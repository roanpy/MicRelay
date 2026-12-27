import Cocoa

#if FLOW_TEST && SYNTHETIC_INPUT
private typealias SessionInputSource = FixtureInput
#else
private typealias SessionInputSource = CGEventSource
#endif

private func attr(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
    return value
}

private func element(_ root: AXUIElement, _ key: String) -> AXUIElement? {
    guard let item = attr(root, key), CFGetTypeID(item) == AXUIElementGetTypeID() else { return nil }
    return (item as! AXUIElement)
}

private func children(_ root: AXUIElement) -> [AXUIElement] {
    attr(root, kAXChildrenAttribute) as? [AXUIElement] ?? []
}

enum DictationKey {
    // Build both halves before dispatch. No global post, delay or second attempt.
    static func events(escape: Bool = false) -> [CGEvent]? {
        make(code: escape ? 53 : 2, flags: escape ? [] : [.maskCommand, .maskShift])
    }

    static func antigravityEvents() -> [CGEvent]? { make(code: 46, flags: .maskControl) }

    static func sendEvents(steering: Bool = false) -> [CGEvent]? {
        make(code: 36, flags: steering ? .maskCommand : [])
    }

    static func steerCheck(_ pid: pid_t) -> CodexBinding.ReturnCheck {
        #if FLOW_TEST
        return fixtureProcess?.processIdentifier == pid && fixtureAllowsAlternate ? .verified : .binding
        #else
        guard let app = NSRunningApplication(processIdentifier: pid),
              app.bundleIdentifier == NativeApp.codex.rawValue, let url = app.bundleURL,
              let info = CFBundleCopyInfoDictionaryForURL(url as CFURL) as? [String: Any] else { return .identity }
        return CodexBinding.steerCheck(version: info["CFBundleShortVersionString"] as? String)
        #endif
    }

    private static func make(code: CGKeyCode, flags: CGEventFlags) -> [CGEvent]? {
        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: false) else { return nil }
        down.flags = flags
        up.flags = down.flags
        return [down, up]
    }
}

private enum VoiceTarget {
    static var front: (processIdentifier: pid_t, bundleIdentifier: String?)? {
        #if FLOW_TEST
        guard let child = fixtureProcess, child.isRunning else { return nil }
        return (child.processIdentifier, fixtureHost.rawValue)
        #else
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        return (app.processIdentifier, app.bundleIdentifier)
        #endif
    }
}

struct Focus: Equatable {
    let pid: pid_t
    let window, editor: AXUIElement

