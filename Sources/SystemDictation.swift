import Cocoa

extension Dictation {
    func systemDictation(_ focus: Focus, startOnly: Bool, menuOnly: Bool,
                         prepareInput: (() async -> String?)?, allowed: () -> Bool) async -> TriggerResult {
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
                    if command == .start, let prepareInput {
                        guard allowed(), Focus.current() == focus, attr(item, kAXEnabledAttribute) as? Bool == true else { return blocked }
                        if let error = await prepareInput() { return .rejected(error) }
                        guard allowed() else { return blocked }
                    }
                    guard attr(item, kAXEnabledAttribute) as? Bool == true,
                          attr(item, kAXTitleAttribute) as? String == labels[index],
                          focus.acceptsDictation, VoiceTarget.front?.processIdentifier == focus.pid,
                          Focus.current() == focus, AXIsProcessTrusted(),
                          AXUIElementPerformAction(item, kAXPressAction as CFString) == .success else { return blocked }
                    return .system(command)
                }
            }
        }
        guard !menuOnly else {
            return .rejected(tr("编辑菜单中未找到听写", "No Dictation command in Edit"))
        }
        #if FLOW_TEST || SMOKE_TEST
        // Even when macOS owns double Fn, a fixture must never post global events.
        return blocked
        #else
        // A toggle cannot guarantee a start when recalling a fixed target.
        guard !startOnly, prepareInput == nil else { return blocked }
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
