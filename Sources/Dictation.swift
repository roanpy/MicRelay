import Cocoa

#if FLOW_TEST && SYNTHETIC_INPUT
private typealias SessionInputSource = FixtureInput
#else
private typealias SessionInputSource = CGEventSource
#endif

enum TriggerResult {
    case requested(String)
    case rejected(String)
    case preserved(ManualReason)
    case system(SystemDictationCommand?)
    case feedback(StopPhase)
    var phase: StopPhase? { if case .feedback(let phase) = self { return phase }; return nil }
    // An intentional manual handoff is a normal stop, not a failed submission.
    // Presentation only: preserve the precise reason in the activity log.
    var noticePhase: StopPhase? {
        switch self {
        case .preserved(.recovered), .preserved(.draft), .preserved(.blankLine),
             .preserved(.attachment), .preserved(.menu), .preserved(.editing), .preserved(.interaction):
            return .manual
        default: return phase
        }
    }
    var message: String {
        switch self {
        case .requested(let message), .rejected(let message): return message
        case .system(let command): return command?.message ?? tr("已请求系统听写", "Dictation requested")
        case .preserved(let reason): return tr("已停止 · ", "Stopped · ") + reason.message
        case .feedback(let phase): return phase.message
        }
    }
    var accepted: Bool {
        switch self {
        case .requested, .system: return true
        case .feedback(let phase): return !phase.needsReview
        case .rejected, .preserved: return false
        }
    }
}

@MainActor
final class Dictation {
    private let observeChanges: @MainActor (Focus) -> EditorChanges?
    init(observeChanges: @escaping @MainActor (Focus) -> EditorChanges? = { EditorChanges($0) }) {
        self.observeChanges = observeChanges
    }

    private enum FocusGap {
        case available, waiting(until: TimeInterval), consumed
    }

    private struct Session {
        let app: NativeApp
        let focus: Focus
        let start: Double
        var reason: ManualReason?
        var confirmed = false
        var gap = FocusGap.available
        let input: InputCounts
        var viaButton = false
    }
    private var observed: Session?
    var sessionApp: NativeApp? { observed?.app }
    private struct ManualStop {
        let app: NativeApp
        let focus: Focus
        let start: Double
        var gate = ManualStopGate()
    }
    private var manualStop: ManualStop?
    var manualReason: ManualReason? { observed?.reason }
    private struct Pending {
        let focus: Focus
        let started: Double
        let escaped: Double
        var reason: ManualReason?
        var clicks: UInt32
        var gate: StopGate
        var changes: EditorChanges?
        var revision: UInt64 = 0
        var keys: UInt32
        var review: ReviewGate?
        var send: AXUIElement?
        var action: ComposerAction?
        var intent: ComposerAction?
        var triedFocus = false
    }
    // Once submitted, discard the button, review gate and dispatch authority.
    // Only the original editor can be observed. No refocus or target search.
    private struct Receipt {
        let focus: Focus
        let intent: ComposerAction
        let submittedCount: Int
        let input: InputCounts
        let started: Double
        var gate = RestoreGate()
    }
    private var receipt: Receipt?
    private var pending: Pending?
    var review: ReviewGate? { pending?.review }

    // No direct dispatch here. The next observation must repeat every final check.
    func confirmReview(source: Trigger) -> Bool {
        guard var task = pending, var gate = task.review,
              gate.confirm(at: ProcessInfo.processInfo.systemUptime) else { return false }
        let snapshot = Self.input
        guard InputCounts(keys: task.keys, clicks: task.clicks).interference(at: snapshot, completing: source) == nil else { return false }
        task.keys = snapshot.keys
        task.clicks = snapshot.clicks
        task.review = gate
        pending = task
        return true
    }

    var awaitingReceipt: Bool { receipt != nil }
    var dispatchedPhase: StopPhase? { receipt.map { .dispatched($0.intent) } }
    var stopping: Bool { pending != nil || manualStop != nil || awaitingReceipt }
    private var generation: UInt = 0
    func reset() {
        generation &+= 1
        observed = nil
        pending = nil
        manualStop = nil
        receipt = nil
    }

