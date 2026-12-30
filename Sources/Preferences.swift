import AppKit
import CoreAudio
import ServiceManagement
import UniformTypeIdentifiers

// Capture the originating app before
// the preferences window receives focus.
@MainActor
final class Preferences: NSPanel, NSWindowDelegate {
    private typealias Grid = SettingsGrid
    unowned let owner: Controller
    let application = NSPopUpButton()
    let checkButton = NSButton()
    let appTarget = NSButton()
    let nextStep = NSButton()
    private var displayedStep: SetupStep?
    let manualCard = ManualRuleCard()
    var useSystem: NSButton { manualCard.useSystem }
    private let addButton = NSButton()
    private let removeButton = NSButton()
    private var originalAppID: String?
    private var appID: String? { application.selectedItem?.representedObject as? String }
    let route = NSPopUpButton()
    let rule = NSPopUpButton()
    let submit = RelaySwitch()
    let busy = NSPopUpButton()
    let fn = RelaySwitch()
    let dji = RelaySwitch()
    let floating = RelaySwitch()
    let test = NSButton()
    let dashboard = AccessDashboard(frame: SettingsGrid.page)
    var diagnose: NSButton { dashboard.accessibilityButton }
    var inputAccess: NSButton { dashboard.monitoringButton }
    let sidebar: SettingsSidebar
    var reminderTask: Task<Void, Never>?
    private var firstActivation = true
    private let pageTitle = NSTextField(labelWithString: "")
    let pageDetail = NSTextField(labelWithString: "")
    let overview = RuleOverview(frame: NSRect(x: Grid.page.minX, y: Grid.page.maxY + 6, width: Grid.page.width, height: 34))
    let lensPreview = NSImageView()
    private let footer = NSTextField(labelWithString: tr("更改自动保存", "Changes save automatically"))
    private var finishCard: NSBox?
    private var optionalSendRows = [NSView]()
    private let opacityValue = NSTextField(labelWithString: "")
    let targetPicker = NSPopUpButton()
    let timing = NSPopUpButton()
    let pin = NSButton()
    let trial = RelaySwitch()
    private let exportButton = NSButton()
    private let importButton = NSButton()
    private let targetHint = NSTextField(wrappingLabelWithString: "")
    private let timingHint = NSTextField(labelWithString: "")
    private var originalWindow: WindowLock?
    private let actions = NSView()
    private let general = NSView()
    private let apps = NSView()
    private var sendRows = [NSView]()
    private var linkRows = [NSView]()
    let record = NSButton()
    let appRecord = NSButton()
    let restoreKey = NSButton()
    private let appKeyLabel = NSTextField(labelWithString: "")
    let bookmarkButton = NSButton()
    private var recordingApp: String?
    private let device = NSTextField(labelWithString: "")
    private let note = NSTextField(labelWithString: "")
    private var recordingKey = false
    var capturingShortcut: Bool { recordingKey }
    let cues = RelaySwitch()
    let recent = NSButton()
    private var rules: [AppRule] {
        AppRule.choices(for: appID, systemOnly: owner.systemOnly, saved: owner.rule(for: appID))
    }
    let automatic = RelaySwitch()
    let opacity = NSSlider(value: 88, minValue: 40, maxValue: 100, target: nil, action: nil)
    private let opacityLabel = NSTextField(labelWithString: "")
    let login = RelaySwitch()
    let receiver = NSPopUpButton()
    let microphone = NSPopUpButton()
    let preferredInput = NSButton()
    var help: NSButton { sidebar.help }
    private let approve = NSButton()
    private let fnLabel = NSTextField(labelWithString: "")

