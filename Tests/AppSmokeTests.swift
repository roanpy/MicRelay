import Cocoa
import ServiceManagement

// Compiled only for the isolated app harness, never into a distribution build.
@MainActor
func runAppSmokeTests() {
    if ProcessInfo.processInfo.environment["MICRELAY_DIRECTORY_CHECK"] == "1" {
        let start = ProcessInfo.processInfo.systemUptime
        let matches = AppSuggestion.installed()
        let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000
        print("Exact local bundle matches", matches.count, "of", AppSuggestion.all.count)
        print("Lookup time (ms)", String(format: "%.2f", elapsed))
        return
    }
    if ProcessInfo.processInfo.environment["MICRELAY_BENCHMARK"] == "1" {
        let domain = "MicRelay.benchmark." + UUID().uuidString
        let storage = UserDefaults(suiteName: domain)!
        defer { storage.removePersistentDomain(forName: domain) }
        let client = Controller(defaults: storage)
        defer { NSStatusBar.system.removeStatusItem(client.item) }
        for count in [0, 100] {
            let rules = Dictionary(uniqueKeysWithValues: (0..<count).map { ("org.example.app\($0)", "system") })
            storage.set(rules, forKey: "appRules")
            let panel = Preferences(owner: client, app: nil)
            for page in SettingsPage.allCases {
                panel.show(page)
                panel.refresh()
                var samples = [Double]()
                for _ in 0..<31 {
                    let start = ProcessInfo.processInfo.systemUptime
                    autoreleasepool { panel.refresh() }
                    samples.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
                }
                samples.sort()
                print("rules=\(count) page=\(page) median_ms=\(String(format: "%.3f", samples[15])) p95_ms=\(String(format: "%.3f", samples[29]))")
            }
        }
        return
    }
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
    testRuntimeGuards()
    let probeWindow = AXUIElementCreateApplication(getpid())
    let probeChild = AXUIElementCreateSystemWide()
    for role: String? in [nil, "AXSheet", "AXDialog", "AXGroup"] {
        for present in [false, true] {
            let plain = Focus.inspectWindow(probeWindow) { node, key in
                if key == kAXChildrenAttribute { return present ? [probeChild] as CFArray : nil }
                guard key == kAXRoleAttribute else { return nil }
                if CFEqual(node, probeWindow) { return "AXWindow" as CFString }
                return role.map { $0 as CFString }
            }
            precondition(plain == (present && role == "AXGroup"))
        }
    }
    testReleaseSelection()
    testUpdateThrottle()
    testUpdateReminder(prefs)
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
    precondition(settings.fn.state == .off && settings.rule.isEnabled && settings.application.selectedItem?.representedObject as? String == NativeApp.codex.rawValue)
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
    settings.rule.selectItem(withTitle: AppRule.menuOnly.title)
    settings.changeRule()
    let restricted = first.profile(for: otherID)
    precondition(restricted.rule == .menuOnly && restricted.route == .system && restricted.submission == nil)
    precondition(restricted.manualHint.contains("Fn") && settings.rule.titleOfSelectedItem == AppRule.menuOnly.title)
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
        settings.show(.apps)
        settings.rule.selectItem(at: 1)
        settings.changeRule()
        let originalTheme = settings.appearance
        func renderSettings(actions: Bool) {
            for (theme, suffix) in [(NSAppearance.Name.darkAqua, ""), (.aqua, "-light")] {
                settings.appearance = NSAppearance(named: theme)
                settings.exportRulesPreview(directory: folder, actionsPage: actions, variant: suffix)
            }
            settings.appearance = originalTheme
        }
        renderSettings(actions: false)
        prefs.set(true, forKey: "submit")
        prefs.set("five", forKey: "delivery")
        prefs.set(NativeApp.codex.rawValue, forKey: "fixedApp")
        prefs.set(MicrophoneMode.byTrigger.rawValue, forKey: MicrophoneMode.key)
        settings.show(.actions)
        precondition(settings.microphone.titleOfSelectedItem == MicrophoneMode.byTrigger.title)
        renderSettings(actions: true)
        for key in ["submit", "delivery", "fixedApp", MicrophoneMode.key] { prefs.removeObject(forKey: key) }
        settings.removeRule()
        settings.show(.general)
    }
    settings.application.selectItem(at: 0)
    settings.changeApplication()
    precondition(first.menu.items.filter { $0.action != nil && $0.action != #selector(Controller.toggleMenuStyle) }.count == (AXIsProcessTrusted() ? 4 : 5))
    precondition(first.menu.item(withTitle: tr("设置…", "Settings…")) != nil)
    precondition(first.menu.items.allSatisfy { $0.submenu == nil })
    precondition(first.menu.items.filter { $0.action != nil }.allSatisfy { $0.image != nil })
    precondition(first.menu.item(withTag: 101)?.title == (AXIsProcessTrusted() ? first.status : tr("需要辅助功能 · 点下方去授权", "Accessibility required · Allow below")))
    precondition(first.menu.item(withTitle: tr("启用语音控制", "Enable voice control"))?.state == .on)
    precondition(first.item.button?.image?.isTemplate == true)
    precondition(!MicMark.appIcon.isTemplate && MicMark.appIcon.size.width == 128)
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let name = "icon_\(points)x\(points)" + (scale == 2 ? "@2x" : "") + ".png"
            let data = try! Data(contentsOf: URL(fileURLWithPath: ".build/MicRelay.iconset/" + name))
            let bitmap = NSBitmapImageRep(data: data)!
            precondition(bitmap.pixelsWide == points * scale && bitmap.pixelsHigh == points * scale)
            precondition(bitmap.colorAt(x: 0, y: 0)!.alphaComponent == 0)
            precondition(bitmap.colorAt(x: points / 2 * scale, y: points / 2 * scale)!.alphaComponent > 0.95)
        }
    }
    precondition(MenuPulse.frames.count == 12 && MenuPulse.frames.allSatisfy { $0.isTemplate && $0.size == MicMark.menuIcon.size })
    precondition(first.statusDot.superview === first.item.button)
    precondition(first.statusDot.hitTest(.zero) == nil)
    precondition(first.menu.items.filter { $0.action == #selector(Controller.toggleMenuStyle) }.count == 1)
    first.toggleMenuStyle()
    precondition(first.monoMenu && first.statusDot.isHidden && first.item.button?.image === MicMark.centeredMenuIcon)
    first.toggleMenuStyle()
    precondition(!first.monoMenu && !first.statusDot.isHidden)
    let pulse = MenuPulse()
    let demo = NSButton()
    pulse.render(demo, recording: true, reduced: false)
    precondition(pulse.animating && demo.image?.isTemplate == true)
    let frame = demo.image
    let frameDeadline = ProcessInfo.processInfo.systemUptime + 2
    while demo.image === frame && ProcessInfo.processInfo.systemUptime < frameDeadline {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.03))
    }
    precondition(demo.image !== frame)
    pulse.render(demo, recording: true, reduced: true)
    precondition(pulse.recording && !pulse.animating && demo.image !== MicMark.menuIcon)
    pulse.render(demo, recording: false)
    precondition(!pulse.recording && !pulse.animating && demo.image === MicMark.menuIcon)
    let readyColor: NSColor = first.lastScope ? .systemGreen : .systemGray
    precondition(first.statusDot.color == (AXIsProcessTrusted() ? readyColor : .systemOrange))
    precondition(first.menu.item(withTag: 101)?.view?.subviews.count == 4)
    precondition(first.menu.items.filter { $0.badge != nil }.count == 1)
    precondition(first.menu.items.allSatisfy { $0.keyEquivalent.isEmpty })
    first.testing = true
    first.menuNeedsUpdate(first.menu)
    precondition(first.menu.item(withTitle: tr("结束测试", "End test")) == nil)
    precondition(first.menu.items.filter { $0.action != nil && $0.action != #selector(Controller.toggleMenuStyle) }.count == (USBReceiver.hasPermission ? 4 : 5) + ((!AXIsProcessTrusted() || !USBReceiver.hasPermission) ? 1 : 0))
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
    panel.render(.excluded, status: "", exclusion: .disabled)
    precondition(panel.quiet && panel.idleDelay < 0.6)
    panel.render(.excluded, status: "")
    precondition(panel.quiet)
    let sample = "org.example.App"
    precondition(PanelExclusion.resolve(front: nil, own: false, invalidLock: false, target: nil, rule: .inherit) == .switching)
    precondition(PanelExclusion.resolve(front: sample, own: true, invalidLock: false, target: nil, rule: .inherit) == .switching)
    precondition(PanelExclusion.resolve(front: sample, own: false, invalidLock: true, target: sample, rule: .inherit) == .locked)
    precondition(PanelExclusion.resolve(front: sample, own: false, invalidLock: false, target: nil, rule: .inherit) == .unconfigured)
    precondition(PanelExclusion.resolve(front: sample, own: false, invalidLock: false, target: nil, rule: .disabled) == .disabled)
    precondition(PanelExclusion.resolve(front: "com.apple.Terminal", own: false, invalidLock: false, target: nil, rule: .inherit) == .restricted)
    panel.render(.ready, status: "")
    precondition(!panel.quiet)
    panel.render(.excluded, status: "")
    if let box = NSScreen.main?.visibleFrame {
        for x in [box.minX + 24, box.maxX - 44 - 24] {
            panel.setFrameOrigin(NSPoint(x: x, y: box.midY))
            panel.collapseIfIdle(pointerInside: true)
            precondition(!panel.tucked)
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
               !panel.frame.contains(NSEvent.mouseLocation), NSEvent.pressedMouseButtons == 0 {
                panel.beginFold()
                precondition(panel.contentView?.layer?.animation(forKey: "fold") != nil)
                panel.render(.recording(false), status: "")
                precondition(panel.contentView?.layer?.animation(forKey: "fold") == nil && !panel.compact)
                panel.render(.excluded, status: "")
            }
            panel.collapseIfIdle(pointerInside: false)
            precondition(panel.tucked && (panel.frame.minX == box.minX || panel.frame.maxX == box.maxX))
            panel.render(.recording(false), status: "")
            panel.collapseIfIdle(pointerInside: false)
            precondition(!panel.compact && !panel.tucked)
            panel.render(.off, status: "")
            panel.updateMode()
            precondition(panel.idleDelay > 0.55)
        }
        for x in [box.minX, box.maxX - 44] {
            panel.setFrameOrigin(NSPoint(x: x, y: box.midY))
            panel.collapseIfIdle(pointerInside: false)
            precondition(panel.tucked && panel.frame.size == EdgeDrop.hitSize && box.contains(panel.frame))
            let drop = panel.contentView!.subviews.compactMap { $0 as? EdgeDrop }.first!
            precondition(drop.bounds.size == EdgeDrop.hitSize && EdgeDrop.visibleSize == NSSize(width: 20, height: 48))
            precondition(drop.atRight == (x != box.minX) && !drop.isHidden && drop.menu === first.menu)
            precondition(drop.draggable && !panel.canBecomeKey)
            precondition(drop.sendAction(drop.action, to: drop.target))
            precondition(!panel.tucked && !panel.compact && !first.voice.observing)
            panel.collapseIfIdle(pointerInside: false)
            precondition(panel.tucked)
            panel.render(.recording(false), status: "")
            precondition(!panel.tucked && !panel.compact && drop.isHidden)
            panel.render(.off, status: "")
            panel.setFrameOrigin(NSPoint(x: box.midX, y: box.midY))
            panel.collapseIfIdle(pointerInside: false)
            precondition(panel.compact && !panel.tucked)
        }
    }
    precondition(panel.contentView!.subviews.compactMap { $0 as? PanelButton }.filter { !$0.isHidden }.count == 1)
    panel.render(.requested, status: "Test")
    precondition(!panel.compact && panel.frame.width == 230)
    precondition(settings.sidebar.selection == .general && settings.rule.isHiddenOrHasHiddenAncestor)
    settings.show(.apps)
    precondition(!settings.rule.isHiddenOrHasHiddenAncestor && settings.dji.isHiddenOrHasHiddenAncestor)
    precondition(settings.sidebar.buttons.count == SettingsPage.allCases.count && SettingsPage.allCases.count == 4)
    for page in SettingsPage.allCases {
        let tab = settings.sidebar.buttons[page.rawValue]
        precondition(tab.sendAction(tab.action, to: tab.target))
        precondition(settings.sidebar.selection == page && tab.state == .on)
        precondition(settings.sidebar.buttons.filter { $0.state == .on }.count == 1)
    }
    settings.show(.actions)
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
    settings.show(.general)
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
    panel.render(.ready, status: "", trial: true)
    if AXIsProcessTrusted() { precondition(texts.contains { $0.stringValue == tr("听写测试", "Dictation test") }) }
    panel.render(.recording(false), status: "", trial: true)
    precondition(texts.contains { $0.stringValue == tr("测试中 · 只停不发", "Test · Stop only") })
    panel.render(.multiple, status: "Test")
    precondition(texts.contains { $0.stringValue == PanelState.multiple.display.title })
    precondition(texts.contains { $0.stringValue == PanelState.multiple.display.hint })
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
    let mic = panel.contentView!.subviews.compactMap { $0 as? PanelButton }.first!
    let drop = panel.contentView!.subviews.compactMap { $0 as? EdgeDrop }.first!
    for v in [40, 55, 70, 88, 100] {
        settings.opacity.integerValue = v
        settings.changeOpacity()
        settings.refresh()
        precondition(settings.opacity.integerValue == v)
        panel.applyAppearance()
        let expected = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? 1 : CGFloat(v) / 100
        precondition(abs(panel.contentView!.layer!.backgroundColor!.alpha - max(0.70, expected)) < 0.001)
        precondition(abs(settings.lensPreview.alphaValue - expected) < 0.001 && settings.sidebar.icon.alphaValue == 1)
        panel.render(.ready, status: "")
        precondition(mic.alphaValue == 1 && abs(drop.alphaValue - expected) < 0.001)
        if let box = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: box.midX, y: box.midY))
            panel.collapseIfIdle(pointerInside: false)
            precondition(panel.compact && !panel.tucked && abs(mic.alphaValue - expected) < 0.001)
        }
        panel.render(.recording(false), status: "")
        precondition(mic.alphaValue == 1)
        panel.render(.check, status: "Check")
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
            precondition(stop.frame.midY == send.frame.midY)
            precondition(stop.frame.midX + send.frame.midX == panel.frame.width)
            precondition(!stop.frame.intersects(send.frame))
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
    precondition(!secondSettings.submit.isEnabled && secondSettings.submit.isHidden && next.auto)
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
    let savedMode = next.busyMode, savedTiming = next.delivery
    precondition(!secondSettings.submit.isEnabled && !next.showQuickBusy)
    next.menuNeedsUpdate(next.menu)
    precondition(next.menu.items.filter { $0.action == #selector(Controller.endTrial) }.count == 1)
    next.endTrial()
    next.menuNeedsUpdate(next.menu)
    precondition(!next.trial && next.auto && next.busyMode == savedMode && next.delivery == savedTiming)
    precondition(next.menu.items.allSatisfy { $0.action != #selector(Controller.endTrial) })
    next.setTrial(true)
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
    let missingTrigger = tr("请在常用中设置触发方式", "Choose a trigger in General")
    let excluded = tr("就绪 · 此应用未启用", "Ready · App not enabled")
    let idle = next.lastScope ? missingTrigger : excluded
    precondition(next.status == idle && !next.enabled && !next.panelShown && !next.fnEnabled)
    next.press()
    precondition(next.status == idle && !next.voice.observing && next.sessionTrigger == nil)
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
    next.sessionPaused()
    next.wake()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.95))
    precondition(next.suspended && !next.listening)
    next.sessionResumed()
    next.sleepNow()
    precondition(next.suspended && !next.listening && !next.testing)
    next.wake()
    // Wait for the scheduled wake callback, not one run-loop iteration.
    // On a busy desktop the main queue can still be pending after 1 s.
    let wakeDeadline = ProcessInfo.processInfo.systemUptime + 5
    while next.suspended && ProcessInfo.processInfo.systemUptime < wakeDeadline {
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }
    precondition(!next.suspended && !next.listening && next.status == (next.lastScope ? missingTrigger : excluded))
    precondition(!TriggerResult.rejected("OK").accepted && TriggerResult.requested("OK").accepted)
    precondition(!runIsolated { await next.voice.trigger(target: getpid(), route: .disabled, autoSend: true) }.accepted)
    precondition(!next.voice.observing)
    precondition(secondSettings.help.action == #selector(Controller.help))
    precondition(secondSettings.sidebar.updates.target === secondSettings)
    precondition(secondSettings.sidebar.updates.action == #selector(Preferences.checkUpdates))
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
    for reason in [ManualReason.recovered, .draft, .blankLine, .attachment, .menu, .editing, .interaction] {
        let result = TriggerResult.preserved(reason)
        precondition(result.noticePhase == .manual && result.phase == nil && !result.accepted)
        precondition(RelayEvent.completion(result) == .preserved(reason))
        panel.render(.requested, status: result.message, phase: result.noticePhase)
        precondition(texts.contains { $0.toolTip == result.message && $0.stringValue == StopPhase.manual.title })
        precondition(texts.contains { $0.stringValue == StopPhase.manual.detail })
    }
    for reason in [ManualReason.device, .unobservable, .unknownCount, .controls, .toolbar, .noSession, .editor] {
        precondition(TriggerResult.preserved(reason).noticePhase == nil)
    }
    precondition(StopPhase.dispatched(nil) == .uncertain)
    for action in [ComposerAction.send, .steer, .queue] {
        let phase = StopPhase.dispatched(action)
        precondition(phase.detail != StopPhase.returned.detail && phase.symbol != "xmark")
    }
    for phase in StopPhase.allCases {
        let result = TriggerResult.feedback(phase)
        precondition(result.accepted == (phase != .uncertain && phase != .textRemaining))
        panel.render(result.accepted ? .requested : .check, status: result.message, phase: phase)
        precondition(mic.frame.width == (result.accepted ? 34 : 48))
        precondition(texts.contains { $0.stringValue == phase.title })
        precondition(texts.contains { $0.stringValue == phase.detail && $0.accessibilityLabel() == phase.detail })
        if phase != .stopping && phase != .checking {
            precondition(mic.accessibilityLabel()?.contains(phase.title) == true)
        }
    }
    if let folder = ProcessInfo.processInfo.environment["MICRELAY_PREVIEW"] {
        exportCandidates(panel, prefs: prefs, directory: folder)
    }
    print("Menu, panel, app rules, sleep/wake and preferences passed", Language.chinese ? "zh" : "en")
}

@MainActor
private func testReleaseSelection() {
    func release(_ tag: String, _ draft: Bool = false, _ beta: Bool = true,
                 _ root: String = "https://github.com/roanpy/MicRelay/releases/download") -> [String: Any] {
        let base = "MicRelay-0.9.9-beta-build45-universal.dmg"
        return ["tag_name": tag, "draft": draft, "prerelease": beta, "assets":
            [base, base + ".sha256"].map { ["name": $0, "browser_download_url": root + "/" + tag + "/" + $0,
                "state": "uploaded", "digest": "sha256:" + String(repeating: "a", count: 64)] }]
    }
    func lookup(_ rows: [[String: Any]], _ build: Int = 44) throws -> BetaUpdate? {
        try BetaUpdate.available(in: JSONSerialization.data(withJSONObject: rows), version: "0.9.9", build: build)
    }
    let tag = "v0.9.9-beta.45"
    let mixed = [release("v1.3.1", false, false), release("v0.9.9-beta.50", true),
                 release("v0.9.9-beta.9"), release(tag)]
    do { _ = try lookup([release(tag), release("v0.9.10-beta.45")]); preconditionFailure("Duplicate build") }
    catch BetaUpdate.Failure.incomplete {} catch { preconditionFailure("Unexpected failure") }
    let assets = release(tag)["assets"] as! [[String: String]]
    for asset in assets {
        var duplicate = release(tag)
        duplicate["assets"] = assets + [asset]
        do { _ = try lookup([duplicate]); preconditionFailure("Duplicate asset") }
        catch BetaUpdate.Failure.incomplete {} catch { preconditionFailure("Unexpected failure") }
    }
    let chosen = try! lookup(mixed)
    precondition(chosen?.build == 45 && chosen?.download.host == "github.com")
    precondition(chosen?.digest.count == 64 && chosen?.checksum.lastPathComponent.hasSuffix(".dmg.sha256") == true)
    try! testVerifiedDownload(chosen!)
    precondition(try! lookup(mixed, 45) == nil)
    precondition(try! lookup([release("v0.9.8-beta.100")]) == nil)
    let mixedVersions = mixed + [release("v0.9.8-beta.100")]
    precondition(try! lookup(mixedVersions)?.build == 45)
    precondition(try! lookup(mixedVersions.reversed())?.build == 45)
    var incomplete = release(tag)
    incomplete["assets"] = []
    for bad in [release(tag, false, true, "https://example.org"), incomplete, release(tag + "/a"),
                release("v1.3.1", false, false)] {
        do { _ = try lookup([bad]); preconditionFailure("Untrusted beta release") } catch {}
    }
}

@MainActor
private func testVerifiedDownload(_ beta: BetaUpdate) throws {
    precondition(BetaUpdate.isAssetHost(URL(string: "https://release-assets.githubusercontent.com/example")!))
    for address in ["http://release-assets.githubusercontent.com/file", "https://example.com",
                    "https://release-assets.githubusercontent.com.example.org/a",
                    "https://user@release-assets.githubusercontent.com/file",
                    "https://release-assets.githubusercontent.com:9000/"] {
        precondition(!BetaUpdate.isAssetHost(URL(string: address)!))
    }
    let file = beta.download.lastPathComponent
    let line = beta.digest + "  " + file
    try beta.verifyChecksum(Data((line + "\n").utf8))
    for bad in [line + "\n" + line, line + ".txt", "", String(repeating: "0", count: 64) + "  " + file] {
        do { try beta.verifyChecksum(Data(bad.utf8)); preconditionFailure("Bad checksum accepted") }
        catch BetaUpdate.DownloadError.integrity {}
    }
    let directory = URL(fileURLWithPath: ".build", isDirectory: true).appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: directory) }
    do { _ = try beta.saveVerified(Data("wrong".utf8), to: directory); preconditionFailure("Corrupt DMG saved") }
    catch BetaUpdate.DownloadError.integrity {}
    precondition(try! FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
    let valid = BetaUpdate(version: beta.version, build: beta.build, download: beta.download,
        page: beta.page, checksum: beta.checksum, digest: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    let original = directory.appendingPathComponent(file)
    try Data("keep".utf8).write(to: original)
    let copy = try valid.saveVerified(Data("abc".utf8), to: directory)
    precondition((try! Data(contentsOf: original)) == Data("keep".utf8))
    precondition(copy != original && (try! Data(contentsOf: copy)) == Data("abc".utf8))
    precondition(try! copy.resourceValues(forKeys: [.quarantinePropertiesKey]).quarantineProperties != nil)
    let offer = UpdatePrompt.result(.success(beta), build: 44)
    let suite = "MicRelay.updates." + UUID().uuidString
    let storage = UserDefaults(suiteName: suite)!
    defer { storage.removePersistentDomain(forName: suite) }
    offer.accessoryView = ReminderOptions(reminder: UpdateReminder(defaults: storage), available: beta.build)
    precondition(offer.buttons.count == 3 && offer.buttons.last?.keyEquivalent == "\u{1b}")
    for prompt in [offer, UpdatePrompt.result(.success(nil), build: 45),
                   UpdatePrompt.result(.failure(BetaUpdate.Failure.incomplete), build: 44),
                   UpdatePrompt.failure(BetaUpdate.DownloadError.integrity),
                   UpdatePrompt.failure(BetaUpdate.DownloadError.write),
                   UpdatePrompt.failure(BetaUpdate.DownloadError.tooLarge),
                   UpdatePrompt.failure(BetaUpdate.Failure.unavailable)] {
        precondition(prompt.buttons[1].title == UpdatePrompt.github)
        precondition(prompt === offer || prompt.buttons.count == 2)
        prompt.layout()
        if let extra = prompt.accessoryView {
            precondition(extra.bounds.width >= extra.subviews.map { $0.frame.maxX }.max()!)
        }
        for button in prompt.buttons {
            precondition(button.frame.width >= button.intrinsicContentSize.width - 2, button.title)
        }
    }
    if let folder = ProcessInfo.processInfo.environment["MICRELAY_RULE_PREVIEW"] {
        offer.window.appearance = NSAppearance(named: .aqua)
        offer.layout()
        let view = offer.window.contentView!
        view.layoutSubtreeIfNeeded()
        let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: rep)
        let name = Language.chinese ? "update-zh.png" : "update-en.png"
        let canvas = NSImage(size: view.bounds.size)
        canvas.lockFocus()
        NSColor.white.setFill()
        view.bounds.fill()
        let snapshot = NSImage(size: view.bounds.size)
        snapshot.addRepresentation(rep)
        snapshot.draw(in: view.bounds, from: .zero, operation: .sourceOver, fraction: 1)
        canvas.unlockFocus()
        try NSBitmapImageRep(data: canvas.tiffRepresentation!)!.representation(using: .png, properties: [:])!
            .write(to: URL(fileURLWithPath: folder).appendingPathComponent(name))
    }
    print("Update prompts, asset host, checksum, quarantine and download collision passed")
}

@MainActor
private func testUpdateReminder(_ defaults: UserDefaults) {
    let notice = UpdateReminder(defaults: defaults)
    let now = Date(timeIntervalSince1970: 1_750_000_000)
    precondition(!notice.enabled && !notice.due(at: now))
    notice.checked(at: now, available: 49)
    precondition(defaults.object(forKey: "checkedAt") == nil && notice.notice(current: 48) == nil)
    let options = ReminderOptions(reminder: notice, available: 49)
    let noRelease = ReminderOptions(reminder: notice, available: nil)
    precondition(noRelease.subviews.count == 1 && !options.skip.isEnabled)
    for button in [options.weekly, options.skip] {
        precondition(options.bounds.contains(button.frame) && button.intrinsicContentSize.width <= button.frame.width)
    }
    precondition(!options.skip.frame.intersects(options.weekly.frame))
    options.weekly.performClick(nil)
    precondition(notice.enabled && options.skip.isEnabled && notice.due(at: now))
    notice.checked(at: now, available: 49)
    precondition(notice.notice(current: 48) == 49 && notice.notice(current: 49) == nil)
    precondition(!notice.due(at: now.addingTimeInterval(UpdateReminder.week - 1)))
    precondition(notice.due(at: now.addingTimeInterval(UpdateReminder.week)))
    precondition(notice.due(at: now.addingTimeInterval(-1)))
    options.skip.performClick(nil)
    precondition(notice.skipped == 49 && notice.notice(current: 48) == nil)
    notice.checked(at: now, available: 50)
    precondition(notice.notice(current: 48) == 50)
    notice.attempted(at: now.addingTimeInterval(UpdateReminder.week))
    precondition(notice.notice(current: 48) == 50 && !notice.due(at: now.addingTimeInterval(UpdateReminder.week)))
    let retry = now.addingTimeInterval(UpdateReminder.week + UpdateReminder.failureDelay)
    precondition(!notice.due(at: retry.addingTimeInterval(-1)) && notice.due(at: retry))
    precondition(defaults.object(forKey: "checkedAt") as? Date == now)
    notice.checked(at: now, available: nil)
    precondition(defaults.object(forKey: "attemptedAt") == nil)
    precondition(notice.notice(current: 48) == nil)
    options.weekly.performClick(nil)
    precondition(!notice.enabled && !options.skip.isEnabled && notice.skipped == 0)
    precondition(defaults.object(forKey: "checkedAt") == nil && defaults.object(forKey: "availableBuild") == nil)
    print("Weekly opt-in, skip, expiry and opt-out passed")
}

@MainActor
private func testUpdateThrottle() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    func response(_ status: Int, _ headers: [String:String], url: URL = BetaUpdate.feed) -> HTTPURLResponse {
        HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers)!
    }
    let limited = runIsolated {
        let gate = UpdateThrottle()
        let cases: [(HTTPURLResponse, TimeInterval)] = [
            (response(403, ["x-ratelimit-remaining":"0", "x-ratelimit-reset":"1800000150"]), 150),
            (response(429, ["Retry-After":"45"]), 45),
            (response(429, [:]), 60),
            (response(403, ["Retry-After":"90", "X-RateLimit-Remaining":"0", "X-RateLimit-Reset":"1800000040"]), 90),
            (response(403, ["X-RateLimit-Remaining":"0", "X-RateLimit-Reset":"1"]), 60),
            (response(429, ["Retry-After":"9999999999999999999999"]), 60)
        ]
        for (http, wait) in cases {
            do { try await gate.validate(http, at: now); preconditionFailure("Limit ignored") }
            catch let limit as UpdateThrottle.Limited { precondition(limit.retryAt == now.addingTimeInterval(wait)) }
            catch { preconditionFailure("Wrong error type") }
            do { try await gate.allow(at: now.addingTimeInterval(wait-1)); preconditionFailure("Early request") }
            catch let limit as UpdateThrottle.Limited { precondition(limit.retryAt == now.addingTimeInterval(wait)) }
            catch { preconditionFailure("Wrong cooldown") }
            try! await gate.allow(at: now.addingTimeInterval(wait))
        }
        for http in [response(403, [:]), response(503, ["Retry-After":"12"]),
                     response(429, [:], url: BetaUpdate.releases)] {
            do { try await gate.validate(http, at: now); preconditionFailure("Unexpected HTTP success") }
            catch BetaUpdate.Failure.unavailable {}
            catch { preconditionFailure("Not a GitHub feed limit") }
        }
        try! await gate.validate(response(200, ["X-RateLimit-Remaining":"0"]), at: now)
        try! await gate.allow(at: now)
        return UpdateThrottle.Limited(retryAt: now)
    }
    let prompt = UpdatePrompt.result(.failure(limited), build: 51)
    precondition(prompt.buttons.count == 2 && prompt.buttons[1].title == UpdatePrompt.github)
    precondition(prompt.messageText.contains("GitHub"))
    precondition(prompt.informativeText.contains(DateFormatter.localizedString(from: now, dateStyle: .short, timeStyle: .medium)))
    print("GitHub quota, retry time, cooldown, expiry and release link passed")
}

