#if SMOKE_TEST
import Cocoa

// Renders the native floating panel with synthetic status, without live capture.
@MainActor
func exportCandidates(_ panel: FloatingPanel, prefs: UserDefaults, directory: String) {
    let original = panel.appearance
    defer { panel.appearance = original }
    let zh = Language.chinese
    let lang = zh ? "zh" : "en"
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
        NSBezierPath(roundedRect:bounds,xRadius:23,yRadius:23).addClip()
        rep.draw(in:bounds)
        NSGraphicsContext.restoreGraphicsState()
    }
    label(tr("需要核对时","When to check"),32,120,15,dark,.bold)
    label(tr("先看对话或波形，避免重复操作。","Check the conversation or waveform before trying again."),166,121,12,muted)
    for (i, phase) in [StopPhase.steerRequested,nil].enumerated() {
        prefs.set(i == 0,forKey:"submit")
        panel.appearance = NSAppearance(named: i == 0 ? .aqua : .darkAqua)
        panel.render(phase == nil ? .check : .requested,status:tr("未确认停止，请检查波形","Check recording"),phase:phase)
        drawPanel(panel.contentView!,at:NSPoint(x:82+350*i,y:24))
    }
    canvas.unlockFocus()
    let data = NSBitmapImageRep(data:canvas.tiffRepresentation!)!.representation(using:.png,properties:[:])!
    try! data.write(to: URL(fileURLWithPath:directory).appendingPathComponent("comparison-\(lang).png"))
}
#endif
