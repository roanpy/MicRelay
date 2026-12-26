import AppKit
import ServiceManagement
import UniformTypeIdentifiers

// Capture the originating app before
// the preferences window receives focus.
@MainActor
final class Preferences: NSPanel, NSWindowDelegate {
    private unowned let owner: Controller
    let application = NSPopUpButton()
    private let addButton = NSButton()
    private let removeButton = NSButton()
    private var originalAppID: String?
    private var appID: String? { application.selectedItem?.representedObject as? String }
    let route = NSPopUpButton()
    let rule = NSPopUpButton()
    let submit = NSSwitch()
    let busy = NSPopUpButton()
    let fn = NSSwitch()
    let dji = NSSwitch()
    let floating = NSSwitch()
    let test = NSButton()
    let diagnose = NSButton()
    let inputAccess = NSButton()
    let pages = NSSegmentedControl()
    let targetPicker = NSPopUpButton()
    let timing = NSPopUpButton()
    let pin = NSButton()
    let trial = NSSwitch()
    private let exportButton = NSButton()
    private let importButton = NSButton()
    private let targetHint = NSTextField(wrappingLabelWithString: "")
    private let timingHint = NSTextField(labelWithString: "")
    private let originalWindow: WindowLock?
    private let actions = NSView()
    private let general = NSView()
    private let advanced = NSView()
    private let details = NSTextField(labelWithString: "")
    let record = NSButton()
    let appRecord = NSButton()
    let bookmarkButton = NSButton()
    private var recordingApp: String?
    private let device = NSTextField(labelWithString: "")
    private let note = NSTextField(labelWithString: "")
    private var recordingKey = false
    private var rules: [AppRule] {
        AppRule.choices(for: appID, systemOnly: owner.systemOnly, saved: owner.rule(for: appID))
    }
    let automatic = NSSwitch()
    let opacity = NSSlider(value: 88, minValue: 70, maxValue: 100, target: nil, action: nil)
    private let opacityLabel = NSTextField(labelWithString: "")
    let login = NSSwitch()
    let receiver = NSPopUpButton()
    let help = NSButton()
    private let approve = NSButton()
    private let fnLabel = NSTextField(labelWithString: "")