    private func observeReceipt(_ submitted: Receipt, auto: Bool) -> TriggerResult? {
        var observation = submitted
        let focus = submitted.focus
        func intact() -> Bool {
            guard auto, Self.input == submitted.input, AXIsProcessTrusted(),
                  let front = VoiceTarget.front else { return false }
            return front.bundleIdentifier == NativeApp.codex.rawValue && front.processIdentifier == focus.pid
        }
        func finish(_ phase: StopPhase) -> TriggerResult {
            receipt = nil
            return .feedback(phase)
        }
        guard intact(), focus.plainWindow else { return finish(.dispatched(submitted.intent)) }
        var evidence = (empty: false, actionable: false)
        if let current = Focus.current() {
            if current == focus {
                evidence = focus.receiptState(auto: auto, submittedCount: submitted.submittedCount)
                if !focus.sameCodex { evidence = (false, false) }
            } else if !focus.ancestorFocused(current) &&
                        !(submitted.intent == .steer && current.pid == focus.pid &&
                          CFEqual(current.window, focus.window) &&
                          attr(current.editor, kAXRoleAttribute) as? String == "AXButton") {
                return finish(.dispatched(submitted.intent))
            }
        }
        // Temporary page or toolbar focus resets stability but consumes the
        // original deadline. Never re-target the replacement editor.
        let age = ProcessInfo.processInfo.systemUptime - submitted.started
        switch observation.gate.sample(age: age, intact: intact(), empty: evidence.empty, actionable: evidence.actionable) {
        case .waiting: receipt = observation; return nil
        case .uncertain: return finish(.dispatched(submitted.intent))
        case .retained: return finish(.textRemaining)
        case .restored: return finish(.cleared(submitted.intent))
        }
    }

    // Only inspect the toolbar of a session started here. Never fetch transcript text.
    var observing: Bool { observed != nil || stopping }
    enum TrackingFocus { case matched, waiting, lost }

    // Only the passive session watcher may wait through a missing AX value. A gap revokes
    // auto-send permanently for this session. No takeover, refocus or key retry.
    func trackingFocus(allowStartupGap: Bool = false) -> TrackingFocus {
        guard let observed, let front = VoiceTarget.front,
              front.processIdentifier == observed.focus.pid,
              front.bundleIdentifier == observed.app.rawValue else { return .lost }
        let now = ProcessInfo.processInfo.systemUptime
        if case let .waiting(deadline) = observed.gap, now >= deadline { return .lost }
        guard let sample = Focus.snapshot(), sample.pid == observed.focus.pid,
              CFEqual(sample.window, observed.focus.window) else { return .lost }
        if let current = sample.focus {
            if case let .waiting(deadline) = observed.gap {
                guard observed.focus == current, observed.focus.plainWindow,
                      observed.input == Self.input,
                      ProcessInfo.processInfo.systemUptime < deadline else { return .lost }
                self.observed?.gap = .consumed
                return .matched
            }
            let same = observed.focus == current || (observed.app == .codex && observed.focus.ancestorFocused(current))
            return same ? .matched : .lost
        }
        guard allowStartupGap, observed.app == .codex,
              AXIsProcessTrusted(), observed.focus.plainWindow, observed.input == Self.input else { return .lost }
        if observed.confirmed {
            // One missed 650 ms poll may recover only the ability to stop.
            // The next poll must find the original editor. Never extend the window.
            guard case .available = observed.gap,
                  observed.reason == nil || observed.reason == .disabled else { return .lost }
            self.observed?.gap = .waiting(until: now + 1.0)
        } else {
            guard now - observed.start < 1.5 else { return .lost }
            self.observed?.gap = .consumed
        }
        if observed.reason == nil { self.observed?.reason = .recovered }
        return .waiting
    }
    // A menu is an interruption. Retain ONLY an already confirmed recording
    // in its original editor, never a start, review, stop or receipt.
    func preserveStopAfterMenu() -> Bool {
        guard !stopping, observed?.confirmed == true, AXIsProcessTrusted(),
              retainsFocus, observed?.focus.plainWindow == true else { return false }
        if observed?.reason == nil { observed?.reason = .menu }
        return true
    }

