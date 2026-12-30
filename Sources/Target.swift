import Cocoa

/// A window reference is valid only for this process lifetime. Never retain a
/// window title, document path, or transcript. A stale lock must fail closed.
struct WindowLock {
    let app: NSRunningApplication
    let window: AXUIElement

    static func capture(_ app: NSRunningApplication?) -> Self? {
        guard let app, app.isActive, app.processIdentifier != getpid(), AXIsProcessTrusted(),
              let focus = Focus.current(), focus.pid == app.processIdentifier, focus.plainWindow else { return nil }
        return Self(app: app, window: focus.window)
    }
    func matches(_ focus: Focus?) -> Bool {
        guard let focus, !app.isTerminated, focus.pid == app.processIdentifier else { return false }
        return CFEqual(window, focus.window)
    }
    var valid: Bool {
        guard !app.isTerminated, AXIsProcessTrusted() else { return false }
        var role: CFTypeRef?
        return AXUIElementCopyAttributeValue(window, kAXRoleAttribute as CFString, &role) == .success &&
               role as? String == kAXWindowRole
    }
    func raise() -> Bool {
        valid && AXUIElementPerformAction(window, kAXRaiseAction as CFString) == .success
    }
}

@MainActor
final class TargetRouter {
    private var timer: Timer?
    private var expected: NSRunningApplication?
    var recalling: Bool { timer != nil }
    func cancel() { timer?.invalidate(); timer = nil; expected = nil }
    func expects(_ app: NSRunningApplication?) -> Bool {
        recalling && expected != nil && expected == app
    }
    static func launch(_ id: String, failed: @escaping @MainActor () -> Void) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id),
              Bundle(url: url)?.bundleIdentifier == id else { failed(); return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        config.createsNewApplicationInstance = false
        NSWorkspace.shared.openApplication(at: url, configuration: config) { app, error in
            if error != nil || app?.bundleIdentifier != id { DispatchQueue.main.async { failed() } }
        }
    }
    // Activation is asynchronous. Require two observations of the same editor.
    // No activation attempt may turn into a stop or send request.
    func recall(_ target: NSRunningApplication, lock: WindowLock?, completion: @escaping (Focus.Snapshot?) -> Void) {
        cancel()
        let initial = Dictation.input
        let start = ProcessInfo.processInfo.systemUptime
        var raised = false
        var candidate: Focus?
        let original = NSWorkspace.shared.frontmostApplication
        expected = target
        timer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, self.timer === timer else { timer.invalidate(); return }
                @MainActor func finish(_ sample: Focus.Snapshot?) { self.cancel(); completion(sample) }
                let front = NSWorkspace.shared.frontmostApplication
                guard AXIsProcessTrusted(), !target.isTerminated, initial == Dictation.input,
                      ProcessInfo.processInfo.systemUptime - start < 2.5,
                      front == original || front == target else { finish(nil); return }
                guard front == target else { candidate = nil; return }
                let sample = Focus.snapshot()
                let current = sample?.focus
                if let lock, !lock.matches(current) {
                    candidate = nil
                    if !raised {
                        raised = true
                        if !lock.raise() { finish(nil) }
                    }
                    return
                }
                guard let sample, sample.pid == target.processIdentifier,
                      Focus.isPlain(sample.window) else { candidate = nil; return }
                if lock == nil && !Self.uniqueWindow(sample) { finish(nil); return }
                // Only a cold Codex window can enter startup recovery. Never
                // use a later missing value to substitute a previously seen editor.
                if let current {
                    if candidate != current { candidate = current; return }
                } else {
                    guard target.bundleIdentifier == NativeApp.codex.rawValue, lock == nil else { return }
                    guard candidate == nil else { finish(nil); return }
                }
                guard initial == Dictation.input, ProcessInfo.processInfo.systemUptime - start < 2.5
                else { finish(nil); return }
                finish(sample)
            }
        }
        if original != target && !target.activate(options: []) { cancel(); completion(nil) }
    }
    static func uniqueWindow(_ focus: Focus.Snapshot) -> Bool {
        var value: CFTypeRef?
        let app = AXUIElementCreateApplication(focus.pid)
        AXUIElementSetMessagingTimeout(app, 0.2)
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement], windows.count == 1 else { return false }
        return CFEqual(windows[0], focus.window)
    }
}