    init(owner: Controller, app: NSRunningApplication?) {
        self.owner = owner
        sidebar = SettingsSidebar(owner: owner, height: Grid.window.height)
        let target = app?.processIdentifier == getpid() ? nil : app
        originalWindow = WindowLock.capture(target)
        super.init(contentRect: Grid.window,
                   styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        title = tr("MicRelay 设置", "MicRelay Settings")
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        delegate = self
        titlebarAppearsTransparent = true
        // Let AppKit inset the traffic lights and preserve their native hit targets.
        toolbarStyle = .unified
        titlebarSeparatorStyle = .none
        toolbar = NSToolbar(identifier: "MicRelay.Settings")
        toolbar?.allowsUserCustomization = false
        titleVisibility = .hidden
        let root = contentView!
        sidebar.install(in: root)
        sidebar.updates.target = self
        sidebar.onSelect = { [weak self] page in self?.show(page) }
        pageTitle.font = .systemFont(ofSize: 22, weight: .bold)
        pageTitle.frame = NSRect(x: Grid.page.minX - 2, y: Grid.page.maxY + 54, width: Grid.page.width, height: 32)
        root.addSubview(pageTitle)
        checkButton.title = tr("兼容性自检…", "Check setup…")
        checkButton.bezelStyle = .rounded
        checkButton.image = NSImage(systemSymbolName: "stethoscope", accessibilityDescription: nil)
        checkButton.imagePosition = .imageLeading
        checkButton.imageHugsTitle = true
        checkButton.target = self
        checkButton.action = #selector(checkSetup)
        checkButton.frame = Grid.headerAction
        checkButton.toolTip = tr("只检查所选应用的配置，不启动听写。", "Check the selected app without starting dictation.")
        root.addSubview(checkButton)
        appTarget.bezelStyle = .rounded
        appTarget.imagePosition = .imageLeading
        appTarget.imageHugsTitle = true
        appTarget.target = self
        appTarget.action = #selector(toggleAppTarget)
        appTarget.frame = Grid.headerAction.offsetBy(dx: -Grid.headerAction.width - 8, dy: 0)
        root.addSubview(appTarget)
        nextStep.bezelStyle = .rounded
        nextStep.frame = checkButton.frame
        nextStep.target = self
        nextStep.action = #selector(advanceSetup)
        root.addSubview(nextStep)
        pageDetail.lineBreakMode = .byTruncatingTail
        pageDetail.font = .systemFont(ofSize: 12)
        pageDetail.textColor = .secondaryLabelColor
        pageDetail.frame = NSRect(x: Grid.page.minX - 2, y: Grid.page.maxY + 23, width: Grid.page.width, height: 19)
        root.addSubview(pageDetail)
        overview.targetButton.target = self
        overview.targetButton.action = #selector(editTarget)
        overview.finishButton.target = self
        overview.finishButton.action = #selector(editEffectiveRule)
        root.addSubview(overview)
        for page in [general, apps, actions] {
            page.frame = Grid.page
            root.addSubview(page)
        }
        root.addSubview(dashboard)
        dashboard.install(in: root, panel: self, owner: owner)
        var view = general
        @discardableResult
        func group(_ title: String, _ symbol: String, _ rect: NSRect) -> GlassCard {
            let y = Grid.heading(rect)
            let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
            icon.symbolConfiguration = .init(pointSize: 12, weight: .medium)
            icon.contentTintColor = Grid.accent
            icon.frame = NSRect(x: 1, y: y - 9, width: 18, height: 18)
            icon.setAccessibilityElement(false)
            view.addSubview(icon)
            let heading = NSTextField(labelWithString: title)
            heading.font = .systemFont(ofSize: 12, weight: .semibold)
            heading.textColor = .labelColor
            heading.frame = NSRect(x: 22, y: y - 9, width: ceil(heading.intrinsicContentSize.width) + 4, height: 18)
            view.addSubview(heading)
            let box = GlassCard(frame: rect)
            view.addSubview(box)
            return box
        }
        func divider(_ y: CGFloat) {
            let line = NSBox(frame: NSRect(x: Grid.inset, y: y, width: Grid.textWidth, height: 1))
            line.boxType = .separator
            view.addSubview(line)
        }
        func headerAction(_ button: NSButton, symbol: String, label: String, card: NSRect,
                          trailing: CGFloat, action: Selector, primary: Bool = true) {
            let color = primary ? Grid.accent : NSColor.secondaryLabelColor
            button.title = label
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            button.imagePosition = .imageLeading
            button.imageHugsTitle = true
            button.isBordered = false
            button.alignment = .right
            button.contentTintColor = color
            button.attributedTitle = NSAttributedString(string: label, attributes: [
                .font: NSFont.systemFont(ofSize: 11.5, weight: .medium), .foregroundColor: color
            ])
            button.target = self
            button.action = action
            button.sizeToFit()
            let width = ceil(button.frame.width) + 6
            button.frame = NSRect(x: trailing - width, y: Grid.heading(card) - 11, width: width, height: 22)
            view.addSubview(button)
        }
        func row(_ text: String, _ control: NSControl, _ y: CGFloat, _ action: Selector,
                 _ field: NSTextField? = nil) {
            let label = field ?? NSTextField(labelWithString: "")
            label.stringValue = text
            label.lineBreakMode = .byTruncatingTail
            let end = control is RelaySwitch ? Grid.trailing - 68 : Grid.column - 10
            label.frame = NSRect(x: Grid.inset - 2, y: y - 10, width: end - Grid.inset + 2, height: 19)
            label.toolTip = text
            view.addSubview(label)
            control.target = self
            control.action = action
            control.setAccessibilityLabel(text)
            control.sizeToFit()
            let w: CGFloat = control is RelaySwitch ? control.frame.width : Grid.controlWidth
            control.frame = NSRect(x: Grid.trailing - w, y: y - control.frame.height/2, width: w, height: control.frame.height)
            view.addSubview(control)
        }
        group(tr("触发方式", "Triggers"), "keyboard", Grid.first)
        record.title = tr("录入快捷键", "Record shortcut")
        record.bezelStyle = .rounded
        row(tr("全局快捷键", "Global shortcut"), record, 368, #selector(beginRecording))
        record.toolTip = tr("点按后输入组合键，删除键清除，Esc 取消。", "Click to record. Delete clears. Esc cancels.")
        note.frame = Grid.text(334)
        note.font = .systemFont(ofSize: 11.5)
        note.textColor = .secondaryLabelColor
        view.addSubview(note)
        divider(323)
        row(tr("双击 Fn", "Double Fn"), fn, 301, #selector(changeFn), fnLabel)
        row(tr("DJI 麦克风按键", "DJI microphone button"), dji, 261, #selector(changeDJI))
        group(tr("悬浮窗与启动", "Floating control and startup"), "macwindow", Grid.second)
        row(tr("显示悬浮按钮", "Show floating button"), floating, 166, #selector(changeFloating))
        row(tr("空闲时收起悬浮窗", "Collapse when idle"), automatic, 121, #selector(changePanelMode))
        opacity.isContinuous = true
        row(tr("浮窗不透明度", "Panel opacity"), opacity, 76, #selector(changeOpacity), opacityLabel)
        refreshLensPreview()
        lensPreview.imageScaling = .scaleProportionallyUpOrDown
        lensPreview.frame = NSRect(x: Grid.column, y: 60, width: 32, height: 32)
        lensPreview.toolTip = tr("空闲图标预览", "Idle icon preview")
        view.addSubview(lensPreview)
        opacity.frame.origin.x = lensPreview.frame.maxX + 8
        opacity.frame.size.width = Grid.trailing - 48 - opacity.frame.minX
        opacityValue.alignment = .right
        opacityValue.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        opacityValue.frame = NSRect(x: Grid.trailing - 42, y: 67, width: 44, height: 18)
        view.addSubview(opacityValue)
        opacity.toolTip = tr("图标与水滴同步调整。文字背景至少 70%，录音操作保持清晰。", "Adjusts the icon and droplet. Text background stays at least 70%. Recording controls stay clear.")
        divider(53)
        row(tr("登录时启动", "Launch at login"), login, 31, #selector(changeLogin))
        approve.title = tr("前往批准…", "Approve…")
        approve.bezelStyle = .rounded
        approve.target = owner
        approve.action = #selector(Controller.approve)
        approve.frame = NSRect(x: Grid.column, y: 15, width: 124, height: 32)
        view.addSubview(approve)

        view = apps
        group(tr("听写方式", "Dictation"), "waveform", Grid.first)
        route.addItems(withTitles: [tr("自动选择", "Automatic"), tr("仅 macOS 听写", "macOS Dictation only"), tr("仅已启用的应用", "Enabled apps only")])
        row(tr("全局范围", "Global scope"), route, 365, #selector(changeRoute))
        headerAction(addButton, symbol: "plus.circle", label: tr("添加应用…", "Add app…"),
                     card: Grid.first, trailing: Grid.page.width, action: #selector(addApplication))
        headerAction(removeButton, symbol: "minus.circle", label: tr("移除规则", "Remove rule"),
                     card: Grid.first, trailing: addButton.frame.minX - 12, action: #selector(removeRule), primary: false)
        divider(341)
        if let target, let id = target.bundleIdentifier, Route.configurable(id) {
            originalAppID = id
            selectApp(id, name: target.localizedName)
        }
        for app in NativeApp.presets { insertApp(app.name, id: app.rawValue) }
        for id in owner.configuredIDs where Route.configurable(id) && item(for: id) == nil {
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            insertApp(url.map { FileManager.default.displayName(atPath: $0.path) } ?? id, id: id)
        }
        if let id = owner.fixedID, Route.configurable(id) {
            selectApp(id, name: owner.fixedName)
        }
        else { application.selectItem(at: 0) }
        application.target = self
        application.action = #selector(changeApplication)
        application.setAccessibilityLabel(tr("应用", "App"))
        application.frame = NSRect(x: Grid.inset, y: 303, width: Grid.column - Grid.inset - 12, height: 26)
        view.addSubview(application)
        rule.target = self
        rule.action = #selector(changeRule)
        rule.setAccessibilityLabel(tr("听写方式", "Dictation mode"))
        rule.frame = NSRect(x: Grid.column, y: 303, width: Grid.controlWidth, height: 26)
        view.addSubview(rule)
        appRecord.bezelStyle = .rounded
        appRecord.title = tr("跟随全局", "Use global")
        appRecord.toolTip = tr("仅替换此应用的触发键。点按录入，删除键恢复全局。固定目标时在所有应用中使用目标的组合键。", "Overrides this app’s trigger. Click to record, Delete to inherit. A fixed target uses its shortcut across apps.")
        row(tr("应用快捷键", "App shortcut"), appRecord, 267, #selector(beginAppRecording), appKeyLabel)
        restoreKey.title = tr("恢复全局", "Use global")
        restoreKey.setAccessibilityLabel(tr("仅恢复全局快捷键", "Restore global shortcut only"))
        restoreKey.toolTip = tr("只移除专属快捷键，保留听写方式和发送设置。", "Remove only the app shortcut. Keep dictation and send settings.")
        restoreKey.isBordered = false
        restoreKey.font = .systemFont(ofSize: 11.5, weight: .medium)
        restoreKey.contentTintColor = Grid.accent
        restoreKey.target = self
        restoreKey.action = #selector(restoreAppShortcut)
        restoreKey.frame = NSRect(x: Grid.column - 90, y: 255, width: 80, height: 24)
        appKeyLabel.frame.size.width = restoreKey.frame.minX - appKeyLabel.frame.minX - 4
        view.addSubview(restoreKey)

        finishCard = group(tr("结束与发送", "Finish and send"), "paperplane", Grid.second)
        let firstSend = view.subviews.count
        row(tr("停止后自动发送", "Auto-send after dictation"), submit, 169, #selector(changeSubmit))
        let firstOptional = view.subviews.count
        busy.addItems(withTitles: BusyMode.allCases.map(\.title))
        row(tr("任务进行中", "When busy"), busy, 131, #selector(changeBusy))
        busy.toolTip = tr("插队引导优先用插队按钮。仅显示排队时，核实 Codex 设置后用一次 ⌘Return。", "Steer uses the Steer button or one verified ⌘Return when only Queue is shown.")
        timing.addItems(withTitles: Delivery.allCases.map(\.title))
        row(tr("提交时机", "Send timing"), timing, 93, #selector(changeTiming))
        optionalSendRows = Array(view.subviews.dropFirst(firstOptional))
        timingHint.frame = Grid.text(12)
        timingHint.font = .systemFont(ofSize: 11.5)
        timingHint.textColor = .secondaryLabelColor
        timingHint.lineBreakMode = .byTruncatingTail
        view.addSubview(timingHint)
        sendRows = Array(view.subviews.dropFirst(firstSend))
        let firstLink = view.subviews.count
        bookmarkButton.bezelStyle = .rounded
        bookmarkButton.title = tr("设置链接…", "Set link…")
        row(tr("常用对话", "Saved chat"), bookmarkButton, 55, #selector(editBookmark))
        linkRows = Array(view.subviews.dropFirst(firstLink))
        manualCard.install(in: view, target: self, owner: owner)

        view = actions
        group(tr("控制目标", "Target"), "scope", Grid.first)
        row(tr("目标应用", "Application"), targetPicker, 370, #selector(changeTarget))
        pin.bezelStyle = .rounded
        row(tr("窗口定位", "Window"), pin, 333, #selector(changePin))
        targetHint.frame = Grid.text(283, 32)
        targetHint.font = .systemFont(ofSize: 11.5)
        targetHint.textColor = .secondaryLabelColor
        view.addSubview(targetHint)
        divider(280)
        row(tr("仅测试启停（退出后恢复）", "Test without sending"), trial, 259, #selector(changeTrial))

        trial.toolTip = tr("只测试听写启停。结束测试或退出后恢复发送设置。", "Test start and stop only. Ending the test or quitting restores your send settings.")
        trial.setAccessibilityHelp(trial.toolTip)
        group(tr("麦克风", "Microphone"), "dot.radiowaves.left.and.right", Grid.second)
        headerAction(recent, symbol: "clock.arrow.circlepath", label: tr("最近操作…", "Recent activity…"),
                     card: Grid.second, trailing: Grid.page.width, action: #selector(showHistory))
        receiver.addItems(withTitles: ReceiverProfile.supported.map { $0.title })
        microphone.addItems(withTitles: MicrophoneMode.allCases.map { $0.title })
        row(tr("听写收音", "Input policy"), microphone, 171, #selector(changeMicrophone))
        for (item, mode) in zip(microphone.itemArray, MicrophoneMode.allCases) { item.toolTip = mode.detail }
        device.frame = Grid.text(137)
        device.font = .systemFont(ofSize: 12)
        device.textColor = .secondaryLabelColor
        device.lineBreakMode = .byTruncatingTail
        view.addSubview(device)
        preferredInput.title = tr("首选麦克风…", "Preferred mic…")
        preferredInput.bezelStyle = .rounded
        preferredInput.controlSize = .small
        preferredInput.target = self
        preferredInput.action = #selector(editPreferredInput)
        preferredInput.frame = NSRect(x: Grid.trailing - 118, y: 135, width: 118, height: 23)
        preferredInput.toolTip = tr("选择 Fn、快捷键和悬浮按钮使用的麦克风。",
                                    "Choose the microphone for Fn, hotkeys and the floating control.")
        preferredInput.setAccessibilityHelp(preferredInput.toolTip)
        view.addSubview(preferredInput)
        divider(128)
        row(tr("接收器", "Receiver"), receiver, 107, #selector(changeReceiver))
        test.bezelStyle = .rounded
        row(tr("DJI 按键检测", "DJI button test"), test, 71, #selector(testButton))
        test.toolTip = tr("只统计 DJI 短按次数，不录音、不发送。", "Count short DJI presses only. No dictation or sending.")
        test.setAccessibilityHelp(test.toolTip)
        divider(51)
        row(tr("DJI 提示音", "DJI sounds"), cues, 28, #selector(changeCues))
        cues.toolTip = tr("默认关闭。提示音可能被麦克风收录。", "Off by default. Sounds may be picked up by the mic.")
        for (i, button) in [importButton, exportButton].enumerated() {
            button.title = i == 0 ? tr("导入规则…", "Import rules…") : tr("导出规则…", "Export rules…")
            button.bezelStyle = .rounded
            button.frame = Grid.footerAction(i)
            button.target = self
            button.action = i == 0 ? #selector(importRules) : #selector(exportRules)
            root.addSubview(button)
        }
        footer.frame = NSRect(x: Grid.page.minX - 2, y: 19, width: 276, height: 18)
        footer.font = .systemFont(ofSize: 11)
        footer.textColor = .secondaryLabelColor
        root.addSubview(footer)
        let done = NSButton(title: tr("完成", "Done"), target: self, action: #selector(finish))
        done.bezelStyle = .rounded
        done.keyEquivalent = "\r"
        done.frame = Grid.footerAction()
        root.addSubview(done)
        show(.general)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(refreshOpacityLabel),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
    }

    private func item(for id: String) -> NSMenuItem? {
        application.itemArray.first { ($0.representedObject as? String) == id }
    }

    func insertApp(_ name: String, id: String?) {
        if let id, item(for: id) != nil { return }
        let entry = NSMenuItem(title: id.map { AppSuggestion.displayName($0, fallback: name) } ?? name, action: nil, keyEquivalent: "")
        entry.representedObject = id
        entry.toolTip = id
        application.menu?.addItem(entry)
    }

    // Selecting a bundle never changes its rule or launches the application.
    @discardableResult
    func selectApp(_ id: String, name: String?) -> Bool {
        guard Route.configurable(id) else { return false }
        let preset = NativeApp.presets.first { $0.rawValue == id }
        insertApp(preset?.name ?? name ?? id, id: id)
        application.select(item(for: id))
        return true
    }

    @objc private func addApplication() {
        let menu = suggestionMenu(AppSuggestion.installed(), owner: owner)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: 0), in: addButton)
    }

    @objc func pickSuggested(_ option: NSMenuItem) {
        guard let id = option.representedObject as? String, let entry = AppSuggestion.find(id),
              selectApp(id, name: entry.title) else { return }
        changeApplication()
    }

    @objc func enableSystem() {
        guard sidebar.selection == .apps, !useSystem.isHiddenOrHasHiddenAncestor,
              let id = appID, owner.route(for: id) == .disabled,
              rules.contains(.system), !NativeApp.presets.contains(where: { $0.rawValue == id }) else { return }
        applyRule(.system, for: id)
    }

    @objc func chooseApp() {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.applicationBundle]
        picker.allowsMultipleSelection = false
        picker.canChooseDirectories = false
        picker.directoryURL = FileManager.default.urls(for: .applicationDirectory, in: .localDomainMask).first
        picker.message = tr("选取应用后，请在右侧设置听写方式。", "Choose an app, then select its dictation mode.")
        guard picker.runModal() == .OK, let url = picker.url else { return }
        guard let id = Bundle(url: url)?.bundleIdentifier,
              selectApp(id, name: FileManager.default.displayName(atPath: url.path)) else {
            let alert = NSAlert()
            alert.messageText = tr("无法添加此应用", "This app is unavailable")
            alert.informativeText = tr("请选取具有应用标识的普通应用，终端和 MicRelay 自身除外。", "Choose an identifiable app other than a terminal or MicRelay.")
            alert.runModal()
            return
        }
        refresh()
    }

    @objc func restoreAppShortcut() {
        guard sidebar.selection == .apps, !recordingKey, let id = appID,
              owner.shortcutSelection(for: id).source == .app else { return }
        owner.setShortcut(nil, for: id)
        refresh()
    }

    @objc func removeRule() {
        guard let id = appID, owner.configuredIDs.contains(id), owner.ruleStore.entries != nil else { return }
        if owner.appShortcuts[id] != nil { owner.setShortcut(nil, for: id) }
        if let error = owner.setRule(.inherit, for: id) { fileError(error); return }
        if id != owner.fixedID && id != originalAppID && !NativeApp.presets.contains(where: { $0.rawValue == id }),
           let entry = item(for: id) {
            application.menu?.removeItem(entry)
            application.selectItem(at: 0)
        }
        refresh()
    }

    #if SMOKE_TEST
    // Render synthetic values only. Never include device names or live permissions.
    func exportRulesPreview(directory: String, actionsPage: Bool = false, variant: String = "") {
        let view = contentView!
        if actionsPage {
            device.stringValue = tr("系统默认输入 · 示例麦克风", "Default input · Example microphone")
            test.title = tr("开始计数", "Start counting")
        }
        defer { refresh() }
        let frame = view.bounds
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        let capture = view.bitmapImageRepForCachingDisplay(in: frame)!
        view.cacheDisplay(in: frame, to: capture)
        let canvas = NSImage(size: frame.size)
        canvas.lockFocus()
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            NSColor.windowBackgroundColor.setFill()
            NSRect(origin: .zero, size: frame.size).fill()
        }
        capture.draw(in: NSRect(origin: .zero, size: frame.size),
                     from: NSRect(origin: .zero, size: capture.size), operation: .sourceOver,
                     fraction: 1, respectFlipped: false, hints: nil)
        canvas.unlockFocus()
        let file = (actionsPage ? "actions" : "rules") + variant + (Language.chinese ? "-zh.png" : "-en.png")
        let png = NSBitmapImageRep(data: canvas.tiffRepresentation!)!.representation(using: .png, properties: [:])!
        try! png.write(to: URL(fileURLWithPath: directory).appendingPathComponent(file))
    }
    #endif

    @objc private func editTarget() { show(.actions) }
    /// Refresh the snapshot on explicit reopen only. A background app switch
    /// must never retarget a rule being edited or change an existing lock.
    func updateOrigin(_ app: NSRunningApplication) {
        originalWindow = WindowLock.capture(app)
        originalAppID = app.bundleIdentifier.flatMap { Route.configurable($0) ? $0 : nil }
        if let id = originalAppID {
            let name = NativeApp.presets.first { $0.rawValue == id }?.name ?? app.localizedName
            insertApp(name ?? id, id: id)
        }
        refresh()
    }

    @objc func editEffectiveRule() {
        if owner.trial || owner.testing || (owner.needsLock && owner.windowLock?.valid != true) {
            show(.actions)
            return
        }
        guard let id = owner.fixedID ?? originalAppID, selectApp(id, name: nil) else {
            show(.actions)
            return
        }
        show(.apps)
    }

    @objc private func checkSetup() {
        guard sidebar.selection == .apps, !recordingKey, attachedSheet == nil, let id = appID else { return }
        let sheet = SetupSheet.make(owner.setupCheck(for: id), name: application.title, id: id)
        sheet.beginSheetModal(for: self) { [weak self] result in
            if result == .alertSecondButtonReturn { self?.show(.access) }
        }
    }

    func show(_ page: SettingsPage) {
        recordingKey = false
        recordingApp = nil
        deviceLabels.invalidate()
        lastReport = nil
        sidebar.selection = page
        nextStep.isHidden = page != .general
        footer.stringValue = tr("更改自动保存", "Changes save automatically")
        footer.lineBreakMode = .byTruncatingTail
        footer.toolTip = nil
        footer.isHidden = page == .apps || page == .access
        checkButton.isHidden = page != .apps
        appTarget.isHidden = page != .apps
        importButton.isHidden = page != .apps
        exportButton.isHidden = page != .apps
        overview.isHidden = page != .general
        pageDetail.isHidden = page == .general
        pageTitle.stringValue = page.title
        pageDetail.textColor = .secondaryLabelColor
        pageDetail.stringValue = page.detail
        pageDetail.toolTip = nil
        general.isHidden = page != .general
        apps.isHidden = page != .apps
        actions.isHidden = page != .actions
        dashboard.isHidden = page != .access
        dashboard.restart.isHidden = dashboard.isHidden
        dashboard.refreshButton.isHidden = dashboard.isHidden
        refresh()
    }

    // Rebuild only the menu presentation. No cached decision is used to
    // activate a target or authorize dictation.
    private struct TargetOptions: Equatable {
        let ids: [String]
        let rules: [String: String]
        let fixed: String?
        let system: Bool
        let scoped: Bool
    }
    private var lastOptions: TargetOptions?

    private func refreshActions() {
        let stored = owner.ruleStore.entries
        let ids = application.itemArray.compactMap { $0.representedObject as? String }
        let options = (stored as? [String: String]).map {
            TargetOptions(ids: ids, rules: $0, fixed: owner.fixedID, system: owner.systemOnly, scoped: owner.scoped)
        }
        if options == nil || options != lastOptions {
            lastOptions = options
            targetPicker.removeAllItems()
            targetPicker.addItem(withTitle: tr("跟随前台应用", "Follow active app"))
            let fixed = owner.fixedID
            let choices = application.itemArray.compactMap { entry -> (String, String)? in
                guard let id = entry.representedObject as? String,
                      id == fixed || owner.route(for: id) != .disabled else { return nil }
                return (id, entry.title)
            }
            func add(_ id: String, _ title: String) {
                let option = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                option.representedObject = id
                option.toolTip = id
                targetPicker.menu?.addItem(option)
            }
            for (id, title) in choices { add(id, title) }
            if let fixed, !ids.contains(fixed) { add(fixed, owner.fixedName ?? fixed) }
        }
        targetPicker.select(targetPicker.itemArray.first { $0.representedObject as? String == owner.fixedID })
        targetPicker.toolTip = owner.fixedID
        pin.title = owner.needsLock ? tr("解除窗口锁定", "Unlock window") : tr("锁定刚才的窗口", "Lock previous window")
        pin.isEnabled = owner.needsLock || (originalWindow != nil && owner.route(for: originalAppID) != .disabled &&
                        (owner.fixedID == nil || originalAppID == owner.fixedID))
        if owner.needsLock {
            targetHint.stringValue = owner.windowLock?.valid == true
                ? tr("已锁定窗口，不锁定其中的对话。重启或关窗后请解除并重新锁定。", "Window locked, not a specific chat. Unlock and re-lock after relaunching or closing it.")
                : tr("原窗口已失效。请解除锁定，在目标窗口打开设置后重新锁定。", "Window unavailable. Unlock, then open settings from the desired window and lock again.")
        } else if let id = owner.fixedID {
            targetHint.stringValue = owner.route(for: id) == .disabled
                ? tr("此应用已停用。请在“应用规则”页启用，或选择跟随前台。", "App disabled. Enable it in App rules or follow the active app.")
                : tr("其他应用在前台时也会接管按键并切换到目标。首次启动需选好输入框再按。", "Triggers work across apps and bring this app forward. After launch, focus the editor and press again.")
        } else {
            targetHint.stringValue = tr("仅控制已启用的前台应用。要锁定窗口，请从目标窗口打开设置。", "Only enabled apps respond. To lock a window, open settings from it.")
        }
        trial.state = owner.trial ? .on : .off
        trial.isEnabled = !owner.testing
    }

    private func refreshRuleActions(hasRules: Bool? = nil) {
        bookmarkButton.title = owner.bookmark == nil ? tr("设置链接…", "Set link…") : tr("编辑链接…", "Edit link…")
        bookmarkButton.toolTip = tr("仅用菜单跳转。锁定窗口或固定其他应用时暂停。", "Open from the menu only. Unavailable with a window lock or a different fixed target.")
        exportButton.isEnabled = hasRules ?? (owner.ruleStore.entries?.isEmpty == false)
        useSystem.isEnabled = rule.isEnabled
        exportButton.toolTip = tr("仅导出“应用规则”页单独设置的规则，不含默认项。", "Only explicit rules in App rules are exported.")
    }

    private func refreshProfile(_ profile: AppProfile) {
        let policy = profile.submission
        for view in sendRows { view.isHidden = policy == nil }
        let expanded = policy?.enabled == true
        for view in optionalSendRows { view.isHidden = !expanded }
        for view in linkRows {
            view.isHidden = !profile.supportsBookmark
            let y: CGFloat = policy == nil ? 74 : (expanded ? 55 : 131)
            view.frame.origin.y = y - view.frame.height / 2
        }
        timingHint.frame.origin.y = expanded ? 12 : 88
        let bottom: CGFloat
        if policy != nil {
            manualCard.hide()
            bottom = expanded ? Grid.second.minY : 76
        } else {
            bottom = manualCard.render(profile, id: appID, name: application.title)
        }
        finishCard?.frame = Grid.finishCard(bottom: bottom)
        submit.isEnabled = policy != nil && !owner.trial
        submit.state = policy?.enabled == true ? .on : .off
        busy.isEnabled = policy?.enabled == true && !owner.trial
        busy.selectItem(at: policy?.mode.rawValue ?? BusyMode.manual.rawValue)
        timing.isEnabled = busy.isEnabled
        timing.selectItem(at: Delivery.allCases.firstIndex(of: policy?.delivery ?? .confirm) ?? 0)
        timingHint.stringValue = owner.trial ? tr("听写测试中 · 暂停发送，结束后恢复。", "Testing · Automatic submission is off.")
            : !timing.isEnabled ? tr("自动发送已关闭，停止后文字保留在输入框。", "Auto-send is off. The text stays in the editor.")
            : policy?.delivery == .confirm ? tr("在 20 秒内用同一方式确认，超时保留文字。", "Repeat the same trigger within 20s or keep the draft.")
            : policy?.delivery == .immediate ? tr("核对通过后直接提交。已有草稿只停止。", "Submit after checks. Existing drafts stay manual.")
            : tr("转写稳定后开始倒计时。再按一次取消，保留文字。", "Countdown starts after checks. Press again to cancel.")
        timingHint.toolTip = timingHint.stringValue
    }

    @objc private func editBookmark() {
        guard owner.profile(for: appID).supportsBookmark else { return }
        let alert = NSAlert()
        alert.messageText = tr("Codex 常用对话", "Saved Codex chat")
        alert.informativeText = tr("填入本机对话链接或 UUID。仅在本机保存 ID，菜单只负责打开对话。锁定窗口或固定其他应用时暂停。", "Enter a local chat link or UUID. Only the ID is stored locally. The menu opens the chat without dictating. Unavailable with a window lock or a different fixed target.")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 360, height: 26))
        field.placeholderString = "codex://threads/…"
        field.stringValue = owner.bookmark?.url.absoluteString ?? ""
        field.setAccessibilityLabel(alert.messageText)
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        alert.addButton(withTitle: tr("保存", "Save"))
        alert.addButton(withTitle: tr("取消", "Cancel"))
        if owner.bookmark != nil { alert.addButton(withTitle: tr("移除", "Remove")) }
        while true {
            switch alert.runModal() {
            case .alertFirstButtonReturn:
                guard let saved = CodexBookmark(field.stringValue) else {
                    alert.informativeText = tr("请输入有效 UUID 或 codex://threads/UUID，不支持参数或新建对话。", "Enter a UUID or codex://threads/UUID. Parameters and new-chat links are not supported.")
                    continue
                }
                owner.defaults.set(saved.id, forKey: "codexBookmark")
            case .alertThirdButtonReturn: owner.defaults.removeObject(forKey: "codexBookmark")
            default: return
            }
            refreshRuleActions()
            return
        }
    }

    @objc func toggleAppTarget() {
        guard sidebar.selection == .apps, !recordingKey, let id = appID else { return }
        if owner.needsLock { show(.actions); return }
        owner.chooseTarget(owner.fixedID == id ? nil : id)
        refresh()
    }

    @objc func changeTarget() {
        owner.chooseTarget(targetPicker.selectedItem?.representedObject as? String)
        refresh()
    }
    @objc func changePin() {
        if owner.needsLock { owner.chooseTarget(owner.fixedID) }
        else if let originalWindow, let originalAppID, pin.isEnabled { owner.chooseTarget(originalAppID, lock: originalWindow) }
        refresh()
    }
    @objc func changeTiming() {
        guard timing.isEnabled, !owner.trial, let policy = owner.profile(for: appID).submission,
              policy.enabled, Delivery.allCases.indices.contains(timing.indexOfSelectedItem) else { return }
        policy.setTiming(Delivery.allCases[timing.indexOfSelectedItem])
        owner.reset()
        refresh()
    }
    @objc func changeTrial() {
        owner.setTrial(trial.state == .on)
        refresh()
    }

    @objc func changeDJI() { owner.toggle(); refresh() }
    @objc func changeFloating() { owner.togglePanel(); refresh() }
    @objc func testButton() {
        owner.test()
        refresh()
        if owner.testing { finish() }
    }

    // Only describe the configured rule, never claim the target is focused
    // or that a physical receiver is available while this panel is open.
    private func setupStep(_ access: DisplayAccess, binding: FnBinding) -> SetupStep {
        let id = owner.fixedID ?? originalAppID
        let key = id.map { owner.triggerShortcut(front: $0) != nil } ?? (Shortcut(owner.defaults) != nil)
        let independent = owner.panelShown || key || (owner.fnEnabled && binding == .free)
        return SetupStep.State(active: owner.active, counting: owner.testing, trial: owner.trial,
            accessible: access.accessibility, lockExpired: owner.needsLock && owner.windowLock?.valid != true,
            appEnabled: id != nil && owner.route(for: id) != .disabled,
            hasTrigger: independent || owner.enabled, hasIndependentTrigger: independent,
            usesDJI: owner.enabled, inputAllowed: owner.enabled && access.input,
            knownReceiver: ReceiverProfile.configured(owner.defaults) != nil).next
    }

    @objc func advanceSetup() {
        guard sidebar.selection == .general, !recordingKey, attachedSheet == nil, let step = displayedStep else { return }
        // If a grant or setting changed under the pointer, refresh rather than
        // performing an action different from the visible label.
        guard step == setupStep(DisplayAccess(), binding: FnShortcut.binding) else { deviceLabels.invalidate(); refresh(); return }
        switch step {
        case .paused: owner.toggleMaster()
        case .counter: owner.test()
        case .accessibility: owner.openAccessibility(); return
        case .input: owner.openInput(); return
        case .target, .receiver: show(.actions); return
        case .app:
            if let id = owner.fixedID ?? originalAppID { _ = selectApp(id, name: nil) }
            show(.apps)
            return
        case .trigger: beginRecording(); return
        case .tryDictation, .endTrial:
            trial.state = step == .tryDictation ? .on : .off
            changeTrial()
            if step == .tryDictation && owner.trial { finish() }
            return
        }
        refresh()
    }

    private func refreshSummary() {
        guard sidebar.selection == .general else { return }
        let id = owner.fixedID ?? originalAppID
        let config = FnShortcut.configuration
        fnLabel.stringValue = config.nativeDoubleFn
            ? tr("双击 Fn · 系统听写占用", "Double Fn · macOS Dictation")
            : config.binding == .free
            ? tr("双击 Fn 控制听写", "Double Fn for dictation")
            : tr("双击 Fn · 系统占用或不可用", "Double Fn · In use or unavailable")
        let labels = deviceLabels.read()
        let step = setupStep(labels, binding: config.binding)
        displayedStep = step
        nextStep.title = step.title
        let hint = step == .endTrial && owner.auto && owner.codexCanSubmit
            ? tr("结束测试后恢复 Codex 自动发送", "End test to restore Codex auto-send.")
            : step == .tryDictation && owner.enabled && !labels.input
            ? tr("可先测试其他方式。DJI 需在「权限与检查」授权", "Test without DJI. Enable it in Access & keys.")
            : step.hint
        nextStep.toolTip = hint
        nextStep.setAccessibilityHelp(hint)
        nextStep.isEnabled = !recordingKey
        footer.stringValue = hint
        footer.toolTip = hint
        let target = id.flatMap { item(for: $0)?.title } ?? owner.fixedName ?? tr("前台应用", "Active app")
        let profile = owner.profile(for: id)
        let key = id == nil ? Shortcut(owner.defaults) : owner.triggerShortcut(front: id)
        let triggers = TriggerSummary(fn: owner.fnEnabled && config.binding == .free, receiver: owner.enabled, shortcut: key?.title, panel: owner.panelShown)
        let result: String
        if !owner.active { result = tr("语音控制已暂停", "Voice control paused") }
        else if owner.testing { result = tr("按键测试中 · 只计数", "Testing · Count only") }
        else if owner.needsLock && owner.windowLock?.valid != true { result = tr("需重新锁定窗口", "Re-lock window") }
        else if owner.trial && id == nil { result = tr("仅测试启停", "Start/stop test") }
        else if id == nil { result = tr("按应用规则处理", "Per-app rules") }
        else { result = profile.summary(trial: owner.trial) }
        let fixed = owner.fixedID != nil
        let scope = fixed ? tr("固定", "Fixed") : tr("前台", "Active")
        let context = fixed ? tr("固定目标", "Fixed target") : tr("打开设置时的前台应用", "Active app when settings opened")
        overview.trigger.stringValue = triggers.compact
        overview.trigger.toolTip = triggers.detail
        overview.trigger.setAccessibilityLabel(triggers.detail)
        overview.targetButton.title = id == nil ? target : scope + " · " + target
        let targetHint = context + " · " + target + " · " + tr("切换目标", "Change target")
        overview.targetButton.toolTip = targetHint
        overview.targetButton.setAccessibilityLabel(targetHint)
        overview.indicateTest(owner.trial || owner.testing)
        overview.finishButton.title = result
        let editControls = owner.trial || owner.testing || (owner.needsLock && owner.windowLock?.valid != true) || id == nil
        let ruleHint = result + " · " + (editControls ? tr("查看操作与设备", "Show controls") : tr("编辑应用规则", "Edit app rules"))
        overview.finishButton.toolTip = ruleHint
        overview.finishButton.setAccessibilityLabel(ruleHint)
    }

    private var deviceLabels = DeviceLabels()
    private func refreshDevices() {
        let snapshot = deviceLabels.read()
        let inputGranted = snapshot.input
        test.title = owner.testing ? tr("结束计数", "Stop counting") : tr("开始计数", "Start counting")
        if !owner.testing && !inputGranted {
            test.title = tr("前往授权…", "Allow access…")
        }
        refreshInputDevice()
        cues.state = owner.soundEnabled ? .on : .off
        receiver.selectItem(at: ReceiverProfile.supported.firstIndex { $0 == ReceiverProfile.configured(owner.defaults) } ?? -1)
    }

    // Reuse a display report only across redraws in one visit. Permission
    // labels expire on page entry, reactivation and explicit recheck.
    private var lastReport: (time: TimeInterval, trial: Bool, value: ShortcutReport)?

    @objc func refreshChecks() {
        deviceLabels.invalidate()
        lastReport = nil
        if sidebar.selection == .access { refreshDashboard() }
    }

    func showAccessStatus(_ access: DisplayAccess) {
        let required = owner.enabled || owner.testing
        dashboard.updatePermissions(access, required: required)
        pageDetail.stringValue = AccessDashboard.guidance(access, required: required)
        pageDetail.toolTip = pageDetail.stringValue
    }

    private func refreshDashboard() {
        showAccessStatus(deviceLabels.read())
        let now = ProcessInfo.processInfo.systemUptime
        if let lastReport, lastReport.trial == owner.trial, now - lastReport.time < 1 {
            dashboard.updateChecks(lastReport.value, restartAllowed: owner.canRelaunch)
            return
        }
        let report = ShortcutReport(owner: owner)
        lastReport = (now, owner.trial, report)
        dashboard.updateChecks(report, restartAllowed: owner.canRelaunch)
    }

    @objc func editGlobalKey() {
        show(.general)
        if record.isEnabled { beginRecording() }
    }

    @objc func inspectCodex() {
        guard attachedSheet == nil else { return }
        let id = NativeApp.codex.rawValue
        let alert = NSAlert()
        alert.messageText = tr("Codex 快捷键", "Codex shortcuts")
        alert.informativeText = tr("仅读取配置，不会触发听写或发送。", "Configuration only. No dictation or messages.")
        alert.accessoryView = SetupSheet.content(ShortcutReport(owner: owner).details, id: id)
        alert.addButton(withTitle: tr("完成", "Done"))
        alert.addButton(withTitle: SettingsPage.apps.title)
        alert.beginSheetModal(for: self) { [weak self] result in
            if result == .alertSecondButtonReturn {
                _ = self?.selectApp(id, name: "Codex")
                self?.show(.apps)
            }
        }
    }

    func refresh() {
        if sidebar.selection == .access { refreshDashboard(); return }
        refreshSummary()
        dji.state = owner.enabled ? .on : .off
        floating.state = owner.panelShown ? .on : .off
        test.isEnabled = owner.active
        dji.isEnabled = owner.active
        if sidebar.selection == .actions { refreshDevices() }
        route.selectItem(at: owner.scoped ? 2 : (owner.systemOnly ? 1 : 0))
        checkButton.isEnabled = appID != nil && !recordingKey
        // Snapshot just this render. Never reuse for a rule change or dispatch.
        let entries = owner.ruleStore.entries
        let selected = appID.map { AppRuleStore.resolve($0, in: entries) } ?? .inherit
        rule.isEnabled = appID != nil && entries != nil
        application.toolTip = appID
        removeButton.isEnabled = rule.isEnabled && appID.map { entries?[$0] != nil || owner.appShortcuts[$0] != nil } == true
        removeButton.toolTip = tr("移除规则和此应用的快捷键，恢复默认方式。", "Remove this app’s rule and shortcut to restore defaults.")
        let options = AppRule.choices(for: appID, systemOnly: owner.systemOnly, saved: selected)
        let titles = options.map { choice -> String in
            if choice == .inherit && owner.scoped, let id = appID {
                return id == NativeApp.codex.rawValue ? tr("原生听写（默认）", "Native (default)") : tr("停用（默认）", "Off (default)")
            }
            if (choice == .antigravity || choice == .buttons || choice == .nativeButton) && owner.systemOnly { return tr("当前仅系统听写", "macOS only (override)") }
            return choice.title
        }
        if rule.itemTitles != titles {
            rule.removeAllItems()
            rule.addItems(withTitles: titles)
        }
        rule.selectItem(at: options.firstIndex(of: selected) ?? 0)
        rule.toolTip = appID == NativeApp.codex.rawValue
            ? tr("仅 Codex 默认原生方式可自动发送。按钮启动模式仍使用 Esc 停止，手动发送。", "Only default native Codex supports auto-send. Button mode uses Esc to stop and keeps the draft.")
            : tr("手动发送。按钮模式需在输入框旁识别到唯一的开始或停止听写按钮。", "Send manually. Button mode requires a unique Start or Stop dictation control beside the editor.")
        refreshProfile(AppProfile(id: appID, rule: selected, systemOnly: owner.systemOnly, scoped: owner.scoped, defaults: owner.defaults))
        refreshRuleActions(hasRules: entries?.isEmpty == false)
        if sidebar.selection == .actions { refreshActions() }
        record.isEnabled = owner.active && !owner.testing
        if sidebar.selection == .apps, let id = appID { refreshAppKey(id) }
        fn.isEnabled = owner.active
        fn.state = owner.fnEnabled ? .on : .off
        guard sidebar.selection == .general else { return }
        if !recordingKey {
            let saved = Shortcut(owner.defaults)
            record.title = saved?.title ?? tr("录入快捷键", "Record shortcut")
            if !owner.active {
                note.stringValue = tr("已暂停。请从菜单栏启用语音控制。", "Paused. Enable voice control from the menu bar.")
            } else if saved == nil && owner.defaults.object(forKey: "shortcut") != nil {
                note.stringValue = tr("全局快捷键无效，请重新录入或按 Delete 清除。", "Invalid shortcut. Record again or press Delete to clear.")
            } else if saved != nil && owner.inScope && !owner.settingsBusy &&
                        owner.shortcut.current == nil && !owner.testing {
                note.stringValue = tr("快捷键不可用，请重新设置。", "Shortcut unavailable. Choose another.")
            } else {
                note.stringValue = tr("无需 DJI。点按后录入，删除键清除，Esc 取消。", "No DJI required. Click to set, Delete to clear, Esc to cancel.")
            }
        }
        opacity.integerValue = Int((FloatingPanel.opacity(owner.defaults, reduceTransparency: false) * 100).rounded())
        refreshOpacityLabel()
        automatic.state = owner.defaults.bool(forKey: "manualPanel") ? .off : .on
        let status = deviceLabels.read().loginStatus
        login.state = status == .enabled ? .on : .off
        approve.isHidden = status != .requiresApproval
    }

    private func refreshAppKey(_ id: String) {
        let selection = owner.shortcutSelection(for: id)
        let profile = owner.profile(for: id)
        let info = RulePresentation(selection: selection, profile: profile, id: id,
            fixedID: owner.fixedID, trial: owner.trial,
            rulesReadable: owner.ruleStore.entries != nil)
        let fixed = owner.fixedID == id
        let locked = owner.needsLock
        appTarget.title = locked ? tr("管理窗口锁定", "Window lock…")
            : fixed ? tr("跟随前台", "Follow active") : tr("固定此应用", "Pin this app")
        appTarget.image = NSImage(systemSymbolName: locked ? "lock" : fixed ? "pin.slash" : "pin", accessibilityDescription: nil)
        appTarget.isEnabled = !recordingKey && (locked || fixed || profile.route != .disabled)
        appTarget.toolTip = locked ? tr("在「操作与设备」管理锁定的窗口。", "Manage the locked window in Controls.")
            : fixed ? tr("恢复跟随前台，不改动应用规则。", "Follow the active app and keep this rule.")
            : profile.route == .disabled ? tr("请先选择听写方式。", "Choose a dictation mode first.")
            : tr("从其他应用触发时先切回此应用。只固定应用，不指定对话。", "Switch back to this app when triggered elsewhere. Does not pin a chat.")
        restoreKey.isHidden = selection.source != .app || recordingKey
        appRecord.isEnabled = record.isEnabled && selection.source != .unreadable &&
            (profile.route != .disabled || selection.source == .app)
        if !recordingKey { appRecord.title = info.keyTitle }
        if recordingKey {
            pageDetail.stringValue = tr("按组合键录入，Delete 恢复全局，Esc 取消。", "Press a shortcut. Delete restores global. Esc cancels.")
        } else if !owner.active {
            pageDetail.stringValue = tr("语音控制已暂停。更改会保存，恢复后生效。", "Paused. Edits take effect when voice control resumes.")
        } else if owner.testing {
            pageDetail.stringValue = tr("正在检测按键，暂不听写或发送。", "Counting button presses. Dictation and sending are paused.")
        } else if owner.needsLock && owner.windowLock?.valid != true {
            pageDetail.stringValue = tr("原窗口已失效，请在「操作与设备」重新锁定。", "Window unavailable. Lock it again in Controls.")
        } else {
            pageDetail.stringValue = info.hint
        }
        pageDetail.textColor = !recordingKey && info.needsAttention ? .labelColor : .secondaryLabelColor
        pageDetail.toolTip = pageDetail.stringValue
    }

    @objc func beginAppRecording() {
        guard appRecord.isEnabled, let appID else { return }
        recordingApp = appID
        recordingKey.toggle()
        checkButton.isEnabled = !recordingKey
        guard recordingKey else { refresh(); return }
        appRecord.title = tr("按组合键 · 删除键清除", "Press keys · Delete clears")
        refreshAppKey(appID)
    }
    @objc func beginRecording() {
        recordingApp = nil
        recordingKey.toggle()
        nextStep.isEnabled = !recordingKey
        checkButton.isEnabled = appID != nil && !recordingKey
        guard recordingKey else { refresh(); return }
        record.title = tr("按下组合键…", "Press shortcut…")
        note.stringValue = tr("两个以上修饰键 + 字母、数字或空格。Esc 取消。", "Use 2+ modifiers and a letter, number or Space. Esc cancels.")
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard recordingKey, event.type == .keyDown else { return super.performKeyEquivalent(with: event) }
        if !event.isARepeat { capture(event.keyCode, flags: event.modifierFlags) }
        return true
    }

    override func sendEvent(_ event: NSEvent) {
        guard recordingKey else { super.sendEvent(event); return }
        if event.type == .keyDown {
            if !event.isARepeat { capture(event.keyCode, flags: event.modifierFlags) }
            return
        }
        let button = recordingApp == nil ? record : appRecord
        if event.type == .leftMouseDown && !button.bounds.contains(button.convert(event.locationInWindow, from: nil)) {
            recordingKey = false
            refresh()
        }
        super.sendEvent(event)
    }

    func capture(_ code: UInt16, flags: NSEvent.ModifierFlags) {
        guard recordingKey else { return }
        if code == 53 || (recordingApp != nil && appID != recordingApp) { recordingKey = false; refresh(); return }
        if [51,117].contains(code) && flags.intersection(Shortcut.modifiers).isEmpty {
            owner.setShortcut(nil, for: recordingApp)
        } else {
            guard let key = Shortcut(code: code, flags: flags) else {
                if recordingApp != nil { appRecord.title = tr("两个修饰键 + 字母等", "2 modifiers + a key") }
                else { note.stringValue = tr("请用至少两个修饰键 + 字母、数字或空格。", "Use 2+ modifiers and a letter, number or Space.") }
                return
            }
            if let issue = owner.setShortcut(key, for: recordingApp) {
                if recordingApp != nil { appRecord.title = issue.message }
                else { note.stringValue = issue.message + tr(" · 原设置未变，Esc 取消", " · Unchanged · Esc cancels") }
                return
            }
        }
        recordingKey = false
        refresh()
    }

    func windowDidResignKey(_ notification: Notification) {
        cancelReminder()
        owner.resumeKeyboardIfNeeded()
        recordingKey = false
        refresh()
    }

    @objc func changeRoute() {
        switch route.indexOfSelectedItem {
        case 0: owner.useAuto()
        case 1: owner.useSystem()
        default: owner.useScoped()
        }
        refresh()
    }
    @objc func changeApplication() { recordingKey = false; refresh() }
    @objc func changeRule() {
        guard let appID, rules.indices.contains(rule.indexOfSelectedItem) else { return }
        applyRule(rules[rule.indexOfSelectedItem], for: appID)
    }

    private func applyRule(_ selected: AppRule, for appID: String) {
        let error = owner.setRule(selected, for: appID)
        refresh()
        if let error { fileError(error) }
    }
    @objc func changeReceiver() {
        guard ReceiverProfile.supported.indices.contains(receiver.indexOfSelectedItem) else { return }
        owner.changeDevice(ReceiverProfile.supported[receiver.indexOfSelectedItem])
        refresh()
    }
    @objc func changeBusy() {
        guard busy.isEnabled, let mode = BusyMode(rawValue: busy.indexOfSelectedItem) else { return }
        owner.setBusyMode(mode, for: appID)
        refresh()
    }
    @objc func changeSubmit() { if submit.isEnabled { owner.toggleSubmission(for: appID) }; refresh() }
    @objc func changeFn() {
        let recordInstead = owner.fnSettings()
        refresh()
        if recordInstead { beginRecording() }
    }
    private var lensAppearance: NSAppearance.Name?
    private func refreshLensPreview() {
        let appearance = lensPreview.effectiveAppearance
        guard lensPreview.image == nil || lensAppearance != appearance.name else { return }
        lensAppearance = appearance.name
        lensPreview.image = NSImage(size: NSSize(width: 44, height: 44), flipped: false) { _ in
            appearance.performAsCurrentDrawingAppearance {
                MicMark.drawControl(ready: true)
            }
            return true
        }
    }
    @objc private func refreshOpacityLabel() {
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        opacityLabel.stringValue = reduced ? tr("系统已降低透明度", "Reduce Transparency") : tr("浮窗与图标不透明度", "Panel & icon opacity")
        opacity.setAccessibilityLabel(opacityLabel.stringValue)
        opacityValue.stringValue = reduced ? "100%" : "\(opacity.integerValue)%"
        opacity.isEnabled = !reduced && owner.panelShown
        automatic.isEnabled = owner.panelShown
        refreshLensPreview()
        lensPreview.alphaValue = reduced ? 1 : CGFloat(opacity.integerValue) / 100
    }
    @objc func changeOpacity() {
        owner.defaults.set(opacity.integerValue, forKey: "panelOpacity")
        refreshOpacityLabel()
        owner.updatePanelOpacity()
    }
    @objc func changePanelMode() {
        owner.defaults.set(automatic.state == .off, forKey: "manualPanel")
        owner.updatePanelMode()
    }
    @objc func changeLogin() { owner.login(); deviceLabels.invalidate(); refresh() }
    func refreshInputDevice() {
        guard sidebar.selection == .actions else { return }
        microphone.selectItem(at: MicrophoneMode.allCases.firstIndex(of: owner.microphoneMode) ?? 0)
        microphone.toolTip = owner.microphoneMode.detail
        microphone.setAccessibilityHelp(microphone.toolTip)
        microphone.isEnabled = !owner.testing && !owner.voice.observing && !owner.runner.busy
        preferredInput.isHidden = owner.microphoneMode != .byTrigger
        preferredInput.isEnabled = microphone.isEnabled
        device.frame = Grid.text(137)
        if !preferredInput.isHidden { device.frame.size.width -= 128 }
        device.stringValue = tr("系统默认输入 · ", "Default input · ") + InputDevice.name
        device.toolTip = device.stringValue
    }
    @objc func editPreferredInput() {
        guard sidebar.selection == .actions, attachedSheet == nil, owner.microphoneMode == .byTrigger,
              !owner.testing, !owner.voice.observing, !owner.runner.busy else { return }
        let saved = PreferredMic.read(owner.defaults)
        let picker = PreferredMicPicker(saved: saved, devices: InputDevice.availableInputs() ?? []) {
            InputDevice.text($0, kAudioObjectPropertyName)
        }
        let alert = NSAlert()
        alert.messageText = tr("Fn、快捷键和悬浮按钮", "Fn, hotkeys and floating button")
        alert.informativeText = tr(
            "开始听写时切换系统输入，结束后不切回。首选设备离线时默认不启动听写。DJI 按键仍用接收器。",
            "Changes the system input at start and leaves it selected. If unavailable, dictation stays off by default. DJI presses still use the receiver.")
        alert.accessoryView = picker
        alert.addButton(withTitle: tr("保存", "Save"))
        alert.addButton(withTitle: tr("取消", "Cancel")).keyEquivalent = "\u{1b}"
        alert.beginSheetModal(for: self) { [weak self] response in
            guard let self, response == .alertFirstButtonReturn, self.owner.microphoneMode == .byTrigger,
                  !self.owner.testing, !self.owner.voice.observing, !self.owner.runner.busy,
                  PreferredMic.read(self.owner.defaults) == saved else { return }
            PreferredMic.save(picker.selection, to: self.owner.defaults)
            self.refreshInputDevice()
        }
    }

    @objc func changeMicrophone() {
        let index = microphone.indexOfSelectedItem
        guard sidebar.selection == .actions, attachedSheet == nil, microphone.isEnabled,
              MicrophoneMode.allCases.indices.contains(index) else { refreshInputDevice(); return }
        let choice = MicrophoneMode.allCases[index]
        let before = owner.microphoneMode
        refreshInputDevice()
        guard choice != before else { return }
        if choice == .system {
            owner.defaults.removeObject(forKey: MicrophoneMode.key)
            refreshInputDevice()
            return
        }
        let prompt = NSAlert()
        prompt.messageText = tr("允许切换系统麦克风？", "Switch the Mac’s default input?")
        prompt.informativeText = choice.detail + "\n\n" + tr(
            "只在开始听写前切换。其他应用也可能受到影响，结束后不会自动切回。应用单独指定的麦克风仍以应用设置为准。",
            "Applies before dictation starts. This may affect other apps and the change persists after dictation. An app may use its own input.")
        prompt.addButton(withTitle: tr("使用此模式", "Use this mode"))
        prompt.addButton(withTitle: tr("取消", "Cancel")).keyEquivalent = "\u{1b}"
        prompt.beginSheetModal(for: self) { [weak self] result in
            guard let self else { return }
            if result == .alertFirstButtonReturn, self.owner.microphoneMode == before,
               !self.owner.testing, !self.owner.voice.observing, !self.owner.runner.busy {
                self.owner.defaults.set(choice.rawValue, forKey: MicrophoneMode.key)
            }
            self.refreshInputDevice()
        }
    }

    @objc func changeCues() {
        owner.defaults.set(cues.state == .on, forKey: "receiverSounds")
    }
    @objc private func showHistory() {
        let alert = NSAlert()
        alert.messageText = tr("最近操作", "Recent activity")
        alert.informativeText = tr("仅保留本次运行最近 15 个事件，不保存文字、按键内容或设备名称。", "Only the last 15 events in memory. No text, key values or device names.")
        alert.accessoryView = ActivityView(owner.history)
        alert.addButton(withTitle: tr("关闭", "Close"))
        if !owner.history.entries.isEmpty { alert.addButton(withTitle: tr("清空", "Clear")) }
        if alert.runModal() == .alertSecondButtonReturn { owner.history.clear() }
    }
    @objc func finish() { close() }
    override func cancelOperation(_ sender: Any?) { close() }
    func windowDidBecomeKey(_ notification: Notification) {
        deviceLabels.invalidate()
        lastReport = nil
        owner.settingsFocused()
        refresh()
        if firstActivation {
            firstActivation = false
            checkWhenOpened()
        }
    }
    func windowWillClose(_ notification: Notification) {
        cancelReminder()
        recordingKey = false
        owner.settingsClosed(self)
    }
}
