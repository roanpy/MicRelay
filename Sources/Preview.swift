#if SMOKE_TEST
import Cocoa

// Renders the native floating panel with synthetic status, without live capture.
@MainActor
func exportCandidates(_ panel: FloatingPanel, prefs: UserDefaults, directory: String) {
    let original = panel.appearance
    defer { panel.appearance = original }
    let zh = Language.chinese
    let lang = zh ? "zh" : "en"
    exportSurfaceStudy(directory)
    let icon = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 88, pixelsHigh: 88,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: icon)
    NSGraphicsContext.current!.cgContext.scaleBy(x: 2, y: 2)
    MicMark.drawControl(ready: true)
    NSGraphicsContext.restoreGraphicsState()
    try! icon.representation(using: .png, properties: [:])!.write(to:
        URL(fileURLWithPath: directory).appendingPathComponent("compact.png"))
    let canvas = NSImage(size: NSSize(width: 744, height: 714))
    canvas.lockFocus()
    let dark = NSColor(srgbRed:0.09,green:0.16,blue:0.24,alpha:1)
    let muted = NSColor(srgbRed:0.28,green:0.36,blue:0.47,alpha:1)
    let blue = NSColor(srgbRed:0.12,green:0.34,blue:0.70,alpha:1)
    func label(_ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: NSColor, _ weight: NSFont.Weight = .medium) {
        (s as NSString).draw(at: NSPoint(x:x,y:y),withAttributes:[.font:NSFont.systemFont(ofSize:size,weight:weight),.foregroundColor:color])
    }
    NSColor(srgbRed:0.96,green:0.97,blue:0.99,alpha:1).setFill()
    NSRect(origin:.zero,size:canvas.size).fill()
    NSGraphicsContext.saveGraphicsState()
    NSAffineTransform(transform: AffineTransform(translationByX: 0, byY: 134)).concat()
    let plist = try! Data(contentsOf: URL(fileURLWithPath:"Info.plist"))
    let info = try! PropertyListSerialization.propertyList(from:plist,format:nil) as! [String:Any]
    let version = info["CFBundleShortVersionString"] as! String
    let build = info["CFBundleVersion"] as! String
    let channel = version.hasPrefix("0.") ? " BETA" : ""
    label("MICRELAY     /     " + version + channel + "     /     BUILD " + build,32,540,12,blue,.bold)
    label(tr("同一个按键，两种收尾方式","One trigger, two ways to finish"),32,493,27,dark,.bold)
    label(tr("模拟界面   ·   不录音，不发送","Simulated states   ·   No audio or messages"),32,465,13,muted)
    prefs.set(true,forKey:"manualPanel")
    panel.updateMode()
    if let screen = NSScreen.main { panel.setFrameOrigin(NSPoint(x:screen.visibleFrame.minX+50,y:screen.visibleFrame.midY)) }
    for auto in [true,false] {
        prefs.set(auto,forKey:"submit")
        let x: CGFloat = auto ? 32 : 382
        let rect = NSRect(x:x,y:34,width:330,height:404)
        (auto ? NSColor(srgbRed:0.85,green:0.93,blue:0.92,alpha:1) : NSColor(srgbRed:0.84,green:0.89,blue:0.96,alpha:1)).setFill()
        NSBezierPath(roundedRect:rect,xRadius:24,yRadius:24).fill()
        label(auto ? tr("A    快捷发送","A    Auto-send") : tr("B    先核对","B    Review first"),x+24,386,21,dark,.bold)
        label(auto ? tr("适合空白对话中的简短指令","Short requests in an empty editor") : tr("适合长句、草稿和重要内容","Long messages and existing drafts"),x+24,360,13,muted)
        for i in 0...2 {
            panel.appearance = NSAppearance(named: i == 1 ? .darkAqua : .aqua)
            let phase: StopPhase? = i == 1 ? .stopping : i == 2 ? (auto ? .returned : .manual) : nil
            panel.render(i == 0 ? .recording(auto) : .requested,status:"",seconds:12,source:.fn,phase:phase)
            let view = panel.contentView!
            view.layoutSubtreeIfNeeded()
            view.displayIfNeeded()
            let y: CGFloat = 260 - CGFloat(i)*96
            drawPanel(view, at:NSPoint(x:x+50,y:y))
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    func drawPanel(_ view: NSView, at point: NSPoint) {
        let rep = view.bitmapImageRepForCachingDisplay(in:view.bounds)!
        view.cacheDisplay(in:view.bounds,to:rep)
        let bounds = NSRect(origin:point,size:view.bounds.size)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect:bounds,xRadius:FloatingPanel.expandedRadius,yRadius:FloatingPanel.expandedRadius).addClip()
        rep.draw(in:bounds)
        NSGraphicsContext.restoreGraphicsState()
    }
    label(tr("操作反馈","Feedback"),32,120,15,dark,.bold)
    label(tr("请求后不重试。停止不明时请检查波形。","No retries. Check the waveform if stopping is unclear."),166,121,12,muted)
    for (i, phase) in [StopPhase.steerRequested,nil].enumerated() {
        prefs.set(i == 0,forKey:"submit")
        panel.appearance = NSAppearance(named: i == 0 ? .aqua : .darkAqua)
        panel.render(phase == nil ? .check : .requested,status:tr("未确认停止，请检查波形","Check recording"),phase:phase)
        drawPanel(panel.contentView!,at:NSPoint(x:82+350*i,y:24))
    }
    canvas.unlockFocus()
    let outcomes = NSImage(size: NSSize(width: 584, height: 314))
    outcomes.lockFocus()
    NSGradient(colors: [0x203343, 0x14212d].map(MicMark.rgb))!.draw(in: NSRect(origin: .zero, size: outcomes.size), angle: 30)
    label(tr("提交后的反馈", "After a request"), 27, 266, 20, .white, .bold)
    label(tr("输入框清空仅代表本地变化，无法证明服务端已收到。","An empty editor is a local signal, not a delivery receipt."), 27, 239, 13, .white.withAlphaComponent(0.8))
    for (index, phase) in [StopPhase.steered, .steerRequested, .textRemaining, .uncertain].enumerated() {
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.render(phase.needsReview ? .check : .requested, status: phase.message, phase: phase)
        drawPanel(panel.contentView!, at: NSPoint(x: 27 + 277 * (index % 2), y: 128 - 101 * (index / 2)))
    }
    outcomes.unlockFocus()
    let states = NSBitmapImageRep(data: outcomes.tiffRepresentation!)!.representation(using: .png, properties: [:])!
    try! states.write(to: URL(fileURLWithPath: directory).appendingPathComponent("delivery-\(lang).png"))
    let data = NSBitmapImageRep(data:canvas.tiffRepresentation!)!.representation(using:.png,properties:[:])!
    try! data.write(to: URL(fileURLWithPath:directory).appendingPathComponent("comparison-\(lang).png"))
}
#endif

