import Cocoa

func attr(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
    return value
}

func element(_ root: AXUIElement, _ key: String) -> AXUIElement? {
    guard let item = attr(root, key), CFGetTypeID(item) == AXUIElementGetTypeID() else { return nil }
    return (item as! AXUIElement)
}

func children(_ root: AXUIElement) -> [AXUIElement] {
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

enum VoiceTarget {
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

    // A missing snapshot is unsafe. Only AX.noValue yields a known window
    // without an editor and permits bounded recovery.
    struct Snapshot {
        let pid: pid_t
        let window: AXUIElement
        let editor: AXUIElement?
        var focus: Focus? { editor.map { Focus(pid: pid, window: window, editor: $0) } }
    }

    static func current() -> Focus? { snapshot()?.focus }

    static func snapshot() -> Snapshot? {
        guard let pid = VoiceTarget.front?.processIdentifier else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.2)
        #if FLOW_TEST
        guard let window = (attr(app, kAXWindowsAttribute) as? [AXUIElement])?.first(where: { candidate in
                  children(candidate).contains { attr($0, kAXRoleAttribute) as? String == "AXGroup" }
              }),
              let group = children(window).first(where: { attr($0, kAXRoleAttribute) as? String == "AXGroup" }) else { return nil }
        if fixtureMissingFocus { return Snapshot(pid: pid, window: window, editor: nil) }
        let row = children(group)
        guard let first = row.first else { return nil }
        // Only in the isolated fixture, model the toolbar receiving focus after ⌘Return.
        let wrapped = attr(first, kAXRoleAttribute) as? String == "AXGroup" && VoiceButtons.profiles[fixtureHost.rawValue] != nil
        let editor = wrapped ? (children(first).first ?? first) : (row.count == 2 && label(row[1]) == "Steer" ? row[1] : first)
        #else
        guard let window = element(app, kAXFocusedWindowAttribute) else { return nil }
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &value)
        // Only a missing value permits startup recovery. Never recover from a secure field,
        // a timeout, a denied request or a missing window.
        if status == .noValue { return Snapshot(pid: pid, window: window, editor: nil) }
        guard status == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        let editor = value as! AXUIElement
        guard attr(editor, kAXSubroleAttribute) as? String != "AXSecureTextField" else { return nil }
        #endif
        return Snapshot(pid: pid, window: window, editor: editor)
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

    var webArea: Bool { attr(editor, kAXRoleAttribute) as? String == "AXWebArea" }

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

    private func buttonsBesideEditor(allowField: Bool, allowWrapper: Bool = false) -> [AXUIElement] {
        guard composerTextArea || (allowField && editableField), let parent = element(editor, kAXParentAttribute) else { return [] }
        var level = children(parent)
        guard level.count <= 16, level.contains(where: { CFEqual($0,editor) }) else { return [] }
        // Only a solitary editor wrapper may be transparent. Never search the window.
        if allowWrapper, level.count == 1, attr(parent, kAXRoleAttribute) as? String == "AXGroup",
           let row = element(parent, kAXParentAttribute), attr(row, kAXRoleAttribute) as? String == "AXGroup" {
            level = children(row)
            guard level.count <= 16, level.contains(where: { CFEqual($0, parent) }) else { return [] }
        }
        var result: [AXUIElement] = []
        var remaining = 48
        for depth in 0...2 {
            remaining -= level.count
            guard remaining >= 0 else { return [] }
            var next: [AXUIElement] = []
            for node in level {
                // A lost role could hide a second editor or action.
                guard let role = attr(node, kAXRoleAttribute) as? String else { return [] }
                switch role {
                case "AXTextArea", "AXTextField": if !CFEqual(node,editor) { return [] }
                case "AXButton": result.append(node)
                case "AXGroup":
                    if depth < 2 {
                        guard let items = attr(node, kAXChildrenAttribute) as? [AXUIElement],
                              items.count <= remaining - next.count else { return [] }
                        next += items
                    }
                default: break
                }
            }
            level = next
        }
        return result
    }

    // No search for another editor after starting. Only tolerate focus on an
    // ancestor of this very same editor, in the original window and process.
    func ancestorFocused(_ current: Focus) -> Bool {
        guard current.pid == pid, CFEqual(window,current.window),
              let role = attr(current.editor, kAXRoleAttribute) as? String,
              ComposerPolicy.canRecover(role: role) else { return false }
        var node = editor
        // The desktop web area can sit 24 levels above the composer.
        let limit = role == "AXWebArea" ? 32 : 14
        for _ in 0..<limit {
            guard let parent = element(node,kAXParentAttribute) else { break }
            if CFEqual(parent,current.editor) { return true }
            if CFEqual(parent,window) { break }
            node = parent
        }
        return false
    }

    var hasDictate: Bool {
        composerButtons.contains { ComposerPolicy.dictateLabels.contains(Self.label($0)) }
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
    func receiptState(auto: Bool, submittedCount: Int) -> (empty: Bool, actionable: Bool) {
        guard acceptsDictation, let count = characterCount, count >= 0 else { return (false, false) }
        let buttons = composerButtons
        var labels = buttons.map(Self.label)
        if let kind = ComposerAction.unique(labels),
           let index = labels.firstIndex(where: { ComposerAction($0) == kind }) {
            let enabled = attr(buttons[index], kAXEnabledAttribute) as? Bool
            if count > 1 { return (false, count == submittedCount && enabled == true && characterCount == count) }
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
        guard let role = attr(editor, kAXRoleAttribute) as? String,
              ComposerPolicy.canRecover(role: role) else { return nil }
        let deadline = ProcessInfo.processInfo.systemUptime + 0.9
        // A sibling web view may have its own composer. Never leave the focused page.
        let page = role == "AXWebArea"
        var todo = [page ? editor : window]
        var match: Focus?
        var slice = ProcessInfo.processInfo.systemUptime
        while let node = todo.popLast() {
            let now = ProcessInfo.processInfo.systemUptime
            guard now < deadline else { return nil }
            if now - slice >= 0.008 {
                await Task.yield()
                guard allowed(), let live = Focus.current(),
                      live == self || (page && live == match) else { return nil }
                slice = ProcessInfo.processInfo.systemUptime
            }
            guard let role = attr(node, kAXRoleAttribute) as? String,
                  role != "AXSheet", role != "AXDialog" else { return nil }
            if page && role == "AXWebArea" && !CFEqual(node, editor) { continue }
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
        guard let match, !page || match.ancestorFocused(self),
              let current = Focus.current(), current == self || current == match,
              allowed(), ProcessInfo.processInfo.systemUptime < deadline else { return nil }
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
            guard allowed() else { return nil }
            guard let sample = Focus.snapshot(), sample.pid == pid, CFEqual(sample.window, window) else { return nil }
            guard let latest = sample.focus else { return origin.webArea && plainWindow ? false : nil }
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
        inspectWindow(window, read: attr)
    }

    // Missing child data cannot prove that a sheet is absent.
    static func inspectWindow(_ window: AXUIElement, read: (AXUIElement, String) -> CFTypeRef?) -> Bool {
        guard let nodes = read(window, kAXChildrenAttribute) as? [AXUIElement], !nodes.isEmpty else { return false }
        return ComposerWindow.allows(role: read(window, kAXRoleAttribute) as? String,
                                     subrole: read(window, kAXSubroleAttribute) as? String,
                                     modal: read(window, kAXModalAttribute) as? Bool,
                                     hasSheet: nodes.contains {
            guard let role = read($0, kAXRoleAttribute) as? String else { return true }
            return role == "AXSheet" || role == "AXDialog"
        })
    }

    func current(in app: NativeApp) -> Bool {
        VoiceTarget.front?.bundleIdentifier == app.rawValue &&
            plainWindow && (composerTextArea || (app != .codex && editableField)) && Focus.current() == self
    }

    var sameCodex: Bool { current(in: .codex) }

    func voiceControl(in app: NativeApp? = nil) -> (button: AXUIElement, match: VoiceControl.Match)? {
        let profile = app.flatMap { VoiceButtons.profiles[$0.rawValue] }
        var candidate: (AXUIElement, VoiceControl.Match)?
        let buttons = buttonsBesideEditor(allowField: true, allowWrapper: profile != nil)
        let actions = buttons.compactMap { ComposerAction(Self.label($0)) }
        for button in buttons {
            guard let match = VoiceControl.match(Self.label(button), help: attr(button, kAXHelpAttribute) as? String ?? "", profile: profile) else { continue }
            guard candidate == nil, attr(button, kAXEnabledAttribute) as? Bool == true else { return nil }
            // A terminal may interpret Control-M as Return. Require a distinct
            // Send sibling even when the control advertises the shortcut.
            candidate = (button, .init(action: match.action, shortcut: match.shortcut && actions == [.send]))
        }
        return candidate
    }

    func performVoiceAction(_ expected: VoiceControl, in app: NativeApp, viaButton: Bool) -> Bool {
        guard app != .codex, let first = voiceControl(in: app), first.match.action == expected,
              acceptsDictation, current(in: app),
              let verified = voiceControl(in: app), first.match == verified.match,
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

    typealias Action = (button: AXUIElement, kind: ComposerAction)

    // One button traversal per observation. Never reuse it across timer ticks
    // or for the independent final checks before dispatch.
    func stopObservation() -> (stopped: Bool, action: Action?) {
        guard acceptsDictation else { return (false, nil) }
        let buttons = composerButtons
        let labels = buttons.map(Self.label)
        guard labels.contains(where: ComposerPolicy.dictateLabels.contains),
              !labels.contains(where: ComposerPolicy.stopLabels.contains),
              dictationSend() == nil else { return (false, nil) }
        guard let kind = ComposerAction.unique(labels),
              let index = labels.firstIndex(where: { ComposerAction($0) == kind }),
              attr(buttons[index], kAXEnabledAttribute) as? Bool == true else { return (true, nil) }
        return (true, (buttons[index], kind))
    }

    var stopped: Bool { stopObservation().stopped }
    func finishedAction() -> Action? { stopObservation().action }

    func finishedSend(mode: BusyMode = .manual) -> AXUIElement? {
        guard let action = finishedAction(), action.kind.allowed(mode) else { return nil }
        return action.button
    }
}

/// A missing focused element at launch is different from a selected, ineligible
/// control. Wait only for a stable editor in the pinned window, never for a send.
@MainActor
enum StartupFocus {
    enum Sample<T> { case missing, page(T), candidate(T), cancel }

    static func resolve<T: Equatable>(expected: T? = nil, prepare: () -> Void, sample: () -> Sample<T>,
                                      pause: () async throws -> Void = { try await Task.sleep(nanoseconds: 60_000_000) }) async -> T? {
        guard !Task.isCancelled else { return nil }
        let deadline = ProcessInfo.processInfo.systemUptime + 0.9
        prepare()
        var first: T?
        var page: T?
        var previousPage = false
        for index in 0...12 {
            if index > 0 { do { try await pause() } catch { return nil } }
            guard !Task.isCancelled, ProcessInfo.processInfo.systemUptime < deadline else { return nil }
            switch sample() {
            case .cancel: return nil
            case .missing:
                if first != nil { return nil }
                previousPage = false
            case .page(let current):
                // Electron may report page → no value → editor. A stable page
                // can only enter the unique-composer search, never replace a known editor.
                guard first == nil, page == nil || page == current else { return nil }
                if previousPage && expected == nil {
                    guard !Task.isCancelled, ProcessInfo.processInfo.systemUptime < deadline else { return nil }
                    return current
                }
                page = current
                previousPage = true
            case .candidate(let editor):
                if let expected, editor != expected { return nil }
                if let first {
                    guard first == editor, !Task.isCancelled, ProcessInfo.processInfo.systemUptime < deadline else { return nil }
                    return editor
                }
                first = editor
            }
        }
        return nil
    }

    static func recover(pid: pid_t, window: AXUIElement, expected: Focus? = nil, allowed: () -> Bool) async -> Focus? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.2)
        func pinned() -> Bool {
            guard allowed(), AXIsProcessTrusted(), Focus.isPlain(window) else { return false }
            var current: CFTypeRef?
            return AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &current) == .success &&
                current.map { CFEqual($0, window) } == true
        }
        guard pinned() else { return nil }
        var origin = expected?.webArea == true ? expected : nil
        let pinnedEditor = origin == nil ? expected : nil
        return await resolve(expected: pinnedEditor, prepare: {
            guard expected == nil else { return }
            // Process-local accessibility exposure, once per attempt. A write result
            // is never evidence of focus. Only the subsequent AX observations count.
            let key = "AXEnhancedUserInterface" as CFString
            var value: CFTypeRef?
            if AXUIElementCopyAttributeValue(app, key, &value) == .success, value as? Bool == false, pinned() {
                _ = AXUIElementSetAttributeValue(app, key, kCFBooleanTrue)
            }
        }, sample: {
            guard pinned() else { return .cancel }
            guard let sample = Focus.snapshot(), sample.pid == pid, CFEqual(sample.window, window) else { return .cancel }
            guard let current = sample.focus else { return .missing }
            if current.webArea {
                guard origin == nil || current == origin,
                      pinnedEditor?.ancestorFocused(current) != false else { return .cancel }
                origin = current
                return .page(current)
            }
            guard current.composerTextArea, current.acceptsDictation,
                  origin.map({ current.ancestorFocused($0) }) != false else { return .cancel }
            return .candidate(current)
        }, pause: { try await Task.sleep(nanoseconds: expected == nil ? 60_000_000 : 40_000_000) })
    }
}
