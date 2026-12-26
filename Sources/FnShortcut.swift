import Cocoa

@MainActor
final class FnShortcut {
    private var monitor: Any?
    private var pair = FnPair()

    // Read only. Unknown preferences never enable a global gesture.
    static var nativeDoubleFn: Bool {
        let keys = UserDefaults.standard.persistentDomain(forName: "com.apple.symbolichotkeys")?["AppleSymbolicHotKeys"] as? [String: Any]
        let entry = keys?["164"] as? [String: Any]
        let value = entry?["value"] as? [String: Any]
        return entry?["enabled"] as? Bool == true && value?["type"] as? String == "modifier"
            && (value?["parameters"] as? [Int])?.first == 0x800000
    }

    static var binding: FnBinding {
        let prefs = UserDefaults.standard
        let keys = prefs.persistentDomain(forName: "com.apple.symbolichotkeys")?["AppleSymbolicHotKeys"] as? [String: Any]
        let entry = keys?["164"] as? [String: Any]
        let value = entry?["value"] as? [String: Any]
        let usage = prefs.persistentDomain(forName: "com.apple.HIToolbox")?["AppleFnUsageType"] as? Int
        return FnBinding.check(usage: usage, enabled: entry?["enabled"] as? Bool,
                               type: value?["type"] as? String, params: value?["parameters"] as? [Int])
    }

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
                                     modified: other, time: event.timestamp, keys: keys) {
                    guard Self.binding == .free else { self.stop(); return }
                    action()
                }
            }
        }
    }
}
