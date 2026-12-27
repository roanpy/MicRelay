import Cocoa
import Carbon

@MainActor
final class FnShortcut {
    private var monitor: Any?
    private var pair = FnPair()

    // Read only. Unknown preferences never enable a global gesture.
    struct Configuration {
        let binding: FnBinding
        let nativeDoubleFn: Bool

        init(usage: Int?, entry: [String: Any]?) {
            let enabled = entry?["enabled"] as? Bool
            let value = entry?["value"] as? [String: Any]
            let type = value?["type"] as? String
            let params = FnBinding.parameters(value)
            binding = FnBinding.check(usage: usage, enabled: enabled, type: type, params: params)
            nativeDoubleFn = enabled == true && type == "modifier" && params?.first == 0x800000
        }
    }

    // One snapshot per display refresh. Never cache a grant across real events.
    static var configuration: Configuration {
        let prefs = UserDefaults.standard
        let keys = prefs.persistentDomain(forName: "com.apple.symbolichotkeys")?["AppleSymbolicHotKeys"] as? [String: Any]
        let usage = prefs.persistentDomain(forName: "com.apple.HIToolbox")?["AppleFnUsageType"] as? Int
        return Configuration(usage: usage, entry: keys?["164"] as? [String: Any])
    }

    static var binding: FnBinding { configuration.binding }
    static var nativeDoubleFn: Bool { configuration.nativeDoubleFn }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        pair = FnPair()
    }

    func reset() { pair = FnPair() }

    func start(_ action: @escaping () -> Void) {
        stop()
        guard Self.binding == .free else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self else { return }
                let flags = event.modifierFlags
                let other = !flags.intersection([.control, .shift, .command, .option]).isEmpty
                let keys = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
                if self.pair.observe(fn: event.keyCode == 63, pressed: flags.contains(.function),
                                     modified: other, time: event.timestamp, keys: keys,
                                     receivedAt: ProcessInfo.processInfo.systemUptime) {
                    guard Self.binding == .free else { self.stop(); return }
                    action()
                }
            }
        }
    }
}

/// Read-only snapshot. This covers macOS symbolic shortcuts, not every
/// third-party event monitor. Global registration is still required.
struct SystemShortcuts {
    private let bindings: [(code: Int, flags: UInt)]
    let readable: Bool

    init(entries: [[String: Any]]?) {
        readable = entries != nil
        bindings = (entries ?? []).compactMap { entry in
            guard entry[kHISymbolicHotKeyEnabled as String] as? Bool == true,
                  let code = entry[kHISymbolicHotKeyCode as String] as? Int,
                  let bits = entry[kHISymbolicHotKeyModifiers as String] as? Int else { return nil }
            var flags: NSEvent.ModifierFlags = []
            if bits & cmdKey != 0 { flags.insert(.command) }
            if bits & shiftKey != 0 { flags.insert(.shift) }
            if bits & optionKey != 0 { flags.insert(.option) }
            if bits & controlKey != 0 { flags.insert(.control) }
            if bits & kEventKeyModifierFnMask != 0 { flags.insert(.function) }
            return (code, flags.rawValue)
        }
    }

    // Carbon also includes system defaults absent from the preferences file.
    // This API is main-thread only. Never call it on a key or polling loop.
    @MainActor static var current: Self {
        var raw: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&raw) == noErr, let raw else { return Self(entries: nil) }
        return Self(entries: raw.takeRetainedValue() as? [[String: Any]])
    }

    func contains(_ code: UInt16, _ flags: NSEvent.ModifierFlags) -> Bool {
        bindings.contains { $0.code == Int(code) && $0.flags == flags.rawValue }
    }
}
