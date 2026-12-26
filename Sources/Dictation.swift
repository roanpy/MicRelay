import Cocoa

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

struct Focus: Equatable {
    let pid: pid_t
    let window, editor: AXUIElement

    static func current() -> Focus? {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.2)
        guard let window = element(app, kAXFocusedWindowAttribute),
              let editor = element(app, kAXFocusedUIElementAttribute),
              attr(editor, kAXSubroleAttribute) as? String != "AXSecureTextField" else { return nil }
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
    var codexEditor: Bool {
        attr(editor, kAXRoleAttribute) as? String == "AXTextArea" &&
        attr(editor, kAXSubroleAttribute) as? String != "AXSecureTextField" &&
        attr(editor, kAXEnabledAttribute) as? Bool != false
    }

    private var controls: [String] {
        guard attr(editor, kAXRoleAttribute) as? String == "AXTextArea",
              let parent = element(editor, kAXParentAttribute) else { return [] }
        return children(parent).compactMap {
            guard attr($0, kAXRoleAttribute) as? String == "AXButton" else { return nil }
            return attr($0, kAXDescriptionAttribute) as? String
        }
    }

    var hasDictate: Bool {
        controls.contains(where: ["听写", "Dictate", "聽寫"].contains)
    }

    var canArm: Bool {
        ComposerPolicy.canArm(count: attr(editor, kAXNumberOfCharactersAttribute) as? Int, controls: controls)
    }

    // Electron can leave focus on the web area while a response streams.
    // Only recover from page focus, never from another editor, sheet or window.
    func composer() -> Focus? {
        if hasDictate || dictationSend() != nil { return self }
        guard ComposerPolicy.canRecover(role: attr(editor, kAXRoleAttribute) as? String ?? "")
        else { return nil }
        let deadline = ProcessInfo.processInfo.systemUptime + 0.9
        var todo = [window]
        var match: Focus?
        while let node = todo.popLast() {
            guard ProcessInfo.processInfo.systemUptime < deadline else { return nil }
            let role = attr(node, kAXRoleAttribute) as? String
            if role == "AXSheet" || role == "AXDialog" { return nil }
            if role == "AXTextArea" {
                let candidate = Focus(pid: pid, window: window, editor: node)
                if candidate.hasDictate || candidate.dictationSend() != nil {
                    guard match == nil else { return nil }
                    match = candidate
                }
            } else if role != "AXStaticText" && role != "AXButton" && role != "AXImage" {
                todo += children(node)
            }
        }
        guard let match, let current = Focus.current(), current == self || current == match else { return nil }
        return match
    }

    func restoreFocus() -> Bool {
        if Focus.current() == self { return true }
        guard let current = Focus.current(), current.pid == pid, CFEqual(current.window, window),
              ComposerPolicy.canRecover(role: attr(current.editor, kAXRoleAttribute) as? String ?? ""),
              AXUIElementSetAttributeValue(editor, kAXFocusedAttribute as CFString, kCFBooleanTrue) == .success
        else { return false }
        return Focus.current() == self
    }

    // Match only the immediate sibling toolbar of this focused composer.
    func dictationSend() -> AXUIElement? {
        guard attr(editor, kAXRoleAttribute) as? String == "AXTextArea",
              let parent = element(editor, kAXParentAttribute) else { return nil }
        let row = children(parent)
        guard row.count == 2, CFEqual(row[0], editor),
              attr(row[1], kAXRoleAttribute) as? String == "AXGroup" else { return nil }
        let nodes = children(row[1])
        let roles = nodes.map { attr($0, kAXRoleAttribute) as? String ?? "" }
        let labels = nodes.map { attr($0, kAXDescriptionAttribute) as? String ?? "" }
        guard let index = ComposerPolicy.sendIndex(roles: roles, labels: labels) else { return nil }
        return nodes[index]
    }

    // Search only the editor row and one adjacent button group. Never press a
    // generic microphone, voice call, send button or a terminal shortcut.
    func dictationButton(labels: Set<String>) -> AXUIElement? {
        guard attr(editor, kAXRoleAttribute) as? String == "AXTextArea",
              let parent = element(editor, kAXParentAttribute) else { return nil }
        let row = children(parent)
        guard row.count <= 16, row.filter({ attr($0, kAXRoleAttribute) as? String == "AXTextArea" }).count == 1 else { return nil }
        let groups = row.filter { attr($0, kAXRoleAttribute) as? String == "AXGroup" }
        let buttons = (row + groups.flatMap(children)).filter {
            attr($0, kAXRoleAttribute) as? String == "AXButton" &&
            labels.contains(attr($0, kAXDescriptionAttribute) as? String ?? "")
        }
        return buttons.count == 1 ? buttons.first : nil
    }

