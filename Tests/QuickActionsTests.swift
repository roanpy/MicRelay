import Carbon
import Cocoa
import CoreAudio

// Isolated defaults, native controls, no app navigation or event injection.
@MainActor
func testQuickActions() {
    let temp = "MicRelay.quick." + UUID().uuidString
    let data = UserDefaults(suiteName: temp)!
    defer { data.removePersistentDomain(forName: temp) }
    let client = Controller(defaults: data)
    defer {
        client.shortcut.stop()
        NSStatusBar.system.removeStatusItem(client.item)
    }
    do {
        let id = "org.example.Dictation"
        func snapshot(_ bundle: String, pid: pid_t = 84, scoped: Bool = true) -> AppQuickRule? {
            AppQuickRule(id: bundle, pid: pid, store: client.ruleStore, scoped: scoped, systemOnly: false)
        }
        let enable = snapshot(id)!
        precondition(!enable.enabled && enable.next == .system && enable.saved == .inherit)
        precondition(snapshot(id, pid: 85) != enable && snapshot(id, scoped: false)?.next == .disabled)
        precondition(snapshot("com.apple.Terminal") == nil && snapshot("io.github.roanpy.MicRelay") == nil)
        precondition(snapshot("untrusted/path") == nil && snapshot("invalid") == nil)
        let option = client.ruleItem(enable, name: "Example")
        precondition(option.title.contains("Example") && option.action == #selector(Controller.applyQuickRule(_:)))
        precondition(client.ruleItem(enable, name: "Example", mute: true).title != option.title)
        client.applyQuickRule(option) // A stale process must never change preferences.
        precondition(client.ruleStore.entries?.isEmpty == true && !client.voice.observing)
        try! client.ruleStore.save(enable.next, for: id)
        let disable = snapshot(id)!
        precondition(disable.enabled && disable.next == .disabled && disable != enable)
        try! client.ruleStore.save(disable.next, for: id)
        precondition(snapshot(id)!.next == .system && snapshot(id) != enable)
        data.set([id: "future"], forKey: "appRules")
        precondition(snapshot(id) == nil)
        data.removeObject(forKey: "appRules")
        print("App quick rules, stale target rejection and unknown rule protection passed")
    }
    let ui = Preferences(owner: client, app: nil)
    // Recovery tests use an unavailable binding and cannot register a real monitor.
    let blocked = FnShortcut(readBinding: { .occupied })
    var attempts = [Int]()
    blocked.start(recover: { _ in preconditionFailure("Stale retry") }, action: { preconditionFailure() })
    blocked.stop()
    blocked.start(recover: { attempts.append($0) }, action: { preconditionFailure("Replayed Fn") })
    let end = ProcessInfo.processInfo.systemUptime + 4
    while attempts.isEmpty && ProcessInfo.processInfo.systemUptime < end {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.03))
    }
    precondition(attempts == [1] && !blocked.listening)
    blocked.stop()
    let monitor = FnShortcut()
    precondition(!monitor.listening && !monitor.receivedPair && !monitor.registrationFailed)
    monitor.stop()
    func state(_ enabled: Bool = true, access: Bool = true, failed: Bool = false,
               listening: Bool = false, received: Bool = false) -> ShortcutReport.Row {
        ShortcutReport.fnStatus(enabled: enabled, access: access, failed: failed, listening: listening, received: received)
    }
    precondition(state(false).level == .info && state().level == .info)
    precondition(state(access: false, received: true).level == .review)
    precondition(state(failed: true, received: true).level == .review)
    precondition(state(listening: true).level == .matched && state(received: true).level == .info)
    precondition(state(received: true).detail != state().detail)
    let denied = DisplayAccess(ax: { false }, hid: { false })
    let keyboard = DisplayAccess(ax: { true }, hid: { false })
    let grantedAccess = DisplayAccess(ax: { true }, hid: { true })
    let ready = AccessDashboard.guidance(grantedAccess, required: true)
    for access in [denied, keyboard, grantedAccess] {
        ui.showAccessStatus(access)
        precondition(ui.pageDetail.intrinsicContentSize.width <= ui.pageDetail.frame.width)
    }
    precondition(AccessDashboard.guidance(keyboard, required: false) == ready)
    precondition(AccessDashboard.guidance(keyboard, required: true) != ready)
    precondition(AccessDashboard.guidance(denied, required: false) != ready)
    client.watchPermission(input: false)
    let initialWatch = client.permissionWatch
    client.configure()
    precondition(initialWatch?.isValid == true)
    client.watchPermission(input: true)
    precondition(initialWatch?.isValid == false)
    client.stopPermissionWatch()
    precondition(client.permissionWatch == nil)
    let fnUsed = FnShortcut.Configuration(usage: 0, entry: ["enabled": true,
        "value": ["type":"modifier", "parameters":[0x800000]]])
    precondition(fnUsed.nativeDoubleFn && fnUsed.binding == .occupied)
    let free = FnShortcut.Configuration(usage: 0, entry: ["enabled":false])
    precondition(!free.nativeDoubleFn && free.binding == .free)
    let missing = FnShortcut.Configuration(usage: nil, entry: nil)
    precondition(!missing.nativeDoubleFn && missing.binding == .unknown)
    testRuleRecovery()
    testStartupFocus()
    testRunner(client)
    let check = testSetupCheck(client)
    precondition(ui.checkButton.isHidden && !ui.nextStep.isHidden)
    precondition(ui.nextStep.frame.maxX == SettingsGrid.page.maxX && ui.nextStep.frame.minY > ui.overview.frame.maxY)
    for step in SetupStep.allCases {
        ui.nextStep.title = step.title
        precondition(ui.nextStep.intrinsicContentSize.width <= ui.nextStep.frame.width, step.title)
        precondition(!step.hint.isEmpty)
    }
    ui.refresh()
    ui.beginRecording()
    precondition(!ui.nextStep.isEnabled)
    ui.advanceSetup()
    precondition(ui.capturingShortcut && !client.trial)
    ui.capture(53, flags: [])
    precondition(ui.nextStep.isEnabled)
    var setup = SetupStep.State()
    precondition(setup.next == .tryDictation)
    setup.usesDJI = true
    precondition(setup.next == .input)
    setup.hasIndependentTrigger = true
    precondition(setup.next == .tryDictation)
    setup.accessible = false
    precondition(setup.next == .accessibility)
    setup.accessible = true
    setup.knownReceiver = false
    precondition(setup.next == .tryDictation)
    setup.hasIndependentTrigger = false
    precondition(setup.next == .receiver)
    setup.hasTrigger = false
    precondition(setup.next == .trigger)
    setup.appEnabled = false
    precondition(setup.next == .app)
    setup.lockExpired = true
    precondition(setup.next == .target)
    setup.accessible = false
    precondition(setup.next == .accessibility)
    setup.counting = true
    precondition(setup.next == .counter)
    setup.trial = true
    precondition(setup.next == .counter)
    setup.trial = false
    setup.active = false
    precondition(setup.next == .paused)
    setup.trial = true
    precondition(setup.next == .endTrial)
    client.trial = true
    ui.refresh()
    precondition(ui.overview.finishButton.image != nil)
    ui.advanceSetup()
    precondition(ui.overview.finishButton.image == nil)
    precondition(!client.trial && !client.auto && data.object(forKey: "submit") == nil)
    ui.show(.apps)
    precondition(ui.nextStep.isHidden && !ui.checkButton.isHidden && ui.checkButton.isEnabled)
    precondition(ui.checkButton.frame.maxX == SettingsGrid.page.maxX)
    precondition(ui.checkButton.frame.minY > SettingsGrid.page.maxY)
    ui.beginRecording()
    precondition(!ui.checkButton.isEnabled)
    ui.capture(53, flags: [])
    precondition(ui.checkButton.isEnabled)
    ui.show(.general)
    // Trigger the real control on an isolated, initially disabled sound preference.
    ui.show(.actions)
    testMicrophones(ui, client)
    precondition(ui.cues.accessibilityRole() == .button && ui.cues.accessibilitySubrole() == .switch)
    precondition(ui.cues.accessibilityPerformPress() && client.soundEnabled)
    precondition(ui.cues.accessibilityValue() as? Bool == true)
    ui.cues.performClick(nil)
    precondition(!client.soundEnabled && ui.cues.state == .off)
    ui.cues.isEnabled = false
    precondition(!ui.cues.accessibilityPerformPress() && !client.soundEnabled)
    ui.cues.isEnabled = true
    ui.show(.general)
    precondition(!ui.cues.accessibilityPerformPress())
    if let close = ui.standardWindowButton(.closeButton), let root = ui.contentView {
        root.layoutSubtreeIfNeeded()
        let rect = close.convert(close.bounds, to: root)
        precondition(root.bounds.contains(rect) && rect.minX > 6 && root.bounds.maxY - rect.maxY > 6)
    }
    // Shared rails across all pages, independent of host appearance.
    let switches = [ui.fn, ui.dji, ui.floating, ui.automatic, ui.login, ui.trial, ui.cues, ui.submit]
    let fields: [NSControl] = [ui.record, ui.appRecord, ui.route, ui.rule, ui.targetPicker,
                               ui.pin, ui.receiver, ui.microphone, ui.busy, ui.timing, ui.bookmarkButton]
    for control in switches {
        precondition(control.frame.maxX == SettingsGrid.trailing)
    }
    for field in fields {
        precondition(field.frame.minX == SettingsGrid.column && field.frame.maxX == SettingsGrid.trailing)
    }
    precondition(ui.test.frame.minX == SettingsGrid.column && ui.test.frame.maxX == SettingsGrid.trailing)
    let previousPage = ui.sidebar.selection
    ui.show(.access)
    let dashboard = ui.dashboard
    precondition(!dashboard.isHidden && !dashboard.restart.isHidden && !dashboard.refreshButton.isHidden)
    precondition(dashboard.buttons.count == 5 && dashboard.bounds.contains(dashboard.drag.frame))
    var occupied = [dashboard.drag.frame]
    for button in dashboard.buttons {
        let rect = button.convert(button.bounds, to: dashboard)
        precondition(rect.maxX == SettingsGrid.trailing && rect.width == ui.diagnose.frame.width)
        precondition(dashboard.bounds.contains(rect) && !occupied.contains(where: { $0.intersects(rect) }))
        precondition(button.action != nil && button.target != nil)
        occupied.append(rect)
    }
    precondition(dashboard.restart.action == #selector(Controller.relaunch))
    precondition(ui.checkButton.frame == SettingsGrid.headerAction && dashboard.refreshButton.frame == ui.checkButton.frame)
    precondition(dashboard.restart.frame == SettingsGrid.footerAction(0))
    let footerButtons = ui.contentView!.subviews.compactMap { $0 as? NSButton }.filter { $0.frame.minY == 12 }
    precondition(footerButtons.count == 4)
    for button in footerButtons + dashboard.buttons + [ui.checkButton, dashboard.refreshButton, ui.sidebar.updates] {
        precondition(button.intrinsicContentSize.width <= button.frame.width, button.title)
    }
    precondition(footerButtons.allSatisfy { $0.frame.size == SettingsGrid.footerAction().size })
    precondition(!SettingsGrid.footerAction(1).intersects(SettingsGrid.footerAction()))
    let helper = GrantHelper(input: true, screen: nil)
    precondition(!helper.isVisible && helper.contentView?.subviews.first is AppDragTile)
    // Passive redraws must never substitute for an explicit recheck.
    let globalLine = dashboard.buttons[2]
    let priorHelp = globalLine.accessibilityHelp()
    let oldValue = data.object(forKey: "shortcut")
    data.set([12], forKey: "shortcut")
    ui.refreshChecks()
    precondition(globalLine.accessibilityHelp() != priorHelp)
    data.set(oldValue, forKey: "shortcut")
    ui.refreshChecks()
    precondition(globalLine.accessibilityHelp() == priorHelp)
    let previousTrial = client.trial
    client.trial = true
    ui.refreshChecks()
    precondition(!dashboard.restart.isEnabled && !client.canRelaunch)
    client.trial = previousTrial
    ui.show(previousPage)
    precondition(dashboard.isHidden && dashboard.restart.isHidden && dashboard.refreshButton.isHidden)
    testShortcutChecks()
    precondition(ui.recent.frame.minY > SettingsGrid.second.maxY && ui.recent.frame.maxY < SettingsGrid.first.minY)
    precondition(ui.lensPreview.frame.maxX < ui.opacity.frame.minX)
    precondition(ui.application.frame.maxX < ui.rule.frame.minX)
    precondition(!client.soundEnabled && ui.cues.state == .off && !ui.capturingShortcut)
    ui.cues.state = .on
    ui.changeCues()
    precondition(client.soundEnabled)
    ui.cues.state = .off
    ui.changeCues()
    precondition(!client.soundEnabled && !client.auto)
    precondition(RelayEvent.started.cue(source: .fn, enabled: true) == nil)
    precondition(RelayEvent.started.cue(source: .receiver, enabled: false) == nil)
    precondition(RelayEvent.started.cue(source: .receiver, enabled: true) == "Tink")
    precondition(RelayEvent.stopped.cue(source: .receiver, enabled: true) == "Pop")
    precondition(RelayEvent.rejected.cue(source: .receiver, enabled: true) == "Basso")
    for action in [ComposerAction.send, .queue, .steer] {
        let phase = StopPhase.dispatched(action)
        let event = RelayEvent.completion(.feedback(phase))
        precondition(event == .requested(action) && event.title == phase.message)
        precondition(event.cue(source: .receiver, enabled: true) == nil)
        precondition(RelayEvent.result(.cleared(action)).title == StopPhase.cleared(action).message)
    }
    precondition(RelayEvent.result(.textRemaining).cue(source: .receiver, enabled: true) == "Basso")
    precondition(RelayEvent.result(.uncertain) == .uncertain)
    precondition(RelayEvent.result(.steered) == .steered)
    precondition(InputHint.classify("Wireless Mic Rx") == nil && InputHint.classify("DJI Mic") == nil)
    precondition(InputHint.classify(nil) == .missing && InputHint.classify("Laptop") == .other)
    for i in 0..<19 { client.history.append(.started, source: .fn, now: Date(timeIntervalSince1970: Double(i))) }
    precondition(client.history.entries.count == 15 && client.history.entries.first?.date.timeIntervalSince1970 == 4)
    client.history.clear()
    precondition(client.history.entries.isEmpty && data.object(forKey: "history") == nil)
    precondition(client.recovery.next() == 0.8 && client.recovery.next() == 2 && client.recovery.next() == 5)
    precondition(client.recovery.next() == nil)
    let generation = client.receiverGeneration
    let retry = DispatchWorkItem { fatalError("Unexpected retry") }
    client.receiverRetry = retry
    client.cancelRecovery()
    precondition(retry.isCancelled && client.receiverRetry == nil && client.receiverGeneration != generation)
    precondition(client.recovery.attempts == 0)
    ui.beginRecording()
    precondition(ui.capturingShortcut)
    ui.windowDidResignKey(Notification(name: NSWindow.didResignKeyNotification))
    precondition(!ui.capturingShortcut)
    print("Activity, input hints, receiver recovery, sound and shortcut isolation passed")
    let codex = NativeApp.codex.rawValue, ag = NativeApp.antigravity.rawValue
    let fallback = Shortcut(code: 1, flags: [.control, .option, .shift])!
    let custom = Shortcut(code: 9, flags: [.control, .option, .shift])!
    data.set(fallback.stored, forKey: "shortcut")
    data.set([ag: "antigravity"], forKey: "appRules")
    data.set([codex: custom.stored], forKey: "appShortcuts")
    precondition(client.triggerShortcut(front: codex) == custom && client.triggerShortcut(front: ag) == fallback)
    precondition(client.triggerShortcut(front: "com.apple.Terminal") == nil)
    data.set(codex, forKey: "fixedApp")
    precondition(client.triggerShortcut(front: ag) == custom)
    data.removeObject(forKey: "fixedApp")
    ui.show(.apps)
    ui.application.selectItem(at: ui.application.itemArray.firstIndex { $0.representedObject as? String == codex }!)
    ui.changeApplication()
    precondition(ui.appRecord.isEnabled && ui.appRecord.title == custom.title)
    // Selecting a rule or assigning a key must not silently take over other apps.
    precondition(client.fixedID == nil && ui.appTarget.isEnabled && !ui.appTarget.isHidden)
    precondition(ui.appTarget.frame.maxX < ui.checkButton.frame.minX)
    precondition(ui.appTarget.intrinsicContentSize.width <= ui.appTarget.frame.width)
    precondition(ui.appTarget.sendAction(ui.appTarget.action, to: ui.appTarget.target))
    precondition(client.fixedID == codex && client.triggerShortcut(front: ag) == custom)
    precondition(ui.appTarget.title == tr("跟随前台", "Follow active"))
    precondition(ui.appTarget.intrinsicContentSize.width <= ui.appTarget.frame.width)
    ui.show(.actions)
    precondition(ui.appTarget.isHidden && ui.targetPicker.selectedItem?.representedObject as? String == codex)
    data.set(true, forKey: "lockWindow")
    ui.show(.apps)
    ui.toggleAppTarget()
    precondition(ui.sidebar.selection == .actions && client.needsLock && client.fixedID == codex)
    ui.changePin()
    ui.show(.apps)
    ui.toggleAppTarget()
    precondition(client.fixedID == nil && client.triggerShortcut(front: ag) == fallback)
    precondition(client.triggerShortcut(front: codex) == custom && !client.voice.observing)
    ui.beginAppRecording()
    ui.capture(2, flags: [.command,.shift])
    precondition(client.appShortcut(codex) == custom && ui.appRecord.title == Shortcut.Conflict.codexVoice.message)
    ui.capture(53, flags: [])
    ui.beginAppRecording()
    ui.capture(51, flags: [])
    precondition(client.appShortcut(codex) == nil && client.triggerShortcut(front: codex) == fallback)
    data.removeObject(forKey: "shortcut")
    client.shortcut.stop()
    // Exercise the actual registration path using an available test chord.
    let available = Shortcut.keys.keys.sorted().compactMap { Shortcut(code: $0, flags: Shortcut.modifiers) }
        .first { !($0.reserved) && client.shortcut.replace($0) }!
    ui.beginAppRecording()
    ui.capture(available.code, flags: available.flags)
    precondition(client.triggerShortcut(front: codex) == available && client.triggerShortcut(front: ag) == nil)
    precondition(Shortcut(data) == nil && ui.appRecord.title == available.title)
    ui.removeRule()
    precondition(client.triggerShortcut(front: codex) == nil && client.rule(for: ag) == .antigravity)
    data.set([codex: [12]], forKey: "appShortcuts")
    precondition(client.triggerShortcut(front: codex) == nil)
    data.removeObject(forKey: "appShortcuts")
    let saved = UUID().uuidString.lowercased()
    data.set(saved, forKey: "codexBookmark")
    precondition(client.bookmark?.id == saved)
    let linkTitle = tr("回到 Codex 常用对话", "Open saved Codex chat")
    @MainActor func picker() -> NSSegmentedControl? {
        client.menuNeedsUpdate(client.menu)
        precondition(client.menu.items.allSatisfy { $0.submenu == nil && $0.keyEquivalent.isEmpty })
        return client.menu.item(withTag: 102)?.view?.subviews.compactMap { $0 as? NSSegmentedControl }.first
    }
    precondition(picker() == nil && client.menu.item(withTitle: linkTitle) != nil)
    data.set(true, forKey: "submit")
    precondition(client.busyTarget(front: "com.apple.systempreferences") == nil)
    precondition(client.busyTarget(front: ag) == nil && client.busyTarget(front: nil) == nil)
    precondition(client.busyTarget(front: codex) == .codex)
    data.set(codex, forKey: "fixedApp")
    precondition(client.busyTarget(front: ag) == .codex)
    for mode in [BusyMode.queue, .manual, .steer] {
        let segment = picker()!
        let caption = segment.superview!.subviews.compactMap { $0 as? NSTextField }.first!
        precondition(segment.superview!.bounds.width == client.menu.item(withTag: 101)?.view?.bounds.width)
        precondition(caption.frame.minX == StatusMenuLayout.textInset)
        precondition(segment.frame.maxX == segment.superview!.bounds.width - StatusMenuLayout.trailing)
        precondition(abs(caption.frame.midY - segment.frame.midY) < 0.6)
        precondition(caption.frame.maxX + 9 <= segment.frame.minX && !caption.stringValue.contains("Codex"))
        segment.selectedSegment = mode.rawValue
        precondition(segment.sendAction(segment.action, to: segment.target))
        ui.refresh()
        precondition(client.busyMode == mode && client.auto && !client.voice.observing)
        precondition(ui.busy.indexOfSelectedItem == mode.rawValue && picker()?.selectedSegment == mode.rawValue)
    }
    data.removeObject(forKey: "fixedApp")
    precondition(RelayEvent.completion(.preserved(.draft)) == .preserved(.draft))
    let triggers = TriggerSummary(fn: true, receiver: true, shortcut: nil, panel: true)
    precondition(triggers.compact == "Fn / DJI" && triggers.detail.contains("DJI") && triggers.detail.contains("Fn"))
    precondition(client.profile(for: "org.example.Other").summary(trial: false) == tr("此应用未启用", "Off for this app"))
    precondition(client.profile(for: codex).summary(trial: true) == tr("仅测试启停", "Start/stop test"))
    var sample = RecentActivity()
    precondition(!ActivityView(sample).hasVerticalScroller)
    let events: [RelayEvent] = [.preserved(.draft), .started, .stopping, .requested(.steer), .started, .steered]
    for (i, event) in events.enumerated() {
        sample.append(event, source: i > 3 ? .receiver : .fn,
                      now: Date(timeIntervalSinceReferenceDate: 4800 + Double(i * 4)))
    }
    let snapshot = ActivityView(sample)
    for _ in 0..<12 { sample.append(.started, source: .shortcut) }
    let scroll = ActivityView(sample)
    precondition(scroll.hasVerticalScroller && scroll.documentView!.frame.height > scroll.frame.height)
    precondition(scroll.documentView!.isFlipped && scroll.documentView!.subviews.compactMap { ($0 as? NSTextField)?.stringValue }.contains(RelayEvent.started.title))
    if let folder = ProcessInfo.processInfo.environment["MICRELAY_RULE_PREVIEW"] {
        data.set(codex, forKey: "fixedApp")
        let view = picker()!.superview!
        let panel = NSPanel(contentRect: view.bounds, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.contentView = view
        try! renderPreview(view, name: "busy", folder: folder)
        let sheet = NSPanel(contentRect: snapshot.bounds, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        sheet.contentView = snapshot
        for (theme, suffix) in [(NSAppearance.Name.darkAqua, ""), (.aqua, "-light")] {
            sheet.appearance = NSAppearance(named: theme)
            try! renderPreview(snapshot, name: "activity" + suffix, folder: folder)
        }
        let checks = SetupSheet.content(check.rows, id: NativeApp.codex.rawValue)
        sheet.setContentSize(checks.bounds.size)
        sheet.contentView = checks
        for (theme, suffix) in [(NSAppearance.Name.darkAqua, ""), (.aqua, "-light")] {
            sheet.appearance = NSAppearance(named: theme)
            try! renderPreview(checks, name: "setup" + suffix, folder: folder)
        }
        ui.show(.apps)
        try! renderThemes("codex", folder: folder)
        data.set(codex, forKey: "fixedApp")
        data.set(true, forKey: "enabled")
        data.set(true, forKey: "fnPair")
        ui.show(.general)
        ui.login.state = .off
        try! renderThemes("settings", folder: folder)
        client.trial = true
        ui.refresh()
        ui.login.state = .off
        try! renderThemes("testing", folder: folder)
        client.trial = false
        ui.show(.access)
        ui.showAccessStatus(DisplayAccess(ax: { true }, hid: { false }))
        try! renderThemes("access", folder: folder)
        let report = SetupSheet.content(ShortcutReport(owner: client).details, id: codex)
        for (theme, suffix) in [(NSAppearance.Name.darkAqua, ""), (.aqua, "-light")] {
            report.appearance = NSAppearance(named: theme)
            try! renderPreview(report, name: "keys" + suffix, folder: folder)
        }
        ui.show(.general)
        ui.refresh()
        data.removeObject(forKey: "enabled")
        data.removeObject(forKey: "fnPair")
        data.removeObject(forKey: "fixedApp")
    }
    @MainActor func renderThemes(_ name: String, folder: String) throws {
        let saved = ui.appearance
        defer { ui.appearance = saved }
        for (theme, suffix) in [(NSAppearance.Name.darkAqua, ""), (.aqua, "-light")] {
            ui.appearance = NSAppearance(named: theme)
            try renderPreview(ui.contentView!, name: name + suffix, folder: folder)
        }
    }
    @MainActor func renderPreview(_ view: NSView, name: String, folder: String) throws {
        view.layoutSubtreeIfNeeded()
        let image = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: image)
        let canvas = NSImage(size: view.bounds.size)
        canvas.lockFocus()
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            NSColor.windowBackgroundColor.setFill()
            view.bounds.fill()
        }
        image.draw(in: view.bounds, from: NSRect(origin: .zero, size: image.size),
                   operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
        canvas.unlockFocus()
        let file = name + (Language.chinese ? "-zh.png" : "-en.png")
        try NSBitmapImageRep(data: canvas.tiffRepresentation!)!.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: folder).appendingPathComponent(file))
    }
    ui.show(.general)
    ui.editEffectiveRule()
    precondition(ui.sidebar.selection == .actions)
    data.set(codex, forKey: "fixedApp")
    ui.show(.general)
    precondition(ui.overview.targetButton.accessibilityLabel()?.contains("Codex") == true)
    precondition(ui.overview.targetButton.sendAction(ui.overview.targetButton.action, to: ui.overview.targetButton.target))
    precondition(ui.sidebar.selection == .actions)
    ui.show(.general)
    precondition(ui.overview.finishButton.sendAction(ui.overview.finishButton.action, to: ui.overview.finishButton.target))
    precondition(ui.sidebar.selection == .apps)
    data.removeObject(forKey: "fixedApp")
    precondition(!ui.submit.isHiddenOrHasHiddenAncestor && !ui.bookmarkButton.isHiddenOrHasHiddenAncestor)
    let timingBefore = client.delivery
    precondition(ui.selectApp(ag, name: nil))
    ui.changeApplication()
    precondition(!ui.submit.isEnabled && ui.submit.isHidden && ui.busy.isHidden && ui.timing.isHidden && ui.bookmarkButton.isHidden)
    ui.changeSubmit()
    ui.busy.selectItem(at: BusyMode.queue.rawValue)
    ui.changeBusy()
    ui.timing.selectItem(at: Delivery.allCases.firstIndex(of: .ten)!)
    ui.changeTiming()
    precondition(client.auto && client.busyMode == .steer && client.delivery == timingBefore)
    if let folder = ProcessInfo.processInfo.environment["MICRELAY_RULE_PREVIEW"] {
        ui.refresh()
        try! renderThemes("antigravity", folder: folder)
    }
    precondition(ui.selectApp(codex, name: nil))
    ui.changeApplication()
    precondition(ui.submit.state == .on && ui.busy.indexOfSelectedItem == BusyMode.steer.rawValue)
    // Simulate a local change after drawing the settings. A stale control cannot write.
    data.set([codex: "system"], forKey: "appRules")
    ui.timing.selectItem(at: Delivery.allCases.firstIndex(of: .ten)!)
    ui.changeTiming()
    ui.busy.selectItem(at: BusyMode.queue.rawValue)
    ui.changeBusy()
    precondition(client.delivery == timingBefore && client.busyMode == .steer && !ui.submit.isEnabled)
    data.set([ag: "antigravity"], forKey: "appRules")
    ui.refresh()
    data.set(codex, forKey: "fixedApp")
    let stale = picker()!
    client.trial = true
    stale.selectedSegment = 0
    precondition(stale.sendAction(stale.action, to: stale.target))
    precondition(client.busyMode == .steer && picker() == nil)
    client.trial = false
    client.testing = true
    precondition(picker() == nil)
    client.testing = false
    data.set(ag, forKey: "fixedApp")
    precondition(picker() == nil && client.menu.item(withTitle: linkTitle) == nil)
    data.set(codex, forKey: "fixedApp")
    data.set(true, forKey: "lockWindow")
    precondition(picker() != nil && client.menu.item(withTitle: linkTitle) == nil)
    data.set([codex: "nativeButton"], forKey: "appRules")
    precondition(picker() == nil)
    data.set("codex://threads/new", forKey: "codexBookmark")
    precondition(client.bookmark == nil)

    // An installed-app suggestion is presentation only, even with a local
    // Codex auto-send preference and alternate steering enabled.
    data.removeObject(forKey: "fixedApp")
    data.removeObject(forKey: "lockWindow")
    data.removeObject(forKey: "appRules")
    ui.show(.apps)
    let all = AppSuggestion.all
    precondition(Set(all.map(\.id)).count == all.count)
    let sampleMenu = ui.suggestionMenu(all, owner: client)
    let choices = sampleMenu.items.flatMap { $0.submenu?.items ?? [] }
    precondition(choices.count == all.count && ui.suggestionMenu([], owner: client).items.count == 1)
    precondition(AppSuggestion.displayName("com.openai.codex", fallback: "ChatGPT") == "Codex")
    precondition(AppSuggestion.find("com.openai.chat")?.title == "ChatGPT")
    for entry in all {
        let id = entry.id
        precondition(Route.configurable(id) && !NativeApp.presets.contains { $0.rawValue == id })
        precondition(client.profile(for: id).route == .disabled && client.profile(for: id).submission == nil)
        precondition((try? RuleFile([id: "system"])) != nil && (try? RuleFile([id: "nativeButton"])) == nil)
        precondition(NativeApp.buttons(for: id)?.canSubmit == false)
        precondition(NativeApp.buttons(for: id)?.allowsControlM == false)
        precondition(NSImage(systemSymbolName: entry.category.icon, accessibilityDescription: nil) != nil)
        let option = choices.first { $0.representedObject as? String == id }!
        ui.pickSuggested(option)
        precondition(ui.application.selectedItem?.representedObject as? String == id)
        precondition(!ui.useSystem.isHiddenOrHasHiddenAncestor && ui.submit.isHidden && ui.busy.isHidden)
        precondition(ui.useSystem.accessibilityLabel()?.contains(entry.title) == true)
        precondition(!ui.manualCard.keyboard.isHiddenOrHasHiddenAncestor)
        precondition(ui.manualCard.keyboard.action == #selector(Controller.openKeyboardSettings))
        precondition(!ui.manualCard.keyboard.frame.intersects(ui.useSystem.frame))
    }
    precondition(client.configuredIDs.isEmpty && client.auto && !client.voice.observing)
    let harness = "com.deepseek.dsh"
    ui.pickSuggested(choices.first { $0.representedObject as? String == harness }!)
    precondition(ui.useSystem.title == tr("选用系统听写", "Use macOS Dictation"))
    ui.enableSystem()
    precondition(client.rule(for: harness) == .system && client.profile(for: harness).submission == nil)
    precondition(ui.submit.isHidden && ui.busy.isHidden && ui.useSystem.isHidden)
    data.removeObject(forKey: "appRules")
    ui.refresh()
    let gemini = "com.google.GeminiMacOS"
    let geminiItem = choices.first { $0.representedObject as? String == gemini }!
    ui.pickSuggested(geminiItem)
    if let folder = ProcessInfo.processInfo.environment["MICRELAY_RULE_PREVIEW"] {
        try! renderThemes("enable", folder: folder)
    }
    ui.show(.actions)
    ui.enableSystem()
    precondition(client.route(for: gemini) == .disabled)
    ui.show(.apps)
    precondition(ui.useSystem.sendAction(ui.useSystem.action, to: ui.useSystem.target))
    precondition(client.configuredIDs == [gemini] && client.profile(for: gemini).route == .system)
    precondition(client.profile(for: gemini).submission == nil && ui.useSystem.isHidden && ui.submit.isHidden)
    precondition(client.auto && client.busyMode == .steer && client.fixedID == nil)
    if let folder = ProcessInfo.processInfo.environment["MICRELAY_RULE_PREVIEW"] {
        try! renderThemes("manual", folder: folder)
    }
    ui.show(.actions)
    let retained = ui.targetPicker.itemArray.first { $0.representedObject as? String == gemini }!
    ui.refresh()
    precondition(ui.targetPicker.itemArray.contains { $0 === retained })
    data.set([gemini: "disabled"], forKey: "appRules")
    ui.refresh()
    precondition(!ui.targetPicker.itemArray.contains { $0.representedObject as? String == gemini })
    data.set(true, forKey: "allApps")
    data.removeObject(forKey: "appRules")
    ui.refresh()
    precondition(ui.targetPicker.itemArray.contains { $0.representedObject as? String == gemini })
    data.removeObject(forKey: "allApps")
    ui.refresh()
    precondition(!ui.targetPicker.itemArray.contains { $0.representedObject as? String == gemini })
    for action: SystemDictationCommand? in [.start, .stop, nil] {
        precondition(RelayEvent.system(action).title == TriggerResult.system(action).message)
        precondition(RelayEvent.system(action).cue(source: .receiver, enabled: true) == nil)
    }
    print("App directory, manual activation and target refresh passed", all.count)
}

