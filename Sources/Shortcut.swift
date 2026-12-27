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
        guard f & ~Self.modifiers.rawValue == 0 else { return nil }
        self.init(code: c, flags: .init(rawValue: f))
    }

    var title: String {
        (flags.contains(.control) ? "⌃" : "") + (flags.contains(.option) ? "⌥" : "") +
        (flags.contains(.shift) ? "⇧" : "") + (flags.contains(.command) ? "⌘" : "") + (Self.keys[code] ?? "")
    }

    @MainActor var reserved: Bool { conflict(in: .current) != nil }

    enum Conflict: Equatable {
        case system, codexVoice, codexCustom, reserved, registration

        var message: String {
            switch self {
            case .system: return tr("macOS 已占用", "Used by macOS")
            case .codexVoice: return tr("Codex 听写键", "Codex dictation")
            case .codexCustom: return tr("Codex 已绑定", "Bound in Codex")
            case .reserved: return tr("系统保留组合", "Reserved shortcut")
            case .registration: return tr("注册失败，请换键", "Cannot register")
            }
        }
    }

    func conflict(in system: SystemShortcuts) -> Conflict? {
        if code == 2 && flags == [.command, .shift] { return .codexVoice }
        if code == 12 && (flags == [.command, .control] || flags == [.command, .shift]) { return .reserved }
        if code == 49 && flags == [.command, .option] { return .reserved }
        return system.contains(code, flags) ? .system : nil
    }

    // Exact single chords only. Do not execute or display command strings.
    func matchesCodexKey(_ text: String) -> Bool {
        let pieces = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "⌘", with: "cmd+").replacingOccurrences(of: "⇧", with: "shift+")
            .replacingOccurrences(of: "⌥", with: "alt+").replacingOccurrences(of: "⌃", with: "ctrl+")
            .components(separatedBy: "+").map { $0.trimmingCharacters(in: .whitespaces) }
        var mods: NSEvent.ModifierFlags = []
        for part in pieces.dropLast() {
            switch part {
            case "cmd", "command", "meta", "mod", "cmdorctrl": mods.insert(.command)
            case "option", "alt", "opt": mods.insert(.option)
            case "ctrl", "control": mods.insert(.control)
            case "shift": mods.insert(.shift)
            default: return false
            }
        }
        guard mods == flags, let last = pieces.last else { return false }
        return code == 49 ? ["space", "spacebar", "␣"].contains(last) : last == Self.keys[code]?.lowercased()
    }

    enum BindingMatch { case clear, conflict, unknown }
    func codexMatch(read: ((_ check: (Data) -> Bool) -> Bool) = CodexBinding.checkFile) -> BindingMatch {
        var hit = false
        let readable = read { data in
            guard let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return false }
            for row in rows {
                guard let key = row["key"] as? String, !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      let command = row["command"] as? String, !command.isEmpty else { return false }
                if matchesCodexKey(key) { hit = true }
            }
            return true
        }
        return hit ? .conflict : readable ? .clear : .unknown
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

    func replace(_ key: Shortcut, system: SystemShortcuts? = nil) -> Bool {
        guard key.conflict(in: system ?? .current) == nil else { return false }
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
    static var currentID: AudioDeviceID? {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr,
              device != kAudioObjectUnknown else { return nil }
        return device
    }

    static var currentName: String? {
        guard let device = currentID else { return nil }
        return text(device, kAudioObjectPropertyName)
    }
}

/// One resolution for registration, settings and diagnostics. Invalid overrides
/// are distinct from absence, including when the dictionary itself is damaged.
struct ShortcutSelection {
    enum Source { case global, app, unreadable }
    let source: Source
    let key: Shortcut?
    let invalid: Bool

    init(_ defaults: UserDefaults, id: String) {
        let table = defaults.object(forKey: "appShortcuts")
        if let table, !(table is [String: Any]) {
            source = .unreadable
            key = nil
            invalid = true
            return
        }
        let local = (table as? [String: Any])?[id]
        source = local == nil ? .global : .app
        let stored = local ?? defaults.object(forKey: "shortcut")
        key = Shortcut(values: stored)
        invalid = stored != nil && key == nil
    }
}

extension Controller {
    var appShortcuts: [String: Any] { defaults.dictionary(forKey: "appShortcuts") ?? [:] }
    func shortcutSelection(for id: String) -> ShortcutSelection { ShortcutSelection(defaults, id: id) }
    func appShortcut(_ id: String) -> Shortcut? { Shortcut(values: appShortcuts[id]) }

    // Exactly one trigger is registered. A malformed override must never
    // silently arm a different combination in that application.
    func triggerShortcut(front: String?) -> Shortcut? {
        guard let id = fixedID ?? front, route(for: id) != .disabled else { return nil }
        return configuredShortcut(for: id)
    }
    func configuredShortcut(for id: String) -> Shortcut? {
        shortcutSelection(for: id).key
    }
    /// Report the actual rejected check. Never unregister the old shortcut
    /// or mutate preferences until the new one has been accepted.
    @discardableResult
    func setShortcut(_ key: Shortcut?, for id: String? = nil) -> Shortcut.Conflict? {
        if let id, !Route.configurable(id) || shortcutSelection(for: id).source == .unreadable ||
            (key != nil && route(for: id) == .disabled) { return .registration }
        if let key {
            let system = SystemShortcuts.current
            if let issue = key.conflict(in: system) { return issue }
            let codex = NativeApp.codex.rawValue
            let applies = id == codex || (id == nil && shortcutSelection(for: codex).source == .global)
            if applies && key.codexMatch() == .conflict { return .codexCustom }
            guard active, !testing, !suspended, shortcut.replace(key, system: system) else { return .registration }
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
        return nil
    }
}
