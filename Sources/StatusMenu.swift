import AppKit

enum StatusMenuLayout {
    static let width: CGFloat = 274
    static let textInset: CGFloat = 28
    static let trailing: CGFloat = 14
}

extension Controller {
    private func header(model: String, message: String) -> NSMenuItem {
        let row = NSMenuItem(title: message, action: nil, keyEquivalent: "")
        row.tag = 101
        let panel = NSView(frame: NSRect(x: 0, y: 0, width: StatusMenuLayout.width, height: 58))
        let icon = NSImageView(frame: NSRect(x: 12, y: 12, width: 34, height: 34))
        icon.symbolConfiguration = .init(pointSize: 21, weight: .medium)
        icon.image = MicMark.appIcon
        icon.imageScaling = .scaleProportionallyUpOrDown
        let title = NSTextField(labelWithString: "MicRelay")
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 54, y: 29, width: 89, height: 20)
        let device = NSTextField(labelWithString: model)
        device.font = .systemFont(ofSize: 11, weight: .medium)
        device.textColor = .secondaryLabelColor
        device.alignment = .right
        device.frame = NSRect(x: 143, y: 31, width: 115, height: 16)
        device.autoresizingMask = [.minXMargin]
        let line = NSTextField(labelWithString: message)
        line.font = .systemFont(ofSize: 12)
        line.textColor = .secondaryLabelColor
        line.lineBreakMode = .byTruncatingTail
        line.frame = NSRect(x: 54, y: 9, width: 208, height: 18)
        line.autoresizingMask = [.width]
        for view in [icon, title, device, line] { panel.addSubview(view) }
        headerStatus = line
        row.view = panel
        return row
    }

    private var menuHost: NativeApp? {
        guard allowsQuickActions, allowNavigation,
              let app = menuApp, app.isActive, AXIsProcessTrusted(),
              fixedID == nil || app.bundleIdentifier == fixedID,
              let host = route(for: app.bundleIdentifier).native, NativeApp.presets.contains(host) else { return nil }
        return host
    }
    @objc func newConversation() {
        guard let host = menuHost, let focus = Focus.current(), menuWindow?.matches(focus) == true,
              !needsLock || windowLock?.matches(focus) == true, focus.newConversation(in: host) else {
            rejectTarget(tr("请在目标应用手动新建", "Create chat in app"))
            return
        }
        reset()
        show(tr("已请求新建，请选输入框", "New chat requested"))
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ text: String, _ symbol: String, _ action: Selector, _ checked: Bool = false) {
            let row = NSMenuItem(title: text, action: action, keyEquivalent: "")
            row.target = self
            if action == #selector(toggleMaster) { row.badge = NSMenuItemBadge(string: tr("⌥ 点按", "⌥ Click")) }
            row.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            row.state = checked ? .on : .off
            menu.addItem(row)
        }
        let model = ReceiverProfile.configured(defaults)?.title ?? tr("选择接收器", "Select receiver")
        let access = DisplayAccess()
        let keyboard = shortcut.current?.title ?? (fn.listening ? tr("Fn 监听中", "Fn listening") : "macOS")
        let label = enabled || testing ? model : keyboard
        menu.addItem(header(model: active ? label : "", message: menuStatus(access)))
        menu.addItem(.separator())
        add(tr("启用语音控制", "Enable voice control"), "power", #selector(toggleMaster), active)
        add(tr("单色菜单栏图标", "Monochrome menu icon"), "circle.lefthalf.filled", #selector(toggleMenuStyle), monoMenu)
        add(tr("显示悬浮按钮", "Show floating button"), "rectangle.on.rectangle", #selector(togglePanel), panelShown)
        menu.addItem(.separator())
        if !access.accessibility && !testing {
            add(tr("授权辅助功能…", "Allow Accessibility…"), "hand.raised", #selector(openAccessibility))
        }
        if (enabled || testing) && !access.input {
            add(tr("授权输入监控…", "Allow Input Monitoring…"), "keyboard", #selector(openInput))
        }
        if (enabled || testing || fnEnabled) && (!access.accessibility || ((enabled || testing) && !access.input)) {
            add(tr("在访达中定位本应用", "Reveal MicRelay in Finder"), "folder", #selector(revealApp))
        }
        if trial && !testing {
            let resume = auto && codexCanSubmit
            add(resume ? tr("结束测试，恢复自动发送", "End test and restore auto-send")
                       : tr("结束听写测试", "End dictation test"), "checkmark.circle", #selector(endTrial))
        }
        // Context menus may request their contents before menuWillOpen.
        let front = menuOpen ? menuApp : NSWorkspace.shared.frontmostApplication
        if menu.delegate === self, allowNavigation, let change = quickRule(for: front) {
            menu.addItem(ruleItem(change, name: front?.localizedName ?? change.id))
        }
        quickActions.populate(menu, owner: self, front: front?.bundleIdentifier, allowNavigation: allowNavigation)
        menuWindow = nil
        if let host = menuHost, let snapshot = WindowLock.capture(menuApp),
           !needsLock || windowLock?.matches(Focus.current()) == true {
            menuWindow = snapshot
            add(tr("在 ", "New chat in ") + host.name + tr(" 新建对话", ""), "square.and.pencil", #selector(newConversation))
        }
        add(tr("设置…", "Settings…"), "gearshape", #selector(settings))
        menu.addItem(.separator())
        add(tr("退出 MicRelay", "Quit MicRelay"), "rectangle.portrait.and.arrow.right", #selector(quit))
    }
}
