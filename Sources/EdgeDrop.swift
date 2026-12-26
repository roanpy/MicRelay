import AppKit

/// A calm, plump liquid-glass edge bead with a fixed hit area. Only the drawing is animated.
final class EdgeDrop: DraggableMenuButton {
    static let hitSize = NSSize(width: 28, height: 56)
    static let visibleSize = NSSize(width: 20, height: 48)
    var atRight = false { didSet { needsDisplay = true } }
    var ready = true { didSet { needsDisplay = true } }
    // Draw with the same upward y-axis as the offscreen lens preview.
    override var isFlipped: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let highContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        let solid = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        let t = NSAffineTransform()
        if atRight { t.translateX(by: bounds.width, yBy: 0); t.scaleX(by: -1, yBy: 1) }
        t.translateX(by: 0, yBy: (bounds.height - Self.visibleSize.height) / 2)
        t.concat()

        // Continuous tangents at both shoulders. The heavy end hangs slightly
        // below the centre and a narrow meniscus connects it to the edge.
        let curvePath = NSBezierPath()
        curvePath.move(to: NSPoint(x: 0, y: 1))
        curvePath.curve(to: NSPoint(x: 7, y: 8),
                        controlPoint1: NSPoint(x: 0.4, y: 6),
                        controlPoint2: NSPoint(x: 2.6, y: 7))
        curvePath.curve(to: NSPoint(x: 19, y: 22),
                        controlPoint1: NSPoint(x: 13.6, y: 9.5),
                        controlPoint2: NSPoint(x: 19, y: 14.5))
        curvePath.curve(to: NSPoint(x: 7, y: 37),
                        controlPoint1: NSPoint(x: 19, y: 29.5),
                        controlPoint2: NSPoint(x: 13.6, y: 34))
        curvePath.curve(to: NSPoint(x: 0, y: 47),
                        controlPoint1: NSPoint(x: 2.6, y: 39),
                        controlPoint2: NSPoint(x: 0.4, y: 41))

        let shape = curvePath.copy() as! NSBezierPath
        shape.close()

        // Subtle contact shadow inside the transparent hit margin.
        if !solid {
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(dark ? 0.28 : 0.14)
            shadow.shadowBlurRadius = 3.5
            shadow.shadowOffset = NSSize(width: atRight ? -1.5 : 1.5, height: -1.5)
            shadow.set()
            NSColor.black.withAlphaComponent(0.01).setFill()
            shape.fill()
            NSGraphicsContext.restoreGraphicsState()
        }

        MicMark.fillLens(shape, ready: ready)

        // Whisper-soft top-shoulder radial highlight inside the glass bead.
        NSGraphicsContext.saveGraphicsState()
        shape.addClip()
        let sheenColor = NSColor.white.withAlphaComponent(dark ? 0.20 : 0.48)
        if let sheen = NSGradient(starting: sheenColor, ending: sheenColor.withAlphaComponent(0)) {
            let pt = NSPoint(x: 8, y: 34)
            sheen.draw(fromCenter: pt, radius: 0, toCenter: pt, radius: 9, options: [])
        }
        // A short, tapered reflection follows the rounded upper shoulder.
        if !solid && !highContrast {
            let glint = NSBezierPath()
            glint.move(to: NSPoint(x: 6, y: 35))
            glint.curve(to: NSPoint(x: 15.6, y: 27.4), controlPoint1: NSPoint(x: 11, y: 34.5),
                        controlPoint2: NSPoint(x: 14.5, y: 31))
            glint.curve(to: NSPoint(x: 6, y: 35), controlPoint1: NSPoint(x: 12, y: 31.7),
                        controlPoint2: NSPoint(x: 9, y: 32.3))
            NSColor.white.withAlphaComponent(dark ? 0.50 : 0.88).setFill()
            glint.fill()
        }
        NSGraphicsContext.restoreGraphicsState()

        // Smooth vertical-gradient bright optical rim along the exposed curve only.
        if let cg = NSGraphicsContext.current?.cgContext {
            cg.saveGState()
            let clipCG = shape.cgPath
            cg.addPath(clipCG)
            cg.clip()
            cg.beginPath()
            cg.addPath(curvePath.cgPath)
            cg.setLineWidth(1.6)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            cg.replacePathWithStrokedPath()
            cg.clip()
            let rimColors = dark
                ? [NSColor.white.withAlphaComponent(0.44).cgColor,
                   NSColor.white.withAlphaComponent(0.10).cgColor,
                   NSColor.white.withAlphaComponent(0.22).cgColor]
                : [NSColor.white.withAlphaComponent(0.92).cgColor,
                   NSColor.white.withAlphaComponent(0.30).cgColor,
                   NSColor.white.withAlphaComponent(0.58).cgColor]
            let space = CGColorSpace(name: CGColorSpace.sRGB)!
            if let grad = CGGradient(colorsSpace: space, colors: rimColors as CFArray, locations: [0.0, 0.50, 1.0]) {
                cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 45), end: CGPoint(x: 0, y: 3), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            cg.restoreGState()
        }

        // Outer 0.5pt meniscus dark hairline along the exposed curve only.
        let outerAlpha: CGFloat = highContrast ? (dark ? 0.56 : 0.38) : (dark ? 0.38 : 0.16)
        NSColor.black.withAlphaComponent(outerAlpha).setStroke()
        curvePath.lineWidth = 0.5
        curvePath.stroke()

        if isHighlighted { NSColor.black.withAlphaComponent(0.14).setFill(); shape.fill() }

        // Quiet three-bar equalizer motif tying back to the transmitter screen.
        let barColor = ready
            ? MicMark.rgb(dark ? 0x62f2d6 : 0x0b8c76)
            : (dark ? NSColor.white.withAlphaComponent(0.55) : MicMark.rgb(0x465c6c).withAlphaComponent(0.68))
        barColor.setFill()
        for (i, height) in [5.5, 11.0, 6.5].enumerated() {
            let h = CGFloat(height)
            NSBezierPath(roundedRect: NSRect(x: CGFloat(i) * 3.0 + 4.8, y: 22.5 - h / 2, width: 1.5, height: h),
                         xRadius: 0.75, yRadius: 0.75).fill()
        }
    }

    func settle() {
        layer?.removeAnimation(forKey: "edge-settle")
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, let layer else { return }
        // Calm area-conserving surface-tension settle anchored to the screen edge.
        let steps: [(CGFloat, CGFloat)] = [(0.68, 1.05), (1.04, 0.985), (0.985, 1.008), (1.0, 1.0)]
        let animation = CAKeyframeAnimation(keyPath: "transform")
        animation.values = steps.map { (sx, sy) -> NSValue in
            let shiftX = (1 - sx) * bounds.midX * (atRight ? 1 : -1)
            let shiftY = (1 - sy) * bounds.midY
            let offset = CATransform3DMakeTranslation(shiftX, shiftY, 0)
            return NSValue(caTransform3D: CATransform3DScale(offset, sx, sy, 1))
        }
        animation.keyTimes = [0, 0.42, 0.72, 1]
        animation.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 3)
        animation.duration = 0.26
        layer.add(animation, forKey: "edge-settle")
    }
}
