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

    func submit(age: Double) -> Bool {
        guard let send = dictationSend(),
              Submit.allowed(enabled: true, sameFocus: self == Focus.current(), age: age, matches: 1),
              attr(send, kAXEnabledAttribute) as? Bool == true,
              let confirmed = dictationSend(), CFEqual(send, confirmed), Focus.current() == self
        else { return false }
        return AXUIElementPerformAction(send, kAXPressAction as CFString) == .success
    }
}

@MainActor
final class Dictation {
    private var pending: (focus: Focus, start: Double)?
    private var observed: Focus?
    func reset() { pending = nil; observed = nil }

    // Only inspect the toolbar of a session started here. Never fetch transcript text.
    var observing: Bool { observed != nil }
    func activeState() -> PanelState? {
        guard let observed, observed == Focus.current(), observed.dictationSend() != nil else { return nil }
        let armed = pending.map { ProcessInfo.processInfo.systemUptime - $0.start < 300 } ?? false
        return .recording(armed)
    }

    func trigger(systemOnly: Bool, autoSend: Bool) -> String {
        guard let app = NSWorkspace.shared.frontmostApplication, AXIsProcessTrusted() else {
            reset()
            return "请检查辅助功能权限"
        }
        let pid = app.processIdentifier
        let focus = Focus.current()
        guard let focus, focus.pid == pid else { reset(); return "请先点入普通输入框" }
        switch Route.select(app.bundleIdentifier, systemOnly: systemOnly) {
        case .system:
            reset()
            return systemDictation(focus)
        case .codex:
            guard let focus = focus.composer(), focus.restoreFocus() else {
                reset()
                return "未找到唯一的 Codex 输入框，请点入后再试"
            }
            let now = ProcessInfo.processInfo.systemUptime
            let starting = focus.hasDictate
            let old = pending
            reset()
            if starting {
                // Manual cancel or an application timeout can end dictation between presses.
                if autoSend && focus.canArm { pending = (focus, now) }
            } else if let old {
                guard old.focus == focus else { return "输入框已变化，已取消提交" }
                if autoSend && focus.submit(age: now - old.start) {
                    return "已请求 Codex 完成听写并提交"
                }
            }
            guard Focus.current() == focus,
                  let down = CGEvent(keyboardEventSource: nil, virtualKey: 2, keyDown: true),
                  let up = CGEvent(keyboardEventSource: nil, virtualKey: 2, keyDown: false)
            else { reset(); return "焦点变化，已取消" }
            for event in [down, up] {
                event.flags = [.maskCommand, .maskShift]
                event.postToPid(pid)
            }
            if !starting { return "已请求停止听写，未自动提交" }
            observed = focus
            return pending == nil ? "已请求听写 · 手动发送" : "已请求听写 · 再按提交"
        }
    }

    private func systemDictation(_ focus: Focus) -> String {
        if let bar = element(AXUIElementCreateApplication(focus.pid), kAXMenuBarAttribute) {
            for menu in children(bar) where ["Edit", "编辑", "編輯"].contains(attr(menu, kAXTitleAttribute) as? String ?? "") {
                for item in children(menu).flatMap(children) {
                    let title = attr(item, kAXTitleAttribute) as? String ?? ""
                    let names = ["Start Dictation", "Stop Dictation", "开始听写", "停止听写", "開始聽寫", "停止聽寫"]
                    if names.contains(title.replacingOccurrences(of: "…", with: "")),
                       Focus.current() == focus,
                       AXUIElementPerformAction(item, kAXPressAction as CFString) == .success {
                        return "已调用系统听写菜单"
                    }
                }
            }
        }
        // Never feed our own Fn listener or simulate a remapped system shortcut.
        guard FnShortcut.nativeDoubleFn else { return "请在目标应用的编辑菜单启动听写" }
        guard Focus.current() == focus else { return "焦点变化，已取消" }
        for down in [true, false, true, false] {
            guard let key = CGEvent(keyboardEventSource: nil, virtualKey: 63, keyDown: down) else { break }
            key.type = .flagsChanged
            key.flags = down ? .maskSecondaryFn : []
            key.post(tap: .cghidEventTap)
            usleep(25000)
        }
        return "已模拟连按两次 Fn"
    }
}
