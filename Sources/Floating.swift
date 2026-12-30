import Cocoa

// Presentation only. Never use a delayed or cached view of app scope to trigger dictation.
enum PanelExclusion: Equatable {
    case unconfigured, disabled, switching, locked, restricted

    static func resolve(front: String?, own: Bool, invalidLock: Bool, target: String?, rule: AppRule) -> Self {
        if invalidLock { return .locked }
        guard !own, let front, !front.isEmpty else { return .switching }
        guard Route.configurable(target ?? front) else { return .restricted }
        return rule == .disabled ? .disabled : .unconfigured
    }

    var display: (title: String, hint: String, icon: String) {
        switch self {
        case .switching: return (tr("等待前台应用", "Waiting for app"), tr("请切回目标应用", "Return to your app"), "ellipsis")
        case .locked: return (tr("窗口锁定失效", "Window unavailable"), tr("点按重新锁定", "Review window lock"), "lock.open")
        case .restricted: return (tr("此应用不支持", "Unsupported app"), tr("点按查看设置", "Review settings"), "hand.raised")
        case .disabled: return (tr("此应用已停用", "Disabled here"), tr("点按选择听写方式", "Click for options"), "hand.raised")
        case .unconfigured: return (tr("尚未设置听写", "Not configured"), tr("点按设置此应用", "Set up this app"), "plus")
        }
    }
}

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

class DraggableMenuButton: MenuButton {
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
                if moved { (window as? FloatingPanel)?.completeDrag() }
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

final class PanelButton: DraggableMenuButton {
    // A quiet crescent on filled action buttons. Leave the transmitter artwork,
    // small receipts, focus ring and native symbol untouched.
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard bounds.width >= 38, (layer?.backgroundColor?.alpha ?? 0) > 0.8,
              !NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency else { return }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let rim = NSBezierPath(ovalIn: bounds.insetBy(dx: 1, dy: 1))
        rim.lineWidth = 0.75
        NSColor.white.withAlphaComponent(0.24).setStroke()
        rim.stroke()
        let arc = NSBezierPath()
        arc.appendArc(withCenter: NSPoint(x: bounds.midX, y: bounds.midY),
                      radius: bounds.width / 2 - 3.5, startAngle: 223, endAngle: 264)
        arc.lineWidth = 1.5
        arc.lineCapStyle = .round
        NSColor.white.withAlphaComponent(0.40).setStroke()
        arc.stroke()
    }
}

private final class Grip: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { rightMouseDown(with: event); return }
        window?.performDrag(with: event)
        (window as? FloatingPanel)?.completeDrag()
    }
}

// CALayer stores resolved colors, so refresh them even when the panel is idle.
private final class PanelSurface: NSView {
    var appearanceDidChange: (() -> Void)?
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        appearanceDidChange?()
    }
}

// Static vector optics overlay for the expanded glass capsule: outer dark meniscus
// hairline, inner bright refraction rim, top specular sheen and subtle semantic caustic.
private final class PanelOpticsOverlay: NSView {
    private let cornerRadius = FloatingPanel.expandedRadius
    var causticColor: NSColor = .clear { didSet { needsDisplay = true } }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let solid = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        let highContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast

        let outerRect = bounds.insetBy(dx: 0.3, dy: 0.3)
        let outerPath = NSBezierPath(roundedRect: outerRect, xRadius: cornerRadius, yRadius: cornerRadius)

        // Inner bright refraction rim.
        let innerRect = bounds.insetBy(dx: 1.0, dy: 1.0)
        let innerPath = NSBezierPath(roundedRect: innerRect, xRadius: max(0, cornerRadius - 0.7), yRadius: max(0, cornerRadius - 0.7))
        NSColor.white.withAlphaComponent(dark ? (solid ? 0.14 : 0.22) : (solid ? 0.55 : 0.72)).setStroke()
        innerPath.lineWidth = 0.75
        innerPath.stroke()