@MainActor
private func testSetupCheck(_ client: Controller) -> SetupCheck {
    var ax = 0, hid = 0
    let display = DisplayAccess(ax: { ax += 1; return true }, hid: { hid += 1; return false })
    precondition(display.accessibility && display.accessibility && ax == 1 && hid == 0)
    precondition(!display.input && !display.input && hid == 1)
    var cache = DeviceLabels()
    let first = cache.read(now: 5)
    precondition(cache.read(now: 5.9) === first && cache.read(now: 6) !== first)
    let second = cache.read(now: 6)
    cache.invalidate()
    precondition(cache.read(now: 6) !== second)

    let data = client.defaults
    let writer = "org.example.Writer"
    let installed: (String) -> [String: Any]? = { ["CFBundleIdentifier": $0] }
    let before = data.dictionaryRepresentation() as NSDictionary
    precondition(client.setupCheck(for: writer, lookup: { _ in nil }).target == .missing)
    precondition(client.setupCheck(for: writer, lookup: installed).target == .disabled)
    precondition(before.isEqual(data.dictionaryRepresentation()) && client.sessionTrigger == nil && !client.voice.observing)
    data.set([writer: "system"], forKey: "appRules")
    data.set(true, forKey: "submit")
    data.set(BusyMode.steer.rawValue, forKey: "busyMode")
    let codex = NativeApp.codex.rawValue
    let manual = client.setupCheck(for: writer, lookup: installed)
    precondition(manual.route == .system && manual.plainReturn == nil && manual.steer == nil && manual.receiver == .off && manual.target == .selected)
    precondition(manual.finish == tr("系统听写 · 手动发送", "macOS · Manual send"))
    data.set(codex, forKey: "fixedApp")
    precondition(client.setupCheck(for: writer, lookup: installed).target == .other)
    data.set(true, forKey: "lockWindow")
    let stale = client.setupCheck(for: codex, lookup: installed)
    precondition(stale.target == .stale && stale.steer == .version && stale.rows.last?.level == .review)
    client.trial = true
    let preview = client.setupCheck(for: codex, lookup: installed)
    precondition(preview.steer == nil && preview.plainReturn == nil)
    client.trial = false
    data.set(true, forKey: "paused")
    precondition(client.setupCheck(for: writer, lookup: installed).target == .paused)
    data.removeObject(forKey: "paused")
    client.testing = true
    precondition(client.setupCheck(for: writer, lookup: installed).target == .counting)
    client.testing = false
    data.set(true, forKey: "panelHidden")
    precondition(client.setupCheck(for: writer, lookup: installed).triggers.isEmpty)
    data.set([writer: [36, 0]], forKey: "appShortcuts")
    precondition(client.setupCheck(for: writer, lookup: installed).invalidKey)
    for key in ["panelHidden", "appRules", "appShortcuts", "busyMode", "submit", "fixedApp", "lockWindow"] {
        data.removeObject(forKey: key)
    }
    let triggers = TriggerSummary(fn: true, receiver: true, shortcut: nil, panel: true)
    func fixture(_ action: CodexBinding.ReturnCheck, _ receiver: SetupCheck.Receiver = .connected,
                 plain: CodexBinding.ReturnCheck = .verified) -> SetupCheck {
        SetupCheck(target: .selected, accessible: true, triggers: triggers, fnConflict: false,
                   invalidKey: false, receiver: receiver, route: .codex,
                   finish: tr("再按确认 · 忙时插队", "Confirm · Busy Steer"), defaultBinding: true,
                   plainReturn: plain, steer: action)
    }
    for result in [CodexBinding.ReturnCheck.version, .identity, .binding, .settings, .verified] {
        let rows = fixture(result).rows
        precondition(rows.count == 6 && rows.last?.level == (result == .verified ? .info : .review))
    }
    for device in [SetupCheck.Receiver.model, .permission, .pending, .ambiguous, .connected, .off] {
        let rows = fixture(.verified, device).rows
        precondition(rows.contains { $0.level == .review } == (device == .model || device == .permission || device == .ambiguous))
    }
    for reason in [CodexBinding.ReturnCheck.binding, .settings] {
        let warning = fixture(.verified, plain: reason)
        precondition(warning.rows.last?.level == .review && warning.rows.last?.detail.contains(tr("手动发送", "manually")) == true)
    }
    let sample = fixture(.version)
    let sheet = SetupSheet.make(sample, name: "Codex", id: codex)
    precondition(sheet.buttons.count == 2 && sheet.accessoryView?.subviews.count == 19)
    print("Setup checks, display lookup counts and label expiry passed")
    return sample
}

