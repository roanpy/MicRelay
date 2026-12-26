import Cocoa

// A panel click must leave the target application's insertion point alone.
class MenuButton: NSButton {
    override func rightMouseDown(with event: NSEvent) {
        if let menu { NSMenu.popUpContextMenu(menu, with: event, for: self) }
        else { super.rightMouseDown(with: event) }
    }
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { rightMouseDown(with: event); return }
        super.mouseDown(with: event)
    }
}

final class PanelButton: MenuButton {
    var draggable = false
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { rightMouseDown(with: event); return }
        guard draggable, let window else { super.mouseDown(with: event); return }
        let start = NSEvent.mouseLocation
        let origin = window.frame.origin
        var moved = false
        highlight(true)
        defer { highlight(false) }
        while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            let point = NSEvent.mouseLocation
            let dx = point.x - start.x, dy = point.y - start.y
            if hypot(dx, dy) > 4 { moved = true }
            if next.type == .leftMouseUp {
                if !moved && bounds.contains(convert(next.locationInWindow, from: nil)) {
                    sendAction(action, to: target)
                }
                break
            }
            if moved { window.setFrameOrigin(NSPoint(x: origin.x + dx, y: origin.y + dy)) }
        }
    }
    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private final class Grip: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
}

// CALayer stores resolved colors, so refresh them even when the panel is idle.
private final class PanelSurface: NSView {
    var appearanceDidChange: (() -> Void)?
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        appearanceDidChange?()
    }
}

final class FloatingPanel: NSPanel, NSWindowDelegate {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    private let prefs: UserDefaults
    private let mainButton = PanelButton()
    private let gear = MenuButton()
    private let handle = MenuButton()
    private(set) var tucked = false
    private var hovering = false
    private var hoverDelay: Timer?
    private lazy var aquaFace = face(ready: false)
    private lazy var mintFace = face(ready: true)

    private func face(ready: Bool) -> NSImage {
        NSImage(size: NSSize(width: 44, height: 44), flipped: false) { _ in
            MicMark.drawControl(ready: ready)
            return true
        }
    }

    private let secondary = PanelButton()
    private(set) var compact = false
    private var pinnedRight = false
    private let heading = NSTextField(labelWithString: "")
    private let hint = NSTextField(labelWithString: "")
    private let grip = Grip()
    private let dot = NSView()
    private var save: Timer?
    private var idle: Timer?
    private var state: PanelState?
    private var automatic: Bool { !prefs.bool(forKey: "manualPanel") }
    private var busy: Bool {
        switch state {
        case .recording, .testing, .requested, .unconfirmed, .check: return true
        default: return false
        }
    }
    private let mint = NSColor(srgbRed: 0.35, green: 0.94, blue: 0.80, alpha: 1)
    private let ink = NSColor(srgbRed: 0.06, green: 0.10, blue: 0.15, alpha: 1)
    private let muted = NSColor(white: 0.80, alpha: 1)