    // The original trigger can still stop. Never revive a review or retry
    // a submission when the input route or physical receiver returns.
    @discardableResult
    func disarmForDeviceChange() -> Bool {
        if observed != nil {
            if observed?.reason == nil { observed?.reason = .device }
            return true
        }
        guard var task = pending, task.gate.submit else { return false }
        task.reason = .device
        task.gate = StopGate(submit: false)
        task.review = nil
        task.changes = nil
        pending = task
        return true
    }

    var retainsFocus: Bool { trackingFocus() == .matched }
    func activeState() -> PanelState? {
        guard let observed, AXIsProcessTrusted(), observed.focus.plainWindow,
              SessionGuard.valid(age: ProcessInfo.processInfo.systemUptime - observed.start,
                                 confirmed: observed.confirmed, sameFocus: retainsFocus,
                                 sameRoute: true) else { return nil }
        if observed.app != .codex {
            guard observed.focus.voiceControl(in: observed.app)?.match.action == .stop, retainsFocus else { return nil }
            self.observed?.confirmed = true
            return .recording(false)
        }
        guard observed.focus.composerTextArea else { return nil }
        if observed.reason == nil { self.observed?.reason = observed.input.interference(at: Self.input) }
        let strict = observed.focus.dictationSend() != nil
        guard let state = ComposerPolicy.recording(strict: strict,
                stop: !strict && observed.focus.stopControl() != nil,
                start: observed.focus.hasDictate, armed: self.observed?.reason == nil),
              retainsFocus else { return nil }
        self.observed?.confirmed = true
        if !strict && self.observed?.reason == nil { self.observed?.reason = .toolbar }
        return state
    }

    static var input: InputCounts {
        InputCounts(keys: SessionInputSource.counterForEventType(.hidSystemState, eventType: .keyDown), clicks: clicks)
    }

    private static var clicks: UInt32 {
        SessionInputSource.counterForEventType(.combinedSessionState, eventType: .leftMouseDown)
        &+ SessionInputSource.counterForEventType(.combinedSessionState, eventType: .rightMouseDown)
        &+ SessionInputSource.counterForEventType(.combinedSessionState, eventType: .otherMouseDown)
    }

    private func requestStop(_ focus: Focus, start: Double, reason: ManualReason?, baseline: InputCounts? = nil, source: Trigger? = nil) -> TriggerResult {
        guard !stopping, AXIsProcessTrusted(), let keys = DictationKey.events(escape: true),
              focus.recordingToolbar, focus.sameCodex else { return .rejected(tr("请在 Codex 中停止", "Stop in Codex")) }
        let now = ProcessInfo.processInfo.systemUptime
        let strict = focus.dictationSend() != nil
        guard focus.sameCodex else { return .rejected(tr("焦点已变", "Focus changed")) }
        // One snapshot closes the recording interval and opens the stop interval.
        let snapshot = Self.input
        let block = reason ?? baseline?.interference(at:snapshot, completing:source)
        let allow = baseline != nil && block == nil && strict && now-start >= 0.8 && now-start < 300
        let changes = allow ? observeChanges(focus) : nil
        let failure: ManualReason? = allow && changes == nil ? .unobservable : block
        guard focus.sameCodex, focus.recordingToolbar, Self.input == snapshot else {
            return .rejected(tr("状态已变，请手动停止", "State changed · Stop manually"))
        }
        pending = Pending(focus: focus, started: start, escaped: now, reason: failure,
                          clicks: snapshot.clicks, gate: StopGate(submit: changes != nil),
                          changes: changes, keys: snapshot.keys)
        observed = nil
        for key in keys { key.postToPid(focus.pid) }
        return .requested(tr("Esc · 正在确认停止", "Esc · Checking stop"))
    }