    func invoke(_ button: AXUIElement, labels: Set<String>) -> Bool {
        guard attr(button, kAXEnabledAttribute) as? Bool == true,
              let again = dictationButton(labels: labels), CFEqual(button, again),
              Focus.current() == self else { return false }
        return AXUIElementPerformAction(button, kAXPressAction as CFString) == .success
    }

    func submit(start: Double) -> Bool {
        let age = ProcessInfo.processInfo.systemUptime - start
        guard let send = dictationSend(),
              Submit.allowed(enabled: true, sameFocus: self == Focus.current(), age: age, matches: 1),
              attr(send, kAXEnabledAttribute) as? Bool == true,
              let confirmed = dictationSend(), CFEqual(send, confirmed),
              attr(confirmed, kAXEnabledAttribute) as? Bool == true,
              codexEditor, Focus.current() == self,
              ProcessInfo.processInfo.systemUptime - start < 300
        else { return false }
        return AXUIElementPerformAction(send, kAXPressAction as CFString) == .success
    }
}

enum TriggerResult {
    case requested(String)
    case rejected(String)
    var message: String {
        switch self { case .requested(let message), .rejected(let message): return message }
    }
    var accepted: Bool { if case .requested = self { return true }; return false }
}

@MainActor
final class Dictation {
    private var observed: (focus: Focus, start: Double, armed: Bool, confirmed: Bool)?
    func reset() { observed = nil }

    // Only inspect the toolbar of a session started here. Never fetch transcript text.
    var observing: Bool { observed != nil }
    var retainsFocus: Bool {
        guard let observed else { return false }
        return observed.focus == Focus.current()
    }
    func activeState() -> PanelState? {
        guard let observed, AXIsProcessTrusted(), observed.focus == Focus.current(),
              observed.focus.codexEditor, observed.focus.dictationSend() != nil,
              SessionGuard.valid(age: ProcessInfo.processInfo.systemUptime - observed.start,
                                 confirmed: observed.confirmed, sameFocus: observed.focus == Focus.current(),
                                 sameRoute: true) else { return nil }
        self.observed?.confirmed = true
        let armed = observed.armed
        return .recording(armed)
    }

    // A stop click must never fall through to submission or restart dictation.
    func finishPanel(submit: Bool) -> TriggerResult {
        defer { reset() }
        let failure = TriggerResult.rejected(tr("请在 Codex 中确认", "Check Codex manually"))
        guard let observed, observed.confirmed, AXIsProcessTrusted(), observed.focus == Focus.current(),
              observed.focus.codexEditor, observed.focus.dictationSend() != nil else { return failure }
        if submit {
            guard observed.armed, observed.focus.submit(start: observed.start) else { return failure }
            return .requested(tr("已请求提交", "Submit requested"))
        }
        let stop: Set<String> = ["Stop dictation", "停止听写", "停止聽寫"]
        guard let button = observed.focus.dictationButton(labels: stop),
              observed.focus.invoke(button, labels: stop) else { return failure }
        return .requested(tr("停止请求 · 手动发送", "Stop · Send manually"))
    }