@MainActor
private func testRunner(_ client: Controller) {
    let runner = client.runner
    var completed: [String] = []
    let ready = runIsolated {
        var started = false
        runner.start({
            started = true
            try? await Task.sleep(nanoseconds: 100_000_000)
            return .requested("stale")
        }, completion: { completed.append($0.message) })
        runner.start({ fatalError("overlap") }, completion: { _ in fatalError("duplicate") })
        while !started { await Task.yield() }
        client.settingsFocused()
        precondition(!runner.busy)
        runner.start({ .requested("current") }, completion: { completed.append($0.message) })
        try? await Task.sleep(nanoseconds: 25_000_000)
        return !runner.busy
    }
    precondition(ready && completed == ["current"])
    runner.start({ fatalError("ran after reset") }, completion: { _ in fatalError("stale UI") })
    client.reset()
    precondition(!runner.busy)
    print("Pending trigger cancellation, overlap and stale callback checks passed")
}


@MainActor
private func testStartupFocus() {
    typealias Sample = StartupFocus.Sample<Int>
    func run(_ values: [Sample], expected: Int?, reads: Int) {
        let passed = runIsolated {
            var prepares = 0, index = 0
            let result: Int? = await StartupFocus.resolve(prepare: { prepares += 1 }, sample: {
                defer { index += 1 }
                return index < values.count ? values[index] : .missing
            }, pause: {})
            return prepares == 1 && index == reads && result == expected
        }
        precondition(passed)
    }
    run([.missing, .missing, .candidate(1), .candidate(1)], expected: 1, reads: 4)
    run([.page(9), .missing, .candidate(1), .candidate(1)], expected: 1, reads: 4)
    run([.page(9), .page(9)], expected: 9, reads: 2)
    run([.page(9), .missing, .page(8)], expected: nil, reads: 3)
    run([.page(9), .cancel], expected: nil, reads: 2)
    run([.candidate(1), .page(9)], expected: nil, reads: 2)
    run([.candidate(1), .candidate(2)], expected: nil, reads: 2)
    run([.candidate(1), .missing, .candidate(1)], expected: nil, reads: 2)
    run([.missing, .cancel, .candidate(2)], expected: nil, reads: 2)
    run([], expected: nil, reads: 13)
    let cancelled = runIsolated {
        let result: Int? = await StartupFocus.resolve(prepare: {}, sample: { .candidate(1) },
                                                       pause: { throw CancellationError() })
        return result == nil
    }
    precondition(cancelled)
    func resume(_ sequence: [Sample], expected: Bool, reads: Int) {
        let passed = runIsolated {
            var index = 0
            let result = await StartupFocus.resolve(expected: 7, prepare: {}, sample: {
                defer { index += 1 }
                return index < sequence.count ? sequence[index] : .missing
            }, pause: {})
            return (result == 7) == expected && index == reads
        }
        precondition(passed)
    }
    resume([.missing, .candidate(7), .candidate(7)], expected: true, reads: 3)
    resume([.page(9), .page(9), .candidate(7), .candidate(7)], expected: true, reads: 4)
    resume([.page(9), .candidate(8)], expected: false, reads: 2)
    resume([.candidate(8), .candidate(8)], expected: false, reads: 1)
    resume([.candidate(7), .missing], expected: false, reads: 2)
    resume([.candidate(7), .candidate(8)], expected: false, reads: 2)
    resume([.cancel], expected: false, reads: 1)
    resume([], expected: false, reads: 13)
    print("Startup focus stability, replacement, timeout and cancellation passed")
}