        // Delicate top-edge specular sheen and bottom semantic caustic glow.
        if !solid {
            NSGraphicsContext.saveGraphicsState()
            outerPath.addClip()
            if !highContrast {
                let sheen = NSBezierPath()
                let inset = min(cornerRadius, bounds.width * 0.25)
                sheen.move(to: NSPoint(x: bounds.minX + inset, y: bounds.maxY - 1.0))
                sheen.line(to: NSPoint(x: bounds.maxX - inset, y: bounds.maxY - 1.0))
                sheen.lineWidth = 1.2
                sheen.lineCapStyle = .round
                NSColor.white.withAlphaComponent(dark ? 0.16 : 0.52).setStroke()
                sheen.stroke()
            }
            if causticColor.alphaComponent > 0.01 {
                let glow = NSGradient(starting: causticColor.withAlphaComponent(dark ? 0.22 : 0.18),
                                      ending: causticColor.withAlphaComponent(0))
                glow?.draw(in: NSRect(x: 0, y: 0, width: bounds.width, height: 14), angle: 90)
            }
            NSGraphicsContext.restoreGraphicsState()
        }

        // Outer dark meniscus hairline keeps light glass crisp on white windows.
        let outerAlpha: CGFloat = highContrast ? (dark ? 0.52 : 0.36) : (dark ? 0.42 : 0.14)
        NSColor.black.withAlphaComponent(outerAlpha).setStroke()
        outerPath.lineWidth = 0.55
        outerPath.stroke()
    }
}

final class FloatingPanel: NSPanel, NSWindowDelegate {
    static let expandedRadius: CGFloat = 31
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    private let prefs: UserDefaults
    private var material: NSView?
    private let optics = PanelOpticsOverlay()
    private var showsReceipt = false
    private let mainButton = PanelButton()
    private let gear = MenuButton()
    private let handle = EdgeDrop()
    private(set) var tucked = false
    private var hovering = false
    private var hoverDelay: Timer?
    private lazy var aquaLightFace = face(ready: false, dark: false)
    private lazy var aquaDarkFace = face(ready: false, dark: true)
    private lazy var mintLightFace = face(ready: true, dark: false)
    private lazy var mintDarkFace = face(ready: true, dark: true)

    private func face(ready: Bool, dark: Bool) -> NSImage {
        let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        return NSImage(size: NSSize(width: 44, height: 44), flipped: false) { _ in
            if let appearance {
                appearance.performAsCurrentDrawingAppearance {
                    MicMark.drawControl(ready: ready)
                }
            } else {
                MicMark.drawControl(ready: ready)
            }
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
    private var folding: Timer?
    var quiet: Bool { state == .excluded }
    var idleDelay: TimeInterval { state == .excluded ? 0.55 : (compact ? 0.8 : 1.4) }
    private static let snapDistance: CGFloat = 28
    private func cancelFold() {
        folding?.invalidate()
        folding = nil
        contentView?.layer?.removeAnimation(forKey: "fold")
    }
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
        body.layer?.cornerRadius = Self.expandedRadius
        body.layer?.cornerCurve = .continuous
        body.layer?.borderWidth = 1
        contentView = body
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView(frame: body.bounds)
            glass.style = .clear
            glass.cornerRadius = Self.expandedRadius
            glass.autoresizingMask = [.width, .height]
            glass.contentView = NSView(frame: glass.bounds)
            glass.contentView?.menu = owner.menu
            glass.menu = owner.menu
            body.addSubview(glass)
            material = glass
        }
        #endif
        if material == nil {
            let blur = NSVisualEffectView(frame: body.bounds)
            blur.blendingMode = .behindWindow
            blur.material = .hudWindow
            blur.state = .active
            blur.autoresizingMask = [.width, .height]
            blur.wantsLayer = true
            blur.layer?.cornerRadius = Self.expandedRadius
            blur.layer?.masksToBounds = true
            blur.menu = owner.menu
            body.addSubview(blur)
            material = blur
        }
        optics.frame = body.bounds
        optics.autoresizingMask = [.width, .height]
        body.addSubview(optics)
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
        handle.wantsLayer = true
        handle.draggable = true
        handle.target = self
        handle.action = #selector(revealEdge)
        handle.setAccessibilityLabel(tr("展开悬浮窗", "Expand floating control"))
        handle.toolTip = tr("悬停或点按展开 · 右键菜单", "Hover or click to expand · Right-click for menu")
        button(secondary, x: 224, size: 38, "paperplane.fill", tr("结束并尝试提交", "Finish and submit"), #selector(Controller.panelSubmit))
        secondary.layer?.backgroundColor = mint.cgColor
        secondary.contentTintColor = ink
        secondary.isHidden = true
        grip.frame = NSRect(x: 69, y: 0, width: 150, height: 76)
        body.addSubview(grip)
        dot.frame = NSRect(x: 8, y: 45.5, width: 7, height: 7)
        dot.wantsLayer = true
        dot.layer?.cornerRadius = 3.5
        grip.addSubview(dot)
        heading.frame = NSRect(x: 20, y: 38, width: 129, height: 22)
        heading.font = .systemFont(ofSize: 16, weight: .semibold)
        heading.textColor = .white
        hint.frame = NSRect(x: 8, y: 16, width: 141, height: 18)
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

    @objc private func revealEdge() {
        guard tucked, !busy else { return }
        hoverDelay?.invalidate()
        resize(compact: false)
        scheduleIdle()
    }

    override func mouseEntered(with event: NSEvent) {
        cancelFold()
        hovering = true
        applyAppearance()
        idle?.invalidate()
        hoverDelay?.invalidate()
        guard compact && !busy && !quiet else { return }
        hoverDelay = Timer.scheduledTimer(withTimeInterval: 0.26, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.hovering, self.isVisible, self.compact, !self.busy, !self.quiet,
                      NSEvent.pressedMouseButtons == 0, self.frame.contains(NSEvent.mouseLocation) else { return }
                self.resize(compact: false)
            }
        }
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        applyAppearance()
        hoverDelay?.invalidate()
        scheduleIdle()
    }

    func scheduleIdle() {
        idle?.invalidate()
        guard automatic, !tucked, !busy else { return }
        idle = Timer.scheduledTimer(withTimeInterval: idleDelay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isVisible else { return }
                self.beginFold()
            }
        }
    }