    static func current(onMissing: ((AXUIElement) -> Void)? = nil) -> Focus? {
        guard let pid = VoiceTarget.front?.processIdentifier else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.2)
        #if FLOW_TEST
        guard let window = (attr(app, kAXWindowsAttribute) as? [AXUIElement])?.first(where: { candidate in
                  children(candidate).contains { attr($0, kAXRoleAttribute) as? String == "AXGroup" }
              }),
              let group = children(window).first(where: { attr($0, kAXRoleAttribute) as? String == "AXGroup" }) else { return nil }
        if fixtureMissingFocus { onMissing?(window); return nil }
        let row = children(group)
        guard let first = row.first else { return nil }
        // Only in the isolated fixture, model the toolbar receiving focus after ⌘Return.
        let editor = row.count == 2 && label(row[1]) == "Steer" ? row[1] : first
        #else
        guard let window = element(app, kAXFocusedWindowAttribute) else { return nil }
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &value)
        // Only a missing value permits startup recovery. Never recover from a secure field,
        // a timeout, a denied request or a missing window.
        if status == .noValue { onMissing?(window) }
        guard status == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        let editor = value as! AXUIElement
        guard attr(editor, kAXSubroleAttribute) as? String != "AXSecureTextField" else { return nil }
        #endif
        return Focus(pid: pid, window: window, editor: editor)
    }

    static func == (a: Focus, b: Focus) -> Bool {
        a.pid == b.pid && CFEqual(a.window, b.window) && CFEqual(a.editor, b.editor)
    }

    var acceptsDictation: Bool {
        var settable = DarwinBoolean(false)
        let editable = attr(editor, "AXEditable") as? Bool ??
            (AXUIElementIsAttributeSettable(editor, kAXValueAttribute as CFString, &settable) == .success && settable.boolValue)
        return TextTarget.allows(role: attr(editor, kAXRoleAttribute) as? String,
                          subrole: attr(editor, kAXSubroleAttribute) as? String,
                          enabled: attr(editor, kAXEnabledAttribute) as? Bool,
                          editable: editable)
    }

    // Electron may expose a read-only transcript while recording. Only use
    // recognized Codex controls in that state, never the system key fallback.
    var composerTextArea: Bool {
        attr(editor, kAXRoleAttribute) as? String == "AXTextArea" &&
        attr(editor, kAXSubroleAttribute) as? String != "AXSecureTextField" &&
        attr(editor, kAXEnabledAttribute) as? Bool != false
    }

    private static func label(_ button: AXUIElement) -> String {
        let description = attr(button, kAXDescriptionAttribute) as? String ?? ""
        return description.isEmpty ? (attr(button, kAXTitleAttribute) as? String ?? "") : description
    }

    // Read only buttons beside this editor. Electron may wrap them again when
    // switching between streaming, transcribing and ready states.
    private var composerButtons: [AXUIElement] { buttonsBesideEditor(allowField: false) }

    private var editableField: Bool {
        attr(editor, kAXRoleAttribute) as? String == "AXTextField" && acceptsDictation
    }

    private func buttonsBesideEditor(allowField: Bool) -> [AXUIElement] {
        guard composerTextArea || (allowField && editableField), let parent = element(editor, kAXParentAttribute) else { return [] }
        var level = children(parent)
        guard level.count <= 16, level.contains(where: { CFEqual($0,editor) }) else { return [] }
        var result: [AXUIElement] = []
        var remaining = 48
        for depth in 0...2 {
            remaining -= level.count
            guard remaining >= 0 else { return [] }
            var next: [AXUIElement] = []
            for node in level {
                switch attr(node, kAXRoleAttribute) as? String {
                case "AXTextArea", "AXTextField": if !CFEqual(node,editor) { return [] }
                case "AXButton": result.append(node)
                case "AXGroup":
                    if depth < 2 { next += children(node) }
                default: break
                }
            }
            level = next
        }
        return result
    }

    private var controls: [String] { composerButtons.map(Self.label) }

    // No search for another editor after starting. Only tolerate focus on an
    // ancestor of this very same editor, in the original window and process.
    func ancestorFocused(_ current: Focus) -> Bool {
        guard current.pid == pid, CFEqual(window,current.window),
              ComposerPolicy.canRecover(role: attr(current.editor,kAXRoleAttribute) as? String ?? "") else { return false }
        var node = editor
        for _ in 0..<14 {
            guard let parent = element(node,kAXParentAttribute) else { break }
            if CFEqual(parent,current.editor) { return true }
            if CFEqual(parent,window) { break }
            node = parent
        }
        return false
    }

    var hasDictate: Bool {
        controls.contains(where: ["听写", "Dictate", "聽寫"].contains)
    }

    // Ignore only one explicitly disabled Send. Unknown state, duplicate
    // submit controls and pending follow-up actions must remain blockers.
    private var idleControls: [String] {
        let buttons = composerButtons
        var labels = buttons.map(Self.label)
        let actions = labels.indices.filter { ComposerAction(labels[$0]) != nil }
        if actions.count == 1, let i = actions.first, ComposerAction(labels[i]) == .send,
           attr(buttons[i], kAXEnabledAttribute) as? Bool == false {
            labels.remove(at: i)
        }
        return labels
    }

    /// This observation can never authorize a send. A busy composer can
    /// replace Send with a disabled Queue or Steer after consuming the draft.
    fileprivate func receiptState(auto: Bool) -> (empty: Bool, actionable: Bool) {
        guard acceptsDictation, let count = characterCount, count >= 0 else { return (false, false) }
        let buttons = composerButtons
        var labels = buttons.map(Self.label)
        if let kind = ComposerAction.unique(labels),
           let index = labels.firstIndex(where: { ComposerAction($0) == kind }) {
            let enabled = attr(buttons[index], kAXEnabledAttribute) as? Bool
            if count > 1 { return (false, enabled == true && characterCount == count) }
            guard enabled == false else { return (false, false) }
            labels.remove(at: index)
        }
        guard count <= 1, ComposerPolicy.canArm(count: 0, controls: labels),
              count == 0 || singleLineBreak(enabled: auto), characterCount == count else { return (false, false) }
        return (true, false)
    }

    var characterCount: Int? { attr(editor, kAXNumberOfCharactersAttribute) as? Int }

    // Only requested for an opted-in Codex start reporting exactly one UTF-16 unit.
    // Never request AXValue, a selection, or the entire editor.
    func singleLineBreak(enabled: Bool) -> Bool {
        guard enabled, composerTextArea, acceptsDictation else { return false }
        return StopGate.singleNewline(enabled: enabled, count: characterCount) {
            var unit = CFRange(location: 0, length: 1)
            guard let parameter = AXValueCreate(.cfRange, &unit) else { return nil }
            var value: CFTypeRef?
            guard AXUIElementCopyParameterizedAttributeValue(editor, kAXStringForRangeParameterizedAttribute as CFString,
                    parameter, &value) == .success else { return nil }
            return value as? String
        }
    }

    func startReason(enabled: Bool) -> ManualReason? {
        guard enabled else { return .disabled }
        guard acceptsDictation else { return .editor }
        let count = characterCount
        let newline = count == 1 && singleLineBreak(enabled: enabled)
        let buttons = idleControls
        if let reason = ComposerPolicy.manualReason(count: count, controls: buttons, newline: newline) {
            return reason
        }
        guard buttons == idleControls else { return .controls }
        guard count == characterCount else { return .draft }
        return nil
    }

    // Electron can leave focus on the web area while a response streams.
    // Only recover from page focus, never from another editor, sheet or window.
    @MainActor
    func composer(allowed: () -> Bool) async -> Focus? {
        guard allowed() else { return nil }
        if hasDictate || dictationSend() != nil || stopControl() != nil { return self }
        // An already focused composer can briefly lack its adjacent controls.
        // Only retry discovery on this exact editor, never the action.
        if composerTextArea {
            let ready = await ComposerPolicy.waitForFocus({
                guard allowed(), Focus.current() == self else { return nil }
                return hasDictate || dictationSend() != nil || stopControl() != nil
            })
            return ready ? self : nil
        }
        guard ComposerPolicy.canRecover(role: attr(editor, kAXRoleAttribute) as? String ?? "")
        else { return nil }
        let deadline = ProcessInfo.processInfo.systemUptime + 0.9
        var todo = [window]
        var match: Focus?
        var slice = ProcessInfo.processInfo.systemUptime
        while let node = todo.popLast() {
            let now = ProcessInfo.processInfo.systemUptime
            guard now < deadline else { return nil }
            if now - slice >= 0.008 {
                await Task.yield()
                guard allowed(), Focus.current() == self else { return nil }
                slice = ProcessInfo.processInfo.systemUptime
            }
            let role = attr(node, kAXRoleAttribute) as? String
            if role == "AXSheet" || role == "AXDialog" { return nil }
            if role == "AXTextArea" {
                let candidate = Focus(pid: pid, window: window, editor: node)
                if candidate.hasDictate || candidate.dictationSend() != nil || candidate.stopControl() != nil {
                    guard match == nil else { return nil }
                    match = candidate
                }
            } else if role != "AXStaticText" && role != "AXButton" && role != "AXImage" {
                todo += children(node)
            }
        }
        guard allowed(), ProcessInfo.processInfo.systemUptime < deadline, let match, let current = Focus.current(), current == self || current == match else { return nil }
        return match
    }

    func requestFocus(from origin: Focus) -> Bool {
        guard let current = Focus.current() else { return false }
        if current == self { return true }
        guard current == origin, current.pid == pid, CFEqual(current.window, window),
              ComposerPolicy.canRecover(role: attr(current.editor, kAXRoleAttribute) as? String ?? ""),
              AXUIElementSetAttributeValue(editor, kAXFocusedAttribute as CFString, kCFBooleanTrue) == .success
        else { return false }
        return true
    }

    // Only the original editor may become focused. Never repeat the AX action.
    @MainActor
    func restoreFocus(from origin: Focus, allowed: () -> Bool) async -> Bool {
        guard allowed(), requestFocus(from: origin) else { return false }
        return await ComposerPolicy.waitForFocus({
            guard allowed(), let latest = Focus.current() else { return nil }
            if latest == self { return true }
            return latest == origin ? false : nil
        })
    }

    // Accept only the exact action sequence adjacent to one editor. Some
    // versions expose the toolbar directly, others wrap it in one or two groups.
    func dictationSend() -> AXUIElement? {
        guard attr(editor, kAXRoleAttribute) as? String == "AXTextArea",
              let parent = element(editor, kAXParentAttribute) else { return nil }
        let row = children(parent)
        guard (2...5).contains(row.count), CFEqual(row[0], editor) else { return nil }
        var nodes = Array(row.dropFirst())
        for _ in 0..<2 {
            var flattened: [AXUIElement] = []
            for node in nodes {
                if attr(node,kAXRoleAttribute) as? String == "AXGroup" {
                    let group = children(node)
                    guard !group.isEmpty else { return nil }
                    flattened += group
                } else { flattened.append(node) }
                guard flattened.count <= 4 else { return nil }
            }
            nodes = flattened
        }
        guard (1...4).contains(nodes.count) else { return nil }
        let roles = nodes.map { attr($0, kAXRoleAttribute) as? String ?? "" }
        guard roles.allSatisfy({ $0 == "AXButton" || $0 == "AXCheckBox" }) else { return nil }
        let labels = nodes.map(Self.label)
        guard let index = ComposerPolicy.sendIndex(roles: roles, labels: labels) else { return nil }
        return nodes[index]
    }

    // Some versions nest the stop button inside a second group while a
    // response streams. Restrict this lookup to stop-only labels.
    func stopControl() -> AXUIElement? {
        let matches = composerButtons.filter { ComposerPolicy.stopLabels.contains(Self.label($0)) }
        return matches.count == 1 ? matches[0] : nil
    }

    func dictationButton(labels: Set<String>) -> AXUIElement? {
        let buttons = composerButtons.filter { labels.contains(Self.label($0)) }
        return buttons.count == 1 ? buttons.first : nil
    }

    func invoke(_ button: AXUIElement, labels: Set<String>) -> Bool {
        guard attr(button, kAXEnabledAttribute) as? Bool == true,
              let again = dictationButton(labels: labels), CFEqual(button, again),
              Focus.current() == self else { return false }
        return AXUIElementPerformAction(button, kAXPressAction as CFString) == .success
    }

    var plainWindow: Bool { Self.isPlain(window) }

    static func isPlain(_ window: AXUIElement) -> Bool {
        ComposerWindow.allows(role:attr(window,kAXRoleAttribute) as? String,
                              subrole:attr(window,kAXSubroleAttribute) as? String,
                              modal:attr(window,kAXModalAttribute) as? Bool,
                              hasSheet:children(window).contains {
                                  ["AXSheet","AXDialog"].contains(attr($0,kAXRoleAttribute) as? String ?? "")
                              })
    }

    func current(in app: NativeApp) -> Bool {
        VoiceTarget.front?.bundleIdentifier == app.rawValue &&
            plainWindow && (composerTextArea || (app != .codex && editableField)) && Focus.current() == self
    }

    var sameCodex: Bool { current(in: .codex) }

    func voiceControl() -> (button: AXUIElement, match: VoiceControl.Match)? {
        var candidate: (AXUIElement, VoiceControl.Match)?
        let buttons = buttonsBesideEditor(allowField: true)
        let actions = buttons.compactMap { ComposerAction(Self.label($0)) }
        for button in buttons {
            guard let match = VoiceControl.match(Self.label(button), help: attr(button, kAXHelpAttribute) as? String ?? "") else { continue }
            guard candidate == nil, attr(button, kAXEnabledAttribute) as? Bool == true else { return nil }
            // A terminal may interpret Control-M as Return. Require a distinct
            // Send sibling even when the control advertises the shortcut.
            candidate = (button, .init(action: match.action, shortcut: match.shortcut && actions == [.send]))
        }
        return candidate
    }

    func performVoiceAction(_ expected: VoiceControl, in app: NativeApp, viaButton: Bool) -> Bool {
        guard app != .codex, let first = voiceControl(), first.match.action == expected,
              acceptsDictation, current(in: app),
              let verified = voiceControl(), first.match == verified.match,
              CFEqual(first.button, verified.button), current(in: app) else { return false }
        if !viaButton && app.allowsControlM && first.match.shortcut {
            guard let keys = DictationKey.antigravityEvents() else { return false }
            for key in keys { key.postToPid(pid) }
            return true
        }
        return AXUIElementPerformAction(verified.button, kAXPressAction as CFString) == .success
    }

    var recordingToolbar: Bool {
        !hasDictate && (dictationSend() != nil || stopControl() != nil)
    }

    var stopped: Bool {
        acceptsDictation && hasDictate && stopControl() == nil && dictationSend() == nil
    }

    // This is only consulted *after* a verified dictation session and ESC.
    // A generic send button in an arbitrary window cannot initiate a send.
    func finishedAction() -> (button: AXUIElement, kind: ComposerAction)? {
        guard stopped else { return nil }
        let buttons = composerButtons
        let labels = buttons.map(Self.label)
        guard let kind = ComposerAction.unique(labels),
              let index = labels.firstIndex(where: { ComposerAction($0) == kind }),
              attr(buttons[index], kAXEnabledAttribute) as? Bool == true else { return nil }
        return (buttons[index], kind)
    }

    func finishedSend(mode: BusyMode = .manual) -> AXUIElement? {
        guard let action = finishedAction(), action.kind.allowed(mode) else { return nil }
        return action.button
    }
}

