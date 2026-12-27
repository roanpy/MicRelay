import AppKit

// Use the same square master for every Finder and Dock representation.
// High-quality scaling keeps the fur and the three light bars legible at 1×.
let source = URL(fileURLWithPath: "Resources/MintMic.png")
guard let input = CGImageSourceCreateWithURL(source as CFURL, nil),
      let master = CGImageSourceCreateImageAtIndex(input, 0, nil),
      master.width == master.height, master.width >= 1024 else {
    fatalError("Expected a square MintMic master ≥ 1024 pixels")
}
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
        let context = graphics.cgContext
        context.interpolationQuality = .high
        // Keep the transparent margin separate from the optical highlights.
        let size = CGFloat(pixels)
        let tile = CGRect(x: size * 0.085, y: size * 0.085, width: size * 0.83, height: size * 0.83)
        let path = CGPath(roundedRect: tile, cornerWidth: size * 0.198, cornerHeight: size * 0.198, transform: nil)
        context.addPath(path)
        context.clip()
        let inset = size * 0.045
        context.draw(master, in: CGRect(x: 0, y: 0, width: pixels, height: pixels).insetBy(dx: inset, dy: inset))
        let suffix = scale == 2 ? "@2x" : ""
        let file = ".build/MicRelay.iconset/icon_\(points)x\(points)\(suffix).png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
    }
}