private func testShortcutChecks() {
    let key = Shortcut(code: 46, flags: [.control, .command])!
    func entry(_ code: Int, _ bits: Int, _ enabled: Bool) -> [String: Any] {
        [kHISymbolicHotKeyEnabled as String: enabled, kHISymbolicHotKeyCode as String: code,
         kHISymbolicHotKeyModifiers as String: bits]
    }
    let mods = cmdKey | controlKey
    let free = SystemShortcuts(entries: [entry(46, mods, false), entry(46, shiftKey, true),
                                          entry(46, mods | kEventKeyModifierFnMask, true)])
    let busy = SystemShortcuts(entries: [entry(46, mods, true), entry(36, cmdKey, true)])
    precondition(key.conflict(in: free) == nil && key.conflict(in: busy) == .system)
    precondition(!SystemShortcuts(entries: nil).readable)
    precondition(key.matchesCodexKey("⌘⌃M") && key.matchesCodexKey("ctrl + cmd + m"))
    precondition(!key.matchesCodexKey("cmd+m") && !key.matchesCodexKey("cmd+ctrl+m f"))
    precondition(key.codexMatch { $0(Data(#"[{"key":"ctrl+cmd+m","command":"test"}]"#.utf8)) } == .conflict)
    precondition(key.codexMatch { $0(Data("[".utf8)) } == .unknown)
    precondition(key.codexMatch { $0(Data("[]".utf8)) } == .clear)
    precondition(ShortcutReport.keyRow(key, saved: true, system: free, codex: .conflict, title: "").level == .review)
    precondition(ShortcutReport.keyRow(nil, saved: true, system: free, codex: nil, title: "").level == .review)
    precondition(ShortcutReport.returnRow(steer: true, result: .verified, system: busy).level == .review)
    precondition(ShortcutReport.returnRow(steer: false, result: .verified, system: busy).level == .matched)
    for failure in [CodexBinding.ReturnCheck.binding, .identity, .version, .settings] {
        precondition(ShortcutReport.returnRow(steer: true, result: failure, system: free).level == .review)
    }
}

@MainActor
private func testRuleRecovery() {
    let name = "MicRelay.recovery." + UUID().uuidString
    let d = UserDefaults(suiteName: name)!
    defer { d.removePersistentDomain(forName: name) }
    let client = Controller(defaults: d)
    defer {
        client.shortcut.stop()
        NSStatusBar.system.removeStatusItem(client.item)
    }
    let writer = "org.example.Writer"
    let global = Shortcut(code: 1, flags: [.control, .option, .shift])!
    let custom = Shortcut(code: 9, flags: [.control, .option, .shift])!
    d.set(global.stored, forKey: "shortcut")
    d.set([writer: "system"], forKey: "appRules")
    d.set(writer, forKey: "fixedApp")
    d.set([writer: [12]], forKey: "appShortcuts")
    let ui = Preferences(owner: client, app: nil)
    ui.show(.apps)
    precondition(client.triggerShortcut(front: writer) == nil)
    precondition(!ui.restoreKey.isHidden && ui.appRecord.title == tr("快捷键无效", "Invalid shortcut"))
    precondition(ui.restoreKey.frame.maxX < ui.appRecord.frame.minX)
    precondition(ui.restoreKey.intrinsicContentSize.width <= ui.restoreKey.frame.width)
    precondition(ui.pageDetail.intrinsicContentSize.width <= ui.pageDetail.frame.width)
    ui.restoreAppShortcut()
    precondition(ui.restoreKey.isHidden && client.rule(for: writer) == .system)
    precondition(client.triggerShortcut(front: writer) == global && ui.appRecord.title.contains(global.title))
    d.set([writer: custom.stored], forKey: "appShortcuts")
    ui.refresh()
    if let folder = ProcessInfo.processInfo.environment["MICRELAY_RULE_PREVIEW"] {
        for (theme, suffix) in [(NSAppearance.Name.darkAqua, ""), (.aqua, "-light")] {
            ui.appearance = NSAppearance(named: theme)
            ui.exportRulesPreview(directory: folder, variant: "-shortcut" + suffix)
        }
        ui.appearance = nil
    }
    precondition(ui.manualCard.keyboard.frame.minX == SettingsGrid.column)
    precondition(ui.pageDetail.stringValue.contains(tr("固定目标", "Pinned")))
    d.set(NativeApp.codex.rawValue, forKey: "fixedApp")
    ui.refresh()
    precondition(ui.pageDetail.stringValue.contains(tr("已固定其他应用", "Another app")))
    precondition(ui.pageDetail.intrinsicContentSize.width <= ui.pageDetail.frame.width)
    d.set(writer, forKey: "fixedApp")
    ui.refresh()
    ui.beginAppRecording()
    precondition(ui.restoreKey.isHidden && ui.capturingShortcut && !ui.appTarget.isEnabled)
    ui.toggleAppTarget()
    precondition(client.fixedID == writer)
    ui.capture(53, flags: [])
    precondition(!ui.restoreKey.isHidden && client.triggerShortcut(front: writer) == custom)
    ui.removeRule()
    precondition(client.fixedID == writer && client.route(for: writer) == .disabled)
    precondition(ui.application.selectedItem?.representedObject as? String == writer)
    let reopened = Preferences(owner: client, app: nil)
    reopened.show(.apps)
    precondition(reopened.application.selectedItem?.representedObject as? String == writer)
    precondition(reopened.appTarget.isEnabled)
    reopened.toggleAppTarget()
    precondition(client.fixedID == nil && !reopened.appTarget.isEnabled)
    reopened.toggleAppTarget()
    precondition(client.fixedID == nil)
    reopened.enableSystem()
    reopened.toggleAppTarget()
    precondition(client.fixedID == writer)
    precondition(client.triggerShortcut(front: writer) == global)
    d.set("malformed", forKey: "appShortcuts")
    precondition(client.triggerShortcut(front: writer) == nil && client.setShortcut(nil, for: writer) != nil)
    precondition(d.string(forKey: "appShortcuts") == "malformed")
    d.removeObject(forKey: "appShortcuts")
    d.set([12], forKey: "shortcut")
    precondition(client.shortcutSelection(for: writer).invalid)
    precondition(Shortcut(values: [1, Int(Shortcut.modifiers.rawValue) | 1]) == nil)
    precondition(client.setupCheck(for: writer, lookup: { _ in nil }).invalidKey)
    d.set(true, forKey: "submit")
    d.set(true, forKey: "appRules")
    precondition(!client.codexCanSubmit && client.route(for: writer) == .disabled)
    d.set(true, forKey: "panelHidden")
    d.set(62, forKey: "panelOpacity")
    ui.show(.general)
    precondition(!ui.automatic.isEnabled && !ui.opacity.isEnabled)
    d.removeObject(forKey: "panelHidden")
    ui.refresh()
    precondition(ui.automatic.isEnabled && ui.opacity.integerValue == 62)
}

@MainActor
private func testMicrophones(_ ui: Preferences, _ owner: Controller) {
    let built = MicInput(id: 11, kind: .builtIn)
    let dji = MicInput(id: 22, kind: .dji)
    let unrelated = MicInput(id: 33, kind: .other)
    let both = [unrelated, built, dji]
    let identity = PreferredMic.fingerprint("unit-test-headset")!
    let preferred = PreferredMic(identity: identity, fallback: false)
    let fallback = PreferredMic(identity: identity, fallback: true)
    let headset = MicInput(id: 44, kind: .other, identity: identity)
    let other = MicInput(id: 55, kind: .other, identity: PreferredMic.fingerprint("other"))
    let reconnected = MicInput(id: 66, kind: .other, identity: identity)
    precondition(PreferredMic.read(owner.defaults) == nil && PreferredMic.fingerprint("") == nil)
    PreferredMic.save(preferred, to: owner.defaults)
    precondition(PreferredMic.read(owner.defaults) == preferred)
    let builtInIdentity = PreferredMic.fingerprint("built-in-mic")!
    let builtInNamed = MicInput(id: built.id, kind: .builtIn, identity: builtInIdentity)
    let picker = PreferredMicPicker(saved: preferred, devices: [builtInNamed, other, headset]) { id in
        id == headset.id ? "EarPods" : "Other microphone"
    }
    precondition(picker.selection == preferred && picker.inputs.numberOfItems == 3)
    precondition(picker.inputs.itemTitles == [tr("内置麦克风（默认）", "Built-in microphone (default)"), "EarPods", "Other microphone"])
    precondition(picker.inputs.itemTitles[1] != picker.inputs.itemTitles[2])
    picker.fallback.state = .on
    precondition(picker.selection == fallback)
    picker.inputs.selectItem(at: 0)
    picker.sync()
    precondition(picker.selection == nil && !picker.fallback.isEnabled)
    let offline = PreferredMicPicker(saved: fallback, devices: []) { _ in nil }
    precondition(offline.selection == fallback)
    PreferredMic.save(nil, to: owner.defaults)
    precondition(PreferredMic.read(owner.defaults) == nil)
    for source in [Trigger.fn, .shortcut, .panel] {
        func choose(_ devices: [MicInput], _ pref: PreferredMic = preferred) -> MicChoice {
            MicrophoneMode.byTrigger.resolve(source, devices: devices, preferred: pref)
        }
        precondition(choose(both + [other,headset]) == .select(44))
        precondition(choose(both + [reconnected]) == .select(66))
        precondition(choose(both + [other]) == .blocked(.offline))
        precondition(choose(both, fallback) == .select(11))
        precondition(choose([dji], fallback) == .blocked(.noBuiltIn))
        precondition(choose([headset,reconnected], fallback) == .blocked(.ambiguous))
    }
    precondition(MicrophoneMode.byTrigger.resolve(.receiver, devices: both, preferred: preferred) == .select(22))
    precondition(MicrophoneMode.system.resolve(.fn, devices: [headset], preferred: preferred) == .unchanged)
    precondition(MicrophoneMode.builtIn.resolve(.fn, devices: both, preferred: preferred) == .select(11))
    precondition(MicrophoneMode.preferDJI.resolve(.fn, devices: both, preferred: preferred) == .select(22))
    runIsolated {
        var list = [headset,built]
        var current: UInt32? = 11
        var writes: [UInt32] = []
        var route = MicrophoneRouter(devices: { list }, current: { current },
            select: { writes.append($0); return true }, pause: { current = 44; list = [built] })
        let removed = await route.prepare(.byTrigger, source: .fn, original: 11, preferred: fallback, allowed: { true })
        precondition(removed == .blocked(.changed) && writes == [44])
        list = [reconnected,built]
        current = 11
        route.pause = { current = 66 }
        let returned = await route.prepare(.byTrigger, source: .fn, original: 11, preferred: preferred, allowed: { true })
        precondition(returned == .select(66) && writes == [44,66])
    }
    print("Preferred microphone selection, identity, fallback, unplug and reconnect passed")
    let usb = UInt32(kAudioDeviceTransportTypeUSB)
    precondition(MicInput.classify(transport: usb, name: "Wireless Mic Rx", maker: "SZ DJI Technology") == .dji)
    precondition(MicInput.classify(transport: usb, name: "Wireless Mic Rx", maker: "Other") == .other)
    precondition(MicInput.classify(transport: usb, name: "DJI Mic Mini 2", maker: "") == .dji)
    precondition(MicInput.classify(transport: kAudioDeviceTransportTypeVirtual, name: "DJI Mic", maker: "DJI") == .other)
    precondition(MicInput.classify(transport: kAudioDeviceTransportTypeBuiltIn, name: "", maker: "") == .builtIn)
    for trigger in [Trigger.fn, .shortcut, .receiver, .panel] {
        precondition(MicrophoneMode.system.resolve(trigger, devices: []) == .unchanged)
        precondition(MicrophoneMode.byTrigger.resolve(trigger, devices: both) == .select(trigger == .receiver ? 22 : 11))
        precondition(MicrophoneMode.preferDJI.resolve(trigger, devices: both) == .select(22))
        precondition(MicrophoneMode.preferDJI.resolve(trigger, devices: [unrelated,built]) == .select(11))
        precondition(MicrophoneMode.builtIn.resolve(trigger, devices: both) == .select(11))
        precondition(MicrophoneMode.builtIn.resolve(trigger, devices: [dji]) == .blocked(.noBuiltIn))
    }
    precondition(MicrophoneMode.byTrigger.resolve(.receiver, devices: [built]) == .blocked(.noDJI))
    precondition(MicrophoneMode.preferDJI.resolve(.fn, devices: both + [dji]) == .blocked(.ambiguous))
    precondition(MicrophoneMode.byTrigger.resolve(.fn, devices: [built, built]) == .blocked(.ambiguous))
    precondition(ui.microphone.indexOfSelectedItem == 0 && owner.microphoneMode == .system)
    precondition(ui.microphone.itemArray.count == MicrophoneMode.allCases.count)
    precondition(ui.microphone.frame.minY > ui.receiver.frame.maxY)
    precondition(ui.receiver.frame.minY > ui.test.frame.maxY && ui.test.frame.minY > ui.cues.frame.maxY)
    for mode in MicrophoneMode.allCases {
        owner.defaults.set(mode.rawValue, forKey: MicrophoneMode.key)
        ui.refreshInputDevice()
        precondition(ui.preferredInput.isHidden == (mode != .byTrigger))
        precondition(ui.microphone.titleOfSelectedItem == mode.title && ui.microphone.toolTip == mode.detail)
    }
    ui.microphone.selectItem(at: 0)
    ui.changeMicrophone()
    precondition(owner.microphoneMode == .system && owner.defaults.object(forKey: MicrophoneMode.key) == nil)
    owner.defaults.set("unsupported", forKey: MicrophoneMode.key)
    precondition(owner.microphoneMode == .system)
    owner.defaults.removeObject(forKey: MicrophoneMode.key)
    runIsolated {
        var id: UInt32? = 33
        var writes: [UInt32] = []
        var checks = 0
        var devices = both
        var router = MicrophoneRouter(devices: { devices }, current: { id },
            select: { writes.append($0); return true }, pause: { checks += 1; if checks >= 2 { id = 11 } })
        let follow = await router.prepare(.system, source: .fn, original: nil, allowed: { false })
        precondition(follow == .unchanged && writes.isEmpty)
        let canceled = await router.prepare(.byTrigger, source: .fn, original: 33, allowed: { false })
        precondition(canceled == .blocked(.changed) && writes.isEmpty)
        let stale = await router.prepare(.byTrigger, source: .fn, original: 22, allowed: { true })
        precondition(stale == .blocked(.changed) && writes.isEmpty)
        let result = await router.prepare(.byTrigger, source: .fn, original: 33, allowed: { true })
        precondition(result == .select(11) && writes == [11] && checks == 3)
        let repeated = await router.prepare(.builtIn, source: .receiver, original: 11, allowed: { true })
        precondition(repeated == .select(11) && writes == [11])
        var enumerations = 0
        router.devices = { enumerations += 1; return enumerations == 1 ? both : [] }
        let vanished = await router.prepare(.builtIn, source: .fn, original: 11, allowed: { true })
        precondition(vanished == .blocked(.changed) && writes == [11])
        router.devices = { devices }
        router.pause = { id = 33 }
        let changed = await router.prepare(.preferDJI, source: .fn, original: 11, allowed: { true })
        precondition(changed == .blocked(.changed) && writes == [11,22])
        router.pause = { id = 22; devices = [built] }
        let lost = await router.prepare(.preferDJI, source: .fn, original: 33, allowed: { true })
        precondition(lost == .blocked(.changed) && writes == [11,22,22])
        checks = 0
        router.pause = { checks += 1 }
        let timeout = await router.prepare(.builtIn, source: .fn, original: 22, allowed: { true })
        precondition(timeout == .blocked(.unavailable) && checks == 12 && writes == [11,22,22,11])
        router.select = { _ in false }
        let denied = await router.prepare(.builtIn, source: .fn, original: 22, allowed: { true })
        precondition(denied == .blocked(.unavailable) && checks == 12)
    }
    print("Input policy, route selection, readback, interruption and timeout passed")
}
