import Cocoa
import ServiceManagement

@MainActor
final class Controller: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        super.init()
    }
    private var lease: InstanceLease?
    private var suspension = Suspension()
    var permissionWatch: Timer?
    var grantHelper: GrantHelper?
    var relaunching = false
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
    var menuApp: NSRunningApplication?
    private let router = TargetRouter()
    var switchingTarget: Bool {
        router.recalling || (launching.map { ProcessInfo.processInfo.systemUptime - $0.time < 10 } ?? false)
    }
    private var launching: (id: String, time: Double)?
    private(set) var windowLock: WindowLock?
    var fixedID: String? { defaults.string(forKey: "fixedApp") }
    var needsLock: Bool { defaults.bool(forKey: "lockWindow") }
    var fixedName: String? {
        guard let id = fixedID else { return nil }
        return AppSuggestion.displayName(id, fallback: id)
    }
    private var codexPolicy: LocalSubmission { .codex(defaults) }
    var delivery: Delivery { codexPolicy.delivery }
    func chooseTarget(_ id: String?, lock: WindowLock? = nil) {
        guard id == nil || route(for: id) != .disabled,
              lock == nil || (id != nil && lock?.app.bundleIdentifier == id && lock?.valid == true) else { return }
        windowLock = lock
        defaults.set(id, forKey: "fixedApp")
        defaults.set(lock != nil, forKey: "lockWindow")
        configure()
    }
    var ruleStore: AppRuleStore { AppRuleStore(defaults: defaults) }
    var configuredIDs: [String] {
        Set((ruleStore.entries ?? [:]).keys).union(appShortcuts.keys).sorted()
    }

    func rule(for id: String?) -> AppRule {
        guard let id else { return .inherit }
        return ruleStore.rule(for: id)
    }

    @discardableResult
    func setRule(_ rule: AppRule, for id: String) -> Error? {
        do { try ruleStore.save(rule, for: id) }
        catch { return error }
        configure()
        return nil
    }

    var scoped: Bool { !systemOnly && !defaults.bool(forKey: "allApps") }
    func profile(for id: String?) -> AppProfile {
        AppProfile(id: id, rule: rule(for: id), systemOnly: systemOnly, scoped: scoped, defaults: defaults)
    }
    func route(for id: String?) -> Route { profile(for: id).route }
    var inScope: Bool {
        guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != getpid() else { return false }
        if let fixedID {
            return route(for: fixedID) != .disabled && (!needsLock || windowLock?.valid == true)
        }
        return route(for: app.bundleIdentifier) != .disabled
    }

    private func panelState(_ access: DisplayAccess) -> PanelState {
        if suspended { return .off }
        if testing {
            guard listening && access.input else { return .blocked }
            switch receiver.link {
            case .ready: return .testing(taps)
            case .waiting: return .waiting
            case .ambiguous: return .multiple
            }
        }
        if let transient { return transient }
        if !inScope { return .excluded }
        return listening && receiver.connected ? .ready : .off
    }

    let shortcut = GlobalShortcut()
    private(set) var sessionTrigger: Trigger?
    var history = RecentActivity()
    var recovery = ReceiverRecovery()
    var receiverRetry: DispatchWorkItem?
    var receiverGeneration = 0
    let inputChanges = InputChanges()
    // Ephemeral Core Audio ID only. No microphone names or audio retained.
    private var sessionInput: UInt32?
    var microphoneMode: MicrophoneMode { MicrophoneMode.read(defaults) }

    func prepareMicrophone(_ mode: MicrophoneMode, source: Trigger, allowed: () -> Bool) async -> String? {
        let preference = PreferredMic.read(defaults)
        let choice = await MicrophoneRouter().prepare(mode, source: source, original: sessionInput,
                                                      preferred: preference) {
            allowed() && PreferredMic.read(self.defaults) == preference
        }
        switch choice {
        case .unchanged: return nil
        case .blocked(let issue): return issue.message
        case .select(let device):
            guard allowed(), !Task.isCancelled, !voice.observing,
                  InputDevice.currentID == device else { return MicIssue.changed.message }
            sessionInput = device
            return nil
        }
    }
    var currentInputHint: String?
    var inputHintUntil: TimeInterval = 0
    private var announcedStart = false
    private(set) var preferences: Preferences?
    private var settingsOrigin: NSRunningApplication?
    var canRelaunch: Bool {
        !relaunching && !testing && !trial && !voice.observing && !runner.busy && !router.recalling &&
            preferences?.capturingShortcut != true && preferences?.attachedSheet == nil
    }

    var settingsBusy: Bool {
        relaunching || preferences?.isKeyWindow == true || preferences?.capturingShortcut == true ||
            preferences?.attachedSheet != nil || NSApp.modalWindow != nil
    }

    let fn = FnShortcut()
    var fnEnabled: Bool { defaults.bool(forKey: "fnPair") }
    let voice = Dictation()
    let runner = TriggerRunner()
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let statusDot = StatusDot()
    let menuPulse = MenuPulse()
    var idleIcon: NSImage { monoMenu ? MicMark.centeredMenuIcon : MicMark.menuIcon }
    var monoMenu: Bool { defaults.bool(forKey: "monoMenu") }

    @objc func toggleMenuStyle() {
        defaults.set(!monoMenu, forKey: "monoMenu")
        refreshPanel()
    }
    let menu = NSMenu()
    var status = tr("就绪", "Ready")
    var testing = false
    var taps = 0
    var listening = false
    var enabled: Bool { defaults.bool(forKey: "enabled") }
    var systemOnly: Bool { defaults.bool(forKey: "systemOnly") }
    var busyMode: BusyMode { codexPolicy.mode }
    var codexCanSubmit: Bool { profile(for: NativeApp.codex.rawValue).submission != nil }
    var trial = false
    func setTrial(_ on: Bool) {
        guard !testing, !runner.busy, !voice.observing, trial != on else { return }
        trial = on
        reset()
        show(on ? tr("听写测试 · 不发送", "Testing · No sending")
                : tr("已结束测试，恢复原设置", "Test ended · Settings restored"))
        preferences?.refresh()
    }

    @objc func endTrial() { setTrial(false) }
    var auto: Bool { codexPolicy.enabled }
    lazy var receiver = USBReceiver(update: { [weak self] message in
        guard let self else { return }
        if self.voice.observing {
            if self.sessionTrigger == .receiver { self.disarmForDeviceChange() }
            return
        }
        guard !self.runner.busy && !self.switchingTarget else { return }
        self.reset()
        self.show(message)
    }, press: { [weak self] in self?.press() })

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        if let index = args.firstIndex(of: "--micrelay-reopen"), args.indices.contains(index + 1),
           let pid = pid_t(args[index + 1]), pid > 0, pid != getpid() {
            // Launch Services can finish terminating the old process before
            // this delegate is called. Reopen the settings page either way.
            let old = NSRunningApplication(processIdentifier: pid)
            awaitExit(old?.bundleURL == Bundle.main.bundleURL ? old : nil,
                      until: ProcessInfo.processInfo.systemUptime + 10)
            return
        }
        startRelay()
    }

    @discardableResult
    func startRelay() -> Bool {
        guard let lease = InstanceLease.acquire() else {
            let alert = NSAlert()
            alert.messageText = tr("未启动第二份 MicRelay", "MicRelay could not start")
            alert.informativeText = tr("请先退出其他副本。若没有副本运行，请检查应用支持目录是否可写。", "Quit any other copy first. If none is open, check access to Application Support.")
            alert.runModal()
            NSApp.terminate(nil)
            return false
        }
        self.lease = lease
        receiver.connectionChanged = { [weak self] link in
            let event: RelayEvent = switch link {
            case .ready: .receiverReady
            case .waiting: .disconnected
            case .ambiguous: .multipleReceivers
            }
            self?.record(event, source: .receiver)
        }
        startInputWatch()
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
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(sessionPaused),
            name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(sessionResumed),
            name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        configure()
        syncPanel()
        if !defaults.bool(forKey: "introduced") {
            defaults.set(true, forKey: "introduced")
            // Show one actionable next step without opening a permission prompt.
            panelSettings()
        }
        return true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openMenu(atPointer: true)
        return true
    }

    private(set) var lastScope = false
    private var waitingForAccess = false

    @objc func appChanged() {
        if let id = NSWorkspace.shared.frontmostApplication?.bundleIdentifier,
           !["com.apple.systempreferences", "com.apple.SystemSettings"].contains(id) {
            dismissGrantHelper()
        }
        if router.expects(NSWorkspace.shared.frontmostApplication) { return }
        let opened = launching.map {
            $0.id == NSWorkspace.shared.frontmostApplication?.bundleIdentifier &&
            ProcessInfo.processInfo.systemUptime - $0.time < 10
        } ?? false
        let interrupted = voice.observing
        let dispatched = voice.dispatchedPhase
        if interrupted && dispatched == nil { record(.interrupted, source: sessionTrigger) }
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

    @objc func sleepNow() { pauseFor(.system) }
    @objc func sessionPaused() { pauseFor(.session) }
    @objc func wake() { resumeAfter(.system) }
    @objc func sessionResumed() { resumeAfter(.session) }

    private func pauseFor(_ reason: Suspension.Reason) {
        guard suspension.pause(reason) else { return }
        stopPermissionWatch()
        dismissGrantHelper()
        wakeTask?.cancel()
        wakeTask = nil
        suspended = true
        configure()
    }

    private func resumeAfter(_ reason: Suspension.Reason) {
        guard suspension.resume(reason), suspended else { return }
        wakeTask?.cancel()
        let task = DispatchWorkItem { [weak self] in
            guard let self, self.suspended else { return }
            self.wakeTask = nil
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
        allowNavigation = !runner.busy && !voice.observing && !router.recalling
        if case .recording = transient, !runner.busy, !switchingTarget,
           sessionTrigger != nil, sessionTrigger != .receiver || USBReceiver.hasPermission,
           voice.preserveStopAfterMenu() {
            fn.reset()
            transient = .recording(false)
            record(.manual(.menu), source: sessionTrigger)
            show(tr("听写中 · 本次仅停止", "Dictating · Stop only"))
        } else {
            reset()
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        if !menuOpen { beginMenu() }
    }

    func menuDidClose(_ menu: NSMenu) {
        menuOpen = false
        fn.reset()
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

    weak var headerStatus: NSTextField?
    private(set) var menuOpen = false
    @objc func togglePanel() {
        defaults.set(panelShown, forKey: "panelHidden")
        syncPanel()
        if active && !suspended && lastScope && !testing && !enabled && transient == nil && !voice.observing {
            showKeyboardStatus()
        } else if !panelShown { refreshPanel() }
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

    private var panelExclusion: PanelExclusion {
        let front = NSWorkspace.shared.frontmostApplication
        return .resolve(front: front?.bundleIdentifier, own: front?.processIdentifier == getpid(),
                        invalidLock: needsLock && windowLock?.valid != true, target: fixedID,
                        rule: rule(for: fixedID ?? front?.bundleIdentifier))
    }

    private func refreshPanel() {
        let access = DisplayAccess()
        let message = menuStatus(access)
        updateIcon(message, access: access)
        if headerStatus?.stringValue != message {
            menu.item(withTag: 101)?.title = message
            headerStatus?.stringValue = message
        }
        guard active && panelShown else { return }
        let state = panelState(access)
        var detail = status
        if state == .blocked {
            if !access.input { detail = tr("请允许输入监控", "Input Monitoring") }
            else if !testing && !access.accessibility { detail = tr("请允许辅助功能", "Allow Accessibility") }
            else { detail = tr("请重新连接接收器", "Reconnect receiver") }
        }
        let inputNotice = ProcessInfo.processInfo.systemUptime < inputHintUntil ? currentInputHint : nil
        floating?.render(state, status: detail, seconds: seconds, canSubmit: sessionTrigger == .panel && auto && !trial,
                         manualReason: auto ? voice.manualReason : nil, source: sessionTrigger, phase: stopPhase, app: voice.sessionApp, countdown: voice.review, targetName: fixedName, delivery: delivery, inputNotice: inputNotice, trial: trial,
                         exclusion: state == .excluded ? panelExclusion : .unconfigured)
    }

    @objc func panelAction() {
        guard active, !suspended, !settingsBusy else { return }
        if let click = NSApp.currentEvent, click.type == .leftMouseUp, click.clickCount > 1 { return }
        if voice.review != nil { press(.panel); return }
        switch panelState(DisplayAccess()) {
        case .excluded:
            guard panelExclusion != .switching else { return }
            let front = NSWorkspace.shared.frontmostApplication
            guard !menuOpen, let change = quickRule(for: front), !change.enabled else {
                showRuleSettings()
                return
            }
            let choices = NSMenu()
            choices.addItem(ruleItem(change, name: front?.localizedName ?? change.id))
            if change.saved != .disabled {
                choices.addItem(ruleItem(change, name: front?.localizedName ?? change.id, mute: true))
            }
            let settings = choices.addItem(withTitle: tr("应用规则…", "App rules…"),
                                           action: #selector(showRuleSettings), keyEquivalent: "")
            settings.target = self
            menuOpen = true
            defer { menuOpen = false; fn.reset(); floating?.scheduleIdle() }
            choices.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        case .unconfirmed: reset(); show(tr("请检查原窗口", "Check original app"))
        case .off: press(.panel)
        case .blocked: checkAccess()
        case .waiting, .multiple, .testing: test()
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
        guard !runner.busy, active, !suspended, !testing, !menuOpen, !settingsBusy else { return }
        guard AXIsProcessTrusted(), sessionTrigger != .receiver || USBReceiver.hasPermission else {
            reset()
            transient = .check
            show(tr("请检查权限", "Check permissions"))
            return
        }
        let result = voice.finishPanel(submit: submit)
        record(voice.stopping ? .stopping : .rejected, source: .panel)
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

    private func needsAX(_ access: DisplayAccess) -> Bool { active && !testing && !suspended && !access.accessibility }
    func menuStatus(_ access: DisplayAccess) -> String {
        if needsAX(access) { return tr("需要辅助功能 · 点下方去授权", "Accessibility required · Allow below") }
        if trial && active && !testing && !suspended && transient == nil && !voice.observing {
            return tr("听写测试 · 不发送", "Testing · No sending")
        }
        return status
    }

    private func updateIcon(_ message: String, access: DisplayAccess) {
        let button = item.button
        if let button, statusDot.superview !== button {
            button.image = MicMark.menuIcon
            button.imagePosition = .imageLeading
            statusDot.frame = button.bounds
            statusDot.autoresizingMask = [.width, .height]
            button.addSubview(statusDot)
        }
        let recording: Bool
        if case .recording = transient { recording = !voice.stopping && stopPhase == nil }
        else { recording = false }
        if let button {
            menuPulse.render(button, recording: recording)
            if !recording && (button.image === MicMark.menuIcon || button.image === MicMark.centeredMenuIcon),
               button.image !== idleIcon { button.image = idleIcon }
        }
        statusDot.isHidden = monoMenu || recording
        statusDot.color = statusColor(access)
        let summary = "MicRelay · " + message
        button?.toolTip = summary + tr("\n⌥ 点按启停  ·  ⇧ 点按测试", "\n⌥ Click to toggle  ·  ⇧ Click to test")
        button?.setAccessibilityLabel(summary)
        let countdown = voice.review.map { review -> String in
            let left = Int(max(0, ceil(review.deadline - ProcessInfo.processInfo.systemUptime)))
            return (review.delivery == .confirm ? " ? " : " ") + "\(left)s"
        }
        let expanded = testing || countdown != nil
        item.length = expanded ? NSStatusItem.variableLength : NSStatusItem.squareLength
        button?.imagePosition = expanded ? .imageLeading : .imageOnly
        button?.title = testing ? " \(taps)" : (countdown ?? "")
    }

    private func startInputWatch() {
        inputChanges.start { [weak self] in
            if let self, self.voice.observing, let input = self.sessionInput, input != InputDevice.currentID {
                self.disarmForDeviceChange()
            }
            self?.updateInputHint()
            self?.preferences?.refreshInputDevice()
            self?.refreshPanel()
        }
    }

    private func disarmForDeviceChange() {
        guard voice.disarmForDeviceChange() else { return }
        sessionInput = nil
        record(.manual(.device), source: sessionTrigger)
        if case .recording = transient { transient = .recording(false) }
        show(tr("设备已变 · 本次不发送", "Device changed · No send"))
    }

    @objc func reset() {
        runner.cancel()
        // Opening a menu, switching apps or revoking access may interrupt
        // observation, never undo dispatch. Completed receipts are already nil.
        if let phase = voice.dispatchedPhase { record(.result(phase), source: sessionTrigger) }
        if voice.review != nil { status = tr("已取消提交，保留文字", "Cancelled · Draft kept") }
        router.cancel()
        launching = nil
        feedback?.invalidate()
        if !testing { item.button?.image = MicMark.menuIcon }
        clock = SessionClock()
        seconds = 0
        sessionTrigger = nil
        sessionInput = nil
        announcedStart = false
        currentInputHint = nil
        inputHintUntil = 0
        stopPhase = nil
        voice.reset()
        fn.reset()
        sessionWatch?.invalidate()
        sessionWatch = nil
        transient = nil
        refreshPanel()
    }

    /// Re-evaluate live authorization at dispatch, never from a cached UI label.
    func canSubmitNow(mode: BusyMode, delivery timing: Delivery) -> Bool {
        guard let source = sessionTrigger, inputChanges.matches(sessionInput, current: InputDevice.currentID), active, !suspended, !testing, !trial,
              !menuOpen, !settingsBusy, codexCanSubmit, auto, mode == busyMode, timing == delivery,
              fixedID == nil || fixedID == NativeApp.codex.rawValue,
              !needsLock || windowLock?.matches(Focus.current()) == true else { return false }
        switch source {
        case .receiver: return enabled && listening && USBReceiver.hasPermission && receiver.originalDeviceConnected
        case .fn: return fnEnabled && fn.listening && FnShortcut.binding == .free
        case .shortcut: return shortcut.current != nil && shortcut.current == triggerShortcut(front: NativeApp.codex.rawValue)
        case .panel: return panelShown
        }
    }

    private func watchStop() {
        stopPhase = .stopping
        refreshPanel()
        sessionWatch?.invalidate()
        sessionWatch = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, self.voice.stopping else { timer.invalidate(); return }
                guard self.active, !self.suspended, !self.testing, !self.menuOpen, !self.settingsBusy,
                      self.sessionTrigger != .receiver || USBReceiver.hasPermission else {
                    self.reset()
                    return
                }
                let mode = self.busyMode, delivery = self.delivery
                guard let result = self.voice.checkStop(auto: self.codexCanSubmit && self.auto && !self.trial,
                    mode: mode, delivery: delivery, canDispatch: {
                        self.canSubmitNow(mode: mode, delivery: delivery)
                    }) else {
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
                self.record(.completion(result), source: self.sessionTrigger)
                self.reset()
                self.finishFeedback(result)
            }
        }
    }

    private func finishFeedback(_ result: TriggerResult) {
        stopPhase = result.noticePhase
        let brief = result.accepted || stopPhase == .manual
        transient = brief ? .requested : .check
        show(result.message)
        guard brief else { return }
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
                let tracking = self.settingsBusy ? .lost : self.voice.trackingFocus(allowStartupGap: true)
                if tracking == .waiting {
                    if case .recording(true) = self.transient {
                        self.transient = .recording(false)
                        self.refreshPanel()
                    }
                    return
                }
                guard tracking == .matched else {
                    self.record(.interrupted, source: self.sessionTrigger)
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
                    if !self.announcedStart {
                        self.announcedStart = true
                        self.record(.started, source: self.sessionTrigger)
                        if let reason = self.voice.manualReason, reason != .disabled {
                            self.record(.manual(reason), source: self.sessionTrigger)
                        }
                        self.updateInputHint()
                    }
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
                    self.record(.timedOut, source: self.sessionTrigger)
                    self.reset()
                    self.transient = .unconfirmed
                    self.show(age >= 300 ? tr("超时，请手动确认", "Timeout · Check app")
                        : tr("请在原窗口确认听写状态", "Check the original app"))
                    self.item.button?.image = NSImage(systemSymbolName: "exclamationmark.circle", accessibilityDescription: self.status)
                }
            }
        }
    }
    func applicationWillTerminate(_ notification: Notification) {
        runner.cancel()
        cancelRecovery()
        stopPermissionWatch()
        inputChanges.stop()
        shortcut.stop()
        fn.stop()
        receiver.stop()
    }
    func show(_ text: String) {
        feedback?.invalidate()
        status = text
        refreshPanel()
    }

    private var lastAction = -1.0
    func press(_ source: Trigger = .receiver) {
        guard active, source.allowed(suspended: suspended, testing: testing, receiverReady: listening && (enabled || testing),
                            fnActive: fnEnabled, registered: shortcut.current != nil) else { return }
        if testing {
            taps += 1
            record(.counting, source: source)
            show(tr("收到短按 \(taps) 次 · 未触发听写", "\(taps) taps · Test only"))
        } else if !menuOpen && !settingsBusy {
            let now = ProcessInfo.processInfo.systemUptime
            guard now - lastAction >= 0.35 else { return }
            lastAction = now
            if runner.busy {
                rejectTarget(tr("已取消等待，请检查输入框", "Canceled · Check the editor"))
                return
            }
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
                record(.permission, source: source)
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
                guard !suspended, sessionTrigger != .receiver || USBReceiver.hasPermission,
                      fixedID == nil || fixedID == app.bundleIdentifier,
                      !needsLock || windowLock?.matches(Focus.current()) == true else {
                    record(.interrupted, source: source)
                    rejectTarget(tr("请检查原窗口", "Check original window"))
                    return
                }
                let stop = voice.stopOnlyAfterSwitch(from: sessionTrigger, to: source, pid: app.processIdentifier,
                                                     route: route(for: app.bundleIdentifier))
                guard stop.accepted, voice.stopping else {
                    record(.rejected, source: source)
                    rejectTarget(stop.message)
                    return
                }
                record(.handoff, source: source)
                transient = .requested
                show(stop.message)
                watchStop()
                return
            }

            dispatch(source, from: app)
        }
    }

    func rejectTarget(_ message: String) {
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
            if decision == .current {
                let sample = lock == nil ? nil : Focus.snapshot()
                if lock?.matches(sample?.focus) != false {
                    perform(source, app: app, recalled: false, sample: sample)
                    return
                }
            }
            guard !voice.observing, let target = lock?.app ?? candidates.first else {
                rejectTarget(tr("请检查原窗口", "Check original window"))
                return
            }
            transient = .requested
            show(tr("正在切换到目标应用", "Switching apps"))
            router.recall(target, lock: lock) { [weak self] sample in
                guard let self, self.active, !self.suspended, !self.testing, !self.menuOpen, !self.settingsBusy,
                      self.fixedID == id, !self.voice.observing else { return }
                guard let sample, self.route(for: id).native != nil,
                      source != .receiver || (self.listening && USBReceiver.hasPermission && self.receiver.connected) else {
                    self.rejectTarget(tr("选择输入框后再按", "Focus editor, try again"))
                    return
                }
                self.perform(source, app: target, recalled: true, sample: sample)
            }
        }
    }

    private func perform(_ source: Trigger, app: NSRunningApplication, recalled: Bool, sample: Focus.Snapshot?) {
        let profile = profile(for: app.bundleIdentifier)
        let route = profile.route
        guard route != .disabled, NSWorkspace.shared.frontmostApplication == app,
              fixedID == nil || fixedID == app.bundleIdentifier,
              !needsLock || windowLock?.matches(sample?.focus) == true else {
            rejectTarget(tr("目标已变，请重试", "Target changed"))
            return
        }
        stopPhase = nil
        feedback?.invalidate()
        sessionWatch?.invalidate()
        if !voice.observing {
            startInputWatch() // Idempotent. Retry a failed Core Audio registration on a new start only.
            sessionInput = InputDevice.currentID
        }
        beginTrigger(source, app: app, recalled: recalled, sample: sample, profile: profile) { [weak self] result in
            self?.completeTrigger(result, source: source)
        }
    }

    private func completeTrigger(_ result: TriggerResult, source: Trigger) {
        if !result.accepted { voice.reset() }
        sessionTrigger = voice.observing ? source : nil
        clock = SessionClock()
        seconds = 0
        transient = result.accepted ? .requested : .check
        show(result.message)
        if case .system(let action) = result { record(.system(action), source: source) }
        if !result.accepted { record(.rejected, source: source) }
        if voice.observing && !inputChanges.matches(sessionInput, current: InputDevice.currentID) {
            disarmForDeviceChange()
        }
        if voice.stopping { record(.stopping, source: source); watchStop(); return }
        watchSession()
        // Indicate receipt in the status bar without activating a window.
        item.button?.image = NSImage(systemSymbolName: result.accepted ? "checkmark.circle" : "exclamationmark.circle", accessibilityDescription: result.message)
        feedback = Timer.scheduledTimer(withTimeInterval: 1.4, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                if self?.menuPulse.recording != true { self?.item.button?.image = self?.idleIcon }
                if self?.transient == .requested && self?.voice.observing == false {
                    self?.transient = nil
                    self?.refreshPanel()
                }
            }
        }
    }

    var keyboardWarning = false
    func configure(request: Bool = false) {
        cancelRecovery()
        lastScope = inScope
        syncKeyboard()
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
            showKeyboardStatus()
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
        openReceiver(profile)
        refreshPanel()
    }

    private func statusColor(_ access: DisplayAccess) -> NSColor {
        if case .recording = transient { return .systemRed }
        if transient == .check || transient == .unconfirmed { return .systemOrange }
        if !active || suspended { return .systemGray }
        if needsAX(access) || transient == .blocked { return .systemOrange }
        if !testing && transient == nil && !lastScope { return .systemGray }
        if !enabled && !testing { return keyboardWarning ? .systemOrange : .systemGreen }
        if !listening || !receiver.connected { return .systemOrange }
        return testing ? .systemIndigo : .systemGreen
    }

    let quickActions = QuickActions()
    var allowNavigation = true
    var allowsQuickActions: Bool {
        active && !suspended && !testing && !runner.busy && !voice.observing && !router.recalling && !settingsBusy
    }

    var menuWindow: WindowLock?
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
        if let panel = preferences {
            if let origin = menuApp, origin.isActive, origin.processIdentifier != getpid() {
                settingsOrigin = origin
                panel.updateOrigin(origin)
            }
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
            return
        }
        settingsOrigin = menuApp
        let panel = Preferences(owner: self, app: menuApp)
        preferences = panel
        if testing || (needsLock && windowLock?.valid != true) { panel.show(.actions) }
        panel.center()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func settingsClosed(_ panel: Preferences) {
        guard preferences === panel else { return }
        stopPermissionWatch()
        dismissGrantHelper()
        let origin = settingsOrigin
        preferences = nil
        settingsOrigin = nil
        // Never reactivate a stale target when the user is working elsewhere.
        if NSApp.isActive, let origin, !origin.isTerminated, origin.processIdentifier != getpid() {
            origin.activate(options: [])
        }
        resumeKeyboardIfNeeded()
    }

    func settingsFocused() {
        if runner.busy || voice.observing {
            if !voice.awaitingReceipt { record(.interrupted, source: sessionTrigger) }
            reset()
        }
        syncKeyboard()
    }

    @objc func openKeyboardSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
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
            if choice == .alertSecondButtonReturn { openKeyboardSettings() }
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

    var requestedAX = false
    var requestedInput = false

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
    func toggleSubmission(for id: String?) {
        guard !trial, let policy = profile(for: id).submission else { return }
        let enable = !policy.enabled
        if enable {
            let alert = NSAlert()
            alert.messageText = tr("允许 MicRelay 提交 Codex 对话？", "Allow submission in Codex?")
            alert.informativeText = tr("提交时机可在“应用规则”页设置。开始前仅在输入框长度为 1 时，本机检查这一字符是否为换行符，不保存。已有草稿只停止。再按时先用 Esc 停止，确认停止后，普通发送向原 Codex 进程发一次回车。听写期间添加的内容也可能一并提交。", "Choose timing in App rules. If the composer reports one character, it is checked locally for a line break and never saved. Drafts require manual sending. The second tap requests Escape and checks that dictation stopped before sending one Return to Codex for normal Send. Content added during dictation may also be sent.")
            alert.addButton(withTitle: tr("取消", "Cancel"))
            alert.addButton(withTitle: tr("允许并记住", "Allow and remember"))
            guard alert.runModal() == .alertSecondButtonReturn else { return }
        }
        guard !trial, let current = profile(for: id).submission, current.enabled != enable else { return }
        current.setEnabled(enable)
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
        点击悬浮麦克风切换听写，拖动即可移动。悬停显示设置，右键打开菜单。拖到屏幕左右边缘可收成水滴，点按展开。方块只停止，纸飞机尝试提交。取消“启用语音控制”会暂停全部触发方式。

        点按菜单栏图标打开菜单。按住 Option 点按可启停，按住 Shift 点按可开始或结束按键测试。

        自定义快捷键与双击 Fn 都无需 DJI。双击 Fn 默认关闭。只有系统释放该手势并单独启用后，双击才相当于短按一次。

        听写需要辅助功能。DJI 按键还需输入监控。「开始计数」只检测按键，「测试听写」会录音但不发送。

        在当前对话中短按一下就松开，说完再短按一下。不要按住，长按可能触发硬件配对。Codex 优先用 ⌘⇧D 开始听写，在“应用规则”页可为 Antigravity 启用原生听写，停止后请手动发送。未配置的应用默认不触发。

        在“操作与设备”页固定应用或锁定窗口，在“应用规则”页选择提交时机。倒计时中再按可取消。使用“仅测试启停”先验证录音。退出前请在原应用结束听写。
        """, """
        Tap the transmitter once to start and again to finish. Holding it may start hardware pairing.

        Dictation needs Accessibility. DJI buttons also need Input Monitoring. Start counting checks taps only. Test dictation records without sending.

        Option-click the icon to toggle control. Shift-click to test. Hover for settings, right-click for the menu, or drag to either side to tuck it away. Click the droplet to expand. The square stops without sending. The paper plane requests submission. Disable voice control to pause all triggers.

        Codex prefers ⌘⇧D to start dictation. Enable native Antigravity dictation in App rules and send manually. Other apps are off by default. A custom shortcut, the floating button and optional double Fn work without DJI. Use Controls to fix a target, lock a window or test without sending. Choose timing in App rules. During a countdown press again to cancel. Finish dictation in the original app before quitting.
        """)
        alert.addButton(withTitle: tr("关闭", "Close"))
        alert.addButton(withTitle: UpdatePrompt.github)
        if alert.runModal() == .alertSecondButtonReturn {
            NSWorkspace.shared.open(BetaUpdate.releases)
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    #if SMOKE_TEST
    runAppSmokeTests()
    #else
    let controller = Controller()
    app.delegate = controller
    withExtendedLifetime(controller) { app.run() }
    #endif
}
