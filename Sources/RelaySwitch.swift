import AppKit

/// Native two-state button tracking, keyboard activation and accessibility.
/// Animation is purely visual: the action always sees the committed state.
final class RelaySwitch: NSButton {
    private var position: CGFloat = 0 { didSet { needsDisplay = true } }
    private var destination: CGFloat = 0
    private var motion: Timer?
    private var track: NSRect {
        NSRect(x: bounds.maxX - 44, y: bounds.midY - 12, width: 44, height: 24)
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        setButtonType(.switch)
        title = ""
        isBordered = false
        focusRingType = .exterior
        setAccessibilityRole(.button)
        setAccessibilitySubrole(.switch)
    }
    required init?(coder: NSCoder) { nil }
    override func accessibilityValue() -> Any? { NSNumber(value: state == .on) }
    override func accessibilityPerformPress() -> Bool {
        guard isEnabled, !isHiddenOrHasHiddenAncestor else { return false }
        performClick(nil)
        return true
    }
    override func sizeToFit() { setFrameSize(NSSize(width: 54, height: 30)) }
    override var focusRingMaskBounds: NSRect { track }
    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: track, xRadius: 12, yRadius: 12).fill()
    }
    override var state: NSControl.StateValue {
        didSet { updatePosition() }
    }
    override func sendAction(_ action: Selector?, to target: Any?) -> Bool {
        // AppKit's cell may toggle before dispatch without invoking the setter.
        let handled = super.sendAction(action, to: target)
        updatePosition()
        return handled
    }

    private func updatePosition() {
        let end: CGFloat = state == .on ? 1 : 0
        guard destination != end else { return }
        destination = end
        motion?.invalidate()
        motion = nil
        guard window?.isVisible == true, !isHiddenOrHasHiddenAncestor,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            position = end
            return
        }
        let from = position
        let start = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self else { timer.invalidate(); return }
                let elapsed = ProcessInfo.processInfo.systemUptime - start
                let t = min(1, CGFloat(elapsed / 0.18))
                if t >= 1 || self.window?.isVisible != true || self.isHiddenOrHasHiddenAncestor ||
                    NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                    timer.invalidate()
                    self.motion = nil
                    self.position = end
                } else {
                    self.position = from + (end - from) * t * t * (3 - 2 * t)
                }
            }
        }
        motion = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let contrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        let solid = contrast || NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        let p = position
        let rail = NSBezierPath(roundedRect: track, xRadius: 12, yRadius: 12)
        let off = MicMark.rgb(dark ? 0x55585c : 0xb4bec2)
        let on = MicMark.rgb(dark ? 0x108875 : 0x007969)
        let tint = off.blended(withFraction: p, of: on) ?? off
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let ctx = NSGraphicsContext.current?.cgContext
        ctx?.setAlpha(isEnabled ? 1 : 0.45)
        tint.setFill()
        rail.fill()
        if !solid {
            NSGradient(starting: .white.withAlphaComponent(0.14), ending: .black.withAlphaComponent(0.05))?
                .draw(in: rail, angle: isFlipped ? 90 : -90)
        }
        (contrast ? NSColor.labelColor : NSColor.labelColor.withAlphaComponent(0.18)).setStroke()
        rail.lineWidth = contrast ? 1.5 : 0.7
        rail.stroke()
        // Stretch only in transit. The two end states have equal circular knobs.
        let travel = userInterfaceLayoutDirection == .rightToLeft ? 1 - p : p
        let stretch = 16 * p * (1 - p) + (isHighlighted && !solid ? 1.5 : 0)
        let rect = NSRect(x: track.minX + 2 + (20 - stretch) * travel,
                          y: track.midY - 10, width: 20 + stretch, height: 20)
        let knob = NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10)
        if !solid {
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
            shadow.shadowBlurRadius = 2
            shadow.shadowOffset = NSSize(width: 0, height: -1)
            shadow.set()
        }
        NSColor.white.setFill()
        knob.fill()
    }
}