    // Called from a short-lived main-loop timer. A timer tick alone never authorizes Return.
    func checkStop(auto: Bool, mode: BusyMode, delivery: Delivery, canDispatch: () -> Bool) -> TriggerResult? {
        if let receipt { return observeReceipt(receipt, auto: auto) }
        if var stop = manualStop {
            let same = AXIsProcessTrusted() && stop.focus.current(in: stop.app)
            let control = same && stop.focus.acceptsDictation ? stop.focus.voiceControl(in: stop.app)?.match.action : nil
            let outcome = stop.gate.sample(age: ProcessInfo.processInfo.systemUptime - stop.start,
                                           sameFocus: same && stop.focus.current(in: stop.app), control: control)
            switch outcome {
            case .waiting: manualStop = stop; return nil
            case .stopped: manualStop = nil; return .feedback(.manual)
            case .unknown:
                manualStop = nil
                return .rejected(tr("未确认停止，请检查原窗口", "Check stop in original window"))
            }
        }
        guard var task = pending else { return nil }
        let focus = task.focus
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = now-task.escaped
        func withinWindow() -> Bool {
            let stamp = ProcessInfo.processInfo.systemUptime
            return stamp - task.started < 300 && (task.review?.fresh(stamp) ?? (stamp - task.escaped < 5))
        }
        func modifiersClear() -> Bool {
            SessionInputSource.flagsState(.combinedSessionState).intersection(
                [.maskCommand,.maskControl,.maskAlternate,.maskShift,.maskSecondaryFn]).isEmpty
        }
        func fail(_ message: String) -> TriggerResult {
            pending = nil
            return .rejected(message)
        }
        if let changes = task.changes, changes.revision != task.revision {
            // Even an equal-length correction restarts the quiet period.
            // A review already shown to the user must never be re-armed.
            guard task.review == nil else { return fail(tr("转写已变，未发送", "Transcript changed · Not sent")) }
            task.revision = changes.revision
        }
        let keys = SessionInputSource.counterForEventType(.hidSystemState, eventType: .keyDown)
        let intact = AXIsProcessTrusted() && task.clicks == Self.clicks && task.keys == keys &&
            (!task.gate.submit || auto) && VoiceTarget.front?.bundleIdentifier == NativeApp.codex.rawValue
        guard intact else { return fail(tr("输入或权限已变，未发送", "Input changed · Not sent")) }
        guard let current = Focus.current() else {
            if !task.gate.sawCandidate && task.review == nil && elapsed < 0.5 {
                task.gate.restartStability()
                pending = task
                return nil
            }
            return fail(tr("焦点不可用，未发送", "No focus · Not sent"))
        }
        if current != focus {
            guard !task.gate.sawCandidate, task.review == nil, elapsed < 2, focus.plainWindow, focus.ancestorFocused(current) else {
                return fail(tr("焦点已变，未发送", "Focus changed · Not sent"))
            }
            if !task.triedFocus && elapsed >= 0.35 && focus.stopped && task.gate.submit {
                task.triedFocus = true
                // The next stop tick verifies focus. Do not stall the main loop.
                _ = focus.requestFocus(from: current)
            }
            task.gate.restartStability()
            pending = task
            return nil
        }
        guard focus.plainWindow else { return fail(tr("窗口已变，未发送", "Window changed")) }
        let (stopped, available) = focus.stopObservation()
        let count = stopped && task.gate.submit ? focus.characterCount : nil
        let action = task.gate.submit ? available : nil
        let intent = action?.kind.intent(mode)
        if let kind = action?.kind, intent == nil {
            return fail(kind == .queue ? tr("忙时未排队，文字保留", "Busy · Not queued") :
                                        tr("忙时未插队，文字保留", "Busy · Not steered"))
        }
        let send = action?.button
        if let review = task.review {
            guard review.delivery == delivery, let previous = task.send, let send, CFEqual(previous, send),
                  review.count == count, review.action == intent, stopped, focus.sameCodex,
                  now - task.started < 300 else { return fail(tr("内容或操作已变，未发送", "Changed · Not sent")) }
        }
        if let previous = task.send, let send {
            guard task.action == action?.kind, task.intent == intent else { return fail(tr("操作已变，未发送", "Action changed · Not sent")) }
            if !CFEqual(previous, send) {
                // A remounted button must independently pass the entire stability period.
                task.gate.restartStability()
            }
        }
        if let action { task.action = action.kind; task.intent = intent; task.send = action.button }
        let result: StopGate.Outcome
        if var review = task.review {
            result = review.sample(now: now, count: count, action: intent, sameButton: true,
                                   modifiersClear: modifiersClear())
            if result == .cancel { return fail(tr("确认已取消，未发送", "Cancelled · Not sent")) }
            task.review = review
        } else {
            result = task.gate.sample(elapsed: elapsed, unchanged: now-task.started < 300,
                                      stopped: stopped, count: count, sendReady: send != nil, revision: task.revision)
        }
        if result == .wait { pending = task; return nil }
        pending = nil
        switch result {
        case .manual:
            if let reason = task.reason, reason != .disabled { return .preserved(reason) }
            return .feedback(.manual)
        case .send:
            guard let count, count > 1, let send, let confirmed = focus.finishedAction(),
                  confirmed.kind == task.action, let intent, intent == task.intent,
                  confirmed.kind.intent(mode) == intent, CFEqual(send,confirmed.button),
                  focus.characterCount == count, AXIsProcessTrusted(), focus.sameCodex,
                  task.clicks == Self.clicks, keys == SessionInputSource.counterForEventType(.hidSystemState, eventType: .keyDown),
                  withinWindow() else {
                return fail(tr("发送前状态变化，未发送", "State changed · Not sent"))
            }
            let alternate = confirmed.kind == .queue && intent == .steer
            if alternate {
                let check = DictationKey.steerCheck(focus.pid)
                guard check == .verified else { return fail(check.message) }
            }
            if confirmed.kind == .send && CodexBinding.plainCheck() != .verified {
                return fail(tr("请检查回车发送设置，未发送", "Check Enter-to-send · Not sent"))
            }
            if task.review == nil && delivery != .immediate {
                task.review = ReviewGate(delivery: delivery, count: count, action: intent,
                                         now: ProcessInfo.processInfo.systemUptime)
                pending = task
                return nil
            }
            guard modifiersClear() else { return fail(tr("修饰键未松开，未发送", "Release modifiers")) }
            // Resolve key events first. Both transport paths then cross the same
            // final boundary. A stale control or authorization cannot be reused.
            let usesKey = confirmed.kind == .send || alternate
            if usesKey && SystemShortcuts.current.contains(36, alternate ? [.command] : []) {
                return fail(tr("系统快捷键冲突，未发送", "macOS shortcut conflict"))
            }
            let events = usesKey ? DictationKey.sendEvents(steering: alternate) : nil
            let check = SubmissionCheck(visible: confirmed.kind, intent: intent, count: count,
                                        input: InputCounts(keys: task.keys, clicks: task.clicks))
            // Resolve the unique stopped action before sampling the live device.
            // Check the original editor and event counters after device/shortcut reads.
            guard !usesKey || events != nil, let final = focus.finishedAction(), canDispatch(),
                  check.permits(action: final.kind, mode: mode, sameControl: CFEqual(final.button, confirmed.button),
                                characters: focus.characterCount, sameEditor: focus.sameCodex,
                                permitted: AXIsProcessTrusted(), modifiersClear: modifiersClear(),
                                current: Self.input, timely: withinWindow()),
                  task.changes?.revision == task.revision else {
                return fail(tr("提交条件变化，已保留文字", "State changed · Draft kept"))
            }
            if let events {
                for event in events { event.postToPid(focus.pid) }
            } else if AXUIElementPerformAction(final.button,kAXPressAction as CFString) != .success {
                return .feedback(.uncertain)
            }
            receipt = Receipt(focus: focus, intent: intent, submittedCount: count, input: InputCounts(keys: task.keys, clicks: task.clicks),
                              started: ProcessInfo.processInfo.systemUptime)
            return nil
        case .cancel, .wait:
            if !stopped { return fail(tr("未确认停止，请检查波形", "Check recording")) }
            if (count ?? 0) <= 1 { return fail(tr("未确认转写，未发送", "No transcript · Not sent")) }
            if action == nil { return fail(tr("未找到唯一发送键", "No unique Send")) }
            return fail(tr("转写未稳定，未发送", "Text changing · Not sent"))
        }
    }

