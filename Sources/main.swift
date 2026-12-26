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
    private var stopPhase: StopPhase?
    private var transient: PanelState?
    var active: Bool { !defaults.bool(forKey: "paused") }
    var panelShown: Bool { !defaults.bool(forKey: "panelHidden") }
    private(set) var suspended = false
    private var wakeTask: DispatchWorkItem?
    private var menuApp: NSRunningApplication?
    private let router = TargetRouter()
    private var launching: (id: String, time: Double)?
    private(set) var windowLock: WindowLock?
    var fixedID: String? { defaults.string(forKey: "fixedApp") }
    var needsLock: Bool { defaults.bool(forKey: "lockWindow") }
    var fixedName: String? {
        guard let id = fixedID else { return nil }
        return NativeApp.presets.first { $0.rawValue == id }?.name ?? id
    }
    var delivery: Delivery {
        if let value = defaults.string(forKey: "delivery") { return Delivery(rawValue: value) ?? .confirm }
        // Existing opt-ins keep their previously selected behavior.
        return auto ? .immediate : .confirm
    }
    func chooseTarget(_ id: String?, lock: WindowLock? = nil) {
        guard id == nil || route(for: id) != .disabled,
              lock == nil || (id != nil && lock?.app.bundleIdentifier == id && lock?.valid == true) else { return }
        windowLock = lock
        defaults.set(id, forKey: "fixedApp")
        defaults.set(lock != nil, forKey: "lockWindow")
        configure()
    }
    var configuredIDs: [String] {
        Set((defaults.dictionary(forKey: "appRules") ?? [:]).keys).union(appShortcuts.keys).sorted()
    }

    func rule(for id: String?) -> AppRule {
        guard let id, let stored = defaults.dictionary(forKey: "appRules")?[id] else { return .inherit }
        guard let name = stored as? String, let rule = AppRule(rawValue: name),
              AppRule.choices(for: id, systemOnly: false, saved: .inherit).contains(rule) else { return .disabled }
        return rule
    }

    func setRule(_ rule: AppRule, for id: String) {
        guard !id.isEmpty else { return }
        var rules = defaults.dictionary(forKey: "appRules") ?? [:]
        rules[id] = rule == .inherit ? nil : rule.rawValue
        defaults.set(rules, forKey: "appRules")
        configure()
    }

    var scoped: Bool { !systemOnly && !defaults.bool(forKey: "allApps") }
    func route(for id: String?) -> Route {
        guard let id, Route.configurable(id) else { return .disabled }
        return Route.select(id, systemOnly: systemOnly, rule: rule(for: id), scoped: scoped)
    }
    var inScope: Bool {
        guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != getpid() else { return false }
        if let fixedID {
            return route(for: fixedID) != .disabled && (!needsLock || windowLock?.valid == true)
        }
        return route(for: app.bundleIdentifier) != .disabled
    }

    private var panelState: PanelState {
        if suspended { return .off }
        if testing {
            guard listening && USBReceiver.hasPermission else { return .blocked }
            return receiver.connected ? .testing(taps) : .waiting
        }
        if let transient { return transient }
        if !inScope { return .excluded }
        return listening && receiver.connected ? .ready : .off
    }

    let shortcut = GlobalShortcut()
    private var sessionTrigger: Trigger?

    private var effectiveShortcut: Shortcut? {
        triggerShortcut(front: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
    }
    func syncKeyboard() {
        fn.stop()
        guard active && !suspended && !testing && inScope else { shortcut.stop(); return }
        shortcut.action = { [weak self] in self?.press(.shortcut) }
        if let key = effectiveShortcut {
            if !shortcut.replace(key) { shortcut.stop() }
        } else { shortcut.stop() }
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
    var busyMode: BusyMode { BusyMode(rawValue: defaults.integer(forKey: "busyMode")) ?? .manual }
    var codexCanSubmit: Bool {
        route(for: NativeApp.codex.rawValue) == .codex && rule(for: NativeApp.codex.rawValue) != .nativeButton
    }
    var trial = false
    var auto: Bool { defaults.bool(forKey: "submit") }
    lazy var receiver = USBReceiver(update: { [weak self] message in
        guard let self, !self.voice.observing || self.sessionTrigger == .receiver else { return }
        self.reset()
        self.show(message)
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
        openMenu(atPointer: true)
        return true
    }

    private var lastScope = false
    private var waitingForAccess = false

    @objc func appChanged() {
        if router.expects(NSWorkspace.shared.frontmostApplication) { return }
        let opened = launching.map {
            $0.id == NSWorkspace.shared.frontmostApplication?.bundleIdentifier &&
            ProcessInfo.processInfo.systemUptime - $0.time < 10
        } ?? false
        let interrupted = voice.observing
        let dispatched = voice.dispatchedPhase
        let changedScope = !testing && lastScope != inScope
        // System Settings can update a previously denied grant after the
        // initial watch has expired. Re-check on return, never prompt here.
        if !changedScope && active && !suspended && (enabled || testing) {
            let allowed = USBReceiver.hasPermission && (testing || AXIsProcessTrusted())
            if (waitingForAccess && allowed) || (listening && !allowed) {
                configure()
                return
            }
        }
        if changedScope { configure() } else { reset() }
        if opened {
            transient = .check
            show(tr("选好输入框后再按", "Focus editor, try again"))
        } else if interrupted {
            if let dispatched { finishFeedback(.feedback(dispatched)) }
            else {
                transient = .check
                show(tr("应用切换，请检查原窗口", "Check original window"))
            }
        }
        if !changedScope { syncKeyboard() }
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

    @objc func panelSettings() {
        menuApp = NSWorkspace.shared.frontmostApplication
        settings()
    }

    private func beginMenu() {
        menuApp = NSWorkspace.shared.frontmostApplication
        menuOpen = true
        allowNavigation = !voice.observing && !router.recalling
        reset()
    }

    func menuWillOpen(_ menu: NSMenu) {
        if !menuOpen { beginMenu() }
    }

    func menuDidClose(_ menu: NSMenu) { menuOpen = false }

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
        floating?.render(state, status: detail, seconds: seconds, canSubmit: sessionTrigger == .panel && auto && !trial,
                         manualReason: auto ? voice.manualReason : nil, source: sessionTrigger, phase: stopPhase, app: voice.sessionApp, countdown: voice.review, targetName: fixedName, delivery: delivery)
    }

    @objc func panelAction() {
        guard active, !suspended else { return }
        if let click = NSApp.currentEvent, click.type == .leftMouseUp, click.clickCount > 1 { return }
        if voice.review != nil { press(.panel); return }
        switch panelState {
        case .excluded:
            menuApp = NSWorkspace.shared.frontmostApplication
            settings()
        case .unconfirmed: reset(); show(tr("请检查原窗口", "Check original app"))
        case .off: press(.panel)
        case .blocked: checkAccess()
        case .waiting: test()
        case .testing: test()
        case .recording: finishPanel(submit: false)
        case .check: reset()
        case .requested where stopPhase != nil:
            if !voice.observing { reset() }
        case .ready, .requested:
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
        if voice.stopping {
            transient = .requested
            show(result.message)
            watchStop()
            return
        }
        reset()
        transient = result.accepted ? .requested : .check
        show(result.message)
        feedback = Timer.scheduledTimer(withTimeInterval: 1.6, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                if self?.transient == .requested { self?.reset() }
            }
        }
    }

    private func openMenu(atPointer: Bool = false) {
        guard !menuOpen, let button = item.button else { return }
        beginMenu()
        button.highlight(true)
        defer { button.highlight(false); menuOpen = false }
        if atPointer || button.window?.screen == nil {
            menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        } else if let window = button.window, let screen = window.screen {
            // Keep the header below the visible menu bar, including on notched displays.
            let box = screen.visibleFrame
            let x = max(box.minX + 5, min(window.frame.minX, box.maxX - 300))
            menu.popUp(positioning: nil, at: NSPoint(x: x, y: box.maxY - 6), in: nil)
        } else {
            let edge = button.isFlipped ? button.bounds.maxY + 4 : button.bounds.minY - 4
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: edge), in: button)
        }
    }

    private var needsAX: Bool { active && !testing && !suspended && !AXIsProcessTrusted() }
    private var menuStatus: String {
        needsAX ? tr("需要辅助功能 · 点下方去授权", "Accessibility required · Allow below") : status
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
        button?.toolTip = "MicRelay · " + menuStatus + tr("\n⌥ 点按启停  ·  ⇧ 点按测试", "\n⌥ Click to toggle  ·  ⇧ Click to test")
        button?.setAccessibilityLabel("MicRelay，" + menuStatus)
        let countdown = voice.review.map { review -> String in
            let left = Int(max(0, ceil(review.deadline - ProcessInfo.processInfo.systemUptime)))
            return (review.delivery == .confirm ? " ? " : " ") + "\(left)s"
        }
        let expanded = testing || countdown != nil
        item.length = expanded ? NSStatusItem.variableLength : NSStatusItem.squareLength
        button?.imagePosition = expanded ? .imageLeading : .imageOnly
        button?.title = testing ? " \(taps)" : (countdown ?? "")
    }

    @objc func reset() {
        if voice.review != nil { status = tr("已取消提交，保留文字", "Cancelled · Draft kept") }
        router.cancel()
        launching = nil
        feedback?.invalidate()
        if !testing { item.button?.image = MicMark.menuIcon }
        clock = SessionClock()
        seconds = 0
        sessionTrigger = nil
        stopPhase = nil
        voice.reset()
        fn.reset()
        sessionWatch?.invalidate()
        sessionWatch = nil
        transient = nil
        refreshPanel()
    }

    private func watchStop() {
        stopPhase = .stopping
        refreshPanel()
        sessionWatch?.invalidate()
        sessionWatch = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, self.voice.stopping else { timer.invalidate(); return }
                guard self.active, !self.suspended, !self.testing, !self.menuOpen, NSApp.modalWindow == nil,
                      self.sessionTrigger != .receiver || USBReceiver.hasPermission else {
                    self.reset()
                    return
                }
                guard let result = self.voice.checkStop(auto: self.auto && !self.trial, mode: self.busyMode, delivery: self.delivery) else {
                    if let review = self.voice.review {
                        let message = review.display(now: ProcessInfo.processInfo.systemUptime, source: self.sessionTrigger)
                        let next = message.title + " · " + message.hint
                        if self.status != next { self.show(next) }
                    } else if self.voice.awaitingReceipt && self.stopPhase != .checking {
                        self.stopPhase = .checking
                        self.show(StopPhase.checking.detail)
                    }
                    return
                }
                self.reset()
                self.finishFeedback(result)
            }
        }
    }

    private func finishFeedback(_ result: TriggerResult) {
        stopPhase = result.phase
        transient = result.accepted ? .requested : .check
        show(result.message)
        guard result.accepted else { return }
        feedback = Timer.scheduledTimer(withTimeInterval: 2.4, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                if self?.transient == .requested { self?.reset() }
            }
        }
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
                    self.transient = .check
                    self.show(self.auto && !self.trial ? tr("焦点已变，已取消提交", "Focus changed · No submit")
                        : tr("焦点已变，请检查波形", "Check recording in app"))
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
                case .ended:
                    // A disappearing toolbar can also mean lost tracking.
                    self.reset()
                    self.transient = .check
                    self.show(tr("跟踪结束，请检查原窗口", "Check original window"))
                case .unavailable, .expired:
                    self.reset()
                    self.transient = .unconfirmed
                    self.show(age >= 300 ? tr("超时，请手动确认", "Timeout · Check app")
                        : tr("请在原窗口确认听写状态", "Check the original app"))
                    self.item.button?.image = NSImage(systemSymbolName: "exclamationmark.circle", accessibilityDescription: self.status)
                }
            }
        }
    }
    func applicationWillTerminate(_ notification: Notification) { shortcut.stop(); fn.stop(); receiver.stop() }
    func show(_ text: String) {
        feedback?.invalidate()
        status = text
        updateIcon()
        menu.item(withTag: 101)?.title = menuStatus
        headerStatus?.stringValue = menuStatus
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
            if source == .shortcut && shortcut.current != triggerShortcut(front: app.bundleIdentifier) {
                syncKeyboard()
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
                openAccessibility()
                return
            }
            if let launching, now - launching.time < 10 { return }
            if router.recalling { rejectTarget(tr("已取消切换后的听写", "Start cancelled")); return }
            if voice.stopping {
                guard !voice.awaitingReceipt else { return }
                if let review = voice.review, source == sessionTrigger, review.delivery == .confirm,
                   voice.confirmReview(source: source) { return }
                rejectTarget(tr("已取消提交，请核对", "Cancelled · Check app"))
                return
            }
            if let sessionTrigger, sessionTrigger != source {
                reset()
                transient = .check
                show(tr("触发方式变化，手动结束", "Finish manually"))
                return
            }

            dispatch(source, from: app)
        }
    }

    private func rejectTarget(_ message: String) {
        reset()
        transient = .check
        show(message)
    }

    private func dispatch(_ source: Trigger, from app: NSRunningApplication) {
        let id = fixedID ?? app.bundleIdentifier
        let candidates = fixedID.map { NSRunningApplication.runningApplications(withBundleIdentifier: $0) } ?? []
        let lock = needsLock ? windowLock : nil
        let decision = TargetDecision.resolve(fixed: fixedID, front: app.bundleIdentifier,
            enabled: route(for: id) != .disabled, running: candidates.count, pinned: needsLock,
            pinValid: lock?.app.bundleIdentifier == id && lock?.valid == true, session: voice.observing)
        switch decision {
        case .unavailable:
            if needsLock {
                if !inScope { configure() }
                rejectTarget(tr("请重新锁定窗口", "Re-lock the window"))
            }
            else { rejectTarget(tr("请检查应用规则", "Check app rules")) }
        case .selectWindow:
            rejectTarget(tr("请先选择目标窗口", "Select target window"))
        case .launch:
            guard let id else { return }
            rejectTarget(tr("打开后选输入框再按", "Focus editor, try again"))
            let stamp = ProcessInfo.processInfo.systemUptime
            launching = (id, stamp)
            TargetRouter.launch(id) { [weak self] in
                guard let self, self.fixedID == id, self.launching?.time == stamp, !self.voice.observing else { return }
                self.rejectTarget(tr("未能打开目标应用", "Cannot open target"))
            }
        case .current, .activate:
            if decision == .current && (lock == nil || lock?.matches(Focus.current()) == true) {
                perform(source, app: app, recalled: false, focus: nil)
                return
            }
            guard !voice.observing, let target = lock?.app ?? candidates.first else {
                rejectTarget(tr("请检查原窗口", "Check original window"))
                return
            }
            transient = .requested
            show(tr("正在切换到目标应用", "Switching apps"))
            router.recall(target, lock: lock) { [weak self] focus in
                guard let self, self.active, !self.suspended, !self.testing, !self.menuOpen, NSApp.modalWindow == nil,
                      self.fixedID == id, !self.voice.observing else { return }
                guard let focus, self.route(for: id).native != nil,
                      source != .receiver || (self.listening && USBReceiver.hasPermission && self.receiver.connected) else {
                    self.rejectTarget(tr("选择输入框后再按", "Focus editor, try again"))
                    return
                }
                self.perform(source, app: target, recalled: true, focus: focus)
            }
        }
    }

    private func perform(_ source: Trigger, app: NSRunningApplication, recalled: Bool, focus: Focus?) {
        let route = route(for: app.bundleIdentifier)
        let expected = focus ?? (needsLock ? Focus.current() : nil)
        guard route != .disabled, NSWorkspace.shared.frontmostApplication == app,
              fixedID == nil || fixedID == app.bundleIdentifier,
              !needsLock || windowLock?.matches(expected) == true else {
            rejectTarget(tr("目标已变，请重试", "Target changed"))
            return
        }
        stopPhase = nil
        let result = voice.trigger(target: app.processIdentifier, route: route,
                                   autoSend: auto && !trial && route.native?.canSubmit == true,
                                   source: source, expected: expected, startOnly: recalled || (trial && !voice.observing),
                                   viaButton: rule(for: app.bundleIdentifier) == .nativeButton)
        sessionTrigger = voice.observing ? source : nil
        clock = SessionClock()
        seconds = 0
        transient = result.accepted ? .requested : .check
        show(result.message)
        if voice.stopping { watchStop(); return }
        watchSession()
        // Indicate receipt in the status bar without activating a window.
        item.button?.image = NSImage(systemSymbolName: result.accepted ? "checkmark.circle" : "exclamationmark.circle", accessibilityDescription: result.message)
        feedback = Timer.scheduledTimer(withTimeInterval: 1.4, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.item.button?.image = MicMark.menuIcon
                if self?.transient == .requested && self?.voice.observing == false {
                    self?.transient = nil
                    self?.refreshPanel()
                }
            }
        }
    }

    func configure(request: Bool = false) {
        lastScope = inScope
        syncKeyboard()
        permissionWatch?.invalidate()
        permissionWatch = nil
        receiver.stop()
        waitingForAccess = false
        listening = false
        reset()
        guard active else { show(tr("语音控制已暂停", "Voice control paused")); return }
        guard !suspended else { show(tr("已暂停 · 等待唤醒", "Paused until wake")); return }
        guard lastScope || testing else {
            if needsLock && windowLock?.valid != true { show(tr("请重新锁定窗口", "Re-lock window")); return }
            show(tr("就绪 · 此应用未启用", "Ready · App not enabled"))
            return
        }
        guard enabled || testing else {
            if effectiveShortcut != nil && shortcut.current == nil && !suspended {
                show(tr("快捷键冲突，请重新设置", "Shortcut unavailable"))
            } else {
                show(tr("就绪", "Ready"))
            }
            return
        }
        guard USBReceiver.hasPermission else {
            waitingForAccess = true
            show(tr("DJI 未接管 · 需允许输入监控", "DJI needs Input Monitoring"))
            if request {
                openInput()
            }
            return
        }
        if !testing && !AXIsProcessTrusted() {
            waitingForAccess = true
            show(tr("等待辅助功能权限 · 授权后重新检查", "Allow Accessibility, then retry"))
            if request {
                openAccessibility()
            }
            return
        }
        guard let profile = ReceiverProfile.configured(defaults) else {
            show(tr("请重新选择接收器", "Select a receiver"))
            return
        }
        listening = receiver.start(profile: profile)
        updateIcon()
        refreshPanel()
    }

    // Only poll while the user is granting a permission, for at most two minutes.
    func watchPermission(input: Bool) {
        let end = ProcessInfo.processInfo.systemUptime + 120
        permissionWatch?.invalidate()
        let watch = Timer(timeInterval: 1, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, ProcessInfo.processInfo.systemUptime < end else { timer.invalidate(); return }
                if input ? USBReceiver.hasPermission : AXIsProcessTrusted() {
                    // Granting DJI access must not interrupt an active Fn session.
                    guard !self.voice.observing else { return }
                    self.configure(request: input && self.enabled && !self.testing)
                }
            }
        }
        permissionWatch = watch
        RunLoop.main.add(watch, forMode: .common)
        RunLoop.main.add(watch, forMode: .modalPanel)
    }

    private var statusColor: NSColor {
        if case .recording = transient { return .systemRed }
        if transient == .check || transient == .unconfirmed { return .systemOrange }
        if !active || suspended { return .systemGray }
        if needsAX { return .systemOrange }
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
        row.title = menuStatus
        let line = NSTextField(labelWithString: menuStatus)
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

    private let quickActions = QuickActions()
    private var allowNavigation = true
    var allowsQuickActions: Bool {
        active && !suspended && !testing && !voice.observing && !router.recalling && NSApp.modalWindow == nil
    }

    private var menuWindow: WindowLock?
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
        menu.addItem(header(model: !active ? "" : (enabled || testing ? model : (shortcut.current?.title ?? "macOS"))))
        menu.addItem(.separator())
        add(tr("启用语音控制", "Enable voice control"), "power", #selector(toggleMaster), active)
        add(tr("显示悬浮按钮", "Show floating button"), "rectangle.on.rectangle", #selector(togglePanel), panelShown)
        menu.addItem(.separator())
        if !AXIsProcessTrusted() && !testing {
            add(tr("授权辅助功能…", "Allow Accessibility…"), "hand.raised", #selector(openAccessibility))
        }
        if (enabled || testing) && !USBReceiver.hasPermission {
            add(tr("授权输入监控…", "Allow Input Monitoring…"), "keyboard", #selector(openInput))
        }
        if (enabled || testing || fnEnabled) && (!AXIsProcessTrusted() || ((enabled || testing) && !USBReceiver.hasPermission)) {
            add(tr("在访达中定位本应用", "Reveal MicRelay in Finder"), "folder", #selector(revealApp))
        }
        quickActions.populate(menu, owner: self, allowNavigation: allowNavigation)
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

    @objc func checkAccess() {
        guard active else { return }
        let needsInput = (enabled || testing) && !USBReceiver.hasPermission
        if needsInput { openInput() }
        else if !testing && !AXIsProcessTrusted() { openAccessibility() }
        else { configure() }
    }

    @objc func settings() {
        guard NSApp.modalWindow == nil else { return }
        reset()
        let panel = Preferences(owner: self, app: menuApp)
        if testing { panel.showAdvanced(true) }
        else if needsLock && windowLock?.valid != true {
            panel.pages.selectedSegment = 2
            panel.switchPage()
        }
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
            openAccessibility()
        }
        return false
    }

    @objc func revealApp() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    @objc func openAccessibility() { privacy(input: false) }
    @objc func openInput() { privacy(input: true) }

    private func privacy(input: Bool) {
        if let panel = NSApp.modalWindow as? Preferences {
            menuApp = nil
            panel.finish()
        }
        let granted = input ? USBReceiver.hasPermission : AXIsProcessTrusted()
        if !granted {
            // Register the requesting app once per run. A denied prompt may never reappear.
            if input && !requestedInput {
                requestedInput = true
                USBReceiver.requestPermission()
            } else if !input && !requestedAX {
                requestedAX = true
                _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
            }
            watchPermission(input: input)
        }
        let pane = input ? "Privacy_ListenEvent" : "Privacy_Accessibility"
        DispatchQueue.main.async {
            for host in ["com.apple.preference.security", "com.apple.settings.PrivacySecurity.extension"] {
                if let url = URL(string: "x-apple.systempreferences:" + host + "?" + pane),
                   NSWorkspace.shared.open(url) { return }
            }
            let alert = NSAlert()
            alert.messageText = tr("请打开系统设置 → 隐私与安全", "Open System Settings → Privacy & Security")
            alert.informativeText = input ? tr("输入监控 → MicRelay", "Input Monitoring → MicRelay")
                : tr("系统与 App 保护覆盖（辅助功能）→ MicRelay", "Accessibility → MicRelay")
            alert.runModal()
        }
    }
    private var requestedAX = false
    private var requestedInput = false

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
    func updatePanelOpacity() { floating?.applyAppearance() }
    func updatePanelMode() { floating?.updateMode() }
    func useScoped() { defaults.set(false, forKey: "allApps"); defaults.set(false, forKey: "systemOnly"); configure() }
    @objc func useAuto() { defaults.set(true, forKey: "allApps"); defaults.set(false, forKey: "systemOnly"); configure() }
    @objc func useSystem() { defaults.set(true, forKey: "systemOnly"); configure() }
    func changeDevice(_ profile: ReceiverProfile) {
        guard ReceiverProfile.supported.contains(profile), ReceiverProfile.configured(defaults) != profile else { return }
        defaults.set(profile.id, forKey: "receiverProfile")
        defaults.set(profile == .experimental, forKey: "legacy")
        configure()
    }
    @objc func test() {
        guard active else { return }
        if !testing && !USBReceiver.hasPermission {
            openInput()
            return
        }
        testing.toggle()
        taps = 0
        configure(request: true)
    }
    @objc func submit() {
        if !auto {
            let alert = NSAlert()
            alert.messageText = tr("允许 MicRelay 提交 Codex 对话？", "Allow submission in Codex?")
            alert.informativeText = tr("提交时机可在“操作”页设置。开始前仅在输入框长度为 1 时，本机检查这一字符是否为换行符，不保存。已有草稿只停止。再按时先用 Esc 停止，确认停止后，普通发送向原 Codex 进程发一次回车。听写期间添加的内容也可能一并提交。", "Choose timing in Actions. If the composer reports one character, it is checked locally for a line break and never saved. Drafts require manual sending. The second tap requests Escape and checks that dictation stopped before sending one Return to Codex for normal Send. Content added during dictation may also be sent.")
            alert.addButton(withTitle: tr("取消", "Cancel"))
            alert.addButton(withTitle: tr("允许并记住", "Allow and remember"))
            guard alert.runModal() == .alertSecondButtonReturn else { return }
        }
        defaults.set(delivery.rawValue, forKey: "delivery")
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
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        let channel = version.hasPrefix("0.") ? " Beta" : ""
        alert.messageText = "MicRelay " + version + channel + " · Build " + build
        alert.informativeText = tr("""
        点击悬浮麦克风切换听写，拖动即可移动。悬停显示设置，右键打开菜单。拖到屏幕左右边缘可隐藏。方块只停止，纸飞机尝试提交。取消“启用语音控制”会暂停全部触发方式。

        点按菜单栏图标打开菜单。按住 Option 点按可启停，按住 Shift 点按可开始或结束按键测试。

        自定义快捷键与双击 Fn 都无需 DJI。双击 Fn 默认关闭。只有系统释放该手势并单独启用后，双击才相当于短按一次。

        听写需要辅助功能。使用 DJI 按键还需输入监控。测试模式只计数。

        在当前对话中短按一下就松开，说完再短按一下。不要按住，长按可能触发硬件配对。Codex 优先用 ⌘⇧D 开始听写，在高级设置中可为 Antigravity 启用原生听写，停止后请手动发送。未配置的应用默认不触发。

        在“操作”页固定应用、锁定窗口或选择提交时机。倒计时中再按可取消。使用“仅测试启停”先验证录音。退出前请在原应用结束听写。
        """, """
        Tap the transmitter once to start and again to finish. Holding it may start hardware pairing.

        Dictation needs Accessibility. DJI buttons also need Input Monitoring. Test mode only counts taps.

        Option-click the icon to toggle control. Shift-click to test. Hover for settings, right-click for the menu, or drag to either side to tuck it away. The square stops without sending. The paper plane requests submission. Disable voice control to pause all triggers.

        Codex prefers ⌘⇧D to start dictation. Enable native Antigravity dictation in Advanced and send manually. Other apps are off by default. A custom shortcut, the floating button and optional double Fn work without DJI. Use Actions to fix a target, lock a window, select timing or test without sending. During a countdown press again to cancel. Finish dictation in the original app before quitting.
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
    let agKeys = DictationKey.antigravityEvents()!
    precondition(agKeys.map(\.type) == [.keyDown, .keyUp])
    precondition(agKeys.allSatisfy { $0.flags == .maskControl && $0.getIntegerValueField(.keyboardEventKeycode) == 46 })
    let submitEvents = DictationKey.sendEvents()!
    precondition(submitEvents.map(\.type) == [.keyDown, .keyUp])
    precondition(submitEvents.allSatisfy { $0.flags.isEmpty && $0.getIntegerValueField(.keyboardEventKeycode) == 36 })
    let steering = DictationKey.sendEvents(steering: true)!
    precondition(steering.map(\.type) == [.keyDown, .keyUp])
    precondition(steering.allSatisfy { $0.flags == .maskCommand && $0.getIntegerValueField(.keyboardEventKeycode) == 36 })
    let esc = DictationKey.events(escape: true)!
    precondition(esc.map(\.type) == [.keyDown, .keyUp])
    precondition(esc.allSatisfy { $0.flags.isEmpty && $0.getIntegerValueField(.keyboardEventKeycode) == 53 })
    let keys = DictationKey.events()!
    precondition(keys.map(\.type) == [.keyDown, .keyUp])
    precondition(keys.allSatisfy { $0.flags == [.maskCommand, .maskShift] && $0.getIntegerValueField(.keyboardEventKeycode) == 2 })
    print("Codex shortcut events verified without dispatch. Default binding:", CodexBinding.usesDefault)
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
    precondition(!settings.busy.isEnabled && first.busyMode == .manual)
    testQuickActions()
    precondition(settings.submit.isEnabled && settings.submit.state == .off)
    precondition(settings.fn.state == .off && settings.rule.isEnabled == false)
    for app in NativeApp.presets {
        let index = settings.application.itemArray.firstIndex { ($0.representedObject as? String) == app.rawValue }!
        settings.application.selectItem(at: index)
        settings.changeApplication()
        precondition(settings.rule.isEnabled && settings.rule.indexOfSelectedItem == 0)
        if app == .antigravity {
            precondition(first.route(for: app.rawValue) == .disabled)
            settings.rule.selectItem(at: settings.rule.numberOfItems - 1)
            settings.changeRule()
            precondition(first.route(for: app.rawValue) == .antigravity)
            precondition(first.route(for: NativeApp.codex.rawValue) == .codex)
            precondition(first.route(for: "unknown") == .disabled)
            settings.rule.selectItem(at: 0)
            settings.changeRule()
            precondition(first.route(for: app.rawValue) == .disabled)
        }
    }
    let otherID = "org.example.Writer"
    let otherProfile = NativeApp.buttons(for: otherID)!
    let initialItems = settings.application.numberOfItems
    precondition(!settings.selectApp("com.apple.Terminal", name: "Terminal"))
    precondition(!settings.selectApp("io.github.roanpy.MicRelay", name: "Self"))
    precondition(settings.selectApp(otherID, name: "Writer"))
    precondition(settings.selectApp(otherID, name: "Writer renamed"))
    settings.changeApplication()
    precondition(settings.application.numberOfItems == initialItems + 1)
    precondition(first.configuredIDs.isEmpty && first.route(for: otherID) == .disabled)
    settings.rule.selectItem(at: 1)
    settings.changeRule()
    precondition(first.route(for: otherID) == .system)
    settings.rule.selectItem(at: settings.rule.numberOfItems - 1)
    settings.changeRule()
    precondition(first.route(for: otherID) == .controls(otherProfile))
    let restored = Controller(defaults: UserDefaults(suiteName: suite)!)
    let restoredSettings = Preferences(owner: restored, app: nil)
    let restoredItem = restoredSettings.application.itemArray.first { ($0.representedObject as? String) == otherID }!
    restoredSettings.application.select(restoredItem)
    restoredSettings.changeApplication()
    precondition(restoredSettings.rule.titleOfSelectedItem == AppRule.buttons.title)
    precondition(restored.route(for: otherID) == otherProfile.route && restored.route(for: otherID + ".Helper") == .disabled)
    precondition(restored.route(for: "com.apple.Terminal") == .disabled)
    restoredSettings.removeRule()
    precondition(restored.configuredIDs.isEmpty && restored.route(for: otherID) == .disabled)
    precondition(restoredSettings.application.numberOfItems == initialItems)
    precondition(restored.route(for: NativeApp.codex.rawValue) == .codex)
    precondition(restored.route(for: NativeApp.antigravity.rawValue) == .disabled)
    prefs.set([otherID: "antigravity", "bad": 1], forKey: "appRules")
    precondition(first.rule(for: otherID) == .disabled && first.rule(for: "bad") == .disabled)
    prefs.removeObject(forKey: "appRules")
    if let folder = ProcessInfo.processInfo.environment["MICRELAY_RULE_PREVIEW"] {
        settings.showAdvanced(true)
        settings.rule.selectItem(at: 1)
        settings.changeRule()
        settings.exportRulesPreview(directory: folder)
        prefs.set(true, forKey: "submit")
        prefs.set("five", forKey: "delivery")
        prefs.set(NativeApp.codex.rawValue, forKey: "fixedApp")
        settings.pages.selectedSegment = 2
        settings.switchPage()
        settings.exportRulesPreview(directory: folder, actionsPage: true)
        for key in ["submit", "delivery", "fixedApp"] { prefs.removeObject(forKey: key) }
        settings.removeRule()
        settings.showAdvanced(false)
    }
    settings.application.selectItem(at: 0)
    settings.changeApplication()
    precondition(first.menu.items.filter { $0.action != nil }.count == (AXIsProcessTrusted() ? 4 : 5))
    precondition(first.menu.item(withTitle: tr("设置…", "Settings…")) != nil)
    precondition(first.menu.items.allSatisfy { $0.submenu == nil })
    precondition(first.menu.items.filter { $0.action != nil }.allSatisfy { $0.image != nil })
    precondition(first.menu.item(withTag: 101)?.title == (AXIsProcessTrusted() ? first.status : tr("需要辅助功能 · 点下方去授权", "Accessibility required · Allow below")))
    precondition(first.menu.item(withTitle: tr("启用语音控制", "Enable voice control"))?.state == .on)
    precondition(first.item.button?.image?.isTemplate == true)
    precondition(!MicMark.appIcon.isTemplate)
    precondition(first.statusDot.superview === first.item.button)
    precondition(first.statusDot.hitTest(.zero) == nil)
    precondition(first.statusDot.color == (AXIsProcessTrusted() ? .systemGreen : .systemOrange))
    precondition(first.menu.item(withTag: 101)?.view?.subviews.count == 4)
    precondition(first.menu.items.filter { $0.badge != nil }.count == 1)
    precondition(first.menu.items.allSatisfy { $0.keyEquivalent.isEmpty })
    first.testing = true
    first.menuNeedsUpdate(first.menu)
    precondition(first.menu.item(withTitle: tr("结束测试", "End test")) == nil)
    precondition(first.menu.items.filter { $0.action != nil }.count == (USBReceiver.hasPermission ? 4 : 5) + ((!AXIsProcessTrusted() || !USBReceiver.hasPermission) ? 1 : 0))
    first.testing = false
    let panel = FloatingPanel(owner: first)
    precondition(!panel.canBecomeKey && !panel.canBecomeMain)
    precondition(panel.styleMask.contains(.nonactivatingPanel) && panel.level == .floating)
    precondition(first.panelShown && first.menu.item(withTitle: tr("显示悬浮按钮", "Show floating button"))?.state == .on)
    first.togglePanel()
    precondition(!first.panelShown && !first.enabled && !first.auto)
    precondition(panel.compact && panel.frame.width == 44)
    precondition(panel.contentView?.menu === first.menu)
    precondition(first.menu.items.last?.action == #selector(Controller.quit))
    precondition(settings.diagnose.action == #selector(Controller.openAccessibility))
    precondition(settings.inputAccess.action == #selector(Controller.openInput))
    if let box = NSScreen.main?.visibleFrame {
        for x in [box.minX, box.maxX - 44] {
            panel.setFrameOrigin(NSPoint(x: x, y: box.midY))
            panel.collapseIfIdle(pointerInside: false)
            precondition(panel.tucked && panel.frame.width == 14 && box.contains(panel.frame))
            panel.render(.recording(false), status: "")
            precondition(!panel.tucked && !panel.compact)
            panel.render(.off, status: "")
            panel.setFrameOrigin(NSPoint(x: box.midX, y: box.midY))
            panel.collapseIfIdle(pointerInside: false)
            precondition(panel.compact && !panel.tucked)
        }
    }
    precondition(panel.contentView!.subviews.compactMap { $0 as? PanelButton }.filter { !$0.isHidden }.count == 1)
    panel.render(.requested, status: "Test")
    precondition(!panel.compact && panel.frame.width == 230)
    precondition(settings.pages.selectedSegment == 0 && settings.rule.isHiddenOrHasHiddenAncestor)
    settings.showAdvanced(true)
    precondition(!settings.rule.isHiddenOrHasHiddenAncestor && settings.dji.isHiddenOrHasHiddenAncestor)
    precondition(settings.pages.segmentCount == 3)
    settings.pages.selectedSegment = 2
    settings.switchPage()
    precondition(settings.rule.isHiddenOrHasHiddenAncestor && !settings.targetPicker.isHiddenOrHasHiddenAncestor)
    precondition(!settings.timing.isEnabled && !settings.pin.isEnabled && !first.trial && first.delivery == .confirm)
    settings.targetPicker.selectItem(at: 1)
    settings.changeTarget()
    precondition(first.fixedID == NativeApp.codex.rawValue && !first.needsLock)
    let restoredTarget = Controller(defaults: prefs)
    precondition(restoredTarget.fixedID == NativeApp.codex.rawValue)
    restoredTarget.chooseTarget("com.apple.Terminal")
    precondition(restoredTarget.fixedID == NativeApp.codex.rawValue)
    prefs.set(true, forKey: "lockWindow")
    precondition(!restoredTarget.inScope)
    settings.refresh()
    precondition(settings.pin.isEnabled)
    settings.changePin()
    precondition(!first.needsLock && first.fixedID == NativeApp.codex.rawValue)
    settings.targetPicker.selectItem(at: 0)
    settings.changeTarget()
    precondition(first.fixedID == nil)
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
    let small = NSSize(width: 44, height: 44)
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
    panel.render(.unconfirmed,status:"Test")
    panel.collapseIfIdle(pointerInside:false)
    precondition(!panel.compact && !panel.tucked)
    panel.render(.check,status:"Check")
    panel.collapseIfIdle(pointerInside:false)
    precondition(!panel.compact && !panel.tucked && texts.contains { $0.stringValue == "Check" })
    let originalAppearance = panel.appearance
    precondition(FloatingPanel.opacity(prefs, reduceTransparency: false) == 0.88)
    for v in [70, 88, 100] {
        settings.opacity.integerValue = v
        settings.changeOpacity()
        settings.refresh()
        precondition(settings.opacity.integerValue == v)
        panel.applyAppearance()
        let expected = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? 1 : CGFloat(v) / 100
        precondition(abs(panel.contentView!.layer!.backgroundColor!.alpha - expected) < 0.001)
        precondition(panel.alphaValue == 1 && FloatingPanel.opacity(prefs, reduceTransparency: true) == 1)
    }
    let oldSubmit = prefs.object(forKey: "submit")
    panel.appearance = NSAppearance(named: .aqua)
    let light = panel.contentView!.layer!.backgroundColor!
    precondition(light.alpha == 1)
    panel.appearance = NSAppearance(named: .darkAqua)
    let dark = panel.contentView!.layer!.backgroundColor!
    precondition(dark != light && dark.alpha == 1)
    for enabled in [true,false] {
        prefs.set(enabled, forKey: "submit")
        for mode in [PanelState.check, .recording(enabled), .requested, .blocked] {
            panel.render(mode,status:"Test",canSubmit:enabled)
            precondition(panel.contentView!.layer!.backgroundColor == dark)
            panel.appearance = NSAppearance(named: .aqua)
            precondition(panel.contentView!.layer!.backgroundColor == light)
            panel.appearance = NSAppearance(named: .darkAqua)
        }
    }
    prefs.removeObject(forKey: "panelOpacity")
    prefs.set(oldSubmit, forKey: "submit")
    panel.appearance = originalAppearance
    panel.render(.testing(1),status:"Test")
    panel.collapseIfIdle(pointerInside:false)
    precondition(!panel.compact)
    if let box = NSScreen.main?.visibleFrame {
        for x in [box.minX, box.midX - 29, box.midX, box.maxX - 44] {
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
    precondition(secondSettings.busy.isEnabled)
    precondition(next.delivery == .immediate && secondSettings.timing.isEnabled)
    next.setRule(.nativeButton, for: NativeApp.codex.rawValue)
    secondSettings.refresh()
    precondition(!next.codexCanSubmit && !secondSettings.submit.isEnabled && !secondSettings.timing.isEnabled)
    next.setRule(.inherit, for: NativeApp.codex.rawValue)
    secondSettings.refresh()
    precondition(next.codexCanSubmit && next.auto && secondSettings.timing.isEnabled)
    for (index, timing) in Delivery.allCases.enumerated() {
        secondSettings.timing.selectItem(at: index)
        secondSettings.changeTiming()
        precondition(next.delivery == timing && first.delivery == timing)
    }
    secondSettings.trial.state = .on
    secondSettings.changeTrial()
    precondition(next.trial && !secondSettings.timing.isEnabled && next.auto && !first.trial)
    secondSettings.trial.state = .off
    secondSettings.changeTrial()
    precondition(!next.trial && secondSettings.timing.isEnabled)
    for timing in [Delivery.confirm, .five, .ten] {
        for trigger in [Trigger.receiver, .fn, .shortcut, .panel] {
            let gate = ReviewGate(delivery: timing, count: 8, action: .send, now: ProcessInfo.processInfo.systemUptime)
            panel.render(.requested, status: "", source: trigger, phase: .stopping, countdown: gate)
            precondition(!panel.compact && !panel.tucked)
            precondition(texts.contains { $0.stringValue == gate.display(now: ProcessInfo.processInfo.systemUptime, source: trigger).hint })
        }
    }
    for choice in [BusyMode.queue, .steer, .manual] {
        secondSettings.busy.selectItem(at: choice.rawValue)
        secondSettings.changeBusy()
        precondition(next.busyMode == choice)
    }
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
    secondSettings.route.selectItem(at: 2)
    secondSettings.changeRoute()
    precondition(next.scoped && first.scoped && next.route(for: "com.openai.codex") == .codex)
    precondition(next.route(for: "example.test") == .disabled)
    next.setRule(.system, for: "example.test")
    precondition(first.route(for: "example.test") == .system)
    next.setRule(.inherit, for: "example.test")
    precondition(first.route(for: "example.test") == .disabled)
    next.sleepNow()
    precondition(next.suspended && !next.listening && !next.testing)
    next.wake()
    // Wait for the scheduled wake callback, not one run-loop iteration.
    // On a busy desktop the main queue can still be pending after 1 s.
    let wakeDeadline = ProcessInfo.processInfo.systemUptime + 5
    while next.suspended && ProcessInfo.processInfo.systemUptime < wakeDeadline {
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }
    precondition(!next.suspended && !next.listening && next.status.hasPrefix(tr("就绪", "Ready")))
    precondition(!TriggerResult.rejected("OK").accepted && TriggerResult.requested("OK").accepted)
    precondition(next.voice.trigger(target: getpid(), route: .disabled, autoSend: true).accepted == false)
    precondition(!next.voice.observing)
    precondition(secondSettings.help.action == #selector(Controller.help))
    precondition(secondSettings.fn.action == #selector(Preferences.changeFn))
    precondition(next.menu.items.filter { !$0.isSeparatorItem }.allSatisfy { !$0.title.isEmpty })
    for source in [Trigger.fn,.receiver] {
        for enabled in [false,true] {
            prefs.set(enabled,forKey:"submit")
            panel.render(.recording(enabled),status:"",seconds:12,source:source)
            let name = source == .fn ? "Fn" : "DJI"
            let verb = enabled ? tr("发送","submit") : tr("停止","stop")
            precondition(texts.contains { $0.stringValue.contains(name) && $0.stringValue.contains(verb) })
            let actions = panel.contentView!.subviews.compactMap { $0 as? PanelButton }.filter { !$0.isHidden }
            precondition(actions.count == 1 && actions[0].action == #selector(Controller.panelAction))
            panel.render(.recording(false),status:"",manualReason:.draft,source:source)
            precondition(texts.contains { $0.stringValue.contains(ManualReason.draft.message) })
        }
    }
    precondition(StopPhase.dispatched(nil) == .uncertain)
    for action in [ComposerAction.send, .steer, .queue] {
        let phase = StopPhase.dispatched(action)
        precondition(phase.detail != StopPhase.returned.detail && phase.symbol != "xmark")
    }
    for phase in StopPhase.allCases {
        let result = TriggerResult.feedback(phase)
        precondition(result.accepted == (phase != .uncertain))
        panel.render(result.accepted ? .requested : .check, status: result.message, phase: phase)
        precondition(texts.contains { $0.stringValue == phase.title })
        precondition(texts.contains { $0.stringValue == phase.detail })
    }
    if let folder = ProcessInfo.processInfo.environment["MICRELAY_PREVIEW"] {
        exportCandidates(panel, prefs: prefs, directory: folder)
    }
    print("Menu, panel, app rules, sleep/wake and preferences passed", Language.chinese ? "zh" : "en")
    #else
    let controller = Controller()
    app.delegate = controller
    withExtendedLifetime(controller) { app.run() }
    #endif
}