    init(owner: Controller) {
        prefs = owner.defaults
        super.init(contentRect: NSRect(x: 0, y: 0, width: 274, height: 76),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        title = "MicRelay"
        level = .floating
        isFloatingPanel = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        let body = PanelSurface(frame: NSRect(origin: .zero, size: frame.size))
        body.wantsLayer = true
        body.layer?.cornerRadius = 23
        body.layer?.cornerCurve = .continuous
        body.layer?.borderWidth = 1
        contentView = body
        func button(_ b: PanelButton, x: CGFloat, size: CGFloat, _ name: String, _ tip: String, _ action: Selector) {
            b.frame = NSRect(x: x, y: (76-size)/2, width: size, height: size)
            b.title = ""
            b.isBordered = false
            b.imagePosition = .imageOnly
            b.wantsLayer = true
            b.layer?.cornerRadius = size/2
            b.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.08).cgColor
            b.contentTintColor = .white
            b.image = NSImage(systemSymbolName: name, accessibilityDescription: tip)
            b.symbolConfiguration = .init(pointSize: size > 40 ? 21 : 13, weight: .semibold)
            b.toolTip = tip
            b.setAccessibilityLabel(tip)
            b.target = owner
            b.action = action
            body.addSubview(b)
        }
        button(mainButton, x: 12, size: 52, "power", tr("切换听写", "Toggle dictation"), #selector(Controller.panelAction))
        mainButton.draggable = true
        mainButton.menu = owner.menu
        body.menu = owner.menu
        grip.menu = owner.menu
        secondary.menu = owner.menu
        body.addTrackingArea(NSTrackingArea(rect: .zero, options: [.inVisibleRect, .activeAlways, .mouseEnteredAndExited], owner: self))
        for button in [gear, handle] {
            button.isBordered = false
            button.title = ""
            button.imagePosition = .imageOnly
            button.target = owner
            button.action = #selector(Controller.panelSettings)
            button.toolTip = tr("打开设置", "Open Settings")
            button.setAccessibilityLabel(button.toolTip)
            button.menu = owner.menu
            body.addSubview(button)
        }
        gear.image = NSImage(systemSymbolName: "gearshape.fill", accessibilityDescription: gear.toolTip)
        gear.contentTintColor = .white
        handle.image = NSImage(size: NSSize(width: 4, height: 18), flipped: false) { _ in
            NSColor(srgbRed: 0.35, green: 0.94, blue: 0.80, alpha: 1).setFill()
            for y in [1, 7, 13] { NSBezierPath(ovalIn: NSRect(x: 0, y: y, width: 4, height: 4)).fill() }
            return true
        }
        handle.image?.isTemplate = true
        button(secondary, x: 224, size: 38, "paperplane.fill", tr("结束并尝试提交", "Finish and submit"), #selector(Controller.panelSubmit))
        secondary.layer?.backgroundColor = mint.cgColor
        secondary.contentTintColor = ink
        secondary.isHidden = true
        grip.frame = NSRect(x: 69, y: 0, width: 150, height: 76)
        body.addSubview(grip)
        dot.frame = NSRect(x: 9, y: 46, width: 7, height: 7)
        dot.wantsLayer = true
        dot.layer?.cornerRadius = 3.5
        grip.addSubview(dot)
        heading.frame = NSRect(x: 21, y: 38, width: 128, height: 22)
        heading.font = .systemFont(ofSize: 16, weight: .semibold)
        heading.textColor = .white
        hint.frame = NSRect(x: 7, y: 16, width: 142, height: 18)
        hint.font = .systemFont(ofSize: 12, weight: .medium)
        hint.textColor = muted
        for field in [heading, hint] {
            field.lineBreakMode = .byTruncatingTail
            grip.addSubview(field)
        }
        body.appearanceDidChange = { [weak self] in self?.applyAppearance() }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(applyAppearance),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        resize(compact: automatic)
        restorePosition()
        delegate = self
        NotificationCenter.default.addObserver(self, selector: #selector(restorePosition),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        idle?.invalidate()
        hoverDelay?.invalidate()
        guard compact && !busy else { return }
        hoverDelay = Timer.scheduledTimer(withTimeInterval: 0.22, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.hovering, self.isVisible, self.compact, !self.busy,
                      NSEvent.pressedMouseButtons == 0, self.frame.contains(NSEvent.mouseLocation) else { return }
                self.resize(compact: false)
            }
        }
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        hoverDelay?.invalidate()
        scheduleIdle()
    }

    func scheduleIdle() {
        idle?.invalidate()
        guard automatic, !tucked, !busy else { return }
        idle = Timer.scheduledTimer(withTimeInterval: compact ? 1.1 : 3, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isVisible else { return }
                self.collapseIfIdle(pointerInside: self.frame.contains(NSEvent.mouseLocation) || NSEvent.pressedMouseButtons != 0)
            }
        }
    }

    func collapseIfIdle(pointerInside: Bool) {
        guard automatic, !tucked, !busy else { return }
        if pointerInside { scheduleIdle(); return }
        let edge = screen.map { abs(frame.minX - $0.visibleFrame.minX) < 1 || abs(frame.maxX - $0.visibleFrame.maxX) < 1 } ?? false
        if edge || !compact { resize(compact: true, tuck: edge) }
    }

    func updateMode() {
        resize(compact: automatic && !busy)
        scheduleIdle()
    }

    private func resize(compact: Bool, tuck: Bool = false) {
        let wasCompact = self.compact
        self.compact = compact
        tucked = tuck
        let showGear = !compact && !busy
        let size = compact ? NSSize(width: tuck ? 14 : 44, height: 44)
                           : NSSize(width: showGear ? 254 : (secondary.isHidden ? 230 : 274), height: 76)
        let box = screen?.visibleFrame ?? frame
        // Keep Stop over the previous microphone position. Never put Send there.
        if wasCompact { pinnedRight = frame.midX >= box.midX }
        var origin = Self.anchor(frame, size: size, screen: box)
        origin.x = pinnedRight ? frame.maxX - size.width : frame.minX
        let clamped = Self.placement(saved: origin, size: size, screens: NSScreen.screens.map(\.visibleFrame))
        setFrame(NSRect(origin: clamped ?? origin, size: size), display: true)
        grip.isHidden = compact
        let layer = contentView?.layer
        layer?.cornerRadius = tuck ? 7 : (compact ? 22 : 23)
        layer?.borderWidth = compact && !tuck ? 0 : 1
        applyAppearance()
        handle.isHidden = !tuck
        handle.frame = NSRect(origin: .zero, size: size)
        gear.isHidden = !showGear
        gear.frame = NSRect(x: pinnedRight ? 6 : size.width - 40, y: 21, width: 34, height: 34)
        mainButton.isHidden = tuck
        mainButton.frame = compact ? NSRect(x: 0, y: 0, width: 44, height: 44)
                                   : NSRect(x: pinnedRight ? size.width - 52 : 4, y: 14, width: 48, height: 48)
        secondary.frame.origin.x = pinnedRight ? 12 : size.width - 50
        grip.frame.origin.x = pinnedRight ? size.width - 214 : 64
        mainButton.layer?.cornerRadius = mainButton.frame.width / 2
        invalidateShadow()
    }

    static func anchor(_ frame: NSRect, size: NSSize, screen: NSRect) -> NSPoint {
        let x = frame.midX < screen.midX ? frame.minX : frame.maxX - size.width
        let y = frame.minY <= screen.minY ? screen.minY :
            (frame.maxY >= screen.maxY ? screen.maxY - size.height : frame.midY - size.height/2)
        return NSPoint(x: x, y: y)
    }

    static func snap(_ frame: NSRect, to screen: NSRect) -> NSPoint {
        func edge(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
            if value - low <= 12 { return low }
            if high - value <= 12 { return high }
            return value
        }
        return NSPoint(x: edge(frame.minX, screen.minX, screen.maxX - frame.width),
                       y: edge(frame.minY, screen.minY, screen.maxY - frame.height))
    }

    static func placement(saved: NSPoint?, size: NSSize, screens: [NSRect]) -> NSPoint? {
        guard let first = screens.first else { return nil }
        let point = saved ?? NSPoint(x: first.maxX - size.width - 24, y: first.minY + first.height * 0.25)
        let box = NSRect(origin: point, size: size)
        let screen = screens.first(where: { $0.contains(NSPoint(x: box.midX, y: box.midY)) }) ?? first
        return NSPoint(x: max(screen.minX, min(point.x, screen.maxX - size.width)),
                       y: max(screen.minY, min(point.y, screen.maxY - size.height)))
    }

    @objc func restorePosition() {
        var saved = prefs.string(forKey: "panelOrigin").map(NSPointFromString)
        if let origin = saved, let value = prefs.string(forKey: "panelSize") {
            let old = NSRect(origin: origin, size: NSSizeFromString(value))
            if let screen = NSScreen.screens.first(where: { $0.visibleFrame.contains(NSPoint(x: old.midX, y: old.midY)) }) {
                saved = Self.anchor(old, size: frame.size, screen: screen.visibleFrame)
            }
        }
        if let origin = Self.placement(saved: saved, size: frame.size, screens: NSScreen.screens.map(\.visibleFrame)) {
            setFrameOrigin(origin)
        }
    }

    func windowDidMove(_ notification: Notification) {
        scheduleSave()
    }

    private func scheduleSave() {
        save?.invalidate()
        save = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let screen = self.screen {
                    let snapped = Self.snap(self.frame, to: screen.visibleFrame)
                    if NSEvent.pressedMouseButtons != 0 { self.scheduleSave(); return }
                    if snapped != self.frame.origin { self.setFrameOrigin(snapped) }
                    if self.compact { self.scheduleIdle() }
                }
                self.prefs.set(NSStringFromSize(self.frame.size), forKey: "panelSize")
                self.prefs.set(NSStringFromPoint(self.frame.origin), forKey: "panelOrigin")
            }
        }
    }

    private var needsPermission = false
    static func opacity(_ prefs: UserDefaults, reduceTransparency: Bool) -> CGFloat {
        let percent = prefs.object(forKey: "panelOpacity") as? Int ?? 88
        return reduceTransparency ? 1 : CGFloat(min(100, max(70, percent))) / 100
    }

    @objc func applyAppearance() {
        guard let surface = contentView, let layer = surface.layer else { return }
        let dark = surface.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let background = dark ? ink : NSColor(srgbRed: 0.96, green: 0.98, blue: 1, alpha: 1)
        let foreground: NSColor = dark ? .white : ink
        let accent = dark ? mint : NSColor(srgbRed: 0.06, green: 0.35, blue: 0.73, alpha: 1)
        let tint: NSColor
        switch state {
        case .recording: tint = NSColor(srgbRed: 1, green: 0.42, blue: 0.40, alpha: 1)
        case .blocked, .waiting, .check, .unconfirmed:
            tint = NSColor(srgbRed: 1, green: 0.77, blue: 0.35, alpha: 1)
        default: tint = accent
        }
        let opacity = Self.opacity(prefs, reduceTransparency: NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)
        layer.backgroundColor = (compact && !tucked ? NSColor.clear : background.withAlphaComponent(opacity)).cgColor
        layer.borderColor = foreground.withAlphaComponent(0.18).cgColor
        gear.contentTintColor = foreground
        handle.contentTintColor = accent
        heading.textColor = foreground
        hint.textColor = dark ? muted : ink.withAlphaComponent(0.78)
        let indicator = state == .off ? foreground.withAlphaComponent(0.56) : tint
        dot.layer?.backgroundColor = (needsPermission ? NSColor.systemOrange : indicator).cgColor
        let showMic = state == .ready || state == .off
        mainButton.layer?.backgroundColor = showMic ? NSColor.clear.cgColor : tint.cgColor
        mainButton.contentTintColor = showMic ? nil : (!dark && tint == accent ? .white : ink)
        secondary.layer?.backgroundColor = accent.cgColor
        secondary.contentTintColor = dark ? ink : .white
    }

    func render(_ state: PanelState, status: String, seconds: Int = 0, canSubmit: Bool = false,
                manualReason: ManualReason? = nil, source: Trigger? = nil, phase: StopPhase? = nil, app: NativeApp? = nil, countdown: ReviewGate? = nil, targetName: String? = nil,
                delivery: Delivery = .immediate) {
        let changed = self.state != state
        self.state = state
        let sendVisible = state == .recording(true) && canSubmit
        let layoutChanged = !secondary.isHidden != sendVisible
        secondary.isHidden = !sendVisible
        if changed || layoutChanged || state == .check {
            switch state {
            case .recording, .requested, .testing, .check, .unconfirmed, .blocked, .waiting: resize(compact: false)
            default:
                if layoutChanged || !automatic || !compact { resize(compact: false) }
            }
        }
        if changed || state == .check { scheduleIdle() }
        heading.font = .systemFont(ofSize: 15, weight: .semibold)
        var action = state.display
        heading.toolTip = nil
        heading.stringValue = action.title
        hint.stringValue = action.hint
        hint.font = .systemFont(ofSize: 12, weight: .medium)
        switch state {
        case .recording(let armed):
            heading.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
            heading.stringValue = (app?.shortName ?? "Codex") + "  " + SessionClock.stamp(seconds)
            heading.toolTip = app?.name
            action.icon = "stop.fill"
            action.hint = tr("仅停止，不发送", "Stop without sending")
            if sendVisible {
                hint.stringValue = tr("方块停止 · 纸飞机提交", "Stop or request send")
            } else if armed && delivery != .immediate {
                switch delivery {
                case .confirm: hint.stringValue = tr("再按停止 · 等待确认", "Stop, then confirm")
                case .five: hint.stringValue = tr("再按停止 · 等待 5 秒", "Stop, then wait 5s")
                case .ten: hint.stringValue = tr("再按停止 · 等待 10 秒", "Stop, then wait 10s")
                case .immediate: break
                }
            } else if armed {
                switch source {
                case .fn: hint.stringValue = tr("再双击 Fn 尝试发送", "Double Fn to submit")
                case .receiver: hint.stringValue = tr("再短按 DJI 尝试发送", "Tap DJI to submit")
                default: hint.stringValue = tr("原按键再按尝试发送", "Repeat key to submit")
                }
            } else if let reason = manualReason, reason != .disabled {
                hint.stringValue = tr("仅停止 · ", "Stop only · ") + reason.message
            } else {
                hint.stringValue = source == .fn ? tr("再双击 Fn 仅停止", "Double Fn to stop") :
                    source == .receiver ? tr("再短按 DJI 仅停止", "Tap DJI to stop") : tr("仅停止 · 手动发送", "Stop · Send manually")
            }
        case .unconfirmed:
            action.hint = tr("仅关闭提示，不停止或发送", "Dismiss only, without stopping or sending")
        case .blocked, .requested, .check:
            hint.stringValue = status
            if hint.intrinsicContentSize.width > hint.frame.width { hint.font = .systemFont(ofSize: 10.5) }
        default: break
        }
        if let phase {
            heading.stringValue = phase.title
            hint.stringValue = phase.detail
            action.icon = phase.symbol
            action.hint = phase.detail
        }
        if let countdown {
            let prompt = countdown.display(now: ProcessInfo.processInfo.systemUptime, source: source)
            heading.stringValue = prompt.title
            hint.stringValue = prompt.hint
            action.icon = prompt.icon
            action.hint = prompt.icon == "xmark" ? tr("取消发送，保留文字", "Cancel and keep draft") : prompt.hint
        } else if let targetName, state == .off || state == .ready {
            heading.stringValue = targetName
            heading.toolTip = targetName
            hint.stringValue = tr("已固定 · 点按调用", "Fixed · Click to start")
        }
        if hint.intrinsicContentSize.width > hint.frame.width {
            hint.font = .systemFont(ofSize: 10.5, weight: .medium)
        }
        hint.toolTip = hint.stringValue
        let missing = (state == .off || state == .ready) && !AXIsProcessTrusted()
        if missing {
            heading.stringValue = tr("去授权", "Allow access")
            action.hint = tr("点按打开辅助功能", "Open Accessibility")
            hint.stringValue = action.hint
        }
        needsPermission = missing
        applyAppearance()
        grip.toolTip = status + tr("\n拖动此处移动悬浮窗", "\nDrag here to move")

        let showMic = state == .ready || state == .off
        mainButton.image = showMic ? (state == .ready ? mintFace : aquaFace)
            : NSImage(systemSymbolName: action.icon, accessibilityDescription: action.hint)
        mainButton.toolTip = action.hint + tr(" · 右键菜单 · 拖到左右边缘隐藏", " · Right-click for menu · Drag to a side to hide")
        mainButton.setAccessibilityLabel(action.hint)
    }
}
