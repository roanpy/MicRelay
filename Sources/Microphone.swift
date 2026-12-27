import CoreAudio
import Foundation

/// Local only. A device being present says nothing about the RF link or signal.
enum MicrophoneMode: String, CaseIterable {
    case system, byTrigger, preferDJI, builtIn
    static let key = "microphoneMode"
    static func read(_ defaults: UserDefaults) -> Self {
        (defaults.object(forKey: key) as? String).flatMap(Self.init(rawValue:)) ?? .system
    }
    var title: String {
        switch self {
        case .system: return tr("跟随系统", "Follow system")
        case .byTrigger: return tr("按触发方式", "By trigger")
        case .preferDJI: return tr("优先 DJI", "Prefer DJI")
        case .builtIn: return tr("仅用内置麦克风", "Built-in only")
        }
    }
    var detail: String {
        switch self {
        case .system: return tr("沿用当前系统输入。", "Leave the current input unchanged.")
        case .byTrigger: return tr("按 DJI 用接收器，双击 Fn、快捷键和悬浮按钮用内置麦克风。",
                                   "Use the receiver for DJI presses and the built-in mic for Fn, shortcuts and the floating control.")
        case .preferDJI: return tr("找不到 DJI 输入时改用内置麦克风。接收器在线时，无法确认发射器是否连接。",
                                   "Use the built-in mic if the DJI input is absent. A connected receiver does not confirm a transmitter link.")
        case .builtIn: return tr("即使按 DJI 按键，也使用 Mac 内置麦克风。", "Use the Mac’s built-in mic even for DJI presses.")
        }
    }

    func resolve(_ trigger: Trigger, devices: [MicInput]) -> MicChoice {
        if self == .system { return .unchanged }
        let external = devices.filter { $0.kind == .dji }
        let needsDJI = self == .byTrigger ? trigger == .receiver : self == .preferDJI && !external.isEmpty
        let matches = needsDJI ? external : devices.filter { $0.kind == .builtIn }
        if matches.count > 1 { return .blocked(.ambiguous) }
        guard let match = matches.first else { return .blocked(needsDJI ? .noDJI : .noBuiltIn) }
        return .select(match.id)
    }
}

enum MicChoice: Equatable {
    case unchanged, select(AudioDeviceID), blocked(MicIssue)
}
enum MicIssue: Equatable {
    case ambiguous, noDJI, noBuiltIn, unavailable, changed
    var message: String {
        switch self {
        case .ambiguous: return tr("多个输入，请手动选择", "Multiple inputs · Choose manually")
        case .noDJI: return tr("未找到 DJI 麦克风", "DJI input not found")
        case .noBuiltIn: return tr("未找到内置麦克风", "No built-in microphone")
        case .unavailable: return tr("未能切换麦克风，请检查声音设置", "Check Sound input settings")
        case .changed: return tr("输入已变，未启动听写", "Input changed · Canceled")
        }
    }
}
struct MicInput: Equatable {
    enum Kind { case builtIn, dji, other }
    let id: AudioDeviceID
    let kind: Kind

    static func classify(transport: UInt32, name: String, maker: String) -> Kind {
        if transport == kAudioDeviceTransportTypeBuiltIn { return .builtIn }
        guard transport == kAudioDeviceTransportTypeUSB else { return .other }
        let label = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let rx = ["wireless mic rx", "wireless microphone rx"].contains(label)
        let vendor = maker.lowercased().split(whereSeparator: { !$0.isLetter }).contains("dji")
        return (rx && vendor) || label == "dji mic" || label.hasPrefix("dji mic ") ? .dji : .other
    }
}

/// Metadata only. No input streams are opened. Readback is bounded, and a
/// concurrent system change is never countered by a second write.
@MainActor
struct MicrophoneRouter {
    var devices: () -> [MicInput]? = InputDevice.availableInputs
    var current: () -> AudioDeviceID? = { InputDevice.currentID }
    var select: (AudioDeviceID) -> Bool = InputDevice.setDefault
    var pause: () async throws -> Void = { try await Task.sleep(nanoseconds: 40_000_000) }

