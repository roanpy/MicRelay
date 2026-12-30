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

extension Controller {
    /// Pin app, editor and input counters before yielding the main actor.
    /// Recheck user intent and live device access on resuming focus recovery.
    func beginTrigger(_ source: Trigger, app: NSRunningApplication, recalled: Bool,
                      sample: Focus.Snapshot?, profile: AppProfile, completion: @escaping @MainActor (TriggerResult) -> Void) {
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
        guard let sample = sample ?? Focus.snapshot(), sample.pid == pid else { completion(missing); return }
        let cold = sample.editor == nil
        if cold && (id != NativeApp.codex.rawValue || profile.route != .codex || needsLock || voice.observing) {
            completion(missing)
            return
        }
        runner.start({ [weak self] in
            guard let self else { return invalid }
            @MainActor func allowed() -> Bool {
                guard !Task.isCancelled, self.active, !self.suspended, !self.testing, !self.settingsBusy, !self.menuOpen,
                      ProcessInfo.processInfo.systemUptime - started < 1.5,
                      !app.isTerminated, NSWorkspace.shared.frontmostApplication == app,
                      self.fixedID == nil || self.fixedID == id else { return false }
                let current = self.profile(for: id)
                guard current.rule == profile.rule, current.route == profile.route,
                      !autoSend || (!self.trial && current.submission?.enabled == true) else { return false }
                return source != .receiver || (self.enabled && self.listening && self.receiver.originalDeviceConnected && USBReceiver.hasPermission)
            }
            guard Dictation.input == initial, allowed() else { return invalid }
            let editor: Focus
            if let focused = sample.focus { editor = focused }
            else {
                guard let recovered = await StartupFocus.recover(pid: pid, window: sample.window, allowed: {
                    allowed() && !self.needsLock && !self.voice.observing && Dictation.input == initial
                }) else { return missing }
                guard !recalled || TargetRouter.uniqueWindow(sample) else { return invalid }
                editor = recovered
            }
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
