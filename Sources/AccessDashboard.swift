import AppKit

/// Drag the bundle already in use. Never stage a second app, an alias or a
/// clipboard item. System Settings decides whether to accept the drop.
@MainActor
final class AppDragTile: NSView, NSDraggingSource {
    static var appURL: URL? {
        let url = Bundle.main.bundleURL
        return url.isFileURL && url.pathExtension == "app" ? url : nil
    }
    private let icon = NSImageView()
    private var anchor: NSPoint?
    private var tracking: NSTrackingArea?
    private var hover = false { didSet { needsDisplay = true } }

    init(frame: NSRect, compact: Bool = false) {
        super.init(frame: frame)
        icon.image = MicMark.appIcon
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.frame = NSRect(x: 9, y: bounds.midY - 18, width: 36, height: 36)
        addSubview(icon)
        let title = NSTextField(labelWithString: tr("拖动 MicRelay 到权限列表", "Drag MicRelay to the list"))
        title.font = .systemFont(ofSize: 12, weight: .semibold)
        let hint = NSTextField(labelWithString: compact ? tr("添加后打开开关", "Enable after adding") :
            tr("点按在访达显示，或用「＋」添加", "Click to reveal in Finder or add with +"))
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        for (field, offset) in [(title, CGFloat(0)), (hint, -16)] {
            field.frame = NSRect(x: 50, y: bounds.midY + offset, width: bounds.width - 58, height: 17)
            field.lineBreakMode = .byTruncatingTail
            addSubview(field)
        }
        toolTip = tr("拖动当前运行的 MicRelay.app，或点按在访达中显示。", "Drag the running app, or click to show it in Finder.")
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(tr("在访达中显示 MicRelay", "Show MicRelay in Finder"))
        setAccessibilityHelp(toolTip)
    }
    required init?(coder: NSCoder) { nil }
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited,.activeAlways], owner: self)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseEntered(with event: NSEvent) { hover = true }
    override func mouseExited(with event: NSEvent) { hover = false }
    override func mouseDown(with event: NSEvent) { anchor = event.locationInWindow }
    override func mouseUp(with event: NSEvent) {
        guard anchor != nil else { return }
        anchor = nil
        _ = accessibilityPerformPress()
    }
    override func accessibilityPerformPress() -> Bool {
        guard let url = Self.appURL else { return false }
        NSWorkspace.shared.activateFileViewerSelecting([url])
        return true
    }
    override func mouseDragged(with event: NSEvent) {
        guard let anchor, let url = Self.appURL else { return }
        let p = event.locationInWindow
        guard hypot(p.x - anchor.x, p.y - anchor.y) > 3 else { return }
        self.anchor = nil
        let item = NSDraggingItem(pasteboardWriter: url as NSURL)
        item.setDraggingFrame(icon.frame, contents: icon.image)
        beginDraggingSession(with: [item], event: event, source: self)
    }
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? [.copy, .link] : []
    }
    override func draw(_ rect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 10, yRadius: 10)
        SettingsGrid.accent.withAlphaComponent(hover ? 0.14 : 0.065).setFill()
        path.fill()
        SettingsGrid.accent.withAlphaComponent(hover ? 0.7 : 0.32).setStroke()
        path.setLineDash([4, 3], count: 2, phase: 0)
        path.stroke()
    }
}

@MainActor
final class AccessDashboard: NSView {
    private final class Line: NSView {
        let mark = NSImageView()
        let title = NSTextField(labelWithString: "")
        let detail = NSTextField(labelWithString: "")
        let action = NSButton()
        init(y: CGFloat, name: String, button: String, owner: AnyObject, selector: Selector) {
            super.init(frame: NSRect(x: 16, y: y, width: SettingsGrid.textWidth, height: 48))
            mark.frame = NSRect(x: 0, y: 14, width: 20, height: 20)
            mark.symbolConfiguration = .init(pointSize: 15, weight: .medium)
            title.font = .systemFont(ofSize: 13, weight: .medium)
            title.stringValue = name
            title.frame = NSRect(x: 28, y: 24, width: 258, height: 18)
            detail.font = .systemFont(ofSize: 11.5)
            detail.textColor = .secondaryLabelColor
            detail.frame = NSRect(x: 28, y: 6, width: 258, height: 17)
            for field in [title, detail] { field.lineBreakMode = .byTruncatingTail }
            action.title = button
            action.bezelStyle = .rounded
            action.font = .systemFont(ofSize: 12, weight: .medium)
            action.frame = NSRect(x: bounds.maxX - 114, y: 9, width: 114, height: 30)
            action.target = owner
            action.action = selector
            for view in [mark, title, detail, action] { addSubview(view) }
        }
        required init?(coder: NSCoder) { nil }
        private var displayedLevel: SetupCheck.Level?
        func update(_ level: SetupCheck.Level, text: String) {
            // Skip only identical drawing work. Permissions are still sampled live.
            guard level != displayedLevel || text != detail.stringValue else { return }
            displayedLevel = level
            let symbol: String
            switch level {
            case .matched: symbol = "checkmark.circle.fill"; mark.contentTintColor = SettingsGrid.accent
            case .info: symbol = "minus.circle"; mark.contentTintColor = .secondaryLabelColor
            case .review: symbol = "exclamationmark.circle.fill"; mark.contentTintColor = .systemOrange
            }
            mark.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            detail.stringValue = text
            detail.toolTip = text
            action.setAccessibilityLabel(title.stringValue + " · " + action.title)
            action.setAccessibilityHelp(text)
        }
    }

