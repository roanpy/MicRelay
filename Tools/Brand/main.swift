import AppKit
import ImageIO

// Run after ./build.sh test. Work from the same template frames as the menu.
let output = URL(fileURLWithPath: ".build/brand", isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func bitmap(_ width: Int, _ height: Int, _ draw: () -> Void) -> NSBitmapImageRep {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
    NSGraphicsContext.current?.imageInterpolation = .high
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return image
}

func save(_ image: NSBitmapImageRep, _ name: String) throws {
    try image.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name + ".png"))
}

func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor) {
    (text as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color])
}

func cover(chinese: Bool) -> NSBitmapImageRep {
    bitmap(1600, 532) {
        let bounds = NSRect(x: 0, y: 0, width: 1600, height: 532)
        let anchor = NSPoint(x: 1230, y: 266)
        NSGradient(colors: [0x101e2a, 0x102c35, 0x215254].map(MicMark.rgb))!.draw(in: bounds, angle: 7)
        let mint = MicMark.rgb(0x76f5d8)
        NSGradient(starting: mint.withAlphaComponent(0.36), ending: mint.withAlphaComponent(0))!
            .draw(fromCenter: anchor, radius: 40, toCenter: anchor, radius: 500, options: [])
        for i in 0..<10 {
            let r = CGFloat(i * 31 + 216)
            let ring = NSBezierPath(ovalIn: NSRect(x: anchor.x - r, y: anchor.y - r, width: r * 2, height: r * 2))
            mint.withAlphaComponent(0.28 - CGFloat(i) * 0.026).setStroke()
            ring.lineWidth = 1.6
            ring.stroke()
        }
        let icon = NSImage(contentsOfFile: ".build/MicRelay.iconset/icon_512x512.png")!
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.44)
        shadow.shadowOffset = NSSize(width: 0, height: -20)
        shadow.shadowBlurRadius = 36
        shadow.set()
        icon.draw(in: NSRect(x: 1014, y: 50, width: 432, height: 432))
        NSGraphicsContext.restoreGraphicsState()
        label("MicRelay", 90, 257, 126, .bold, .white)
        label(chinese ? "按一下开始听写，再按一下停止。" : "Press to dictate. Press again to stop.",
              98, 188, 42, .medium, MicMark.rgb(0xc9ece9))
        for (i, h) in [16, 32, 20].enumerated() {
            mint.setFill()
            NSBezierPath(roundedRect: NSRect(x: 102 + 13 * i, y: 114 - h/2, width: 8, height: h), xRadius: 4, yRadius: 4).fill()
        }
        label(chinese ? "双击 Fn    /    DJI 麦克风    /    快捷键    /    悬浮按钮" :
            "Double Fn    /    DJI mic    /    Shortcut    /    Floating button", 158, 96, 26, .medium, mint)
    }
}

@MainActor func template(_ image: NSImage, scale: Int) -> NSBitmapImageRep {
    bitmap(22 * scale, 18 * scale) {
        NSGraphicsContext.current!.cgContext.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        image.draw(at: .zero, from: .zero, operation: .sourceOver, fraction: 1)
    }
}

@MainActor func animation(chinese: Bool, name: String) {
    let file = output.appendingPathComponent(name + ".gif")
    let gif = CGImageDestinationCreateWithURL(file as CFURL, "com.compuserve.gif" as CFString, MenuPulse.frames.count, nil)!
    CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
    let idle = template(MicMark.centeredMenuIcon, scale: 3).cgImage!
    for frame in MenuPulse.frames {
        let wave = template(frame, scale: 3).cgImage!
        let art = bitmap(980, 166) {
            for x in [0, 490] {
                MicMark.rgb(x == 0 ? 0xe8f1f2 : 0x142630).setFill()
                NSRect(x: x, y: 0, width: 490, height: 166).fill()
                let tint = MicMark.rgb(x == 0 ? 0x152b32 : 0xf4fafb)
                for (index, glyph) in [idle, wave].enumerated() {
                    let center = x + 122 + 245 * index
                    let box = NSRect(x: center - 33, y: 78, width: 66, height: 54)
                    NSGraphicsContext.saveGraphicsState()
                    NSGraphicsContext.current!.cgContext.clip(to: box, mask: glyph)
                    tint.setFill()
                    box.fill()
                    NSGraphicsContext.restoreGraphicsState()
                    let text = (chinese ? ["待机", "听写中"] : ["Ready", "Dictating"])[index]
                    let w = (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 24, weight: .medium)]).width
                    label(text, CGFloat(center) - w/2, 22, 24, .medium, tint)
                }
            }
        }
        CGImageDestinationAddImage(gif, art.cgImage!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.125]] as CFDictionary)
    }
    precondition(CGImageDestinationFinalize(gif))
}

try MainActor.assumeIsolated {
    for scale in [1, 2, 3] {
        let suffix = scale == 1 ? "" : "@\(scale)x"
        try save(template(MicMark.centeredMenuIcon, scale: scale), "MicRelayTemplate" + suffix)
        try save(template(MicMark.menuIcon, scale: scale), "MicRelayStatusTemplate" + suffix)
        for (i, frame) in MenuPulse.frames.enumerated() {
            try save(template(frame, scale: scale), "Wave\(i)" + suffix)
        }
    }
    for lang in ["zh", "en"] {
        try save(cover(chinese: lang == "zh"), "cover-" + lang)
        animation(chinese: lang == "zh", name: "menu-" + lang)
    }
}