    func trigger(target: pid_t, route: Route, autoSend: Bool) -> TriggerResult {
        guard route != .disabled else {
            reset()
            return .rejected(tr("当前应用已停用", "Disabled in this app"))
        }
        guard let app = NSWorkspace.shared.frontmostApplication, AXIsProcessTrusted() else {
            reset()
            return .rejected(tr("请检查辅助功能权限", "Check Accessibility permission"))
        }
        let pid = app.processIdentifier
        guard pid == target, route != .codex || app.bundleIdentifier == "com.openai.codex" else {
            reset()
            return .rejected(tr("应用已切换", "Active app changed"))
        }
        let focus = Focus.current()
        guard let focus, focus.pid == pid else { reset(); return .rejected(tr("请先点入普通输入框", "Click an editable field first")) }
        // Never reacquire an editor for a follow-up press. Recovery is start-only.
        if let observed, !SessionGuard.valid(age: ProcessInfo.processInfo.systemUptime - observed.start,
                                             confirmed: observed.confirmed, sameFocus: observed.focus == focus,
                                             sameRoute: route == .codex) {
            reset()
            return .rejected(tr("会话已变化，请手动确认", "Session changed"))
        }
        switch route {
        case .disabled: return .rejected(tr("当前应用已停用", "Disabled in this app"))
        case .system:
            reset()
            guard focus.acceptsDictation else { return .rejected(tr("请点入可编辑输入框", "Select an editable field")) }
            return systemDictation(focus)
        case .antigravity:
            reset()
            let labels: Set<String> = ["Start dictation", "Stop dictation", "Start voice input", "Stop voice input",
                "Start voice dictation", "Stop voice dictation", "开始听写", "停止听写", "开始语音输入", "停止语音输入"]
            guard app.bundleIdentifier == "com.google.antigravity", focus.acceptsDictation,
                  let button = focus.dictationButton(labels: labels), focus.invoke(button, labels: labels)
            else { return .rejected(tr("请检查原生听写按钮", "Check dictation button")) }
            return .requested(tr("原生听写 · 手动发送", "Send manually"))
        case .codex:
            let candidate = observed == nil ? focus.composer() : focus
            guard let focus = candidate, focus.codexEditor, focus.restoreFocus() else {
                reset()
                return .rejected(tr("请点入 Codex 输入框", "Select Codex editor"))
            }
            let now = ProcessInfo.processInfo.systemUptime
            let starting = focus.hasDictate
            let previous = observed
            reset()
            guard starting || focus.dictationSend() != nil else {
                return .rejected(tr("请确认听写状态", "Check dictation status"))
            }
            if let previous {
                let age = now - previous.start
                switch FollowUp.choose(sameFocus: previous.focus == focus && focus == Focus.current(),
                                       toolbar: !starting && focus.dictationSend() != nil,
                                       armed: autoSend && previous.armed, age: age) {
                case .cancel:
                    return .rejected(tr("状态已变，请手动确认", "Check Codex manually"))
                case .submit:
                    guard focus.submit(start: previous.start) else {
                        return .rejected(tr("请核对发送结果", "Check send status"))
                    }
                    return .requested(tr("已请求提交", "Submit requested"))
                case .stop: break
                }
            }
            let eligible = starting && autoSend && focus.acceptsDictation && focus.canArm
            let labels: Set<String> = starting ? ["听写", "Dictate", "聽寫"] : ["Stop dictation", "停止听写", "停止聽寫"]
            if let button = focus.dictationButton(labels: labels) {
                guard focus.invoke(button, labels: labels) else {
                    return .rejected(tr("请检查听写按钮", "Check dictation button"))
                }
            } else {
                // A custom binding is never blindly replayed as a key event.
                guard !starting, focus.dictationSend() != nil, CodexBinding.usesDefault,
                      let down = CGEvent(keyboardEventSource: nil, virtualKey: 2, keyDown: true),
                      let up = CGEvent(keyboardEventSource: nil, virtualKey: 2, keyDown: false),
                      Focus.current() == focus else {
                    return .rejected(tr("请手动控制听写", "Use Codex controls"))
                }
                for event in [down, up] {
                    event.flags = [.maskCommand, .maskShift]
                    event.postToPid(pid)
                }
            }
            if !starting { return .requested(tr("停止请求 · 手动发送", "Stop · Send manually")) }
            observed = (focus, now, eligible, false)
            return .requested(eligible ? tr("等待听写确认", "Awaiting dictation") : tr("请手动发送", "Send manually"))
        }
    }

    private func systemDictation(_ focus: Focus) -> TriggerResult {
        if let bar = element(AXUIElementCreateApplication(focus.pid), kAXMenuBarAttribute) {
            for menu in children(bar) where ["Edit", "编辑", "編輯"].contains(attr(menu, kAXTitleAttribute) as? String ?? "") {
                for item in children(menu).flatMap(children) {
                    let title = attr(item, kAXTitleAttribute) as? String ?? ""
                    let names = ["Start Dictation", "Stop Dictation", "开始听写", "停止听写", "開始聽寫", "停止聽寫"]
                    let name = title.replacingOccurrences(of: "…", with: "").replacingOccurrences(of: "...", with: "")
                    guard names.contains(name) else { continue }
                    guard attr(item, kAXEnabledAttribute) as? Bool == true, Focus.current() == focus,
                          AXUIElementPerformAction(item, kAXPressAction as CFString) == .success else {
                        return .rejected(tr("请检查系统听写", "Check macOS Dictation"))
                    }
                    return .requested(tr("已调用系统听写菜单", "macOS Dictation menu invoked"))
                }
            }
        }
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
        return .requested(tr("已模拟连按两次 Fn", "Double Fn requested"))
    }
}