    init(owner: Controller, app: NSRunningApplication?) {
        self.owner = owner
        let target = app?.processIdentifier == getpid() ? nil : app
        originalWindow = WindowLock.capture(target)
        super.init(contentRect: NSRect(x: 0, y: 0, width: 426, height: 480),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = tr("MicRelay 设置", "MicRelay Settings")
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        delegate = self
        let root = contentView!
        for page in [general, advanced, actions] {
            page.frame = NSRect(x: 0, y: 35, width: 426, height: 384)
            root.addSubview(page)
        }
        pages.segmentCount = 3
        pages.setLabel(tr("操作", "Actions"), forSegment: 2)
        pages.setLabel(tr("常用", "General"), forSegment: 0)
        pages.setLabel(tr("高级", "Advanced"), forSegment: 1)
        pages.selectedSegment = 0
        pages.target = self
        pages.action = #selector(switchPage)
        pages.frame = NSRect(x: 58, y: 431, width: 310, height: 28)
        root.addSubview(pages)
        advanced.isHidden = true
        actions.isHidden = true
        var view = general
        func group(_ title: String, _ top: CGFloat, extra: CGFloat = 0) {
            let heading = NSTextField(labelWithString: title)
            heading.font = .systemFont(ofSize: 12, weight: .semibold)
            heading.textColor = .secondaryLabelColor
            heading.frame = NSRect(x: 24, y: top, width: 370, height: 18)
            view.addSubview(heading)
            let box = NSBox(frame: NSRect(x: 18, y: top - 133 - extra, width: 390, height: 126 + extra))
            box.boxType = .custom
            box.cornerRadius = 12
            box.borderWidth = 1
            box.borderColor = .separatorColor
            box.fillColor = .controlBackgroundColor
            view.addSubview(box)
        }
        func row(_ text: String, _ control: NSControl, _ y: CGFloat, _ action: Selector,
                 _ field: NSTextField? = nil) {
            let label = field ?? NSTextField(labelWithString: "")
            label.stringValue = text
            label.lineBreakMode = .byTruncatingTail
            label.frame = NSRect(x: 34, y: y - 9, width: control is NSSwitch ? 304 : 155, height: 19)
            label.toolTip = text
            view.addSubview(label)
            control.target = self
            control.action = action
            control.setAccessibilityLabel(text)
            control.sizeToFit()
            let w: CGFloat = control is NSSwitch ? control.frame.width : 194
            control.frame = NSRect(x: 393 - w, y: y - control.frame.height/2, width: w, height: control.frame.height)
            view.addSubview(control)
        }
        group(tr("触发方式", "Triggers"), 350, extra: 22)
        record.title = tr("设置快捷键…", "Set shortcut…")
        record.bezelStyle = .rounded
        row(tr("全局快捷键", "Global shortcut"), record, 320, #selector(beginRecording))
        record.toolTip = tr("点按后输入组合键，删除键清除，Esc 取消。", "Click to record. Delete clears. Esc cancels.")
        note.frame = NSRect(x: 32, y: 280, width: 365, height: 24)
        note.font = .systemFont(ofSize: 11)
        note.textColor = .secondaryLabelColor
        view.addSubview(note)
        row(tr("双击 Fn", "Double Fn"), fn, 258, #selector(changeFn), fnLabel)
        row(tr("DJI 麦克风按键", "DJI microphone button"), dji, 217, #selector(changeDJI))
        group(tr("偏好", "Preferences"), 176, extra: 40)
        row(tr("Codex 停止后自动发送", "Auto-send after dictation in Codex"), submit, 148, #selector(changeSubmit))
        busy.addItems(withTitles: BusyMode.allCases.map(\.title))
        row(tr("遇到排队或插队", "Queue or Steer"), busy, 108, #selector(changeBusy))
        busy.toolTip = tr("插队引导优先用插队按钮。仅显示排队时，核实 Codex 设置后用一次 ⌘Return。", "Steer uses the Steer button or one verified ⌘Return when only Queue is shown.")
        row(tr("登录时启动", "Launch at login"), login, 66, #selector(changeLogin))
        approve.title = tr("前往批准…", "Approve…")
        approve.bezelStyle = .rounded
        approve.target = owner
        approve.action = #selector(Controller.approve)
        approve.frame = NSRect(x: 212, y: 50, width: 124, height: 32)
        view.addSubview(approve)
        row(tr("显示悬浮按钮", "Show floating button"), floating, 24, #selector(changeFloating))

        view = advanced
        group(tr("应用规则", "App rules"), 350, extra: 40)
        route.addItems(withTitles: [tr("自动选择", "Automatic"), tr("仅 macOS 听写", "macOS Dictation only"), tr("仅已启用的应用", "Enabled apps only")])
        row(tr("默认方式", "Default mode"), route, 322, #selector(changeRoute))
        for (button, symbol, label, x) in [
            (addButton, "plus.circle", tr("添加应用…", "Add app…"), 294),
            (removeButton, "minus.circle", tr("移除规则", "Remove rule"), 191)
        ] {
            button.title = label
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            button.imagePosition = .imageLeading
            button.isBordered = false
            button.contentTintColor = button === addButton ? .linkColor : .secondaryLabelColor
            button.attributedTitle = NSAttributedString(string: label, attributes: [
                .font: NSFont.systemFont(ofSize: 11, weight: .medium),
                .foregroundColor: button === addButton ? NSColor.linkColor : NSColor.secondaryLabelColor
            ])
            button.target = self
            button.action = button === addButton ? #selector(chooseApp) : #selector(removeRule)
            button.frame = NSRect(x: x, y: 348, width: 100, height: 22)
            view.addSubview(button)
        }
        if let target, let id = target.bundleIdentifier, Route.configurable(id) {
            originalAppID = id
            selectApp(id, name: target.localizedName)
        } else {
            insertApp(tr("选择应用", "Select app"), id: nil)
        }
        for app in NativeApp.presets { insertApp(app.name, id: app.rawValue) }
        for id in owner.configuredIDs where Route.configurable(id) && item(for: id) == nil {
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            insertApp(url.map { FileManager.default.displayName(atPath: $0.path) } ?? id, id: id)
        }
        application.selectItem(at: 0)
        application.target = self
        application.action = #selector(changeApplication)
        application.setAccessibilityLabel(tr("应用", "App"))
        application.frame = NSRect(x: 31, y: 275, width: 161, height: 26)
        view.addSubview(application)
        rule.target = self
        rule.action = #selector(changeRule)
        rule.setAccessibilityLabel(tr("听写方式", "Dictation mode"))
        rule.frame = NSRect(x: 199, y: 275, width: 194, height: 26)
        view.addSubview(rule)
        appRecord.bezelStyle = .rounded
        appRecord.title = tr("跟随全局", "Use global")
        appRecord.toolTip = tr("仅替换此应用的触发键。点按录入，删除键恢复全局。固定目标时在所有应用中使用目标的组合键。", "Overrides this app’s trigger. Click to record, Delete to inherit. A fixed target uses its shortcut across apps.")
        row(tr("应用快捷键", "App shortcut"), appRecord, 255, #selector(beginAppRecording))
        row(tr("空闲时收起悬浮窗", "Collapse when idle"), automatic, 222, #selector(changePanelMode))
        opacity.isContinuous = true
        row(tr("浮窗不透明度", "Panel opacity"), opacity, 190, #selector(changeOpacity), opacityLabel)
        opacity.toolTip = tr("只调整背景。系统开启降低透明度时保持不透明。", "Background only. Reduce Transparency keeps it opaque.")
        group(tr("设备与权限", "Devices and access"), 149, extra: 6)
        receiver.addItems(withTitles: ReceiverProfile.supported.map { $0.title })
        row(tr("接收器", "Receiver"), receiver, 121, #selector(changeReceiver))
        for (i, label) in [device, details].enumerated() {
            label.frame = NSRect(x: 34, y: 84 - 20 * i, width: 360, height: 18)
            label.font = .systemFont(ofSize: 12)
            label.textColor = .secondaryLabelColor
            label.lineBreakMode = .byTruncatingTail
            view.addSubview(label)
        }
        for (i, button) in [test, diagnose, inputAccess].enumerated() {
            button.frame = NSRect(x: 28 + 124 * i, y: 23, width: 122, height: 32)
            button.bezelStyle = .rounded
            button.target = i == 0 ? self : owner
            button.action = [#selector(testButton), #selector(Controller.openAccessibility), #selector(Controller.openInput)][i]
            button.font = .systemFont(ofSize: 12)
            view.addSubview(button)
        }
        diagnose.title = tr("辅助功能…", "Accessibility…")
        inputAccess.title = tr("输入监控…", "Input Monitoring…")
        diagnose.toolTip = tr("打开隐私与安全 → 系统与 App 保护覆盖（辅助功能）", "Open Accessibility in Privacy & Security")
        view = actions
        group(tr("控制目标", "Target"), 350, extra: 14)
        row(tr("目标应用", "Application"), targetPicker, 318, #selector(changeTarget))
        pin.bezelStyle = .rounded
        row(tr("窗口定位", "Window"), pin, 278, #selector(changePin))
        bookmarkButton.bezelStyle = .rounded
        bookmarkButton.title = tr("设置链接…", "Set link…")
        row(tr("Codex 常用对话", "Saved Codex chat"), bookmarkButton, 244, #selector(editBookmark))
        targetHint.frame = NSRect(x: 34, y: 204, width: 359, height: 26)
        targetHint.font = .systemFont(ofSize: 10.5)
        targetHint.textColor = .secondaryLabelColor
        view.addSubview(targetHint)

        group(tr("Codex 停止后", "After Codex dictation"), 174, extra: -9)
        timing.addItems(withTitles: Delivery.allCases.map(\.title))
        row(tr("提交时机", "Send timing"), timing, 141, #selector(changeTiming))
        row(tr("仅测试启停（退出后恢复）", "Test without sending until quit"), trial, 105, #selector(changeTrial))
        timingHint.frame = NSRect(x: 34, y: 60, width: 360, height: 18)
        timingHint.font = .systemFont(ofSize: 11.5)
        timingHint.textColor = .secondaryLabelColor
        timingHint.lineBreakMode = .byTruncatingTail
        view.addSubview(timingHint)
        for (i, button) in [importButton, exportButton].enumerated() {
            button.title = i == 0 ? tr("导入应用规则…", "Import app rules…") : tr("导出应用规则…", "Export app rules…")
            button.bezelStyle = .rounded
            button.frame = NSRect(x: 18 + i * 198, y: 6, width: 191, height: 32)
            button.target = self
            button.action = i == 0 ? #selector(importRules) : #selector(exportRules)
            view.addSubview(button)
        }
        help.title = tr("帮助与版本更新…", "Help and updates…")
        help.bezelStyle = .inline
        help.target = owner
        help.action = #selector(Controller.help)
        help.sizeToFit()
        help.setFrameOrigin(NSPoint(x: 20, y: 10))
        root.addSubview(help)
        let quit = NSButton(title: tr("退出 MicRelay", "Quit MicRelay"), target: owner, action: #selector(Controller.quit))
        quit.bezelStyle = .inline
        quit.sizeToFit()
        quit.setFrameOrigin(NSPoint(x: 194, y: 10))
        root.addSubview(quit)
        let done = NSButton(title: tr("完成", "Done"), target: self, action: #selector(finish))
        done.bezelStyle = .rounded
        done.keyEquivalent = "\r"
        done.frame = NSRect(x: 316, y: 4, width: 96, height: 34)
        root.addSubview(done)
        refresh()
    }

    private func item(for id: String) -> NSMenuItem? {
        application.itemArray.first { ($0.representedObject as? String) == id }
    }

    private func insertApp(_ name: String, id: String?) {
        if let id, item(for: id) != nil { return }
        let entry = NSMenuItem(title: name, action: nil, keyEquivalent: "")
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

    @objc private func chooseApp() {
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

    @objc func removeRule() {
        guard let id = appID, owner.configuredIDs.contains(id) else { return }
        if owner.appShortcuts[id] != nil { _ = owner.setShortcut(nil, for: id) }
        owner.setRule(.inherit, for: id)
        if id != originalAppID && !NativeApp.presets.contains(where: { $0.rawValue == id }),
           let entry = item(for: id) {
            application.menu?.removeItem(entry)
            application.selectItem(at: 0)
        }
        refresh()
    }

    #if SMOKE_TEST
    // Render just the app rules. Never include device names or live permissions.
    func exportRulesPreview(directory: String, actionsPage: Bool = false) {
        let view = actionsPage ? actions : advanced
        let frame = actionsPage ? view.bounds : NSRect(x: 0, y: 172, width: 426, height: 212)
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
        let file = (actionsPage ? "actions" : "rules") + (Language.chinese ? "-zh.png" : "-en.png")
        let png = NSBitmapImageRep(data: canvas.tiffRepresentation!)!.representation(using: .png, properties: [:])!
        try! png.write(to: URL(fileURLWithPath: directory).appendingPathComponent(file))
    }
    #endif

    func showAdvanced(_ show: Bool) {
        recordingKey = false
        pages.selectedSegment = show ? 1 : 0
        switchPage()
    }
    @objc func switchPage() {
        recordingKey = false
        general.isHidden = pages.selectedSegment != 0
        advanced.isHidden = pages.selectedSegment != 1
        actions.isHidden = pages.selectedSegment != 2
        refresh()
    }

    private func refreshActions() {
        targetPicker.removeAllItems()
        targetPicker.addItem(withTitle: tr("跟随前台应用", "Follow active app"))
        var ids = Set<String>()
        for entry in application.itemArray {
            guard let id = entry.representedObject as? String,
                  owner.route(for: id) != .disabled || id == owner.fixedID else { continue }
            ids.insert(id)
            let option = NSMenuItem(title: entry.title, action: nil, keyEquivalent: "")
            option.representedObject = id
            option.toolTip = id
            targetPicker.menu?.addItem(option)
        }
        if let id = owner.fixedID {
            if !ids.contains(id) {
                let option = NSMenuItem(title: id, action: nil, keyEquivalent: "")
                option.representedObject = id
                targetPicker.menu?.addItem(option)
            }
            targetPicker.select(targetPicker.itemArray.first { $0.representedObject as? String == id })
        }
        targetPicker.toolTip = owner.fixedID
        bookmarkButton.title = owner.bookmark == nil ? tr("设置链接…", "Set link…") : tr("编辑或移除…", "Edit or remove…")
        bookmarkButton.toolTip = tr("仅用菜单跳转。锁定窗口或固定其他应用时暂停。", "Open from the menu only. Unavailable with a window lock or a different fixed target.")
        pin.title = owner.needsLock ? tr("解除窗口锁定", "Unlock window") : tr("锁定刚才的窗口", "Lock previous window")
        pin.isEnabled = owner.needsLock || (originalWindow != nil && owner.route(for: originalAppID) != .disabled &&
                        (owner.fixedID == nil || originalAppID == owner.fixedID))
        if owner.needsLock {
            targetHint.stringValue = owner.windowLock?.valid == true
                ? tr("已锁定窗口，不锁定其中的对话。重启或关窗后请解除并重新锁定。", "Window locked, not a specific chat. Unlock and re-lock after relaunching or closing it.")
                : tr("原窗口已失效。请解除锁定，在目标窗口打开设置后重新锁定。", "Window unavailable. Unlock, then open settings from the desired window and lock again.")
        } else if let id = owner.fixedID {
            targetHint.stringValue = owner.route(for: id) == .disabled
                ? tr("此应用已停用。请在高级页启用，或选择跟随前台。", "App disabled. Enable it in Advanced or follow the active app.")
                : tr("其他应用在前台时也会接管按键并切换到目标。首次启动需选好输入框再按。", "Triggers work across apps and bring this app forward. After launch, focus the editor and press again.")
        } else {
            targetHint.stringValue = tr("仅控制前台已启用的应用。可在高级页添加应用。锁定时请从目标窗口打开设置。", "Control enabled apps in front. Add apps in Advanced. To lock a window, open settings from that window.")
        }
        trial.state = owner.trial ? .on : .off
        timing.isEnabled = submit.isEnabled && owner.auto && !owner.trial
        timing.selectItem(at: Delivery.allCases.firstIndex(of: owner.delivery) ?? 0)
        timingHint.stringValue = owner.trial ? tr("试用中 · 不会自动发送或排队。", "Testing · Automatic submission is off.")
            : !timing.isEnabled ? tr("请先启用 Codex 原生听写和常用页的自动发送。", "Enable native Codex and auto-send in General.")
            : owner.delivery == .confirm ? tr("在 20 秒内用同一方式确认，超时保留文字。", "Repeat the same trigger within 20s or keep the draft.")
            : owner.delivery == .immediate ? tr("核对通过后直接提交。已有草稿只停止。", "Submit after checks. Existing drafts stay manual.")
            : tr("转写稳定后开始倒计时。再按一次取消，保留文字。", "Countdown starts after checks. Press again to cancel.")
        timingHint.toolTip = timingHint.stringValue
        exportButton.isEnabled = owner.defaults.dictionary(forKey: "appRules")?.isEmpty == false
        exportButton.toolTip = tr("仅导出高级页单独设置的规则，不含默认项。", "Only explicit rules in Advanced are exported.")
    }

    @objc private func editBookmark() {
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
            refreshActions()
            return
        }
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
        guard timing.isEnabled, Delivery.allCases.indices.contains(timing.indexOfSelectedItem) else { return }
        owner.defaults.set(Delivery.allCases[timing.indexOfSelectedItem].rawValue, forKey: "delivery")
        owner.reset()
        refresh()
    }
    @objc func changeTrial() {
        owner.trial = trial.state == .on
        owner.reset()
        refresh()
    }

    private func fileError() {
        let alert = NSAlert()
        alert.messageText = tr("无法处理应用规则", "Cannot process app rules")
        alert.informativeText = tr("请检查文件权限、格式和应用标识。仅支持 MicRelay/1，最多 100 条、64 KB。", "Check file access, format and bundle IDs. Use MicRelay/1 with up to 100 rules and 64 KB.")
        alert.runModal()
    }

    @objc private func importRules() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { throw RuleFile.Invalid.format }
            let file = try FileHandle(forReadingFrom: url)
            defer { try? file.close() }
            let profile = try RuleFile(data: file.read(upToCount: RuleFile.limit + 1) ?? Data())
            let alert = NSAlert()
            alert.messageText = tr("合并应用规则？", "Merge app rules?")
            alert.informativeText = tr("同名规则会更新。不会导入触发键、固定目标或发送权限。", "Matching rules will be updated. Triggers, targets and send permissions stay local.")
            let preview = NSScrollView(frame: NSRect(x: 0, y: 0, width: 350, height: 115))
            let list = NSTextView(frame: preview.bounds)
            list.isEditable = false
            list.isVerticallyResizable = true
            list.string = profile.rules.keys.sorted().map { id in
                id + "  →  " + AppRule(rawValue: profile.rules[id]!)!.title
            }.joined(separator: "\n")
            preview.hasVerticalScroller = true
            preview.documentView = list
            alert.accessoryView = preview
            alert.addButton(withTitle: tr("取消", "Cancel"))
            alert.addButton(withTitle: tr("合并", "Merge"))
            guard alert.runModal() == .alertSecondButtonReturn else { return }
            profile.apply(to: owner.defaults)
            for id in profile.rules.keys.sorted() { insertApp(id, id: id) }
            owner.configure()
            refresh()
        } catch { fileError() }
    }
    @objc private func exportRules() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "MicRelay-rules.json"
        panel.message = tr("文件包含应用标识与听写方式。分享前请检查。", "Includes bundle IDs and modes. Review before sharing.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let rules = owner.defaults.dictionary(forKey: "appRules") as? [String: String] ?? [:]
            try RuleFile(rules).data().write(to: url, options: .atomic)
        } catch { fileError() }
    }
    @objc func changeDJI() { owner.toggle(); refresh() }
    @objc func changeFloating() { owner.togglePanel(); refresh() }
    @objc func testButton() {
        owner.test()
        refresh()
        if owner.testing { finish() }
    }

    func refresh() {
        dji.state = owner.enabled ? .on : .off
        floating.state = owner.panelShown ? .on : .off
        test.title = owner.testing ? tr("结束测试", "End test") : tr("测试 DJI 按键", "Test DJI button")
        if !owner.testing && !USBReceiver.hasPermission {
            test.title = tr("授权后测试…", "Grant access…")
        }
        test.isEnabled = owner.active
        dji.isEnabled = owner.active
        let access = AXIsProcessTrusted() ? tr("已允许", "Allowed") : tr("未授权", "Not granted")
        let input = USBReceiver.hasPermission ? tr("已允许", "Allowed") : tr("未授权", "Not granted")
        details.stringValue = tr("辅助功能 \(access)    ·    输入监控 \(input)（仅 DJI）", "Accessibility: \(access)  ·  Input Monitoring: \(input)")
        details.toolTip = USBReceiver.hasPermission ? owner.status : tr("若开关已开但仍未授权，请在输入监控中移除旧的 MicRelay，重新添加当前应用后重开。", "If already enabled, remove the old MicRelay entry from Input Monitoring, add this copy and reopen it.")
        route.selectItem(at: owner.scoped ? 2 : (owner.systemOnly ? 1 : 0))
        rule.isEnabled = appID != nil
        application.toolTip = appID
        removeButton.isEnabled = appID.map(owner.configuredIDs.contains) ?? false
        removeButton.toolTip = tr("移除规则和此应用的快捷键，恢复默认方式。", "Remove this app’s rule and shortcut to restore defaults.")
        let options = rules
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
        rule.selectItem(at: options.firstIndex(of: owner.rule(for: appID)) ?? 0)
        rule.toolTip = appID == NativeApp.codex.rawValue
            ? tr("仅 Codex 默认原生方式可自动发送。按钮启动模式仍使用 Esc 停止，手动发送。", "Only default native Codex supports auto-send. Button mode uses Esc to stop and keeps the draft.")
            : tr("手动发送。按钮模式需在输入框旁识别到唯一的开始或停止听写按钮。", "Send manually. Button mode requires a unique Start or Stop dictation control beside the editor.")
        submit.state = owner.auto ? .on : .off
        submit.isEnabled = owner.codexCanSubmit
        refreshActions()
        busy.isEnabled = submit.isEnabled && owner.auto
        busy.selectItem(at: owner.busyMode.rawValue)
        submit.toolTip = submit.isEnabled ? nil : tr("请先恢复 Codex 自动听写", "Restore automatic mode for Codex first")
        record.isEnabled = owner.active && !owner.testing
        let appKey = appID.flatMap(owner.appShortcut)
        appRecord.isEnabled = record.isEnabled && appID != nil && (owner.route(for: appID) != .disabled || appKey != nil)
        if !recordingKey || recordingApp == nil {
            appRecord.title = appKey?.title ?? (owner.route(for: appID) == .disabled ? tr("请先启用应用", "Enable app first") : tr("跟随全局", "Use global"))
        }
        fn.isEnabled = owner.active
        fn.state = owner.fnEnabled ? .on : .off
        device.stringValue = tr("系统默认输入 · ", "Default input · ") + InputDevice.name
        device.toolTip = device.stringValue
        if !recordingKey {
            let saved = Shortcut(owner.defaults)
            record.title = saved?.title ?? tr("设置快捷键…", "Set shortcut…")
            if !owner.active {
                note.stringValue = tr("已暂停。请从菜单栏启用语音控制。", "Paused. Enable voice control from the menu bar.")
            } else if saved != nil && owner.inScope && owner.shortcut.current == nil && !owner.testing {
                note.stringValue = tr("快捷键不可用，请重新设置。", "Shortcut unavailable. Choose another.")
            } else {
                note.stringValue = tr("无需 DJI。点按后录入，删除键清除，Esc 取消。", "No DJI required. Click to set, Delete to clear, Esc to cancel.")
            }
        }
        fnLabel.stringValue = FnShortcut.nativeDoubleFn
            ? tr("双击 Fn · 系统听写占用", "Double Fn · macOS Dictation")
            : FnShortcut.binding == .free
            ? tr("双击 Fn 控制听写", "Double Fn for dictation")
            : tr("双击 Fn · 系统占用或不可用", "Double Fn · In use or unavailable")
        opacity.integerValue = Int((FloatingPanel.opacity(owner.defaults, reduceTransparency: false) * 100).rounded())
        refreshOpacityLabel()
        automatic.state = owner.defaults.bool(forKey: "manualPanel") ? .off : .on
        let status = SMAppService.mainApp.status
        login.state = status == .enabled ? .on : .off
        approve.isHidden = status != .requiresApproval
        receiver.selectItem(at: ReceiverProfile.supported.firstIndex { $0 == ReceiverProfile.configured(owner.defaults) } ?? -1)
    }

    @objc func beginAppRecording() {
        guard appRecord.isEnabled, let appID else { return }
        recordingApp = appID
        recordingKey.toggle()
        guard recordingKey else { refresh(); return }
        appRecord.title = tr("按组合键 · 删除键清除", "Press keys · Delete clears")
    }
    @objc func beginRecording() {
        recordingApp = nil
        recordingKey.toggle()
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
            _ = owner.setShortcut(nil, for: recordingApp)
        } else {
            guard let key = Shortcut(code: code, flags: flags) else {
                if recordingApp != nil { appRecord.title = tr("两个修饰键 + 字母等", "2 modifiers + a key") }
                else { note.stringValue = tr("请用至少两个修饰键 + 字母、数字或空格。", "Use 2+ modifiers and a letter, number or Space.") }
                return
            }
            guard owner.setShortcut(key, for: recordingApp) else {
                if recordingApp != nil { appRecord.title = tr("不可用 · Esc 取消", "Unavailable · Esc cancels") }
                else { note.stringValue = tr("组合键已占用或被保留，原设置未变。Esc 取消。", "Reserved or in use. Previous shortcut kept. Esc cancels.") }
                return
            }
        }
        recordingKey = false
        refresh()
    }

    func windowDidResignKey(_ notification: Notification) {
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
        owner.setRule(rules[rule.indexOfSelectedItem], for: appID)
        refresh()
    }
    @objc func changeReceiver() {
        guard ReceiverProfile.supported.indices.contains(receiver.indexOfSelectedItem) else { return }
        owner.changeDevice(ReceiverProfile.supported[receiver.indexOfSelectedItem])
        refresh()
    }
    @objc func changeBusy() {
        guard busy.isEnabled, let mode = BusyMode(rawValue: busy.indexOfSelectedItem) else { return }
        owner.setBusyMode(mode)
        refresh()
    }
    @objc func changeSubmit() { if submit.isEnabled { owner.submit() }; refresh() }
    @objc func changeFn() {
        let recordInstead = owner.fnSettings()
        refresh()
        if recordInstead { beginRecording() }
    }
    private func refreshOpacityLabel() {
        opacityLabel.stringValue = tr("浮窗不透明度", "Panel opacity") + "  \(opacity.integerValue)%"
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
    @objc func changeLogin() { owner.login(); refresh() }
    @objc func finish() { close() }
    override func cancelOperation(_ sender: Any?) { close() }
    func windowDidBecomeKey(_ notification: Notification) {
        owner.syncKeyboard()
        refresh()
    }
    func windowWillClose(_ notification: Notification) {
        if NSApp.modalWindow === self { NSApp.stopModal() }
    }
}
