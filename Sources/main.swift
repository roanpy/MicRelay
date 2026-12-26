import Cocoa
import ServiceManagement

@MainActor
final class Controller: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        super.init()
    }
    var permissionWatch: Timer?
    var feedback: Timer?
    var sessionWatch: Timer?
    private var floating: FloatingPanel?
    private var transient: PanelState?
    var panelShown: Bool { !defaults.bool(forKey: "panelHidden") }
    private var panelState: PanelState {
        if !enabled && !testing { return .off }
        if !listening { return .blocked }
        if testing { return .testing(taps) }
        if !AXIsProcessTrusted() { return .blocked }
        if !receiver.connected { return .waiting }
        return transient ?? .ready
    }
    let fn = FnShortcut()
    var fnEnabled: Bool { defaults.bool(forKey: "fnPair") }
    let voice = Dictation()
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    var status = "已关闭 · 保留原按键功能"
    var testing = false
    var taps = 0
    var listening = false
    var enabled: Bool { defaults.bool(forKey: "enabled") }
    var systemOnly: Bool { defaults.bool(forKey: "systemOnly") }
    var auto: Bool { defaults.bool(forKey: "submit") }
    lazy var receiver = USBReceiver(update: { [weak self] message in
        self?.reset()
        self?.show(message)
    }, press: { [weak self] in self?.press() })

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.delegate = self
        item.button?.target = self
        item.button?.action = #selector(statusClick)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(reset),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(reset),
            name: NSWorkspace.willSleepNotification, object: nil)
        configure()
        syncPanel()
        if !defaults.bool(forKey: "introduced") {
            defaults.set(true, forKey: "introduced")
            openMenu()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openMenu()
        return true
    }

    @objc func statusClick() {
        guard let event = NSApp.currentEvent, event.type == .leftMouseUp else { openMenu(); return }
        let flags = event.modifierFlags
        switch MenuGesture.resolve(option: flags.contains(.option), shift: flags.contains(.shift),
                                   other: !flags.intersection([.command, .control, .function]).isEmpty) {
        case .menu: openMenu()
        case .toggle: toggle()
        case .test: test()
        }
    }

    private weak var headerStatus: NSTextField?
    private weak var headerIcon: NSImageView?
    private var menuOpen = false
    @objc func togglePanel() {
        defaults.set(panelShown, forKey: "panelHidden")
        syncPanel()
    }

    func syncPanel() {
        guard panelShown else {
            floating?.orderOut(nil)
            sessionWatch?.invalidate()
            transient = nil
            return
        }
        if floating == nil { floating = FloatingPanel(owner: self) }
        floating?.restorePosition()
        refreshPanel()
        floating?.orderFrontRegardless()
        if voice.observing { watchSession() }
    }

    private func refreshPanel() {
        updateIcon()
        guard panelShown else { return }
        floating?.render(panelState, status: status)
    }

    @objc func panelAction() {
        if let click = NSApp.currentEvent, click.type == .leftMouseUp, click.clickCount > 1 { return }
        switch panelState {
        case .off: toggle()
        case .blocked, .waiting: retry()
        case .testing: test()
        case .ready, .check, .recording, .requested: press()
        }
    }

    @objc func panelSecondary() {
        if let click = NSApp.currentEvent, click.type == .leftMouseUp, click.clickCount > 1 { return }
        if !enabled && !testing { test(); return }
        testing = false
        defaults.set(false, forKey: "enabled")
        configure()
    }

    @objc func panelMenu(_ sender: NSButton) { openMenu(anchor: sender) }

    private func openMenu(anchor: NSButton? = nil) {
        guard !menuOpen, let button = anchor ?? item.button else { return }
        menuOpen = true
        reset()
        button.highlight(true)
        defer { button.highlight(false); menuOpen = false }
        let edge = button.isFlipped ? button.bounds.maxY + 4 : button.bounds.minY - 4
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: edge), in: button)
    }

    private func updateIcon() {
        let button = item.button
        button?.image = MicMark.badged(color: statusColor)
        button?.toolTip = "MicRelay · " + status + "\n⌥ 点按启停  ·  ⇧ 点按测试"
        button?.setAccessibilityLabel("MicRelay，" + status)
        button?.title = testing ? " \(taps)" : ""
    }

    @objc func reset() {
        voice.reset()
        fn.reset()
        sessionWatch?.invalidate()
        sessionWatch = nil
        transient = nil
        refreshPanel()
    }

    private func watchSession() {
        sessionWatch?.invalidate()
        guard voice.observing && panelShown else { return }
        let start = ProcessInfo.processInfo.systemUptime
        sessionWatch = Timer.scheduledTimer(withTimeInterval: 0.65, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, self.panelShown, self.voice.observing else { timer.invalidate(); return }
                let age = ProcessInfo.processInfo.systemUptime - start
                if age < 300, let state = self.voice.activeState() {
                    if self.transient != state {
                        self.transient = state
                        self.refreshPanel()
                    }
                } else if age > 3 {
                    self.reset()
                }
            }
        }
    }
    func applicationWillTerminate(_ notification: Notification) { fn.stop(); receiver.stop() }
    func show(_ text: String) {
        feedback?.invalidate()
        status = text
        updateIcon()
        menu.item(withTag: 101)?.title = text
        headerStatus?.stringValue = text
        headerIcon?.image = MicMark.appIcon
        refreshPanel()
    }

    private var lastAction = -1.0
    func press() {
        guard listening else { return }
        if testing {
            taps += 1
            show("收到短按 \(taps) 次 · 未触发听写")
        } else if enabled && !menuOpen && NSApp.modalWindow == nil {
            let now = ProcessInfo.processInfo.systemUptime
            guard now - lastAction >= 0.35 else { return }
            lastAction = now
            let result = voice.trigger(systemOnly: systemOnly, autoSend: auto)
            transient = result.hasPrefix("已") ? .requested : .check
            show(result)
            watchSession()
            // Indicate receipt in the status bar without activating a window.
            item.button?.title = result.hasPrefix("已") ? " ✓" : " !"
            feedback = Timer.scheduledTimer(withTimeInterval: 1.4, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.item.button?.title = ""
                    if self?.transient == .requested {
                        self?.transient = nil
                        self?.refreshPanel()
                    }
                }
            }
        }
    }

    func configure(request: Bool = false) {
        fn.stop()
        permissionWatch?.invalidate()
        permissionWatch = nil
        receiver.stop()
        listening = false
        reset()
        guard enabled || testing else { show("已关闭 · 保留原按键功能"); return }
        guard USBReceiver.hasPermission else {
            show("等待输入监控权限 · 授权后重新检查")
            if request {
                USBReceiver.requestPermission()
                watchPermission(input: true)
            }
            return
        }
        if !testing && !AXIsProcessTrusted() {
            show("等待辅助功能权限 · 授权后重新检查")
            if request {
                _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
                watchPermission(input: false)
            }
            return
        }
        receiver.productID = defaults.bool(forKey: "legacy") ? 0x4008 : 0x4011
        listening = receiver.start()
        if listening && enabled && !testing && fnEnabled {
            fn.start { [weak self] in self?.press() }
        }
        updateIcon()
        refreshPanel()
    }

    // Only poll while the user is granting a permission, for at most two minutes.
    func watchPermission(input: Bool) {
        let end = ProcessInfo.processInfo.systemUptime + 120
        permissionWatch = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, ProcessInfo.processInfo.systemUptime < end else { timer.invalidate(); return }
                if input ? USBReceiver.hasPermission : AXIsProcessTrusted() {
                    self.configure(request: true)
                }
            }
        }
    }

    private var statusColor: NSColor {
        if !enabled && !testing { return .systemGray }
        if case .recording = transient { return .systemRed }
        if !listening || !receiver.connected { return .systemOrange }
        return testing ? .systemIndigo : .systemGreen
    }

    private func header(model: String) -> NSMenuItem {
        let row = NSMenuItem(title: status, action: nil, keyEquivalent: "")
        row.tag = 101
        let panel = NSView(frame: NSRect(x: 0, y: 0, width: 274, height: 58))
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
        let line = NSTextField(labelWithString: status)
        line.font = .systemFont(ofSize: 12)
        line.textColor = .secondaryLabelColor
        line.lineBreakMode = .byTruncatingTail
        line.frame = NSRect(x: 54, y: 9, width: 208, height: 18)
        line.autoresizingMask = [.width]
        for view in [icon, title, device, line] { panel.addSubview(view) }
        headerStatus = line
        headerIcon = icon
        row.view = panel
        return row
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ text: String, _ symbol: String, _ action: Selector, _ checked: Bool = false) {
            let row = NSMenuItem(title: text, action: action, keyEquivalent: "")
            row.target = self
            if action == #selector(toggle) { row.badge = NSMenuItemBadge(string: "⌥ 点按") }
            if action == #selector(test) { row.badge = NSMenuItemBadge(string: "⇧ 点按") }
            row.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            row.state = checked ? .on : .off
            menu.addItem(row)
        }
        let model = defaults.bool(forKey: "legacy") ? "DJI 4008" : "DJI Mic Mini 2"
        menu.addItem(header(model: model))
        menu.addItem(.separator())
        add(enabled ? "关闭麦克风按键" : "启用麦克风按键", "power", #selector(toggle))
        add(testing ? "结束测试，恢复原设置" : "测试按键（不听写）", "waveform", #selector(test), testing)
        add("显示悬浮窗", "rectangle.on.rectangle", #selector(togglePanel), panelShown)
        if (enabled || testing) && (!listening || panelState == .blocked) {
            add("授权并重新检查…", "lock.open", #selector(retry))
            if !USBReceiver.hasPermission || !testing && !AXIsProcessTrusted() {
                add("打开权限设置…", "hand.raised", #selector(privacy))
            }
        }
        menu.addItem(.sectionHeader(title: "听写方式"))
        add("自动选择 · Codex 优先", "sparkles", #selector(useAuto), !systemOnly)
        add("始终用 macOS 听写", "keyboard", #selector(useSystem), systemOnly)
        if !systemOnly { add("Codex 再按提交", "paperplane", #selector(submit), auto) }
        add(fnEnabled && FnShortcut.binding != .free ? "双击 Fn 暂停 · 请检查占用…" : "双击 Fn 控制听写…",
            "globe", #selector(fnSettings), fnEnabled && FnShortcut.binding == .free)
        menu.addItem(.sectionHeader(title: "偏好设置"))
        add("登录时启动", "power.circle", #selector(login), SMAppService.mainApp.status == .enabled)
        if SMAppService.mainApp.status == .requiresApproval {
            add("前往批准登录项…", "gearshape", #selector(approve))
        }
        add("使用旧款 DJI 4008（实验）", "cable.connector", #selector(changeDevice), defaults.bool(forKey: "legacy"))
        menu.addItem(.separator())
        add("使用说明与快捷操作…", "questionmark.circle", #selector(help))
        add("退出 MicRelay", "rectangle.portrait.and.arrow.right", #selector(quit))

    }

    @objc func fnSettings() {
        if fnEnabled {
            defaults.set(false, forKey: "fnPair")
            fn.stop()
            reset()
            show("已关闭双击 Fn")
            return
        }
        let prompt = NSAlert()
        if FnShortcut.binding != .free {
            prompt.messageText = "双击 Fn 已被占用或无法确认"
            prompt.informativeText = "保留系统设置即可继续使用原有听写。若要改由 MicRelay 处理，请到键盘设置将听写快捷键改为其他组合，并将单按 Fn 或地球仪键设为无操作。然后再次点此选项。"
            prompt.addButton(withTitle: "保留原设置")
            prompt.addButton(withTitle: "打开键盘设置")
            if prompt.runModal() == .alertSecondButtonReturn,
               let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
                NSWorkspace.shared.open(url)
            }
            return
        }
        prompt.messageText = "启用双击 Fn 控制听写？"
        prompt.informativeText = "请确认其他工具未占用该手势。仅按键接管开启时监听修饰键变化，双击等同短按一次。若开启 Codex 再按提交，第二组双击可能提交当前消息。"
        prompt.addButton(withTitle: "取消")
        prompt.addButton(withTitle: "启用")
        guard prompt.runModal() == .alertSecondButtonReturn, FnShortcut.binding == .free else { return }
        defaults.set(true, forKey: "fnPair")
        configure()
    }

    @objc func privacy() {
        let pane = USBReceiver.hasPermission ? "Privacy_Accessibility" : "Privacy_ListenEvent"
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?" + pane) {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func toggle() {
        testing = false
        defaults.set(!enabled, forKey: "enabled")
        configure(request: true)
    }
    @objc func retry() { configure(request: true) }
    @objc func useAuto() { defaults.set(false, forKey: "systemOnly"); reset() }
    @objc func useSystem() { defaults.set(true, forKey: "systemOnly"); reset() }
    @objc func changeDevice() {
        defaults.set(!defaults.bool(forKey: "legacy"), forKey: "legacy")
        configure()
    }
    @objc func test() { testing.toggle(); taps = 0; configure(request: true) }
    @objc func submit() {
        if !auto {
            let alert = NSAlert()
            alert.messageText = "允许第二次短按提交 Codex 对话？"
            alert.informativeText = "将记住选择。在空白输入框开始、同一输入框结束，才尝试提交。检测到草稿时改为手动发送。听写期间添加的内容也可能一并提交。"
            alert.addButton(withTitle: "取消")
            alert.addButton(withTitle: "允许并记住")
            guard alert.runModal() == .alertSecondButtonReturn else { return }
        }
        defaults.set(!auto, forKey: "submit")
        reset()
    }
    @objc func login() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { show("登录项设置失败 · 请检查系统设置") }
    }
    @objc func approve() { SMAppService.openSystemSettingsLoginItems() }
    @objc func quit() { NSApp.terminate(nil) }
    @objc func help() {
        let alert = NSAlert()
        alert.messageText = "MicRelay · 短按配对键"
        alert.informativeText = """
        悬浮窗左侧大按钮启用或切换听写，拖动文字可移动，点箭头收起或展开。暂停只关闭按键接管，× 只隐藏悬浮窗，可从菜单栏恢复。

        点按菜单栏图标打开菜单。按住 Option 点按可启停，按住 Shift 点按可开始或结束按键测试。

        双击 Fn 默认关闭。只有系统释放该手势并单独启用后，双击才相当于短按一次。

        首次启用请允许输入监控和辅助功能，按系统提示重开或选择授权并重新检查。测试模式只计数。

        在当前对话中短按一下就松开，说完再短按一下。不要按住，长按可能触发硬件配对。Codex 使用 ⌘⇧D，其他应用使用系统听写，可从键盘设置启用系统听写。

        关闭或退出会释放接收器。已开始的听写请在原应用中结束。登录启动和提交选项分别保存。
        """
        alert.runModal()
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    #if SMOKE_TEST
    let suite = "io.github.roanpy.MicRelay.test." + UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    defer { prefs.removePersistentDomain(forName: suite) }
    let first = Controller(defaults: prefs)
    first.configure()
    first.menuNeedsUpdate(first.menu)
    precondition(!first.enabled && !first.auto && !first.listening && !first.fnEnabled)
    print("System Fn availability:", FnShortcut.binding)
    precondition(first.menu.item(withTitle: "Codex 再按提交") != nil)
    precondition(first.menu.items.filter { $0.action != nil }.allSatisfy { $0.image != nil })
    precondition(first.menu.item(withTag: 101)?.title == first.status)
    precondition(first.menu.item(withTitle: "启用麦克风按键") != nil)
    precondition(first.item.button?.image?.isTemplate == false)
    precondition(first.menu.item(withTag: 101)?.view?.subviews.count == 4)
    precondition(first.menu.items.filter { $0.badge != nil }.count == 2)
    precondition(first.menu.items.allSatisfy { $0.keyEquivalent.isEmpty })
    first.testing = true
    first.menuNeedsUpdate(first.menu)
    precondition(first.menu.item(withTitle: "结束测试，恢复原设置") != nil)
    first.testing = false
    let panel = FloatingPanel(owner: first)
    precondition(!panel.canBecomeKey && !panel.canBecomeMain)
    precondition(panel.styleMask.contains(.nonactivatingPanel) && panel.level == .floating)
    precondition(first.panelShown && first.menu.item(withTitle: "显示悬浮窗")?.state == .on)
    first.togglePanel()
    precondition(!first.panelShown && !first.enabled && !first.auto)
    panel.toggleCompact()
    precondition(panel.compact && panel.frame.width == 106)
    let copy = FloatingPanel(owner: first)
    precondition(copy.compact && copy.frame.width == 106)
    panel.toggleCompact()
    precondition(!panel.compact && panel.frame.width == 368)
    let screen = NSRect(x: 0, y: 24, width: 1440, height: 800)
    let left = NSRect(x: -1440, y: 24, width: 1440, height: 800)
    let size = panel.frame.size
    let saved = NSPoint(x: -700, y: 130)
    precondition(FloatingPanel.placement(saved: saved, size: size, screens: [screen,left]) == saved)
    let moved = FloatingPanel.placement(saved: saved, size: size, screens: [screen])!
    precondition(screen.contains(NSRect(origin: moved, size: size)))
    precondition(FloatingPanel.placement(saved: nil, size: size, screens: []) == nil)
    for state in [PanelState.off, .blocked, .waiting, .ready, .recording(true), .recording(false),
                  .testing(2), .requested, .check] {
        panel.render(state, status: "Test")
        let buttons = panel.contentView!.subviews.compactMap { $0 as? PanelButton }
        precondition(buttons.count == 5 && buttons.allSatisfy { $0.image != nil && !$0.acceptsFirstResponder })
    }
    first.useSystem()
    prefs.set(true, forKey: "submit")
    prefs.set(true, forKey: "enabled")
    let next = Controller(defaults: UserDefaults(suiteName: suite)!)
    precondition(next.systemOnly && next.auto && next.enabled && !next.panelShown)
    next.toggle()
    precondition(!next.enabled && !next.listening && next.auto)
    next.menuNeedsUpdate(next.menu)
    precondition(next.menu.item(withTitle: "Codex 再按提交") == nil)
    next.press()
    precondition(next.status.hasPrefix("已关闭"))
    print("Menu, preferences, disabled input checks passed")
    #else
    let controller = Controller()
    app.delegate = controller
    withExtendedLifetime(controller) { app.run() }
    #endif
}