    private var lines: [Line] = []
    var accessibilityButton: NSButton { lines[0].action }
    var monitoringButton: NSButton { lines[1].action }
    var buttons: [NSButton] { lines.map(\.action) }
    let drag = AppDragTile(frame: NSRect(x: 16, y: 215, width: 408, height: 52))
    let restart = NSButton()
    let refreshButton = NSButton()

    func install(in root: NSView, panel: Preferences, owner: Controller) {
        func section(_ name: String, symbol: String, rect: NSRect) {
            let image = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
            image.contentTintColor = SettingsGrid.accent
            image.frame = NSRect(x: 0, y: rect.maxY + 8, width: 18, height: 20)
            let label = NSTextField(labelWithString: name)
            label.font = .systemFont(ofSize: 12, weight: .semibold)
            label.frame = NSRect(x: 22, y: rect.maxY + 9, width: 276, height: 18)
            addSubview(image)
            addSubview(label)
            addSubview(GlassCard(frame: rect))
        }
        section(tr("系统权限", "System access"), symbol: "lock.shield", rect: NSRect(x: 0, y: 202, width: 440, height: 192))
        section(tr("快捷键检查", "Shortcut checks"), symbol: "keyboard", rect: NSRect(x: 0, y: 4, width: 440, height: 154))
        let jump = tr("打开设置", "Open settings")
        lines = [
            Line(y: 338, name: tr("辅助功能", "Accessibility"), button: jump, owner: owner, selector: #selector(Controller.openAccessibility)),
            Line(y: 282, name: tr("输入监控", "Input Monitoring"), button: jump, owner: owner, selector: #selector(Controller.openInput)),
            Line(y: 106, name: tr("全局快捷键", "Global shortcut"), button: tr("设置快捷键", "Edit shortcut"), owner: panel, selector: #selector(Preferences.editGlobalKey)),
            Line(y: 57, name: tr("双击 Fn", "Double Fn"), button: tr("键盘设置", "Keyboard"), owner: owner, selector: #selector(Controller.openKeyboardSettings)),
            Line(y: 8, name: "Codex", button: tr("查看详情", "Details"), owner: panel, selector: #selector(Preferences.inspectCodex))
        ]
        for line in lines { addSubview(line) }
        for y in [334, 105, 56] {
            let divider = NSBox(frame: NSRect(x: 44, y: y, width: 380, height: 1))
            divider.boxType = .separator
            addSubview(divider)
        }
        addSubview(drag)
        for (button, text, symbol, selector, frame) in [
            (refreshButton, tr("重新检查", "Recheck"), "arrow.clockwise", #selector(Preferences.refreshChecks), SettingsGrid.headerAction),
            (restart, tr("重新打开", "Relaunch"), "arrow.triangle.2.circlepath", #selector(Controller.relaunch), SettingsGrid.footerAction(0))
        ] {
            button.title = text
            button.bezelStyle = .rounded
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            button.imagePosition = .imageLeading
            button.imageHugsTitle = true
            button.target = button === restart ? owner : panel
            button.action = selector
            button.frame = frame
            root.addSubview(button)
        }
    }

    static func guidance(_ access: DisplayAccess, required: Bool) -> String {
        if !access.accessibility {
            return tr("先授权辅助功能。已开启仍无效时，请重新打开应用。", "Allow Accessibility. Already on? Relaunch MicRelay.")
        }
        if required && !access.input {
            return tr("DJI 按键还需输入监控。其他触发方式可独立使用。", "Only the DJI button still needs Input Monitoring.")
        }
        return tr("权限已就绪。点「完成」后在目标应用测试。", "Access ready. Click Done and test in the target app.")
    }

    func updatePermissions(_ access: DisplayAccess, required: Bool) {
        let granted = tr("已允许", "Allowed")
        let needed = tr("待授权", "Required")
        let ax = access.accessibility, hid = access.input
        lines[0].update(ax ? .matched : .review, text: (ax ? granted : needed) + tr(" · 控制目标输入框", " · Control the editor"))
        lines[1].update(hid ? .matched : required ? .review : .info,
            text: (hid ? granted : required ? needed : tr("可选", "Optional")) + tr(" · 仅 DJI 按键需要", " · DJI button only"))
    }

    func updateChecks(_ report: ShortcutReport, restartAllowed: Bool) {
        for (index, row) in [report.global, report.fn, report.codex].enumerated() {
            lines[index + 2].update(row.level, text: row.detail)
        }
        restart.isEnabled = restartAllowed
        restart.toolTip = restartAllowed ? tr("退出并重新打开当前副本", "Quit and reopen this copy") :
            tr("先结束测试或听写", "Finish testing or dictation first")
    }
}