enum TriggerResult {
    case requested(String)
    case rejected(String)
    case preserved(ManualReason)
    case system(SystemDictationCommand?)
    case feedback(StopPhase)
    var phase: StopPhase? { if case .feedback(let phase) = self { return phase }; return nil }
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
    private struct Session {
        let app: NativeApp
        let focus: Focus
        let start: Double
        var reason: ManualReason?
        var confirmed = false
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
        let reason: ManualReason?
        var clicks: UInt32
        var gate: StopGate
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
                evidence = focus.receiptState(auto: auto)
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

    // Only the start observer may wait through a missing AX value. A gap revokes
    // auto-send permanently for this session. No takeover, refocus or key retry.
    func trackingFocus(allowStartupGap: Bool = false) -> TrackingFocus {
        guard let observed, let front = VoiceTarget.front,
              front.processIdentifier == observed.focus.pid,
              front.bundleIdentifier == observed.app.rawValue else { return .lost }
        var sameWindow = false
        if let current = Focus.current(onMissing: { sameWindow = CFEqual($0, observed.focus.window) }) {
            let same = observed.focus == current || (observed.app == .codex && observed.focus.ancestorFocused(current))
            return same ? .matched : .lost
        }
        guard allowStartupGap, sameWindow, !observed.confirmed, observed.app == .codex,
              ProcessInfo.processInfo.systemUptime - observed.start < 1.5,
              AXIsProcessTrusted(), observed.focus.plainWindow, observed.input == Self.input else { return .lost }
        if observed.reason == nil { self.observed?.reason = .recovered }
        return .waiting
    }
    var retainsFocus: Bool { trackingFocus() == .matched }
    func activeState() -> PanelState? {
        guard let observed, AXIsProcessTrusted(), retainsFocus,
              observed.focus.plainWindow,
              SessionGuard.valid(age: ProcessInfo.processInfo.systemUptime - observed.start,
                                 confirmed: observed.confirmed, sameFocus: retainsFocus,
                                 sameRoute: true) else { return nil }
        if observed.app != .codex {
            guard observed.focus.voiceControl()?.match.action == .stop, retainsFocus else { return nil }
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
        pending = Pending(focus: focus, started: start, escaped: now, reason: block,
                          clicks: snapshot.clicks, gate: StopGate(submit: allow), keys: snapshot.keys)
        observed = nil
        for key in keys { key.postToPid(focus.pid) }
        return .requested(tr("Esc · 正在确认停止", "Esc · Checking stop"))
    }

    // Called from a short-lived main-loop timer. A timer tick alone never authorizes Return.
    func checkStop(auto: Bool, mode: BusyMode, delivery: Delivery) -> TriggerResult? {
        if let receipt { return observeReceipt(receipt, auto: auto) }
        if var stop = manualStop {
            let same = AXIsProcessTrusted() && stop.focus.current(in: stop.app)
            let control = same && stop.focus.acceptsDictation ? stop.focus.voiceControl()?.match.action : nil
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
        let keys = SessionInputSource.counterForEventType(.hidSystemState, eventType: .keyDown)
        let intact = AXIsProcessTrusted() && task.clicks == Self.clicks && task.keys == keys &&
            (!task.gate.submit || auto) && VoiceTarget.front?.bundleIdentifier == NativeApp.codex.rawValue
        guard intact else { return fail(tr("输入或权限已变，未发送", "Input changed · Not sent")) }
        guard let current = Focus.current() else {
            if task.review == nil && elapsed < 0.5 {
                task.gate = StopGate(submit: task.gate.submit)
                pending = task
                return nil
            }
            return fail(tr("焦点不可用，未发送", "No focus · Not sent"))
        }
        if current != focus {
            guard task.review == nil, elapsed < 2, focus.plainWindow, focus.ancestorFocused(current) else {
                return fail(tr("焦点已变，未发送", "Focus changed · Not sent"))
            }
            if !task.triedFocus && elapsed >= 0.35 && focus.stopped && task.gate.submit {
                task.triedFocus = true
                // The next stop tick verifies focus. Do not stall the main loop.
                _ = focus.requestFocus(from: current)
            }
            task.gate = StopGate(submit: task.gate.submit)
            pending = task
            return nil
        }
        guard focus.plainWindow else { return fail(tr("窗口已变，未发送", "Window changed")) }
        let stopped = focus.stopped
        let count = stopped && task.gate.submit ? focus.characterCount : nil
        let action = stopped && task.gate.submit ? focus.finishedAction() : nil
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
                task.gate = StopGate(submit: task.gate.submit)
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
                                      stopped: stopped, count: count, sendReady: send != nil)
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
                  withinWindow(),
                  ProcessInfo.processInfo.systemUptime - task.started < 300 else {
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
            if confirmed.kind == .send || alternate {
                // Dispatch only to this Codex process. No global key or AXPress fallback.
                guard let events = DictationKey.sendEvents(steering: alternate),
                      let final = focus.finishedAction(), final.kind == confirmed.kind, CFEqual(final.button,confirmed.button),
                      focus.characterCount == count, focus.sameCodex, modifiersClear(),
                      task.clicks == Self.clicks,
                      keys == SessionInputSource.counterForEventType(.hidSystemState,eventType:.keyDown),
                      withinWindow() else {
                    return fail(tr("输入状态变化，未发送", "Input changed · Not sent"))
                }
                for event in events { event.postToPid(focus.pid) }
            } else if AXUIElementPerformAction(confirmed.button,kAXPressAction as CFString) != .success {
                pending = nil
                return .feedback(.uncertain)
            }
            receipt = Receipt(focus: focus, intent: intent, input: InputCounts(keys: task.keys, clicks: task.clicks),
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
        let control = focus.voiceControl()?.match.action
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
                 recoveredFocus: Bool = false, viaButton: Bool = false, stillAllowed: () -> Bool = { true }) async -> TriggerResult {
        let interrupted = TriggerResult.rejected(tr("操作已取消，请检查原窗口", "Canceled · Check original window"))
        guard !Task.isCancelled, stillAllowed() else { return interrupted }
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
        guard let focus = Focus.current(), focus.pid == pid, expected == nil || expected == focus else {
            reset()
            return .rejected(route == .codex ? tr("请点入 Codex 输入框", "Focus the Codex editor") :
                tr("请先点入普通输入框", "Click an editable field first"))
        }
        if route.native != nil && !focus.plainWindow {
            reset()
            return .rejected(tr("请先返回对话窗口", "Return to the chat"))
        }
        let epoch = generation
        let baseline = Self.input
        func allowed() -> Bool {
            !Task.isCancelled && generation == epoch && Self.input == baseline &&
                VoiceTarget.front?.processIdentifier == pid && AXIsProcessTrusted() && stillAllowed()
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
            reset()
            guard focus.acceptsDictation else { return .rejected(tr("请点入可编辑输入框", "Select an editable field")) }
            return systemDictation(focus, startOnly: startOnly)
        case .controls(let profile):
            return controlDictation(focus, in: profile, viaButton: viaButton)
        case .codex:
            let origin = targetFocus
            // Recall may land on the page instead of the editor. Recover only
            // a unique idle composer in the same window on a start-only request.
            let candidate = observed == nil ? await origin.composer(allowed: allowed) : origin
            guard allowed() else { return interrupted }
            if (startOnly || recoveredFocus) && (observed != nil || candidate?.stopped != true) {
                return .rejected(tr("请确认对话和听写状态", "Check chat and dictation"))
            }
            guard let focus = candidate, focus.composerTextArea else {
                reset()
                return .rejected(tr("请选择对话并点入输入框", "Select chat and editor"))
            }
            let focused = observed == nil ? await focus.restoreFocus(from: origin, allowed: allowed) : Focus.current() == focus
            guard allowed() else { return interrupted }
            guard focused, focus.plainWindow, Focus.current() == focus else {
                reset()
                return .rejected(tr("请选择对话并点入输入框", "Select chat and editor"))
            }
            let now = ProcessInfo.processInfo.systemUptime
            let starting = focus.hasDictate
            let previous = observed
            reset()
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
                                       armed: strict && autoSend && !viaButton && previous.reason == nil, age: age) {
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
            let labels: Set<String> = ["听写", "Dictate", "聽寫"]
            guard let button = focus.dictationButton(labels: labels) else {
                return .rejected(tr("请检查听写按钮", "Check dictation button"))
            }
            let method = CodexStart.choose(defaultBinding: !viaButton && CodexBinding.usesDefault,
                enabled: attr(button, kAXEnabledAttribute) as? Bool == true,
                sameFocus: Focus.current() == focus, stopping: focus.stopControl() != nil)
            let baseline = Self.input
            // A recalled page does not prove this editor was previously selected.
            let recoveredOnRecall = recoveredFocus || (startOnly && origin != focus)
            let reason = recoveredOnRecall ? ManualReason.recovered : focus.startReason(enabled: autoSend && !viaButton)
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

    private func systemDictation(_ focus: Focus, startOnly: Bool) -> TriggerResult {
        let blocked = TriggerResult.rejected(tr("请检查编辑菜单中的听写", "Check Edit → Dictation"))
        if let bar = element(AXUIElementCreateApplication(focus.pid), kAXMenuBarAttribute) {
            #if FLOW_TEST
            // AppKit can append a real Start Dictation item to Edit. Never
            // allow an OS-provided command into the fixture action set.
            let menuNames: Set<String> = ["Fixture Edit"]
            let itemPrefix = "Fixture "
            #else
            let menuNames = SystemDictationCommand.editMenus
            let itemPrefix = ""
            #endif
            let menus = children(bar).filter { menuNames.contains(attr($0, kAXTitleAttribute) as? String ?? "") }
            guard menus.count <= 1 else { return blocked }
            if let menu = menus.first {
                let entries = children(menu).flatMap(children).filter { attr($0, kAXRoleAttribute) as? String == "AXMenuItem" }
                let labels = entries.map { attr($0, kAXTitleAttribute) as? String ?? "" }
                let titles = labels.map { label in
                    itemPrefix.isEmpty ? label : label.hasPrefix(itemPrefix) ? String(label.dropFirst(itemPrefix.count)) : ""
                }
                switch SystemDictationCommand.select(titles: titles, startOnly: startOnly) {
                case .blocked: return blocked
                case .missing: break
                case .item(let index, let command):
                    let item = entries[index]
                    guard attr(item, kAXEnabledAttribute) as? Bool == true,
                          attr(item, kAXTitleAttribute) as? String == labels[index],
                          focus.acceptsDictation, VoiceTarget.front?.processIdentifier == focus.pid,
                          Focus.current() == focus, AXIsProcessTrusted(),
                          AXUIElementPerformAction(item, kAXPressAction as CFString) == .success else { return blocked }
                    return .system(command)
                }
            }
        }
        #if FLOW_TEST || SMOKE_TEST
        // Even when macOS owns double Fn, a fixture must never post global events.
        return blocked
        #else
        // A toggle cannot guarantee a start when recalling a fixed target.
        guard !startOnly else { return blocked }
        // Never feed our own Fn listener or simulate a remapped system shortcut.
        guard FnShortcut.nativeDoubleFn else { return .rejected(tr("请从编辑菜单启动听写", "Use Edit → Dictation")) }
        guard Focus.current() == focus else { return .rejected(tr("焦点变化，已取消", "Focus changed · Canceled")) }
        for down in [true, false, true, false] {
            if down && Focus.current() != focus { return .rejected(tr("焦点变化，已取消", "Focus changed")) }
            guard let key = CGEvent(keyboardEventSource: nil, virtualKey: 63, keyDown: down) else {
                return .rejected(tr("无法模拟 Fn", "Could not simulate Fn"))
            }
            key.type = .flagsChanged
            key.flags = down ? .maskSecondaryFn : []
            key.post(tap: .cghidEventTap)
            usleep(25000)
        }
        return .system(nil)
        #endif
    }
}

extension Focus {
    // Only the File menu of a verified preset is examined. Never enumerate
    // recent documents, window titles, message contents or nested submenus.
    func newConversation(in host: NativeApp) -> Bool {
        guard NativeApp.presets.contains(host), VoiceTarget.front?.bundleIdentifier == host.rawValue,
              Focus.current() == self, plainWindow, !recordingToolbar,
              let bar = element(AXUIElementCreateApplication(pid), kAXMenuBarAttribute) else { return false }
        let menus = children(bar).filter { ["File", "文件", "檔案"].contains(attr($0, kAXTitleAttribute) as? String ?? "") }
        guard menus.count == 1 else { return false }
        let entries = children(menus[0]).flatMap(children).filter { attr($0, kAXRoleAttribute) as? String == "AXMenuItem" }
        let labels = entries.map { attr($0, kAXTitleAttribute) as? String ?? "" }
        let enabled = entries.map { attr($0, kAXEnabledAttribute) as? Bool == true }
        guard let index = ConversationCommand.index(labels, enabled: enabled),
              attr(entries[index], kAXTitleAttribute) as? String == labels[index],
              attr(entries[index], kAXEnabledAttribute) as? Bool == true,
              plainWindow, Focus.current() == self, VoiceTarget.front?.bundleIdentifier == host.rawValue else { return false }
        return AXUIElementPerformAction(entries[index], kAXPressAction as CFString) == .success
    }
}
