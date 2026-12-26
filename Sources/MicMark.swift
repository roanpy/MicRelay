import AppKit

// A clip-on transmitter with a furry windscreen. Render the detailed artwork
// only at build time. Use a silhouette for tiny icon representations.
enum MicMark {
    private static func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
    }

    private static func stroke(_ path: NSBezierPath, _ width: CGFloat, _ color: NSColor) {
        color.setStroke()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    static func draw(_ size: CGFloat, badge: Bool, ink: NSColor, small: Bool = false) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let scale = NSAffineTransform()
        scale.scale(by: size / 100)
        scale.concat()
        if badge {
            let tile = rounded(6, 6, 88, 88, 21)
            NSGradient(colors: [rgb(0xb9ffe9), rgb(0x55e8cd), rgb(0x1ab0c0)])!.draw(in: tile, angle: -62)
            tile.addClip()
            let tilt = NSAffineTransform()
            tilt.translateX(by: 50, yBy: 50)
            tilt.rotate(byDegrees: -10)
            tilt.translateX(by: -50, yBy: -50)
            tilt.concat()
            if !small {
                drawTransmitter()
                return
            }
            let inset = NSAffineTransform()
            inset.translateX(by: 12, yBy: 11)
            inset.scale(by: 0.76)
            inset.concat()
        }
        let color = badge ? rgb(0x142235) : ink
        color.setFill()
        rounded(30, 5, 42, 56, 10).fill()
        rounded(19, 18, 7, 31, 3.5).fill()
        // Broad tufts stay distinct at 18 points.
        let fur = NSBezierPath()
        let count = small ? 13 : 19
        for i in 0..<(count * 2) {
            let a = CGFloat(i) * .pi / CGFloat(count)
            let r: CGFloat = i % 2 == 0 ? 1 : 0.79
            let point = NSPoint(x: 50 + 40*r*cos(a) + 2*sin(3*a),
                                y: 68 + 28*r*sin(a) + 2*cos(4*a))
            if i == 0 { fur.move(to: point) } else { fur.line(to: point) }
        }
        fur.close()
        fur.fill()
        if badge { rgb(0x78f9dc).setFill() }
        else { NSGraphicsContext.current?.cgContext.setBlendMode(.clear) }
        if small {
            rounded(42, 18, 18, 9, 4.5).fill()
        } else {
            for (x,h): (CGFloat,CGFloat) in [(39,9),(48,20),(57,13)] {
                rounded(x, 24-h/2, 6, h, 3).fill()
            }
        }
    }

    static func rgb(_ value: Int) -> NSColor {
        NSColor(srgbRed: CGFloat((value >> 16) & 255)/255, green: CGFloat((value >> 8) & 255)/255,
                blue: CGFloat(value & 255)/255, alpha: 1)
    }

    private static func drawTransmitter() {
        #if ICON_BUILD
        artwork()
        #endif
    }

    @MainActor static let appIcon: NSImage = {
        if let url = Bundle.main.url(forResource: "MicRelay", withExtension: "icns"),
           let image = NSImage(contentsOf: url) {
            image.isTemplate = false
            return image
        }
        return NSImage(size: NSSize(width: 32, height: 32), flipped: false) { _ in
            draw(32, badge: true, ink: .black, small: true)
            return true
        }
    }()

    // Let the status bar choose the foreground independently of the app theme.
    @MainActor static let menuIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
            draw(18, badge: false, ink: .black, small: true)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = tr("带防风毛套的领夹麦克风", "Wireless clip-on microphone")
        return image
    }()
}

// Keep the state indicator in color without tinting the template or intercepting clicks.
final class StatusDot: NSView {
    var color: NSColor = .systemGray { didSet { needsDisplay = true } }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let button = superview as? NSButton, let cell = button.cell else { return }
        let rect = cell.imageRect(forBounds: button.bounds)
        let center = convert(NSPoint(x: rect.maxX - 4, y: rect.midY + (button.isFlipped ? 5 : -5)), from: button)
        let dot = NSRect(x: center.x - 3, y: center.y - 3, width: 6, height: 6)
        NSColor.labelColor.setFill()
        NSBezierPath(ovalIn: dot.insetBy(dx: -0.75, dy: -0.75)).fill()
        color.setFill()
        NSBezierPath(ovalIn: dot).fill()
    }
}