    // Animate only the surface. Keep the window and hit targets still until
    // completion, and cancel immediately on hover, a drag or a new session.
    func beginFold() {
        guard automatic, !busy, !tucked, folding == nil else { return }
        if frame.contains(NSEvent.mouseLocation) || NSEvent.pressedMouseButtons != 0 {
            scheduleIdle()
            return
        }
        guard let box = screen?.visibleFrame else { return }
        let right = frame.midX >= box.midX
        let gap = right ? box.maxX - frame.maxX : frame.minX - box.minX
        let edge = gap <= Self.snapDistance
        guard edge || !compact else { return }
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, let layer = contentView?.layer else {
            collapseIfIdle(pointerInside: false)
            return
        }
        let width: CGFloat = edge ? EdgeDrop.hitSize.width : 44
        let height: CGFloat = edge ? EdgeDrop.hitSize.height : 44
        let dx = ((right ? 1 : 0) - layer.anchorPoint.x) * (frame.width - width)
        let dy = (0.5 - layer.anchorPoint.y) * (frame.height - height)
        let fold = CABasicAnimation(keyPath: "transform")
        fold.fromValue = CATransform3DIdentity
        fold.toValue = CATransform3DScale(CATransform3DMakeTranslation(dx, dy, 0),
                                          width / frame.width, height / frame.height, 1)
        fold.duration = 0.18
        fold.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        fold.fillMode = .forwards
        fold.isRemovedOnCompletion = false
        layer.add(fold, forKey: "fold")
        folding = Timer.scheduledTimer(withTimeInterval: fold.duration, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.cancelFold()
                guard self.isVisible else { return }
                self.collapseIfIdle(pointerInside: self.frame.contains(NSEvent.mouseLocation) || NSEvent.pressedMouseButtons != 0)
            }
        }
    }

    func collapseIfIdle(pointerInside: Bool) {
        guard automatic, !tucked, !busy else { return }
        if pointerInside { scheduleIdle(); return }
        guard let box = screen?.visibleFrame else { return }
        let right = frame.midX >= box.midX
        let edge = (right ? box.maxX - frame.maxX : frame.minX - box.minX) <= Self.snapDistance
        if edge {
            setFrameOrigin(NSPoint(x: right ? box.maxX - frame.width : box.minX, y: frame.minY))
        }
        if edge || !compact { resize(compact: true, tuck: edge) }
    }

    func updateMode() {
        resize(compact: automatic && !busy)
        scheduleIdle()
    }

    private func resize(compact: Bool, tuck: Bool = false) {
        cancelFold()
        let wasCompact = self.compact
        let wasTucked = tucked
        self.compact = compact
        tucked = tuck
        let showGear = !compact && !busy
        let size = compact ? (tuck ? EdgeDrop.hitSize : NSSize(width: 44, height: 44))
                           : NSSize(width: showGear ? 254 : (secondary.isHidden ? 230 : 274), height: 76)
        let box = screen?.visibleFrame ?? frame
        // Keep Stop over the previous microphone position. Never put Send there.
        if wasCompact || tuck { pinnedRight = frame.midX >= box.midX }
        var origin = Self.anchor(frame, size: size, screen: box)
        origin.x = pinnedRight ? frame.maxX - size.width : frame.minX
        let clamped = Self.placement(saved: origin, size: size, screens: NSScreen.screens.map(\.visibleFrame))
        setFrame(NSRect(origin: clamped ?? origin, size: size), display: true)
        grip.isHidden = compact
        let layer = contentView?.layer
        layer?.cornerRadius = tuck ? 0 : (compact ? 22 : Self.expandedRadius)
        layer?.borderWidth = 0
        optics.isHidden = compact
        applyAppearance()
        handle.isHidden = !tuck
        handle.frame = NSRect(origin: .zero, size: size)
        if tuck {
            handle.atRight = pinnedRight
            if isVisible { handle.settle() }
        }
        gear.isHidden = !showGear
        gear.frame = NSRect(x: pinnedRight ? 6 : size.width - 40, y: 21, width: 34, height: 34)
        mainButton.isHidden = tuck
        let side: CGFloat = showsReceipt ? 34 : 48
        let inset: CGFloat = showsReceipt ? 30 : 35
        let center = pinnedRight ? size.width - inset : inset
        mainButton.frame = compact ? NSRect(x: 0, y: 0, width: 44, height: 44)
                                   : NSRect(x: center - side/2, y: (size.height - side)/2, width: side, height: side)
        secondary.frame.origin.x = (pinnedRight ? inset : size.width - inset) - secondary.frame.width / 2
        let textInset: CGFloat = showGear ? 64 : 68
        grip.frame.origin.x = pinnedRight ? size.width - textInset - grip.frame.width : 64
        mainButton.layer?.cornerRadius = mainButton.frame.width / 2
        if wasTucked && !compact && !busy && isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let reveal = CABasicAnimation(keyPath: "opacity")
            reveal.fromValue = 0.3
            reveal.toValue = 1
            reveal.duration = 0.16
            grip.wantsLayer = true
            grip.layer?.add(reveal, forKey: "reveal")
        }
        invalidateShadow()
    }

    static func anchor(_ frame: NSRect, size: NSSize, screen: NSRect) -> NSPoint {
        let x = frame.midX < screen.midX ? frame.minX : frame.maxX - size.width
        let y = frame.minY <= screen.minY ? screen.minY :
            (frame.maxY >= screen.maxY ? screen.maxY - size.height : frame.midY - size.height/2)
        return NSPoint(x: x, y: y)
    }

    fileprivate func completeDrag() {
        guard let screen else { return }
        let target = Self.snap(frame, to: screen.visibleFrame, distance: Self.snapDistance)
        if target != frame.origin { setFrameOrigin(target) }
        if tucked && target.x != screen.visibleFrame.minX && target.x + frame.width != screen.visibleFrame.maxX {
            resize(compact: true)
        }
        scheduleSave()
        scheduleIdle()
    }

    static func snap(_ frame: NSRect, to screen: NSRect, distance: CGFloat = 12) -> NSPoint {
        func edge(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
            if value - low <= distance { return low }
            if high - value <= distance { return high }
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
                    if self.tucked {
                        let box = screen.visibleFrame
                        if abs(self.frame.minX - box.minX) >= 1 && abs(self.frame.maxX - box.maxX) >= 1 {
                            self.resize(compact: true)
                        } else {
                            self.handle.atRight = self.frame.midX > box.midX
                        }
                    }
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
        return reduceTransparency ? 1 : CGFloat(min(100, max(40, percent))) / 100
    }

    @objc func applyAppearance() {
        guard let surface = contentView, let layer = surface.layer else { return }
        let dark = surface.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let background = dark ? ink : NSColor(srgbRed: 0.96, green: 0.98, blue: 1, alpha: 1)
        let foreground: NSColor = dark ? .white : ink
        let accent = dark ? mint : NSColor(srgbRed: 0.04, green: 0.45, blue: 0.41, alpha: 1)
        let tint: NSColor
        switch state {
        case .recording: tint = NSColor(srgbRed: 1, green: 0.42, blue: 0.40, alpha: 1)
        case .blocked, .waiting, .multiple, .check, .unconfirmed:
            tint = NSColor(srgbRed: 1, green: 0.77, blue: 0.35, alpha: 1)
        default: tint = accent
        }
        let opacity = Self.opacity(prefs, reduceTransparency: NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)
        // The compact face draws its own disc, independent of the surface.
        // Fade it as a group so the windscreen and its highlights stay aligned.
        layer.backgroundColor = (compact ? NSColor.clear : background.withAlphaComponent(max(0.70, opacity))).cgColor
        let idleOpacity = hovering ? max(0.92, opacity) : opacity
        mainButton.alphaValue = compact && (state == .ready || state == .off) ? idleOpacity : 1
        handle.ready = state == .ready
        handle.alphaValue = idleOpacity
        material?.isHidden = tucked || NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        let radius: CGFloat = compact ? 22 : Self.expandedRadius
        #if compiler(>=6.2)
        if #available(macOS 26.0, *), let glass = material as? NSGlassEffectView { glass.cornerRadius = radius }
        #endif
        if let blur = material as? NSVisualEffectView {
            blur.material = dark ? .hudWindow : .popover
            blur.layer?.cornerRadius = radius
        }
        material?.alphaValue = compact ? idleOpacity * 0.72 : opacity * 0.50
        optics.isHidden = compact
        switch state {
        case .recording: optics.causticColor = NSColor(srgbRed: 1, green: 0.42, blue: 0.40, alpha: 1)
        case .blocked, .waiting, .multiple, .check, .unconfirmed: optics.causticColor = NSColor(srgbRed: 1, green: 0.76, blue: 0.30, alpha: 1)
        case .ready: optics.causticColor = accent
        default: optics.causticColor = .clear
        }
        layer.borderWidth = 0
        gear.contentTintColor = foreground.withAlphaComponent(dark ? 0.86 : 0.78)
        handle.contentTintColor = accent
        heading.textColor = foreground
        hint.textColor = dark ? muted : ink.withAlphaComponent(0.78)
        let indicator = state == .off ? foreground.withAlphaComponent(0.56) : tint
        dot.layer?.backgroundColor = (needsPermission ? NSColor.systemOrange : indicator).cgColor
        let showMic = state == .ready || state == .off
        if showMic {
            mainButton.image = state == .ready
                ? (dark ? mintDarkFace : mintLightFace)
                : (dark ? aquaDarkFace : aquaLightFace)
        }
        mainButton.layer?.backgroundColor = showMic ? NSColor.clear.cgColor : tint.cgColor
        mainButton.contentTintColor = showMic ? nil : (!dark && tint == accent ? .white : ink)
        mainButton.layer?.borderWidth = showsReceipt ? 1.25 : 0
        mainButton.layer?.borderColor = accent.withAlphaComponent(dark ? 0.56 : 0.46).cgColor
        if showsReceipt {
            mainButton.layer?.backgroundColor = accent.withAlphaComponent(dark ? 0.12 : 0.10).cgColor
            mainButton.contentTintColor = accent
        }
        secondary.layer?.backgroundColor = accent.cgColor
        secondary.contentTintColor = dark ? ink : .white
    }

    func render(_ state: PanelState, status: String, seconds: Int = 0, canSubmit: Bool = false,
                manualReason: ManualReason? = nil, source: Trigger? = nil, phase: StopPhase? = nil, app: NativeApp? = nil, countdown: ReviewGate? = nil, targetName: String? = nil,
                delivery: Delivery = .immediate, inputNotice: String? = nil, trial: Bool = false,
                exclusion: PanelExclusion = .unconfigured) {
        if state == .excluded { hoverDelay?.invalidate() }
        let changed = self.state != state
        self.state = state
        let sendVisible = state == .recording(true) && canSubmit && !trial
        let receipt = state == .requested && phase != nil && countdown == nil
        let layoutChanged = !secondary.isHidden != sendVisible || showsReceipt != receipt
        showsReceipt = receipt
        mainButton.symbolConfiguration = .init(pointSize: receipt ? 15 : 21, weight: .semibold)
        secondary.isHidden = !sendVisible
        if changed || layoutChanged || state == .check {
            switch state {
            case .recording, .requested, .testing, .check, .unconfirmed, .blocked, .waiting, .multiple: resize(compact: false)
            default:
                if layoutChanged || !automatic || !compact { resize(compact: false) }
            }
        }
        if changed || state == .check { scheduleIdle() }
        heading.font = .systemFont(ofSize: 15, weight: .semibold)
        var action = state.display
        if quiet {
            action = exclusion.display
        }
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
            } else if trial {
                hint.stringValue = tr("测试中 · 只停不发", "Test · Stop only")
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
            // Keep the stop/send instruction visible. A brief input hint
            // replaces only the app name, never a safety message.
            if let inputNotice {
                heading.font = .systemFont(ofSize: 12, weight: .semibold)
                heading.stringValue = inputNotice
                heading.toolTip = inputNotice
            }
        case .unconfirmed:
            action.hint = tr("仅关闭提示，不停止或发送", "Dismiss only, without stopping or sending")
        case .multiple:
            action.hint = tr("结束按键测试", "End button test")
        case .blocked, .requested, .check:
            hint.stringValue = status
            if hint.intrinsicContentSize.width > hint.frame.width { hint.font = .systemFont(ofSize: 10.5) }
        default: break
        }
        if let phase {
            heading.stringValue = phase.title
            if phase == .manual { heading.toolTip = status }
            hint.stringValue = phase.detail
            action.icon = phase.symbol
            action.hint = phase == .stopping || phase == .checking
                ? phase.detail : tr("关闭提示", "Dismiss") + " · " + phase.message
        }
        if let countdown {
            let prompt = countdown.display(now: ProcessInfo.processInfo.systemUptime, source: source)
            heading.stringValue = prompt.title
            hint.stringValue = prompt.hint
            action.icon = prompt.icon
            action.hint = prompt.icon == "xmark" ? tr("取消发送，保留文字", "Cancel and keep draft") : prompt.hint
        } else if trial, state == .off || state == .ready {
            heading.stringValue = tr("听写测试", "Dictation test")
            hint.stringValue = tr("不发送 · 右键结束测试", "No send · Right-click to end")
            action.hint = tr("点按测试听写，不发送", "Try dictation without sending")
            heading.toolTip = targetName
        } else if let targetName, state == .off || state == .ready {
            heading.stringValue = targetName
            heading.toolTip = targetName
            hint.stringValue = tr("已固定 · 点按调用", "Fixed · Click to start")
        }
        if hint.intrinsicContentSize.width > hint.frame.width {
            hint.font = .systemFont(ofSize: 10.5, weight: .medium)
        }
        let missing = (state == .off || state == .ready) && !AXIsProcessTrusted()
        if missing {
            heading.stringValue = tr("去授权", "Allow access")
            action.hint = tr("点按打开辅助功能", "Open Accessibility")
            hint.stringValue = action.hint
        }
        hint.toolTip = hint.stringValue
        heading.setAccessibilityLabel(heading.stringValue)
        hint.setAccessibilityLabel(hint.stringValue)
        needsPermission = missing
        applyAppearance()
        grip.toolTip = status + tr("\n拖动此处移动悬浮窗", "\nDrag here to move")

        let showMic = state == .ready || state == .off
        let dark = contentView?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        mainButton.image = showMic
            ? (state == .ready ? (dark ? mintDarkFace : mintLightFace) : (dark ? aquaDarkFace : aquaLightFace))
            : NSImage(systemSymbolName: action.icon, accessibilityDescription: action.hint)
        mainButton.toolTip = action.hint + tr(" · 右键菜单 · 拖到左右边缘隐藏", " · Right-click for menu · Drag to a side to hide")
        mainButton.setAccessibilityLabel(action.hint)
    }
}
