import Cocoa

// A panel click must leave the target application's insertion point alone.
final class PanelButton: NSButton {
    var draggable = false
    override func mouseDown(with event: NSEvent) {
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

final class FloatingPanel: NSPanel, NSWindowDelegate {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    private let prefs: UserDefaults
    private let mainButton = PanelButton()
    private lazy var transmitter: NSImage = {
        guard let url = Bundle.main.url(forResource: "Transmitter", withExtension: "png"),
              let image = NSImage(contentsOf: url) else { return MicMark.appIcon }
        image.size = NSSize(width: 43, height: 43)
        return image
    }()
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
        case .recording, .testing, .requested: return true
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
        let body = NSView(frame: NSRect(origin: .zero, size: frame.size))
        body.wantsLayer = true
        body.layer?.backgroundColor = ink.withAlphaComponent(0.97).cgColor
        body.layer?.cornerRadius = 23
        body.layer?.cornerCurve = .continuous
        body.layer?.borderWidth = 1
        body.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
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
        resize(compact: automatic)
        restorePosition()
        delegate = self
        NotificationCenter.default.addObserver(self, selector: #selector(restorePosition),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    func scheduleIdle() {
        idle?.invalidate()
        guard automatic, !compact, !busy else { return }
        idle = Timer.scheduledTimer(withTimeInterval: 3, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isVisible else { return }
                self.collapseIfIdle(pointerInside: NSEvent.pressedMouseButtons != 0 && self.frame.contains(NSEvent.mouseLocation))
            }
        }
    }

    func collapseIfIdle(pointerInside: Bool) {
        guard automatic, !compact, !busy else { return }
        if pointerInside { scheduleIdle(); return }
        resize(compact: true)
    }

    func updateMode() {
        resize(compact: automatic && !busy)
        scheduleIdle()
    }

    private func resize(compact: Bool) {
        let wasCompact = self.compact
        self.compact = compact
        let size = compact ? NSSize(width: 56, height: 56) : NSSize(width: secondary.isHidden ? 230 : 274, height: 76)
        let box = screen?.visibleFrame ?? frame
        // Keep Stop over the previous microphone position. Never put Send there.
        if wasCompact { pinnedRight = frame.midX >= box.midX }
        var origin = Self.anchor(frame, size: size, screen: box)
        origin.x = pinnedRight ? frame.maxX - size.width : frame.minX
        let clamped = Self.placement(saved: origin, size: size, screens: NSScreen.screens.map(\.visibleFrame))
        setFrame(NSRect(origin: clamped ?? origin, size: size), display: true)
        grip.isHidden = compact
        contentView?.layer?.cornerRadius = compact ? 28 : 23
        mainButton.frame = NSRect(x: pinnedRight ? size.width - 52 : 4, y: (size.height - 48)/2, width: 48, height: 48)
        secondary.frame.origin.x = pinnedRight ? 12 : size.width - 50
        grip.frame.origin.x = pinnedRight ? size.width - 214 : 64
        mainButton.layer?.cornerRadius = mainButton.frame.width / 2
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
        save?.invalidate()
        save = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let screen = self.screen {
                    let snapped = Self.snap(self.frame, to: screen.visibleFrame)
                    if snapped != self.frame.origin { self.setFrameOrigin(snapped) }
                }
                self.prefs.set(NSStringFromSize(self.frame.size), forKey: "panelSize")
                self.prefs.set(NSStringFromPoint(self.frame.origin), forKey: "panelOrigin")
            }
        }
    }

    func render(_ state: PanelState, status: String, seconds: Int = 0, canSubmit: Bool = false) {
        let changed = self.state != state
        self.state = state
        let sendVisible = state == .recording(true) && canSubmit
        let layoutChanged = !secondary.isHidden != sendVisible
        secondary.isHidden = !sendVisible
        if changed || layoutChanged || state == .check {
            switch state {
            case .recording, .requested, .testing, .check, .blocked, .waiting: resize(compact: false)
            default:
                if layoutChanged || !automatic { resize(compact: false) }
            }
        }
        if changed || state == .check { scheduleIdle() }
        let color: NSColor
        switch state {
        case .off: color = NSColor(srgbRed: 0.59, green: 0.80, blue: 1.0, alpha: 1)
        case .recording: color = NSColor(srgbRed: 1, green: 0.42, blue: 0.40, alpha: 1)
        case .blocked, .waiting, .check: color = NSColor(srgbRed: 1, green: 0.77, blue: 0.35, alpha: 1)
        default: color = mint
        }
        var action = state.display
        heading.stringValue = action.title
        hint.stringValue = action.hint
        hint.font = .systemFont(ofSize: 12, weight: .medium)
        switch state {
        case .recording(let armed):
            heading.stringValue = "Codex  " + SessionClock.stamp(seconds)
            action.icon = "stop.fill"
            action.hint = tr("仅停止，不发送", "Stop without sending")
            hint.stringValue = sendVisible ? tr("停止或发送", "Stop or send") :
                (armed ? tr("原按键可提交", "Repeat key to send") : tr("停止后手动发送", "Send manually"))
        case .blocked, .requested, .check:
            if state == .check { heading.stringValue = tr("请检查", "Check app") }
            hint.stringValue = status
            if hint.intrinsicContentSize.width > hint.frame.width { hint.font = .systemFont(ofSize: 10.5) }
        default: break
        }
        dot.layer?.backgroundColor = (state == .off ? muted : color).cgColor
        grip.toolTip = status + tr("\n拖动此处移动悬浮窗", "\nDrag here to move")
        mainButton.layer?.backgroundColor = color.cgColor
        let showMic = state == .ready || state == .off
        mainButton.contentTintColor = showMic ? nil : ink
        mainButton.image = showMic ? transmitter
            : NSImage(systemSymbolName: action.icon, accessibilityDescription: action.hint)
        mainButton.toolTip = action.hint + tr(" · 拖动可移动", " · Drag to move")
        mainButton.setAccessibilityLabel(action.hint)
    }
}
