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

    // Limit the lookup to a nearby composer group. Never press a generic Send button.
    func submit(age: Double) -> Bool {
        let deadline = ProcessInfo.processInfo.systemUptime + 0.65
        var group = editor
        for _ in 0..<6 {
            guard let parent = element(group, kAXParentAttribute),
                  !CFEqual(parent, window), attr(parent, kAXRoleAttribute) as? String != "AXWebArea"
            else { return false }
            group = parent
            var queue = children(group)
            var matches = [AXUIElement]()
            while let node = queue.popLast() {
                guard ProcessInfo.processInfo.systemUptime < deadline, queue.count < 100 else { return false }
                if attr(node, kAXRoleAttribute) as? String == "AXButton" {
                    if [kAXDescriptionAttribute, kAXTitleAttribute].contains(where: {
                        Submit.labels.contains(attr(node, $0) as? String ?? "")
                    }), attr(node, kAXEnabledAttribute) as? Bool == true { matches.append(node) }
                } else if !CFEqual(node, editor) {
                    queue += children(node)
                }
            }
            if !matches.isEmpty {
                guard Submit.allowed(enabled: true, sameFocus: self == Focus.current(),
                                     age: age, matches: matches.count) else { return false }
                return AXUIElementPerformAction(matches[0], kAXPressAction as CFString) == .success
            }
        }
        return false
    }
}

@MainActor
final class Dictation {
    private var pending: (focus: Focus, start: Double)?
    func reset() { pending = nil }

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
            let now = ProcessInfo.processInfo.systemUptime
            if let old = pending {
                reset()
                if autoSend && old.focus == focus && focus.submit(age: now - old.start) {
                    return "已请求 Codex 完成听写并提交"
                }
            } else if autoSend {
                pending = (focus, now)
            }
            guard Focus.current() == focus,
                  let down = CGEvent(keyboardEventSource: nil, virtualKey: 2, keyDown: true),
                  let up = CGEvent(keyboardEventSource: nil, virtualKey: 2, keyDown: false)
            else { reset(); return "焦点变化，已取消" }
            for event in [down, up] {
                event.flags = [.maskCommand, .maskShift]
                event.postToPid(pid)
            }
            return "已请求切换 Codex 听写"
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
        // macOS default Dictation shortcut: double Fn. No Return or clipboard access.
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
