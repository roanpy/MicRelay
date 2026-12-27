import AppKit

enum MicMark {
    // A single monochrome shape for the menu bar. The transmitter clip and
    // three clear bars survive template tinting, even at non-Retina sizes.
    static func drawMenuMic(in rect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let transform = NSAffineTransform()
        transform.translateX(by: rect.minX, yBy: rect.minY)
        transform.scaleX(by: rect.width / 16, yBy: rect.height / 18)
        transform.concat()
        func pill(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) {
            NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r).fill()
        }
        NSColor.black.setFill()
        pill(3, 0.5, 10, 12, 2.6)
        pill(0.5, 3, 1.5, 6.5, 0.75)
        for (x, y, w, h): (CGFloat, CGFloat, CGFloat, CGFloat) in [
            (0.5, 9, 15, 7), (2, 11, 7, 6), (6, 11, 7, 6.5), (10, 10, 5, 6)
        ] {
            NSBezierPath(ovalIn: NSRect(x: x, y: y, width: w, height: h)).fill()
        }
        NSGraphicsContext.current?.cgContext.setBlendMode(.clear)
        for (x, h): (CGFloat, CGFloat) in [(4.5, 3), (7.25, 6), (10, 3)] {
            pill(x, 5 - h / 2, 1.5, h, 0.75)
        }
    }

    static func rgb(_ value: Int) -> NSColor {
        NSColor(srgbRed: CGFloat((value >> 16) & 255)/255, green: CGFloat((value >> 8) & 255)/255,
                blue: CGFloat(value & 255)/255, alpha: 1)
    }

    // Shared neutral crystal glass body. Keep tint whisper-quiet so the droplet
    // reads like modern macOS Liquid Glass rather than a cyan jelly bubble.
    static func fillLens(_ path: NSBezierPath, ready: Bool) {
        let solid = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        let dark = NSAppearance.currentDrawing().bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        if solid {
            let colors = dark ? [0x24303a, 0x19222b] : [0xf5f8fa, 0xe5edf1]
            NSGradient(colors: colors.map(rgb))!.draw(in: path, relativeCenterPosition: NSPoint(x: -0.22, y: 0.28))
            if ready {
                NSGraphicsContext.saveGraphicsState()
                path.addClip()
                let b = path.bounds
                let tint = rgb(0x52ebd0).withAlphaComponent(dark ? 0.14 : 0.16)
                if let g = NSGradient(starting: tint, ending: tint.withAlphaComponent(0)) {
                    let pt = NSPoint(x: b.minX + b.width * 0.62, y: b.minY + b.height * 0.20)
                    g.draw(fromCenter: pt, radius: 0, toCenter: pt, radius: max(b.width, b.height) * 0.42, options: [])
                }
                NSGraphicsContext.restoreGraphicsState()
            }
            return
        }
        let colors: [NSColor]
        if dark {
            colors = [
                NSColor(white: 1.0, alpha: 0.16),
                NSColor(srgbRed: 0.10, green: 0.14, blue: 0.18, alpha: 0.50),
                NSColor(srgbRed: 0.06, green: 0.10, blue: 0.14, alpha: 0.68)
            ]
        } else {
            colors = [
                NSColor(white: 1.0, alpha: 0.84),
                NSColor(srgbRed: 0.94, green: 0.96, blue: 0.97, alpha: 0.56),
                NSColor(srgbRed: 0.86, green: 0.90, blue: 0.93, alpha: 0.74)
            ]
        }
        let locations: [CGFloat] = [0.0, 0.58, 1.0]
        if let grad = NSGradient(colors: colors, atLocations: locations, colorSpace: .sRGB) {
            grad.draw(in: path, relativeCenterPosition: NSPoint(x: -0.25, y: 0.30))
        }
        // Restrained bottom focal caustic glow.
        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        let causticColor = ready
            ? rgb(0x52ebd0).withAlphaComponent(dark ? 0.22 : 0.20)
            : NSColor.white.withAlphaComponent(dark ? 0.10 : 0.18)
        if let caustic = NSGradient(starting: causticColor, ending: causticColor.withAlphaComponent(0)) {
            let b = path.bounds
            let pt = NSPoint(x: b.midX + b.width * 0.10, y: b.minY + b.height * 0.18)
            caustic.draw(fromCenter: pt, radius: 0, toCenter: pt, radius: max(b.width, b.height) * 0.42, options: [])
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    // Small bundled rendition for the menu, glass lens and preferences.
    // Test binaries run outside an app bundle, from the project root.
    static let appIcon: NSImage = {
        #if SMOKE_TEST
        let url: URL? = URL(fileURLWithPath: ".build/MicRelay.iconset/icon_128x128.png")
        #else
        let url = Bundle.main.url(forResource: "MintMic", withExtension: "png")
        #endif
        guard let url, let image = NSImage(contentsOf: url) else {
            return NSImage(systemSymbolName: "mic.fill", accessibilityDescription: "MicRelay")!
        }
        image.isTemplate = false
        return image
    }()

    static func drawControl(ready: Bool) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let disc = NSBezierPath(ovalIn: NSRect(x: 1, y: 1, width: 42, height: 42))
        fillLens(disc, ready: ready)
        disc.addClip()
        NSGraphicsContext.current?.imageInterpolation = .high
        appIcon.draw(in: NSRect(x: -3, y: -3, width: 50, height: 50),
                     from: .zero, operation: .sourceOver, fraction: ready ? 1 : 0.65)
        let contrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        disc.lineWidth = contrast ? 3 : 1.6
        NSColor.white.withAlphaComponent(contrast ? 0.95 : 0.65).setStroke()
        disc.stroke()
    }

    @MainActor static let centeredMenuIcon = template(offset: 3)
    @MainActor static let menuIcon = template(offset: 0)
    private static func template(offset: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
            drawMenuMic(in: NSRect(x: offset, y: 0, width: 16, height: 18))
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = tr("带防风毛套的领夹麦克风", "Wireless clip-on microphone")
        return image
    }
}

// Keep the state indicator in color without tinting the template or intercepting clicks.
final class StatusDot: NSView {
    var color: NSColor = .systemGray { didSet { if color != oldValue { needsDisplay = true } } }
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
