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
    private var seconds = 0
    private var clock = SessionClock()
    private var transient: PanelState?
    var active: Bool { !defaults.bool(forKey: "paused") }
    var panelShown: Bool { !defaults.bool(forKey: "panelHidden") }
    private var suspended = false
    private var wakeTask: DispatchWorkItem?
    private var menuApp: NSRunningApplication?
    func rule(for id: String?) -> AppRule {
        guard let id, let name = defaults.dictionary(forKey: "appRules")?[id] as? String else { return .inherit }
        return AppRule(rawValue: name) ?? .disabled
    }

    func setRule(_ rule: AppRule, for id: String) {
        var rules = defaults.dictionary(forKey: "appRules") as? [String: String] ?? [:]
        rules[id] = rule == .inherit ? nil : rule.rawValue
        defaults.set(rules, forKey: "appRules")
        reset()
    }

    private var panelState: PanelState {
        if suspended { return .off }
        if testing {
            guard listening && USBReceiver.hasPermission else { return .blocked }
            return receiver.connected ? .testing(taps) : .waiting
        }
        if let transient { return transient }
        if rule(for: NSWorkspace.shared.frontmostApplication?.bundleIdentifier) == .disabled { return .excluded }
        return listening && receiver.connected ? .ready : .off
    }

    let shortcut = GlobalShortcut()
    private var sessionTrigger: Trigger?

    func setShortcut(_ key: Shortcut?) -> Bool {
        if let key {
            guard active, shortcut.replace(key) else { return false }
            defaults.set([Int(key.code), Int(key.flags.rawValue)], forKey: "shortcut")
            if !active || suspended || testing { shortcut.stop() }
        } else {
            shortcut.stop()
            defaults.removeObject(forKey: "shortcut")
        }
        reset()
        return true
    }

    func syncKeyboard() {
        fn.stop()
        guard active && !suspended && !testing else { shortcut.stop(); return }
        shortcut.action = { [weak self] in self?.press(.shortcut) }
        if let key = Shortcut(defaults), !shortcut.replace(key) {
            shortcut.stop()
        }
        if fnEnabled && AXIsProcessTrusted() {
            fn.start { [weak self] in self?.press(.fn) }
        }
    }

    let fn = FnShortcut()
    var fnEnabled: Bool { defaults.bool(forKey: "fnPair") }
    let voice = Dictation()
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let statusDot = StatusDot()
    let menu = NSMenu()
    var status = tr("就绪", "Ready")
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
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(appChanged),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(sleepNow),
            name: NSWorkspace.willSleepNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(wake),
            name: NSWorkspace.didWakeNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(sleepNow),
            name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(wake),
            name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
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

    @objc func appChanged() {
        reset()
        if fnEnabled || Shortcut(defaults) != nil { syncKeyboard() }
    }

    @objc func sleepNow() {
        wakeTask?.cancel()
        suspended = true
        configure()
    }

    @objc func wake() {
        wakeTask?.cancel()
        let task = DispatchWorkItem { [weak self] in
            guard let self, self.suspended else { return }
            self.suspended = false
            self.configure()
        }
        wakeTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: task)
    }

    @objc func statusClick() {
        guard let event = NSApp.currentEvent, event.type == .leftMouseUp else { openMenu(); return }
        let flags = event.modifierFlags
        switch MenuGesture.resolve(option: flags.contains(.option), shift: flags.contains(.shift),
                                   other: !flags.intersection([.command, .control, .function]).isEmpty) {
        case .menu: openMenu()
        case .toggle: toggleMaster()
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
        guard active && panelShown else {
            floating?.orderOut(nil)
            return
        }
        if floating == nil { floating = FloatingPanel(owner: self) }
        floating?.restorePosition()
        refreshPanel()
        floating?.orderFrontRegardless()
        floating?.scheduleIdle()

    }

    private func refreshPanel() {
        updateIcon()
        guard active && panelShown else { return }
        let state = panelState
        var detail = status
        if state == .blocked {
            if !USBReceiver.hasPermission { detail = tr("请允许输入监控", "Input Monitoring") }
            else if !testing && !AXIsProcessTrusted() { detail = tr("请允许辅助功能", "Allow Accessibility") }
            else { detail = tr("请重新连接接收器", "Reconnect receiver") }
        }
        floating?.render(state, status: detail, seconds: seconds, canSubmit: sessionTrigger == .panel && auto)
    }

    @objc func panelAction() {
        guard active, !suspended else { return }
        if let click = NSApp.currentEvent, click.type == .leftMouseUp, click.clickCount > 1 { return }
        switch panelState {
        case .excluded:
            menuApp = NSWorkspace.shared.frontmostApplication
            settings()
        case .off: press(.panel)
        case .blocked: checkAccess()
        case .waiting: test()
        case .testing: test()
        case .recording: finishPanel(submit: false)
        case .ready, .check, .requested:
            if !voice.observing { press(.panel) }
        }
    }

    @objc func panelSubmit() {
        guard auto, sessionTrigger == .panel, transient == .recording(true) else { return }
        finishPanel(submit: true)
    }

    private func finishPanel(submit: Bool) {
        guard active, !suspended, !testing, !menuOpen, NSApp.modalWindow == nil else { return }
        guard AXIsProcessTrusted(), sessionTrigger != .receiver || USBReceiver.hasPermission else {
            reset()
            transient = .check
            show(tr("请检查权限", "Check permissions"))
            return
        }
        let result = voice.finishPanel(submit: submit)
        reset()
        transient = result.accepted ? .requested : .check
        show(result.message)
        feedback = Timer.scheduledTimer(withTimeInterval: 1.6, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                if self?.transient == .requested { self?.reset() }
            }
        }
    }

    private func openMenu() {
        guard !menuOpen, let button = item.button else { return }
        menuApp = NSWorkspace.shared.frontmostApplication
        menuOpen = true
        reset()
        button.highlight(true)
        defer { button.highlight(false); menuOpen = false }
        if let window = button.window, let screen = window.screen {
            // Keep the header below the visible menu bar, including on notched displays.
            let box = screen.visibleFrame
            let x = max(box.minX + 5, min(window.frame.minX, box.maxX - 300))
            menu.popUp(positioning: nil, at: NSPoint(x: x, y: box.maxY - 6), in: nil)
        } else {
            let edge = button.isFlipped ? button.bounds.maxY + 4 : button.bounds.minY - 4
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: edge), in: button)
        }
    }

    private func updateIcon() {
        let button = item.button
        if let button, statusDot.superview !== button {
            button.image = MicMark.menuIcon
            button.imagePosition = .imageLeading
            statusDot.frame = button.bounds
            statusDot.autoresizingMask = [.width, .height]
            button.addSubview(statusDot)
        }
        statusDot.color = statusColor
        button?.toolTip = "MicRelay · " + status + tr("\n⌥ 点按启停  ·  ⇧ 点按测试", "\n⌥ Click to toggle  ·  ⇧ Click to test")
        button?.setAccessibilityLabel("MicRelay，" + status)
        button?.title = testing ? " \(taps)" : ""
    }

    @objc func reset() {
        feedback?.invalidate()
        if !testing { item.button?.title = "" }
        clock = SessionClock()
        seconds = 0
        sessionTrigger = nil
        voice.reset()
        fn.reset()
        sessionWatch?.invalidate()
        sessionWatch = nil
        transient = nil
        refreshPanel()
    }

    private func watchSession() {
        sessionWatch?.invalidate()
        guard voice.observing else { return }
        let start = ProcessInfo.processInfo.systemUptime
        sessionWatch = Timer.scheduledTimer(withTimeInterval: 0.65, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, self.voice.observing else { timer.invalidate(); return }
                guard AXIsProcessTrusted(), self.sessionTrigger != .receiver || USBReceiver.hasPermission else {
                    self.reset()
                    self.transient = .check
                    self.show(tr("权限失效，请手动结束", "Finish manually"))
                    return
                }
                guard self.voice.retainsFocus else {
                    self.reset()
                    self.show(tr("焦点已变，已取消提交", "Focus changed · No submit"))
                    return
                }
                let age = ProcessInfo.processInfo.systemUptime - start
                let state = self.voice.activeState()
                switch self.clock.sample(age: age, toolbar: state != nil) {
                case .starting: break
                case .active(let elapsed):
                    if self.transient != state || self.seconds != elapsed {
                        self.transient = state
                        self.seconds = elapsed
                        self.refreshPanel()
                    }
                case .ended: self.reset()
                case .unavailable, .expired:
                    self.reset()
                    self.transient = .check
                    self.show(age >= 300 ? tr("超时，请手动确认", "Timeout · Check app")
                        : tr("未确认听写，检查快捷键", "Check shortcut"))
                    self.item.button?.title = " !"
                }
            }
        }
    }
    func applicationWillTerminate(_ notification: Notification) { shortcut.stop(); fn.stop(); receiver.stop() }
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
    func press(_ source: Trigger = .receiver) {
        guard active, source.allowed(suspended: suspended, testing: testing, receiverReady: listening && (enabled || testing),
                            fnActive: fnEnabled, registered: shortcut.current != nil) else { return }
        if testing {
            taps += 1
            show(tr("收到短按 \(taps) 次 · 未触发听写", "\(taps) taps · Test only"))
        } else if !menuOpen && NSApp.modalWindow == nil {
            let now = ProcessInfo.processInfo.systemUptime
            guard now - lastAction >= 0.35 else { return }
            lastAction = now
            guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != getpid() else {
                reset()
                return
            }
            if source == .receiver && !USBReceiver.hasPermission {
                configure()
                return
            }
            if !AXIsProcessTrusted() {
                reset()
                transient = .check
                show(tr("请允许辅助功能", "Allow Accessibility"))
                _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
                watchPermission(input: false)
                return
            }
            if let sessionTrigger, sessionTrigger != source {
                reset()
                transient = .check
                show(tr("触发方式变化，手动结束", "Finish manually"))
                return
            }
            let id = app.bundleIdentifier
            let route = Route.select(id, systemOnly: systemOnly, rule: rule(for: id))
            let result = voice.trigger(target: app.processIdentifier, route: route, autoSend: auto && route == .codex)
            sessionTrigger = voice.observing ? source : nil
            clock = SessionClock()
            seconds = 0
            transient = result.accepted ? .requested : .check
            show(result.message)
            watchSession()
            // Indicate receipt in the status bar without activating a window.
            item.button?.title = result.accepted ? " ✓" : " !"
            feedback = Timer.scheduledTimer(withTimeInterval: 1.4, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.item.button?.title = ""
                    if self?.transient == .requested && self?.voice.observing == false {
                        self?.transient = nil
                        self?.refreshPanel()
                    }
                }
            }
        }
    }

    func configure(request: Bool = false) {
        syncKeyboard()
        permissionWatch?.invalidate()
        permissionWatch = nil
        receiver.stop()
        listening = false
        reset()
        guard active else { show(tr("语音控制已暂停", "Voice control paused")); return }
        guard !suspended else { show(tr("已暂停 · 等待唤醒", "Paused until wake")); return }
        guard enabled || testing else {
            if Shortcut(defaults) != nil && shortcut.current == nil && !suspended {
                show(tr("快捷键冲突，请重新设置", "Shortcut unavailable"))
            } else {
                show(tr("就绪", "Ready"))
            }
            return
        }
        guard USBReceiver.hasPermission else {
            show(tr("等待输入监控权限 · 授权后重新检查", "Allow Input Monitoring, then retry"))
            if request {
                USBReceiver.requestPermission()
                watchPermission(input: true)
            }
            return
        }
        if !testing && !AXIsProcessTrusted() {
            show(tr("等待辅助功能权限 · 授权后重新检查", "Allow Accessibility, then retry"))
            if request {
                _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
                watchPermission(input: false)
            }
            return
        }
        receiver.productID = defaults.bool(forKey: "legacy") ? 0x4008 : 0x4011
        listening = receiver.start()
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
        if case .recording = transient { return .systemRed }
        if transient == .check { return .systemOrange }
        if !active || suspended { return .systemGray }
        if !enabled && !testing { return .systemGreen }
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
            if action == #selector(toggleMaster) { row.badge = NSMenuItemBadge(string: tr("⌥ 点按", "⌥ Click")) }
            row.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            row.state = checked ? .on : .off
            menu.addItem(row)
        }
        let model = defaults.bool(forKey: "legacy") ? "DJI 4008" : "DJI Mic Mini 2"
        menu.addItem(header(model: !active ? "" : (enabled || testing ? model : (shortcut.current?.title ?? "macOS"))))
        menu.addItem(.separator())
        add(tr("启用语音控制", "Enable voice control"), "power", #selector(toggleMaster), active)
        add(tr("显示悬浮按钮", "Show floating button"), "rectangle.on.rectangle", #selector(togglePanel), panelShown)
        menu.addItem(.separator())
        add(tr("设置…", "Settings…"), "gearshape", #selector(settings))
        add(tr("退出 MicRelay", "Quit MicRelay"), "rectangle.portrait.and.arrow.right", #selector(quit))
    }

    @objc func checkAccess() {
        guard active else { return }
        let needsInput = (enabled || testing) && !USBReceiver.hasPermission
        let missing = needsInput || (!testing && !AXIsProcessTrusted())
        configure(request: !missing)
        if missing {
            privacy(input: needsInput)
            watchPermission(input: needsInput)
        }
    }

    @objc func settings() {
        guard NSApp.modalWindow == nil else { return }
        reset()
        let panel = Preferences(owner: self, app: menuApp)
        if testing { panel.showAdvanced(true) }
        panel.center()
        NSApp.activate(ignoringOtherApps: true)
        NSApp.runModal(for: panel)
        if NSApp.isActive, let target = menuApp, !target.isTerminated,
           target.processIdentifier != getpid() { target.activate(options: []) }
    }

    func fnSettings() -> Bool {
        if fnEnabled {
            defaults.set(false, forKey: "fnPair")
            fn.stop()
            reset()
            show(tr("已关闭双击 Fn", "Double Fn is off"))
            return false
        }
        let prompt = NSAlert()
        if FnShortcut.binding != .free {
            prompt.messageText = FnShortcut.nativeDoubleFn
                ? tr("双击 Fn 正在用于系统听写", "Double Fn is used by macOS Dictation")
                : tr("双击 Fn 已被占用或无法确认", "Double Fn is assigned or unavailable")
            prompt.informativeText = tr("保留系统设置即可继续使用原有听写。若要改由 MicRelay 处理，请到键盘设置将听写快捷键改为其他组合，并将单按 Fn 或地球仪键设为无操作。然后再次点此选项。", "Keep your current settings to use native dictation. To switch, change the Dictation shortcut in Keyboard settings and set a single Fn or Globe press to Do Nothing. Then try again.")
            prompt.addButton(withTitle: tr("保留原设置", "Keep settings"))
            prompt.addButton(withTitle: tr("打开键盘设置", "Keyboard settings"))
            prompt.addButton(withTitle: tr("设置其他快捷键", "Choose another shortcut"))
            let choice = prompt.runModal()
            if choice == .alertThirdButtonReturn { return true }
            if choice == .alertSecondButtonReturn,
               let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
                NSWorkspace.shared.open(url)
            }
            return false
        }
        prompt.messageText = tr("启用双击 Fn 控制听写？", "Use double Fn for dictation?")
        prompt.informativeText = tr("请确认其他工具未占用该手势。双击 Fn 可独立听写，无需 DJI。只监听修饰键变化。若开启 Codex 再按提交，第二组双击可能提交当前消息。", "Check other apps for conflicts. Double Fn works without DJI and observes only modifier changes. Another pair may submit in Codex if you enabled submission.")
        prompt.addButton(withTitle: tr("取消", "Cancel"))
        prompt.addButton(withTitle: tr("启用", "Enable"))
        guard prompt.runModal() == .alertSecondButtonReturn, FnShortcut.binding == .free else { return false }
        defaults.set(true, forKey: "fnPair")
        syncKeyboard()
        if active && !AXIsProcessTrusted() {
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
            watchPermission(input: false)
        }
        return false
    }

    func privacy(input: Bool) {
        let pane = input ? "Privacy_ListenEvent" : "Privacy_Accessibility"
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?" + pane) {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func toggleMaster() {
        defaults.set(active, forKey: "paused")
        testing = false
        taps = 0
        configure()
        syncPanel()
    }

    @objc func toggle() {
        guard active else { return }
        testing = false
        defaults.set(!enabled, forKey: "enabled")
        configure(request: true)
    }
    func updatePanelMode() { floating?.updateMode() }
    @objc func useAuto() { defaults.set(false, forKey: "systemOnly"); reset() }
    @objc func useSystem() { defaults.set(true, forKey: "systemOnly"); reset() }
    @objc func changeDevice() {
        defaults.set(!defaults.bool(forKey: "legacy"), forKey: "legacy")
        configure()
    }
    @objc func test() {
        guard active else { return }
        testing.toggle()
        taps = 0
        configure(request: true)
    }
    @objc func submit() {
        if !auto {
            let alert = NSAlert()
            alert.messageText = tr("允许第二次短按提交 Codex 对话？", "Submit on the second tap in Codex?")
            alert.informativeText = tr("将记住选择。在空白输入框开始、同一输入框结束，才尝试提交。检测到草稿时改为手动发送。听写期间添加的内容也可能一并提交。", "This choice is saved. Submission requires starting in an apparently empty composer and ending in the same field. Detected drafts require manual sending. Content added during dictation may also be sent.")
            alert.addButton(withTitle: tr("取消", "Cancel"))
            alert.addButton(withTitle: tr("允许并记住", "Allow and remember"))
            guard alert.runModal() == .alertSecondButtonReturn else { return }
        }
        defaults.set(!auto, forKey: "submit")
        reset()
    }
    @objc func login() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { show(tr("登录项设置失败 · 请检查系统设置", "Check login items in System Settings")) }
    }
    @objc func approve() { SMAppService.openSystemSettingsLoginItems() }
    @objc func quit() { NSApp.terminate(nil) }
    @objc func help() {
        let alert = NSAlert()
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        alert.messageText = "MicRelay " + version
        alert.informativeText = tr("""
        点击悬浮麦克风切换听写，拖动即可移动。空闲时自动收起。方块只停止，纸飞机尝试提交。取消“启用语音控制”会暂停全部触发方式。

        点按菜单栏图标打开菜单。按住 Option 点按可启停，按住 Shift 点按可开始或结束按键测试。

        自定义快捷键与双击 Fn 都无需 DJI。双击 Fn 默认关闭。只有系统释放该手势并单独启用后，双击才相当于短按一次。

        听写需要辅助功能。使用 DJI 按键还需输入监控。测试模式只计数。

        在当前对话中短按一下就松开，说完再短按一下。不要按住，长按可能触发硬件配对。Codex 优先使用听写按钮，其他应用默认使用系统听写，可从键盘设置启用系统听写。

        关闭或退出会释放接收器。已开始的听写请在原应用中结束。登录启动和提交选项分别保存。
        """, """
        Tap the transmitter once to start and again to finish. Holding it may start hardware pairing.

        Dictation needs Accessibility. DJI buttons also need Input Monitoring. Test mode only counts taps.

        Option-click the icon to toggle control. Shift-click to test. Drag the microphone to move it. The square stops without sending. The paper plane requests submission. Disable voice control to pause all triggers.

        Codex uses its dictation button first. Other apps default to macOS Dictation. A custom shortcut, the floating button and optional double Fn work without DJI. Finish active dictation in the original app before quitting.
        """)
        alert.addButton(withTitle: tr("关闭", "Close"))
        alert.addButton(withTitle: tr("查看 GitHub 发布记录", "View GitHub releases"))
        if alert.runModal() == .alertSecondButtonReturn,
           let url = URL(string: "https://github.com/roanpy/MicRelay/releases") {
            NSWorkspace.shared.open(url)
        }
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
    let settings = Preferences(owner: first, app: nil)
    precondition(Shortcut.keys.count == 37 && Shortcut.keys[46] == "M")
    precondition(Shortcut(code: 46, flags: [.command]) == nil)
    for code: UInt16 in [36,76,53,48,51,63,117] {
        for flags: NSEvent.ModifierFlags in [[], [.command,.option], Shortcut.modifiers] {
            precondition(Shortcut(code: code, flags: flags) == nil)
        }
    }
    precondition(Shortcut(code: 2, flags: [.command,.shift])!.reserved)
    precondition(Shortcut(code: 46, flags: [.command,.option])!.title == "⌥⌘M")
    settings.beginRecording()
    settings.capture(2, flags: [.command,.shift])
    precondition(Shortcut(prefs) == nil)
    settings.capture(53, flags: [])
    precondition(Shortcut(prefs) == nil)
    precondition(!first.enabled && first.shortcut.current == nil)
    precondition(settings.submit.isEnabled && settings.submit.state == .off)
    precondition(settings.fn.state == .off && settings.rule.isEnabled == false)
    precondition(first.menu.items.filter { $0.action != nil }.count == 4)
    precondition(first.menu.item(withTitle: tr("设置…", "Settings…")) != nil)
    precondition(first.menu.items.allSatisfy { $0.submenu == nil })
    precondition(first.menu.items.filter { $0.action != nil }.allSatisfy { $0.image != nil })
    precondition(first.menu.item(withTag: 101)?.title == first.status)
    precondition(first.menu.item(withTitle: tr("启用语音控制", "Enable voice control"))?.state == .on)
    precondition(first.item.button?.image?.isTemplate == true)
    precondition(!MicMark.appIcon.isTemplate)
    precondition(first.statusDot.superview === first.item.button)
    precondition(first.statusDot.hitTest(.zero) == nil)
    precondition(first.statusDot.color == .systemGreen)
    precondition(first.menu.item(withTag: 101)?.view?.subviews.count == 4)
    precondition(first.menu.items.filter { $0.badge != nil }.count == 1)
    precondition(first.menu.items.allSatisfy { $0.keyEquivalent.isEmpty })
    first.testing = true
    first.menuNeedsUpdate(first.menu)
    precondition(first.menu.item(withTitle: tr("结束测试", "End test")) == nil)
    precondition(first.menu.items.filter { $0.action != nil }.count == 4)
    first.testing = false
    let panel = FloatingPanel(owner: first)
    precondition(!panel.canBecomeKey && !panel.canBecomeMain)
    precondition(panel.styleMask.contains(.nonactivatingPanel) && panel.level == .floating)
    precondition(first.panelShown && first.menu.item(withTitle: tr("显示悬浮按钮", "Show floating button"))?.state == .on)
    first.togglePanel()
    precondition(!first.panelShown && !first.enabled && !first.auto)
    precondition(panel.compact && panel.frame.width == 56)
    precondition(panel.contentView!.subviews.compactMap { $0 as? PanelButton }.filter { !$0.isHidden }.count == 1)
    panel.render(.requested, status: "Test")
    precondition(!panel.compact && panel.frame.width == 230)
    precondition(settings.pages.selectedSegment == 0 && settings.rule.isHiddenOrHasHiddenAncestor)
    settings.showAdvanced(true)
    precondition(!settings.rule.isHiddenOrHasHiddenAncestor && settings.dji.isHiddenOrHasHiddenAncestor)
    settings.showAdvanced(false)
    first.toggleMaster()
    precondition(!first.active && !first.listening && first.shortcut.current == nil)
    precondition(!Controller(defaults: prefs).active)
    first.menuNeedsUpdate(first.menu)
    precondition(first.menu.item(withTitle: tr("启用语音控制", "Enable voice control"))?.state == .off)
    settings.refresh()
    precondition(!settings.dji.isEnabled && !settings.record.isEnabled && !settings.test.isEnabled)
    first.toggle()
    precondition(!first.enabled)
    first.panelSubmit()
    precondition(!first.voice.observing)
    first.test()
    precondition(!first.testing)
    first.press(.panel)
    precondition(!first.voice.observing)
    first.toggleMaster()
    settings.refresh()
    precondition(first.active && !first.enabled && !first.panelShown && settings.dji.isEnabled)
    precondition(!first.voice.finishPanel(submit: true).accepted && !first.voice.finishPanel(submit: false).accepted)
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
        precondition(buttons.count == 2 && buttons.filter { !$0.isHidden }.count == 1 && buttons.allSatisfy { $0.image != nil && !$0.acceptsFirstResponder })
    }
    panel.render(.recording(true), status: "Test", canSubmit: true)
    precondition(panel.frame.width == 274 && panel.contentView!.subviews.compactMap { $0 as? PanelButton }.allSatisfy { !$0.isHidden })
    panel.render(.recording(true), status: "Test", canSubmit: false)
    precondition(panel.frame.width == 230)
    let small = NSSize(width: 56, height: 56)
    let corner = NSRect(x: -1435, y: 33, width: 106, height: 60)
    precondition(FloatingPanel.snap(corner, to: left) == left.origin)
    let far = NSRect(x: 1324, y: 753, width: 106, height: 60)
    precondition(FloatingPanel.snap(far, to: screen) == NSPoint(x: 1334, y: 764))
    let middle = NSRect(x: 540, y: 430, width: 106, height: 60)
    precondition(FloatingPanel.snap(middle, to: screen) == middle.origin)
    for display in [left,screen] {
        for x in [display.minX,display.maxX-small.width] {
            for y in [display.minY,display.maxY-small.height] {
                let initial = NSRect(origin: NSPoint(x:x,y:y),size:small)
                let expanded = NSRect(origin: FloatingPanel.anchor(initial,size:size,screen:display),size:size)
                precondition(display.contains(expanded))
                precondition(FloatingPanel.anchor(expanded,size:small,screen:display) == initial.origin)
            }
        }
    }
    panel.render(.ready,status:"Test")
    panel.collapseIfIdle(pointerInside:true)
    precondition(!panel.compact)
    panel.collapseIfIdle(pointerInside:false)
    precondition(panel.compact)
    panel.render(.recording(true),status:"Test",seconds:61)
    panel.collapseIfIdle(pointerInside:false)
    precondition(!panel.compact)
    let texts = panel.contentView!.subviews.flatMap { $0.subviews }.compactMap { $0 as? NSTextField }
    precondition(texts.contains { $0.stringValue.contains("01:01") })
    panel.render(.blocked,status:"Access")
    precondition(texts.contains { $0.stringValue == "Access" })
    panel.render(.ready,status:"Test")
    settings.automatic.state = .off
    settings.changePanelMode()
    panel.collapseIfIdle(pointerInside:false)
    precondition(!panel.compact && prefs.bool(forKey:"manualPanel"))
    panel.render(.recording(false),status:"Test")
    precondition(!panel.compact)
    settings.automatic.state = .on
    settings.changePanelMode()
    panel.render(.testing(1),status:"Test")
    panel.collapseIfIdle(pointerInside:false)
    precondition(!panel.compact)
    if let box = NSScreen.main?.visibleFrame {
        for x in [box.minX, box.midX - 29, box.midX, box.maxX - 56] {
            panel.render(.ready, status: "")
            panel.collapseIfIdle(pointerInside: false)
            panel.setFrameOrigin(NSPoint(x: x, y: box.midY))
            let point = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
            panel.render(.requested, status: "")
            panel.render(.recording(true), status: "", canSubmit: true)
            let controls = panel.contentView!.subviews.compactMap { $0 as? PanelButton }
            let stop = controls.first { $0.action == #selector(Controller.panelAction) }!
            let send = controls.first { $0.action == #selector(Controller.panelSubmit) }!
            precondition(stop.frame.contains(panel.convertPoint(fromScreen: point)))
            precondition(!send.frame.contains(panel.convertPoint(fromScreen: point)))
        }
    }
    first.useSystem()
    prefs.set(true, forKey: "submit")
    prefs.set(true, forKey: "enabled")
    let next = Controller(defaults: UserDefaults(suiteName: suite)!)
    precondition(next.systemOnly && next.auto && next.enabled && !next.panelShown)
    next.toggle()
    precondition(!next.enabled && !next.listening && next.auto)
    next.menuNeedsUpdate(next.menu)
    let secondSettings = Preferences(owner: next, app: nil)
    precondition(!secondSettings.submit.isEnabled && secondSettings.submit.state == .on)
    precondition(next.menu.item(withTitle: tr("显示悬浮按钮", "Show floating button"))?.state == .off)
    secondSettings.route.selectItem(at: 0)
    secondSettings.changeRoute()
    precondition(!next.systemOnly && secondSettings.submit.isEnabled)
    secondSettings.route.selectItem(at: 1)
    secondSettings.changeRoute()
    precondition(next.systemOnly && !secondSettings.submit.isEnabled)
    next.press()
    precondition(next.status.hasPrefix(tr("就绪", "Ready")))
    next.setRule(.disabled, for: "example.test")
    precondition(next.rule(for: "example.test") == .disabled && next.rule(for: "example.other") == .inherit)
    next.setRule(.system, for: "example.test")
    precondition(first.rule(for: "example.test") == .system)
    next.setRule(.inherit, for: "example.test")
    precondition(next.rule(for: "example.test") == .inherit)
    next.sleepNow()
    precondition(!next.listening && !next.testing)
    next.wake()
    RunLoop.current.run(until: Date().addingTimeInterval(1))
    precondition(!next.listening && next.status.hasPrefix(tr("就绪", "Ready")))
    precondition(!TriggerResult.rejected("OK").accepted && TriggerResult.requested("OK").accepted)
    precondition(next.voice.trigger(target: getpid(), route: .disabled, autoSend: true).accepted == false)
    precondition(!next.voice.observing)
    precondition(secondSettings.help.action == #selector(Controller.help))
    precondition(secondSettings.fn.action == #selector(Preferences.changeFn))
    precondition(next.menu.items.filter { !$0.isSeparatorItem }.allSatisfy { !$0.title.isEmpty })
    print("Menu, panel, app rules, sleep/wake and preferences passed", Language.chinese ? "zh" : "en")
    #else
    let controller = Controller()
    app.delegate = controller
    withExtendedLifetime(controller) { app.run() }
    #endif
}
