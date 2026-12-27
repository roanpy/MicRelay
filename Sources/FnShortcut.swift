import Cocoa
import Carbon

@MainActor
final class FnShortcut {
    private let readBinding: () -> FnBinding
    init(readBinding: (() -> FnBinding)? = nil) {
        self.readBinding = readBinding ?? { FnShortcut.binding }
    }

    private var monitor: Any?
    private var retry: DispatchWorkItem?
    static let delays: [TimeInterval] = [1, 3, 8, 20, 45]
    private var pair = FnPair()
    private var generation: UInt = 0
    private(set) var registrationFailed = false
    private(set) var receivedPair = false
    var listening: Bool { monitor != nil }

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
        retry?.cancel()
        retry = nil
        generation &+= 1
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        pair = FnPair()
    }

    func reset() { pair = FnPair() }

    // Only re-register the passive monitor. Never replay a prior gesture.
    func start(attempt: Int = 0, recover: @escaping (Int) -> Void, action: @escaping () -> Void) {
        stop()
        guard readBinding() == .free else { schedule(attempt, recover); return }
        let current = generation
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self, self.generation == current, self.listening else { return }
                let flags = event.modifierFlags
                let other = !flags.intersection([.control, .shift, .command, .option]).isEmpty
                let keys = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
                if self.pair.observe(fn: event.keyCode == 63, pressed: flags.contains(.function),
                                     modified: other, time: event.timestamp, keys: keys,
                                     receivedAt: ProcessInfo.processInfo.systemUptime) {
                    guard self.readBinding() == .free else {
                        self.stop()
                        self.schedule(0, recover)
                        return
                    }
                    self.receivedPair = true
                    action()
                }
            }
        }
        registrationFailed = monitor == nil
        if registrationFailed { schedule(attempt, recover) }
    }

    private func schedule(_ attempt: Int, _ recover: @escaping (Int) -> Void) {
        guard Self.delays.indices.contains(attempt) else { return }
        let current = generation
        let task = DispatchWorkItem { [weak self] in
            guard let self, self.generation == current, !self.listening else { return }
            self.retry = nil
            recover(attempt + 1)
        }
        retry = task
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.delays[attempt], execute: task)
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