    private func controlDictation(_ focus: Focus, in app: NativeApp, viaButton: Bool = false) -> TriggerResult {
        let now = ProcessInfo.processInfo.systemUptime
        let age = observed.map { now - $0.start } ?? 0
        let control = focus.voiceControl(in: app)?.match.action
        if observed == nil, control == nil, VoiceButtons.profiles[app.rawValue] != nil {
            return .rejected(tr("请启用语音插件并点入输入框", "Enable voice input and focus the editor"))
        }
        guard let action = VoiceControl.next(session: observed != nil, current: control, age: age),
              focus.performVoiceAction(action, in: app, viaButton: observed?.viaButton ?? viaButton) else {
            reset()
            return .rejected(tr("请检查原窗口的听写状态", "Check dictation in the app"))
        }
        switch action {
        case .start:
            observed = Session(app: app, focus: focus, start: now, reason: .disabled, input: Self.input, viaButton: viaButton)
            return .requested(tr("等待听写 · 手动发送", "Starting · Send manually"))
        case .stop:
            observed = nil
            manualStop = ManualStop(app: app, focus: focus, start: now)
            return .requested(tr("正在确认停止", "Checking stop"))
        }
    }

    // A different trigger can only stop a confirmed, still-visible session.
    // This path has no start, target-switch, focus recovery or send fallback.
    func stopOnlyAfterSwitch(from: Trigger, to: Trigger, pid: pid_t, route: Route) -> TriggerResult {
        guard from != to, !stopping, let observed, observed.confirmed,
              observed.focus.pid == pid, observed.app.route == route,
              observed.focus.current(in: observed.app), activeState() != nil else {
            return .rejected(tr("请在原窗口手动停止", "Stop in original window"))
        }
        return finishPanel(submit: false)
    }