@MainActor
private func testRuntimeGuards() {
    var pause = Suspension()
    precondition(!pause.resume(.system))
    precondition(pause.pause(.session) && !pause.pause(.session))
    precondition(pause.pause(.system))
    precondition(!pause.resume(.session))
    precondition(!pause.resume(.session))
    precondition(pause.resume(.system))
    precondition(!pause.resume(.system) && !pause.resume(.session))
    for _ in 0..<1000 {
        precondition(pause.pause(.system) && pause.pause(.session))
        precondition(!pause.resume(.system) && !pause.resume(.system))
        precondition(pause.resume(.session) && !pause.resume(.session))
    }
    let inputs = InputChanges()
    precondition(!inputs.matches(7, current: 7) && !inputs.matches(nil, current: nil))
    inputs.start {}
    precondition(inputs.matches(7, current: 7) && !inputs.matches(7, current: 8))
    precondition(!inputs.matches(nil, current: nil) && !inputs.matches(7, current: nil))
    inputs.stop()
    precondition(!inputs.matches(7, current: 7))
    print("1,000 overlapping wake cycles and input monitor lifecycle passed")
    let folder = URL(fileURLWithPath: ".build").appendingPathComponent(UUID().uuidString)
    try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: folder) }
    var lease = InstanceLease(in: folder)
    precondition(lease != nil && InstanceLease(in: folder) == nil)
    lease = nil
    precondition(InstanceLease(in: folder) != nil)
    print("Overlapping sleep and session pauses, duplicate lease passed")
}
