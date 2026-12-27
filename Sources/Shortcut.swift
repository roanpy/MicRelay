import AppKit
import Carbon
import CoreAudio

struct Shortcut: Equatable {
    let code: UInt16
    let flags: NSEvent.ModifierFlags
    static let modifiers: NSEvent.ModifierFlags = [.control, .option, .shift, .command]
    // Physical keys, labeled using the US layout.
    static let keys = Dictionary(uniqueKeysWithValues: zip(
        [0,1,2,3,4,5,6,7,8,9,11,12,13,14,15,16,17,18,19,20,21,22,23,25,26,28,29,31,32,34,35,37,38,40,45,46,49] as [UInt16],
        Array("ASDFHGZXCVBQWERYT1234659780OUIPLJKNM␣".uppercased()).map(String.init)))

    init?(code: UInt16, flags: NSEvent.ModifierFlags) {
        let mods = flags.intersection(Self.modifiers)
        guard Self.keys[code] != nil, !flags.contains(.function),
              mods.rawValue.nonzeroBitCount >= 2 else { return nil }
        self.code = code
        self.flags = mods
    }

    init?(_ defaults: UserDefaults) {
        self.init(values: defaults.array(forKey: "shortcut"))
    }

    var stored: [Int] { [Int(code), Int(flags.rawValue)] }

    init?(values: Any?) {
        guard let values = values as? [Int], values.count == 2,
              let c = UInt16(exactly: values[0]), let f = UInt(exactly: values[1]) else { return nil }
        self.init(code: c, flags: .init(rawValue: f))
    }

    var title: String {
        (flags.contains(.control) ? "⌃" : "") + (flags.contains(.option) ? "⌥" : "") +
        (flags.contains(.shift) ? "⇧" : "") + (flags.contains(.command) ? "⌘" : "") + (Self.keys[code] ?? "")
    }

    var reserved: Bool {
        if code == 2 && flags == [.command, .shift] { return true }
        if code == 12 && flags == [.command, .control] { return true }
        if code == 12 && flags == [.command, .shift] { return true }
        if code == 49 && flags == [.command, .option] { return true }
        let prefs = UserDefaults.standard.persistentDomain(forName: "com.apple.symbolichotkeys")
        let keys = prefs?["AppleSymbolicHotKeys"] as? [String: Any] ?? [:]
        return keys.values.contains { entry in
            guard let item = entry as? [String: Any], item["enabled"] as? Bool == true,
                  let value = item["value"] as? [String: Any], value["type"] as? String == "standard",
                  let params = value["parameters"] as? [Int], params.count >= 3 else { return false }
            return params[1] == Int(code) && params[2] & Int(Self.modifiers.rawValue) == Int(flags.rawValue)
        }
    }

    var carbonFlags: UInt32 {
        var bits = 0
        if flags.contains(.command) { bits |= cmdKey }
        if flags.contains(.control) { bits |= controlKey }
        if flags.contains(.option) { bits |= optionKey }
        if flags.contains(.shift) { bits |= shiftKey }
        return UInt32(bits)
    }
}

@MainActor
final class GlobalShortcut {
    private var handler: EventHandlerRef?
    private var registration: EventHotKeyRef?
    private var serial: UInt32 = 0
    private var held = false
    private(set) var current: Shortcut?
    var action: (() -> Void)?

    func replace(_ key: Shortcut) -> Bool {
        guard !key.reserved else { return false }
        if key == current { return true }
        if handler == nil {
            var events = [kEventHotKeyPressed, kEventHotKeyReleased].map {
                EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
            }
            let result = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
                guard let event, let context else { return OSStatus(eventNotHandledErr) }
                var id = EventHotKeyID()
                guard GetEventParameter(event, EventParamName(kEventParamDirectObject),
                          EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                      id.signature == 0x4D524C59 else { return OSStatus(eventNotHandledErr) }
                let owner = Unmanaged<GlobalShortcut>.fromOpaque(context).takeUnretainedValue()
                MainActor.assumeIsolated {
                    owner.handle(id.id, down: GetEventKind(event) == kEventHotKeyPressed)
                }
                return noErr
            }, 2, &events, Unmanaged.passUnretained(self).toOpaque(), &handler)
            guard result == noErr else { return false }
        }
        var next: EventHotKeyRef?
        let id = EventHotKeyID(signature: 0x4D524C59, id: serial &+ 1)
        guard RegisterEventHotKey(UInt32(key.code), key.carbonFlags, id, GetApplicationEventTarget(),
                                 UInt32(kEventHotKeyExclusive), &next) == noErr, let next else { return false }
        if let registration { UnregisterEventHotKey(registration) }
        registration = next
        serial = id.id
        current = key
        held = false
        return true
    }

    func handle(_ id: UInt32, down: Bool) {
        guard id == serial, current != nil else { return }
        let fire = down && !held
        held = down
        if fire { action?() }
    }

    func stop() {
        if let registration { UnregisterEventHotKey(registration) }
        if let handler { RemoveEventHandler(handler) }
        registration = nil
        handler = nil
        current = nil
        held = false
    }
}

enum InputDevice {
    static var name: String { currentName ?? tr("无默认输入", "No default input") }
    static var currentName: String? {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr,
              device != kAudioObjectUnknown else { return nil }
        address.mSelector = kAudioObjectPropertyName
        var value: Unmanaged<CFString>?
        size = UInt32(MemoryLayout.size(ofValue: value))
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr,
              let value else { return nil }
        return value.takeRetainedValue() as String
    }
}

extension Controller {
    var appShortcuts: [String: Any] { defaults.dictionary(forKey: "appShortcuts") ?? [:] }
    func appShortcut(_ id: String) -> Shortcut? { Shortcut(values: appShortcuts[id]) }

    // Exactly one trigger is registered. A malformed override must never
    // silently arm a different combination in that application.
    func triggerShortcut(front: String?) -> Shortcut? {
        guard let id = fixedID ?? front, route(for: id) != .disabled else { return nil }
        return configuredShortcut(for: id)
    }
    func configuredShortcut(for id: String) -> Shortcut? {
        if let saved = appShortcuts[id] { return Shortcut(values: saved) }
        return Shortcut(defaults)
    }
    func setShortcut(_ key: Shortcut?, for id: String? = nil) -> Bool {
        if let id, !Route.configurable(id) || (key != nil && route(for: id) == .disabled) { return false }
        if let key {
            guard active, !testing, !suspended, shortcut.replace(key) else { return false }
        }
        if let id {
            var keys = appShortcuts
            keys[id] = key?.stored
            defaults.set(keys, forKey: "appShortcuts")
        } else {
            defaults.set(key?.stored, forKey: "shortcut")
        }
        syncKeyboard()
        reset()
        return true
    }
}
