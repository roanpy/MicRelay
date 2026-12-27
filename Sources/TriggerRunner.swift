import AppKit

/// Owns only the transition from a physical trigger to an observed session.
/// A canceled task must not clear a later task or publish stale UI feedback.
@MainActor
final class TriggerRunner {
    private var task: Task<Void, Never>?
    var busy: Bool { task != nil }

    func cancel() {
        task?.cancel()
        task = nil
    }

    func start(_ operation: @escaping @MainActor () async -> TriggerResult,
               completion: @escaping @MainActor (TriggerResult) -> Void) {
        guard !busy else { return }
        task = Task { @MainActor [weak self] in
            guard !Task.isCancelled else { return }
            let result = await operation()
            guard !Task.isCancelled, let self else { return }
            self.task = nil
            completion(result)
        }
    }
}

/// A missing focused element at launch is different from a selected, ineligible
/// control. Wait only for a stable editor in the pinned window, never for a send.
@MainActor
enum StartupFocus {
    enum Sample<T> { case missing, candidate(T), cancel }

    static func resolve<T: Equatable>(prepare: () -> Void, sample: () -> Sample<T>,
                                      pause: () async throws -> Void = { try await Task.sleep(nanoseconds: 60_000_000) }) async -> T? {
        guard !Task.isCancelled else { return nil }
        let deadline = ProcessInfo.processInfo.systemUptime + 0.9
        prepare()
        var first: T?
        for index in 0...12 {
            if index > 0 { do { try await pause() } catch { return nil } }
            guard !Task.isCancelled, ProcessInfo.processInfo.systemUptime < deadline else { return nil }
            switch sample() {
            case .cancel: return nil
            case .missing: if first != nil { return nil }
            case .candidate(let editor):
                if let first {
                    guard first == editor, !Task.isCancelled, ProcessInfo.processInfo.systemUptime < deadline else { return nil }
                    return editor
                }
                first = editor
            }
        }
        return nil
    }

    static func recover(pid: pid_t, window: AXUIElement, allowed: () -> Bool) async -> Focus? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.2)
        func pinned() -> Bool {
            guard allowed(), AXIsProcessTrusted(), Focus.isPlain(window) else { return false }
            var current: CFTypeRef?
            return AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &current) == .success &&
                current.map { CFEqual($0, window) } == true
        }
        guard pinned() else { return nil }
        return await resolve(prepare: {
            // Process-local accessibility exposure, once per attempt. A write result
            // is never evidence of focus. Only the subsequent AX observations count.
            let key = "AXEnhancedUserInterface" as CFString
            var value: CFTypeRef?
            if AXUIElementCopyAttributeValue(app, key, &value) == .success, value as? Bool == false, pinned() {
                _ = AXUIElementSetAttributeValue(app, key, kCFBooleanTrue)
            }
        }, sample: {
            guard pinned() else { return .cancel }
            var missing = false
            guard let current = Focus.current(onMissing: { missing = CFEqual($0, window) }) else {
                return missing ? .missing : .cancel
            }
            guard current.pid == pid, CFEqual(current.window, window),
                  current.composerTextArea, current.acceptsDictation else { return .cancel }
            return .candidate(current)
        })
    }
}

extension Controller {
    /// Pin app, editor and input counters before yielding the main actor.
    /// Recheck user intent and live device access on resuming focus recovery.
    func beginTrigger(_ source: Trigger, app: NSRunningApplication, recalled: Bool,
                      expected: Focus?, profile: AppProfile, completion: @escaping @MainActor (TriggerResult) -> Void) {
        let pid = app.processIdentifier
        let id = app.bundleIdentifier
        let initial = Dictation.input
        let mode = microphoneMode
        let startOnly = recalled || (trial && !voice.observing)
        let autoSend = !trial && profile.submission?.enabled == true
        let started = ProcessInfo.processInfo.systemUptime
        let invalid = TriggerResult.rejected(tr("目标或输入已变，操作已取消", "Target or input changed · Canceled"))
        let missing = TriggerResult.rejected(profile.route == .codex ?
            tr("请点入 Codex 输入框", "Focus the Codex editor") : tr("请先点入普通输入框", "Click an editable field first"))
        var window: AXUIElement?
        let initialEditor = expected ?? Focus.current(onMissing: { window = $0 })
        let coldWindow = window
        let cold = initialEditor == nil
        if cold && (coldWindow == nil || id != NativeApp.codex.rawValue || profile.route != .codex ||
                    recalled || needsLock || voice.observing) {
            completion(missing)
            return
        }
        runner.start({ [weak self] in
            guard let self else { return invalid }
            @MainActor func allowed() -> Bool {
                guard !Task.isCancelled, self.active, !self.suspended, !self.testing, !self.settingsBusy, !self.menuOpen,
                      ProcessInfo.processInfo.systemUptime - started < 1.5,
                      !app.isTerminated, NSWorkspace.shared.frontmostApplication == app,
                      self.fixedID == nil || self.fixedID == id,
                      self.rule(for: id) == profile.rule, self.route(for: id) == profile.route,
                      !autoSend || (!self.trial && self.profile(for: id).submission?.enabled == true)
                else { return false }
                return source != .receiver || (self.enabled && self.listening && self.receiver.originalDeviceConnected && USBReceiver.hasPermission)
            }
            guard Dictation.input == initial, allowed() else { return invalid }
            let editor: Focus
            if let initialEditor { editor = initialEditor }
            else if let coldWindow, let recovered = await StartupFocus.recover(pid: pid, window: coldWindow, allowed: {
                allowed() && !self.needsLock && !self.voice.observing && Dictation.input == initial
            }) { editor = recovered }
            else { return missing }
            guard editor.pid == pid, Dictation.input == initial else { return invalid }
            // Stop paths do not prepare input, even when the physical trigger changed.
            let prepare: (() async -> String?)?
            if mode == .system || self.voice.observing {
                prepare = nil
            } else {
                prepare = {
                    await self.prepareMicrophone(mode, source: source) {
                        allowed() && self.microphoneMode == mode && Dictation.input == initial &&
                            (!self.needsLock || self.windowLock?.matches(editor) == true)
                    }
                }
            }
            return await self.voice.trigger(target: pid, route: profile.route, autoSend: autoSend,
                source: source, expected: editor, startOnly: startOnly || cold, recoveredFocus: cold,
                rule: profile.rule, prepareInput: prepare) {
                    allowed() && (!self.needsLock || self.windowLock?.matches(editor) == true)
                }
        }, completion: completion)
    }
}
