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
        self?.voice.reset()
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
    private func openMenu() {
        guard !menuOpen, let button = item.button else { return }
        menuOpen = true
        reset()
        button.highlight(true)
        defer { button.highlight(false); menuOpen = false }
        let edge = button.isFlipped ? button.bounds.maxY + 4 : button.bounds.minY - 4
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: edge), in: button)
    }

    private var statusSymbol: String {
        if !listening { return (enabled || testing) ? "exclamationmark.triangle" : "mic.slash" }
        if !receiver.connected { return "antenna.radiowaves.left.and.right.slash" }
        return testing ? "waveform" : "mic.fill"
    }

    private func updateIcon() {
        let button = item.button
        button?.image = NSImage(systemSymbolName: statusSymbol, accessibilityDescription: "MicRelay")
        button?.toolTip = "MicRelay · " + status + "\n⌥ 点按启停  ·  ⇧ 点按测试"
        button?.setAccessibilityLabel("MicRelay，" + status)
        button?.title = testing ? " \(taps)" : ""
    }

    @objc func reset() { voice.reset() }
    func applicationWillTerminate(_ notification: Notification) { receiver.stop() }
    func show(_ text: String) {
        feedback?.invalidate()
        status = text
        updateIcon()
        menu.item(withTag: 101)?.title = text
        headerStatus?.stringValue = text
        headerIcon?.image = item.button?.image
        headerIcon?.contentTintColor = statusColor
    }

    func press() {
        guard listening else { return }
        if testing {
            taps += 1
            show("收到短按 \(taps) 次 · 未触发听写")
        } else if enabled && !menuOpen && NSApp.modalWindow == nil {
            let result = voice.trigger(systemOnly: systemOnly, autoSend: auto)
            show(result)
            // Indicate receipt in the status bar without activating a window.
            item.button?.title = result.hasPrefix("已") ? " ✓" : " !"
            feedback = Timer.scheduledTimer(withTimeInterval: 1.4, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.item.button?.title = "" }
            }
        }
    }

    func configure(request: Bool = false) {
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
        updateIcon()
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
        if !enabled && !testing { return .secondaryLabelColor }
        if !listening || !receiver.connected { return .systemOrange }
        return testing ? .systemIndigo : .systemGreen
    }

    private func header(model: String) -> NSMenuItem {
        let row = NSMenuItem(title: status, action: nil, keyEquivalent: "")
        row.tag = 101
        let panel = NSView(frame: NSRect(x: 0, y: 0, width: 274, height: 58))
        let icon = NSImageView(frame: NSRect(x: 12, y: 12, width: 34, height: 34))
        icon.symbolConfiguration = .init(pointSize: 21, weight: .medium)
        icon.image = item.button?.image
        icon.contentTintColor = statusColor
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
        if (enabled || testing) && !listening {
            add("授权并重新检查…", "lock.open", #selector(retry))
            if !USBReceiver.hasPermission || !testing && !AXIsProcessTrusted() {
                add("打开权限设置…", "hand.raised", #selector(privacy))
            }
        }
        menu.addItem(.sectionHeader(title: "听写方式"))
        add("自动选择 · Codex 优先", "sparkles", #selector(useAuto), !systemOnly)
        add("始终用 macOS 听写", "keyboard", #selector(useSystem), systemOnly)
        if !systemOnly { add("Codex 再按提交", "paperplane", #selector(submit), auto) }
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
        点按菜单栏图标打开菜单。按住 Option 点按可启停，按住 Shift 点按可开始或结束按键测试。

        首次启用请允许输入监控和辅助功能，按系统提示重开或选择授权并重新检查。测试模式只计数。

        在当前对话中短按一下就松开，说完再短按一下。不要按住，长按可能触发硬件配对。Codex 使用 ⌘⇧D，其他应用使用系统听写，请在键盘设置启用听写并设为连按两次 Fn。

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
    precondition(!first.enabled && !first.auto && !first.listening)
    precondition(first.menu.item(withTitle: "Codex 再按提交") != nil)
    precondition(first.menu.items.filter { $0.action != nil }.allSatisfy { $0.image != nil })
    precondition(first.menu.item(withTag: 101)?.title == first.status)
    precondition(first.menu.item(withTitle: "启用麦克风按键") != nil)
    precondition(first.item.button?.image != nil)
    precondition(first.menu.item(withTag: 101)?.view?.subviews.count == 4)
    precondition(first.menu.items.filter { $0.badge != nil }.count == 2)
    precondition(first.menu.items.allSatisfy { $0.keyEquivalent.isEmpty })
    first.testing = true
    first.menuNeedsUpdate(first.menu)
    precondition(first.menu.item(withTitle: "结束测试，恢复原设置") != nil)
    first.testing = false
    first.useSystem()
    prefs.set(true, forKey: "submit")
    prefs.set(true, forKey: "enabled")
    let next = Controller(defaults: UserDefaults(suiteName: suite)!)
    precondition(next.systemOnly && next.auto && next.enabled)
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