#if SMOKE_TEST
/// Only bundled artwork and views from this process. No desktop screenshots or live input.
@MainActor
func exportSurfaceStudy(_ directory: String) {
    let canvas = NSImage(size: NSSize(width: 620, height: 320))
    canvas.lockFocus()
    let rect = NSRect(origin: .zero, size: canvas.size)
    let darkArea = NSRect(x: 0, y: 160, width: 416, height: 160)
    let lightArea = NSRect(x: 0, y: 0, width: 416, height: 160)
    let darkEdge = NSRect(x: 416, y: 160, width: 204, height: 160)
    let lightEdge = NSRect(x: 416, y: 0, width: 204, height: 160)

    NSGradient(colors: [0x121d2d, 0x20354a, 0x27454d].map(MicMark.rgb))!.draw(in: darkArea, angle: -12)
    NSGradient(colors: [0xf7fafc, 0xecf3f6, 0xe4f1ef].map(MicMark.rgb))!.draw(in: lightArea, angle: 12)
    NSGradient(colors: [0x162433, 0x243b49].map(MicMark.rgb))!.draw(in: darkEdge, angle: -30)
    NSGradient(colors: [0xb4cadb, 0xeaf8f4].map(MicMark.rgb))!.draw(in: lightEdge, angle: 45)
    NSColor.black.withAlphaComponent(0.10).setFill()
    NSRect(x: 0, y: 159.5, width: rect.width, height: 1).fill()

    func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ point: CGFloat, _ color: NSColor, _ weight: NSFont.Weight = .medium) {
        (text as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: [
            .font: NSFont.systemFont(ofSize: point, weight: weight), .foregroundColor: color])
    }
    func drawFace(dark: Bool, ready: Bool) -> NSImage {
        let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
        return NSImage(size: NSSize(width: 44, height: 44), flipped: false) { _ in
            appearance.performAsCurrentDrawingAppearance { MicMark.drawControl(ready: ready) }
            return true
        }
    }

    // Dark row
    label(tr("深色背景 · 40%–100% 不透明度", "Dark backdrop · 40%–100% opacity"), 28, 286, 13, .white, .semibold)
    let darkReady = drawFace(dark: true, ready: true)
    let darkStandby = drawFace(dark: true, ready: false)
    for (i, level) in [40, 70, 88, 100].enumerated() {
        let x = CGFloat(i * 76 + 28)
        darkReady.draw(in: NSRect(x: x, y: 214, width: 44, height: 44), from: .zero, operation: .sourceOver,
                       fraction: CGFloat(level) / 100)
        label("\(level)%", x + 9, 186, 11.5, .white.withAlphaComponent(0.84))
    }
    darkStandby.draw(in: NSRect(x: 344, y: 214, width: 44, height: 44), from: .zero, operation: .sourceOver, fraction: 0.88)
    label(tr("待连", "Idle"), 354, 186, 11.5, .white.withAlphaComponent(0.66))

    // Light row
    let ink = MicMark.rgb(0x142235)
    label(tr("浅色背景 · 40%–100% 不透明度", "Light backdrop · 40%–100% opacity"), 28, 126, 13, ink, .semibold)
    let lightReady = drawFace(dark: false, ready: true)
    let lightStandby = drawFace(dark: false, ready: false)
    for (i, level) in [40, 70, 88, 100].enumerated() {
        let x = CGFloat(i * 76 + 28)
        lightReady.draw(in: NSRect(x: x, y: 54, width: 44, height: 44), from: .zero, operation: .sourceOver,
                        fraction: CGFloat(level) / 100)
        label("\(level)%", x + 9, 26, 11.5, ink.withAlphaComponent(0.78))
    }
    lightStandby.draw(in: NSRect(x: 344, y: 54, width: 44, height: 44), from: .zero, operation: .sourceOver, fraction: 0.88)
    label(tr("待连", "Idle"), 354, 26, 11.5, ink.withAlphaComponent(0.60))

    // Tucked edge droplets on dark and light backdrops.
    label(tr("贴边水滴 · 深色", "Edge droplet · Dark"), 440, 286, 13, .white, .semibold)
    label(tr("贴边水滴 · 浅色", "Edge droplet · Light"), 440, 126, 13, ink, .semibold)
    label(tr("左就绪 / 右待连", "Left ready / Right idle"), 440, 186, 11, .white.withAlphaComponent(0.68))
    label(tr("左右自动吸附", "Snaps to either side"), 440, 26, 11, MicMark.rgb(0x30555c))
    for (rowDark, yBase) in [(true, CGFloat(210)), (false, CGFloat(50))] {
        let appearance = NSAppearance(named: rowDark ? .darkAqua : .aqua)!
        for atRight in [false, true] {
            let drop = EdgeDrop(frame: NSRect(origin: .zero, size: EdgeDrop.hitSize))
            drop.appearance = appearance
            drop.atRight = atRight
            drop.ready = !atRight
            NSGraphicsContext.saveGraphicsState()
            let pose = NSAffineTransform()
            pose.translateX(by: atRight ? 592 : 416, yBy: yBase)
            pose.concat()
            appearance.performAsCurrentDrawingAppearance { drop.draw(drop.bounds) }
            NSGraphicsContext.restoreGraphicsState()
        }
    }
    canvas.unlockFocus()
    let name = Language.chinese ? "surface-zh.png" : "surface-en.png"
    let png = NSBitmapImageRep(data: canvas.tiffRepresentation!)!.representation(using: .png, properties: [:])!
    try! png.write(to: URL(fileURLWithPath: directory).appendingPathComponent(name))
}
#endif
