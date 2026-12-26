import AppKit

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        MicMark.draw(CGFloat(pixels), badge: true, ink: .white, small: pixels <= 32)
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        let file = ".build/MicRelay.iconset/icon_\(points)x\(points)\(suffix).png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
    }
}

// Transparent artwork for the floating control, rasterized once during the build.
let side = 144
let mark = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: mark)
let transform = NSAffineTransform()
transform.scale(by: CGFloat(side)/85)
transform.translateX(by: -7, yBy: -9)
transform.concat()
MicMark.artwork()
NSGraphicsContext.restoreGraphicsState()
try mark.representation(using: .png, properties: [:])!.write(to:
    URL(fileURLWithPath: ".build/MicRelay.app/Contents/Resources/Transmitter.png"))
