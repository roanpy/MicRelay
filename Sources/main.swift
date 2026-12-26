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
        item.menu = menu
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(reset),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(reset),
            name: NSWorkspace.willSleepNotification, object: nil)
        configure()
        if !defaults.bool(forKey: "introduced") {
            defaults.set(true, forKey: "introduced")
            item.button?.performClick(nil)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        item.button?.performClick(nil)
        return true
    }

    @objc func reset() { voice.reset() }
    func applicationWillTerminate(_ notification: Notification) { receiver.stop() }
    func show(_ text: String) {
        feedback?.invalidate()
        status = text
        let symbol = testing ? "waveform" : (listening ? "mic.fill" : "mic.slash")
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "MicRelay")
        item.button?.toolTip = text
        item.button?.title = testing ? " \(taps)" : ""
        menu.items.first?.title = text
    }

    func press() {
        guard listening else { return }
        if testing {
            taps += 1
            show("收到短按 \(taps) 次 · 未触发听写")
        } else if enabled {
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

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ text: String, _ action: Selector? = nil, _ checked: Bool = false) {
            let row = NSMenuItem(title: text, action: action, keyEquivalent: "")
            row.target = self
            row.state = checked ? .on : .off
            menu.addItem(row)
        }
        add(status)
        menu.addItem(.separator())
        add("启用麦克风按键", #selector(toggle), enabled)
        add("登录时启动", #selector(login), SMAppService.mainApp.status == .enabled)
        if SMAppService.mainApp.status == .requiresApproval {
            add("前往批准登录项…", #selector(approve))
        }
        if (enabled || testing) && !listening {
            add("授权并重新检查…", #selector(retry))
        }
        menu.addItem(.separator())
        add("自动选择 · Codex 优先，其余用系统", #selector(useAuto), !systemOnly)
        add("始终用 macOS 听写", #selector(useSystem), systemOnly)
        if !systemOnly { add("Codex 再按提交", #selector(submit), auto) }
        menu.addItem(.separator())
        add(testing ? "结束测试，恢复原设置" : "测试按键（不听写）", #selector(test), testing)
        add("使用旧款 DJI 4008（实验）", #selector(changeDevice), defaults.bool(forKey: "legacy"))
        add("使用说明…", #selector(help))
        add("退出 MicRelay", #selector(quit))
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
            alert.addButton(withTitle: "允许并记住")
            alert.addButton(withTitle: "取消")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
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