    func finishPanel(submit: Bool) -> TriggerResult {
        if let observed, observed.app != .codex {
            guard !submit, observed.confirmed, AXIsProcessTrusted(), observed.focus.current(in: observed.app) else {
                return .rejected(tr("请在原窗口手动结束", "Finish in original window"))
            }
            return controlDictation(observed.focus, in: observed.app)
        }
        guard let observed, observed.confirmed, observed.focus.sameCodex else {
            return .rejected(tr("请在 Codex 中确认", "Check Codex manually"))
        }
        var reason = observed.reason
        if !submit { reason = .disabled }
        else if reason == nil && observed.focus.dictationSend() == nil { reason = .toolbar }
        return requestStop(observed.focus, start: observed.start, reason: reason, baseline: observed.input, source: .panel)
    }

    func trigger(target: pid_t, route: Route, autoSend: Bool, source: Trigger? = nil, expected: Focus? = nil, startOnly: Bool = false,
                 recoveredFocus: Bool = false, rule: AppRule = .inherit,
                 prepareInput: (() async -> String?)? = nil, stillAllowed: () -> Bool = { true }) async -> TriggerResult {
        let viaButton = rule == .nativeButton
        let maySend = autoSend && rule == .inherit
        let interrupted = TriggerResult.rejected(tr("操作已取消，请检查原窗口", "Canceled · Check original window"))
        guard rule != .menuOnly || route == .system, !Task.isCancelled, stillAllowed() else { return interrupted }
        guard !stopping else { return .rejected(tr("正在确认停止", "Checking stop")) }
        guard route != .disabled else {
            reset()
            return .rejected(tr("当前应用已停用", "Disabled in this app"))
        }
        guard let app = VoiceTarget.front, AXIsProcessTrusted() else {
            reset()
            return .rejected(tr("请检查辅助功能权限", "Check Accessibility permission"))
        }
        let pid = app.processIdentifier
        guard pid == target, route.native.map({ $0.matches(app.bundleIdentifier, route: route) }) ?? true else {
            reset()
            return .rejected(tr("应用已切换", "Active app changed"))
        }
        if Route.terminal(app.bundleIdentifier) {
            reset()
            return .rejected(tr("终端中请手动听写", "Use terminal controls"))
        }
        let epoch = generation
        let baseline = Self.input
        func allowed() -> Bool {
            !Task.isCancelled && generation == epoch && Self.input == baseline &&
                VoiceTarget.front?.processIdentifier == pid && AXIsProcessTrusted() && stillAllowed()
        }
        let sample = Focus.snapshot()
        var initialFocus = sample?.focus
        var resumed = false
        if observed == nil, route == .codex, let expected, expected.pid == pid,
           let sample, sample.pid == pid, CFEqual(sample.window, expected.window),
           expected.webArea || (expected.composerTextArea && (initialFocus == nil || initialFocus?.webArea == true)),
           expected.plainWindow {
            // If the page already handed focus to an editor, pin that editor
            // before yielding. Never substitute a later editor in the same page.
            var anchor = expected
            if let current = initialFocus, current != expected {
                if expected.webArea {
                    guard current.composerTextArea, current.ancestorFocused(expected) else { return interrupted }
                    anchor = current
                } else if !expected.ancestorFocused(current) { return interrupted }
            }
            initialFocus = await StartupFocus.recover(pid: pid, window: sample.window, expected: anchor) {
                allowed() && self.observed == nil
            }
            guard allowed(), observed == nil else { return interrupted }
            resumed = initialFocus != nil
        }
        guard let focus = initialFocus, focus.pid == pid, expected == nil || expected == focus || resumed else {
            reset()
            return .rejected(route == .codex ? tr("请点入 Codex 输入框", "Focus the Codex editor") :
                tr("请先点入普通输入框", "Click an editable field first"))
        }
        if route.native != nil && !focus.plainWindow {
            reset()
            return .rejected(tr("请先返回对话窗口", "Return to the chat"))
        }
        // An explicit stop may refocus only the original editor with recording controls.
        var targetFocus = focus
        if route == .codex, observed?.app == .codex, let original = observed?.focus, original != focus,
           original.ancestorFocused(focus), original.recordingToolbar {
            let recovered = await original.restoreFocus(from: focus, allowed: allowed)
            guard allowed() else { return interrupted }
            if recovered { targetFocus = original }
        }
        if let observed, !SessionGuard.valid(age: ProcessInfo.processInfo.systemUptime - observed.start,
                                             confirmed: observed.confirmed, sameFocus: observed.focus == targetFocus,
                                             sameRoute: observed.app.matches(app.bundleIdentifier, route: route)) {
            reset()
            return .rejected(tr("会话已变化，请手动确认", "Session changed"))
        }
        switch route {
        case .disabled: return .rejected(tr("当前应用已停用", "Disabled in this app"))
        case .system:
            guard focus.acceptsDictation else { return .rejected(tr("请点入可编辑输入框", "Select an editable field")) }
            return await systemDictation(focus, startOnly: startOnly, menuOnly: rule == .menuOnly,
                                         prepareInput: prepareInput, allowed: allowed)
        case .controls(let profile):
            if let prepareInput, observed == nil, focus.voiceControl(in: profile)?.match.action == .start {
                guard allowed(), Focus.current() == focus else { return interrupted }
                if let error = await prepareInput() { return .rejected(error) }
                guard allowed(), Focus.current() == focus, focus.plainWindow,
                      focus.voiceControl(in: profile)?.match.action == .start else { return interrupted }
            }
            return controlDictation(focus, in: profile, viaButton: viaButton)
        case .codex:
            let origin = targetFocus
            // Recall may land on the page instead of the editor. Recover only
            // a unique idle composer in the same window on a start-only request.
            let candidate = observed == nil ? await origin.composer(allowed: allowed) : origin
            guard allowed() else { return interrupted }
            if (startOnly || recoveredFocus || resumed) && (observed != nil || candidate?.stopped != true) {
                return .rejected(tr("请确认对话和听写状态", "Check chat and dictation"))
            }
            guard let focus = candidate, focus.composerTextArea else {
                reset()
                return .rejected(tr("请选择对话并点入输入框", "Select chat and editor"))
            }
            if observed == nil && origin != focus {
                guard await focus.restoreFocus(from: origin, allowed: allowed) else { return interrupted }
            }
            guard allowed() else { return interrupted }
            guard focus.plainWindow, Focus.current() == focus else {
                reset()
                return .rejected(tr("请选择对话并点入输入框", "Select chat and editor"))
            }
            let now = ProcessInfo.processInfo.systemUptime
            let starting = focus.hasDictate
            let previous = observed
            if previous != nil { reset() }
            if starting && focus.stopControl() != nil {
                return .rejected(tr("请在 Codex 确认听写状态", "Check dictation in Codex"))
            }
            let strict = !starting && focus.dictationSend() != nil
            let stopOnly = !starting && !strict && focus.stopControl() != nil
            guard starting || strict || stopOnly else {
                return .rejected(tr("请确认听写状态", "Check dictation status"))
            }
            if let previous {
                let age = now - previous.start
                switch FollowUp.choose(sameFocus: previous.focus == focus && focus == Focus.current(),
                                       toolbar: strict || stopOnly,
                                       armed: strict && maySend && previous.reason == nil, age: age) {
                case .cancel:
                    return .rejected(tr("状态已变，请手动确认", "Check Codex manually"))
                case .submit:
                    return requestStop(focus, start: previous.start, reason: nil, baseline: previous.input, source: source)
                case .stop:
                    return requestStop(focus, start: previous.start, reason: previous.reason ?? .toolbar)
                }
            }
            if !starting {
                if startOnly { return .rejected(tr("请检查原窗口", "Check original window")) }
                return requestStop(focus, start: now, reason: .noSession)
            }
            let labels = ComposerPolicy.dictateLabels
            guard let button = focus.dictationButton(labels: labels) else {
                return .rejected(tr("请检查听写按钮", "Check dictation button"))
            }
            let method = CodexStart.choose(defaultBinding: !viaButton && CodexBinding.usesDefault && !SystemShortcuts.current.contains(2, [.command, .shift]),
                enabled: attr(button, kAXEnabledAttribute) as? Bool == true,
                sameFocus: Focus.current() == focus, stopping: focus.stopControl() != nil)
            if let prepareInput, method != .reject {
                guard allowed(), focus.sameCodex else { return interrupted }
                if let error = await prepareInput() { return .rejected(error) }
                guard allowed(), focus.sameCodex, focus.stopControl() == nil,
                      let current = focus.dictationButton(labels: labels), CFEqual(current, button),
                      attr(current, kAXEnabledAttribute) as? Bool == true else { return interrupted }
            }
            let baseline = Self.input
            // A recalled page does not prove this editor was previously selected.
            let recovered = resumed || recoveredFocus || origin != focus
            let reason = recovered ? ManualReason.recovered : focus.startReason(enabled: maySend)
            guard allowed() else { return interrupted }
            switch method {
            case .shortcut:
                guard let keys = DictationKey.events(), let current = focus.dictationButton(labels: labels),
                      CFEqual(button, current), attr(current, kAXEnabledAttribute) as? Bool == true,
                      VoiceTarget.front?.bundleIdentifier == NativeApp.codex.rawValue,
                      Focus.current() == focus else {
                    return .rejected(tr("请确认当前输入框", "Check the current editor"))
                }
                for key in keys { key.postToPid(pid) }
            case .button:
                guard focus.invoke(button, labels: labels) else {
                    return .rejected(tr("请检查听写按钮", "Check dictation button"))
                }
            case .reject:
                return .rejected(tr("请确认听写状态", "Check dictation status"))
            }
            observed = Session(app: .codex, focus: focus, start: ProcessInfo.processInfo.systemUptime, reason: reason, input: baseline)
            return .requested(method == .shortcut ? tr("⌘⇧D · 等待听写", "⌘⇧D · Waiting") :
                tr("按钮 · 等待听写", "Button · Waiting"))
        }
    }
}
