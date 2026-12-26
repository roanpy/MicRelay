import Cocoa
final class TestEditor: NSTextView {
    var returns = 0
    override func keyDown(with event:NSEvent) {
        if event.keyCode == 36 { returns += 1 }
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let panel = NSPanel(contentRect:NSRect(x:30,y:80,width:120,height:40),styleMask:[.titled,.nonactivatingPanel],backing:.buffered,defer:false)
let editor = TestEditor(frame:panel.contentView!.bounds)
panel.contentView!.addSubview(editor)
panel.makeKeyAndOrderFront(nil)
panel.makeFirstResponder(editor)
DispatchQueue.main.asyncAfter(deadline:.now()+0.3) {
    guard panel.firstResponder === editor else {exit(2)}
    let before = CGEventSource.counterForEventType(.hidSystemState,eventType:.keyDown)
    for event in DictationKey.sendEvents()! { event.postToPid(getpid()) }
    DispatchQueue.main.asyncAfter(deadline:.now()+0.4) {
        let after = CGEventSource.counterForEventType(.hidSystemState,eventType:.keyDown)
        print("Physical key count unchanged:",before == after)
        panel.orderOut(nil)
        print("Isolated editor Return count:",editor.returns)
        exit(editor.returns == 1 ? 0 : 1)
    }
}
app.run()