    func prepare(_ mode: MicrophoneMode, source: Trigger, original: AudioDeviceID?,
                 allowed: () -> Bool) async -> MicChoice {
        guard mode != .system else { return .unchanged }
        guard let inputs = devices() else { return .blocked(.unavailable) }
        let choice = mode.resolve(source, devices: inputs)
        guard case .select(let wanted) = choice else { return choice }
        guard let original, allowed(), !Task.isCancelled, current() == original else { return .blocked(.changed) }
        func verifiedChoice() -> MicChoice {
            guard let latest = devices(), mode.resolve(source, devices: latest) == choice,
                  allowed(), !Task.isCancelled, current() == wanted else { return .blocked(.changed) }
            return choice
        }
        // The default ID can outlive a device disappearing from enumeration.
        guard original != wanted else { return verifiedChoice() }
        guard select(wanted) else { return .blocked(.unavailable) }
        var matched = false
        for _ in 0..<12 {
            do { try await pause() } catch { return .blocked(.changed) }
            guard allowed(), !Task.isCancelled else { return .blocked(.changed) }
            let observed = current()
            if observed == wanted {
                if matched { return verifiedChoice() }
                matched = true
            } else if matched || (observed != nil && observed != original) { return .blocked(.changed) }
        }
        return .blocked(.unavailable)
    }
}

extension InputDevice {
    private static func address(_ selector: AudioObjectPropertySelector, input: Bool = false) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: input ? kAudioObjectPropertyScopeInput : kAudioObjectPropertyScopeGlobal,
                                   mElement: kAudioObjectPropertyElementMain)
    }
    private static func number(_ device: AudioDeviceID, _ selector: AudioObjectPropertySelector, input: Bool = false) -> UInt32? {
        var key = address(selector, input: input)
        var value: UInt32 = 0, size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &key, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }
    static func text(_ device: AudioDeviceID, _ selector: AudioObjectPropertySelector) -> String? {
        var key = address(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout.size(ofValue: value))
        guard AudioObjectGetPropertyData(device, &key, 0, nil, &size, &value) == noErr,
              let value else { return nil }
        return value.takeRetainedValue() as String
    }
    static func kind(_ id: AudioDeviceID) -> MicInput.Kind {
        MicInput.classify(transport: number(id, kAudioDevicePropertyTransportType) ?? 0,
                          name: text(id, kAudioObjectPropertyName) ?? "",
                          maker: text(id, kAudioObjectPropertyManufacturer) ?? "")
    }
    static func availableInputs() -> [MicInput]? {
        var key = address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        let stride = UInt32(MemoryLayout<AudioDeviceID>.stride)
        guard AudioObjectGetPropertyDataSize(system, &key, 0, nil, &size) == noErr,
              size > 0, size % stride == 0, size / stride <= 4096 else { return nil }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size / stride))
        let result = ids.withUnsafeMutableBytes { AudioObjectGetPropertyData(system, &key, 0, nil, &size, $0.baseAddress!) }
        guard result == noErr, size == stride * UInt32(ids.count) else { return nil }
        return ids.compactMap { id in
            guard number(id, kAudioDevicePropertyDeviceIsAlive) == 1,
                  number(id, kAudioDevicePropertyDeviceCanBeDefaultDevice, input: true) == 1 else { return nil }
            return MicInput(id: id, kind: kind(id))
        }
    }
    static func setDefault(_ id: AudioDeviceID) -> Bool {
        #if SMOKE_TEST || FLOW_TEST
        return false
        #else
        var key = address(kAudioHardwarePropertyDefaultInputDevice)
        var value = id
        var writable: DarwinBoolean = false
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectIsPropertySettable(system, &key, &writable) == noErr, writable.boolValue else { return false }
        return AudioObjectSetPropertyData(system, &key, 0, nil, UInt32(MemoryLayout.size(ofValue: value)), &value) == noErr
        #endif
    }
}