#if ICON_BUILD
extension MicMark {
    static func artwork() {
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowBlurRadius = 4
        shadow.shadowOffset = NSSize(width: 1, height: -3)
        shadow.shadowColor = rgb(0x003043).withAlphaComponent(0.55)
        shadow.set()
        rgb(0x16202e).setFill()
        rounded(30, 14, 41, 49, 7).fill()
        NSBezierPath(ovalIn: NSRect(x: 24, y: 48, width: 52, height: 37)).fill()
        NSGraphicsContext.restoreGraphicsState()

        func metal(_ path: NSBezierPath, _ colors: [Int], _ angle: CGFloat = 0) {
            NSGradient(colors: colors.map(rgb))!.draw(in: path, angle: angle)
        }
        metal(rounded(24, 22, 9, 33, 3.4), [0x131f2c,0x7a8996,0x111b29,0x0b121c])
        metal(rounded(29, 14, 42, 48, 7), [0x718599,0x212938,0x080e18,0x293440])
        metal(rounded(33, 14.8, 37.6, 46, 6.2), [0x354457,0x101820,0x1b2533], -55)
        stroke(rounded(33, 14.8, 37.6, 46, 6.2), 0.55, rgb(0x738293))
        metal(rounded(34.5, 16.2, 34.6, 43, 5.1), [0x0a111c,0x263342,0x0c131e], -62)
        metal(rounded(70.7, 31.5, 2.7, 9, 1.3), [0x641c16,0xff734c,0xfc4126,0x962d1c], 90)
        rgb(0x67ffe0).setFill()
        rounded(38.5, 39.4, 6, 2, 1).fill()
        for (i,h) in [4.0, 8, 13, 7, 4].enumerated() {
            let x = 43.6 + CGFloat(i) * 3.6
            rounded(x, 28-CGFloat(h)/2, 2.2, CGFloat(h), 1.1).fill()
        }

        // Seeded, layered curved hairs follow the oval windscreen's surface.
        var seed: UInt64 = 7819
        func rand() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(seed >> 40) / 16777216
        }
        let core = NSBezierPath(ovalIn: NSRect(x: 24, y: 48, width: 52, height: 37))
        metal(core, [0x8096a8,0x354353,0x101826], -65)
        for layer in 0...2 {
            for _ in 0..<[2800,4500,2200][layer] {
                let a = 2 * CGFloat.pi * rand()
                let r = sqrt(rand())
                let dx = r*cos(a), dy = r*sin(a)
                let x = 50 + dx*25, y = 66.5 + dy*18
                let swirl = 0.6*sin(7*dx + 2*dy) + 0.35*cos(dy*6)
                let length = (2.2 + 5.8*rand()) * (layer == 2 ? 0.78 : 1)
                let angle = a + swirl + (rand()-0.5)*0.95
                let vx = length*cos(angle), vy = 0.9*length*sin(angle)
                let path = NSBezierPath()
                path.move(to: NSPoint(x: x, y: y))
                path.curve(to: NSPoint(x: x+vx, y: y+vy),
                           controlPoint1: NSPoint(x: x+0.25*vx-0.27*vy, y: y+0.28*vy+0.2*vx),
                           controlPoint2: NSPoint(x: x+0.53*vx, y: y+0.82*vy))
                let light = 0.24 + 0.21*dy - 0.10*dx + 0.055*sin(15*dx+3*dy) + 0.08*swirl
                let v = max(0.05,min(0.89, light + (rand()-0.52)*0.44 + (layer == 2 ? 0.09 : 0)))
                let color = NSColor(srgbRed: v*0.86, green: v*0.96+0.02, blue: v+0.07, alpha: 0.80)
                stroke(path, [0.48,0.22,0.11][layer], color)
            }
        }
    }
}
#endif
