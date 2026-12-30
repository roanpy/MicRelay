import Cocoa

// Self-contained AX regression. No key events or action presses. Synthetic text only.
if CommandLine.arguments.dropFirst().first == "--fixture" {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let window = NSPanel(contentRect: NSRect(x: 10, y: 120, width: 320, height: 260),
                         styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
    window.title = "MicRelay isolated controls"
    window.ignoresMouseEvents = true
    window.alphaValue = 0.02
    let disabled = NSTextField()
    disabled.isEnabled = false
    let label = NSTextField(labelWithString: "Label")
    let readOnly = NSTextView()
    readOnly.isEditable = false
    let controls: [NSView] = [NSTextField(), NSSecureTextField(), disabled,
                              NSButton(title: "Inert", target: nil, action: nil), label, NSTextView(), readOnly]
    for (i, view) in controls.enumerated() {
        view.frame = NSRect(x: 12, y: 218 - i * 34, width: 280, height: 28)
        view.setAccessibilityIdentifier("fixture-\(i)")
        window.contentView!.addSubview(view)
    }
    // Model the deep web area in the current desktop composer.
    let page = NSView(frame: window.contentView!.bounds)
    page.setAccessibilityElement(true)
    page.setAccessibilityRole(NSAccessibility.Role(rawValue: "AXWebArea"))
    page.setAccessibilityIdentifier("deep-page")
    window.contentView!.addSubview(page)
    var level = page
    for _ in 1..<24 {
        let group = NSView(frame: page.bounds)
        group.setAccessibilityElement(true)
        group.setAccessibilityRole(.group)
        level.addSubview(group)
        level = group
    }
    level.addSubview(NSTextView(frame: page.bounds))
    // A stop-only composer with nested controls, without any Send action.
    let group = NSView(frame: NSRect(x: 150, y: 0, width: 150, height: 220))
    group.setAccessibilityElement(true)
    group.setAccessibilityRole(.group)
    let editor = NSTextView(frame: NSRect(x: 0, y: 60, width: 100, height: 40))
    editor.setAccessibilityIdentifier("stop-editor")
    group.addSubview(editor)
    let tools = NSView(frame: NSRect(x: 0, y: 0, width: 130, height: 55))
    tools.setAccessibilityElement(true)
    tools.setAccessibilityRole(.group)
    let stop = NSButton(title: "", target: nil, action: nil)
    stop.setAccessibilityLabel("Stop dictation")
    stop.frame = tools.bounds
    tools.addSubview(stop)
    group.addSubview(tools)
    window.contentView!.addSubview(group)
    for depth in 0...2 {
        func wrapper() -> NSView {
            let v = NSView(frame: NSRect(x: 0, y: 0, width: 120, height: 120))
            v.setAccessibilityElement(true)
            v.setAccessibilityRole(.group)
            return v
        }
        let composer = wrapper()
        let text = NSTextView(frame: NSRect(x: 0, y: 90, width: 110, height: 25))
        text.setAccessibilityIdentifier("toolbar-\(depth)")
        composer.addSubview(text)
        var row = composer
        for _ in 0..<depth {
            let group = wrapper()
            row.addSubview(group)
            row = group
        }
        for (i,label) in ["Cancel dictation","Stop dictation","Send"].enumerated() {
            let b = NSButton(title: "", target: nil, action: nil)
            b.setAccessibilityLabel(label)
            b.frame = NSRect(x: i*36, y: 0, width: 32, height: 24)
            row.addSubview(b)
        }
        window.contentView!.addSubview(composer)
    }
    for (tag, sample, labels) in [
        ("voiceField", "", ["Start dictation"]),
        ("voiceSecure", "", ["Start dictation"]),
        ("voiceStart", "", ["Start voice input (Ctrl + M)", "Send"]),
        ("voiceNoSend", "", ["Start voice input (Ctrl+M)"]),
        ("voiceAmbiguous", "", ["Start voice input (Ctrl+M)", "Send", "Queue"]),
        ("voiceStop", "", ["停止听写"]),
        ("voiceConflict", "", ["Start dictation", "Stop dictation"]),
        ("voiceCall", "", ["Start voice chat", "Mute microphone"]),
        ("voiceDisabled", "", ["Start dictation"]),
        ("returnedSingle", "稿", ["听写"]),
        ("returnedLong", "残留", ["听写"]),
        ("attachment", "", ["听写","移除附件"]),
        ("idle", "", ["听写"]),
        ("idleLine", "\n", ["听写","语音"]),
        ("disabledIdle", "\n", ["Dictate","Send"]),
        ("disabledDraft", "稿", ["Dictate","Send"]),
        ("enabledIdle", "", ["听写","发送"]),
        ("dupIdle", "", ["听写","发送","发送"]),
        ("queueIdle", "", ["听写","排队"]),
        ("line", "\n", ["Dictate","Start voice chat"]),
        ("single", "稿", ["Dictate","Start voice chat"]),
        ("draft", "草稿", ["Dictate","Send"]),
        ("duplicate", "test", ["Dictate","Send","Send"]),
        ("disabled", "test", ["Dictate","Send"]),
        ("queue", "test", ["Dictate","Queue"]),
        ("steer", "test", ["听写","插队"]),
        ("stopping", "test", ["Dictate","Stop dictation","Stop dictation","Send"]),
        ("mixed", "test", ["听写","插队","发送"]),
        ("nested", "test", ["听写","发送"])
    ] {
        let box = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 120))
        box.setAccessibilityElement(true)
        box.setAccessibilityRole(.group)
        let frame = NSRect(x: 0, y: 70, width: 160, height: 45)
        let field: NSView
        if tag == "voiceField" { field = NSTextField(frame: frame) }
        else if tag == "voiceSecure" { field = NSSecureTextField(frame: frame) }
        else {
            let view = NSTextView(frame: frame)
            view.string = sample
            field = view
        }
        field.setAccessibilityIdentifier("post-" + tag)
        box.addSubview(field)
        var parent = box
        if tag == "nested" {
            for _ in 0..<2 {
                let wrapper = NSView(frame: NSRect(x:0,y:0,width:150,height:48))
                wrapper.setAccessibilityElement(true)
                wrapper.setAccessibilityRole(.group)
                parent.addSubview(wrapper)
                parent = wrapper
            }
        }
        for (i, label) in labels.enumerated() {
            let b = NSButton(title: "", target: nil, action: nil)
            b.setAccessibilityLabel(label)
            b.isEnabled = tag != "voiceDisabled" && ((!tag.hasPrefix("disabled") && tag != "dupIdle") || i == 0)
            b.frame = NSRect(x: i*40, y: 0, width: 36, height: 28)
            parent.addSubview(b)
        }
        window.contentView!.addSubview(box)
    }
    window.orderFrontRegardless()
    _ = Timer.scheduledTimer(withTimeInterval: 4, repeats: false) { _ in NSApp.terminate(nil) }
    runFixture(app)
    exit(0)
}

func property(_ node: AXUIElement, _ key: String) -> CFTypeRef? {
    var result: CFTypeRef?
    guard AXUIElementCopyAttributeValue(node, key as CFString, &result) == .success else { return nil }
    return result
}

requireFixtureSession()
guard AXIsProcessTrusted() else {
    print("Accessibility unavailable. No permission requested. AX tests did not run.")
    exit(2)
}
let child = Process()
child.executableURL = Bundle.main.executableURL!
child.arguments = ["--fixture"]
try child.run()
let pid = child.processIdentifier
let client = AXUIElementCreateApplication(pid)
AXUIElementSetMessagingTimeout(client, 0.2)
var checked = Set<String>()
let deadline = ProcessInfo.processInfo.systemUptime + 3
while child.isRunning && checked.count < 41 && ProcessInfo.processInfo.systemUptime < deadline {
    Thread.sleep(forTimeInterval: 0.12)
    guard let window = (property(client, kAXWindowsAttribute) as? [AXUIElement])?.first,
          let views = property(window, kAXChildrenAttribute) as? [AXUIElement] else { continue }
    for node in views {
        if property(node, kAXIdentifierAttribute) as? String == "deep-page" {
            let page = Focus(pid: pid, window: window, editor: node)
            var leaf = node
            for _ in 0..<24 {
                guard let next = children(leaf).first else { break }
                leaf = next
            }
            let target = Focus(pid: pid, window: window, editor: leaf)
            guard page.webArea, target.composerTextArea, target.ancestorFocused(page) else { continue }
            checked.insert("deep-page")
            continue
        }
        if let row = property(node, kAXChildrenAttribute) as? [AXUIElement],
           let editor = row.first(where: {property($0,kAXIdentifierAttribute) as? String == "stop-editor"}) {
            let target = Focus(pid: pid, window: window, editor: editor)
            precondition(target.dictationSend() == nil)
            if target.stopControl() != nil { checked.insert("stop-editor") }
        }
        for item in property(node,kAXChildrenAttribute) as? [AXUIElement] ?? [] {
            guard let tag = property(item,kAXIdentifierAttribute) as? String else { continue }
            if tag.hasPrefix("post-") {
                let target = Focus(pid: pid,window:window,editor:item)
                if tag.hasPrefix("post-voice") {
                    let match = target.voiceControl()?.match
                    switch tag {
                    case "post-voiceStart": precondition(match == .init(action: .start, shortcut: true))
                    case "post-voiceField", "post-voiceNoSend", "post-voiceAmbiguous": precondition(match == .init(action: .start, shortcut: false))
                    case "post-voiceStop": precondition(match == .init(action: .stop, shortcut: false))
                    default: precondition(match == nil)
                    }
                    precondition(target.finishedSend() == nil)
                    checked.insert(tag)
                    continue
                }
                guard target.hasDictate else { continue }
                if tag == "post-stopping" {
                    let sample = target.stopObservation()
                    precondition(!sample.stopped && sample.action == nil)
                    checked.insert(tag)
                    continue
                }
                precondition(target.stopped)
                precondition(target.startReason(enabled:false) == .disabled)
                precondition((target.startReason(enabled:true) == nil) == ["post-line","post-idle","post-idleLine","post-disabledIdle"].contains(tag),tag)
                if tag == "post-returnedSingle" { precondition(target.startReason(enabled:true) == .blankLine) }
                if tag == "post-returnedLong" { precondition(target.startReason(enabled:true) == .draft) }
                if tag == "post-attachment" { precondition(target.startReason(enabled:true) == .attachment) }
                let plain = ["post-draft", "post-nested", "post-enabledIdle"].contains(tag)
                precondition((target.finishedSend() != nil) == plain,tag)
                precondition((target.finishedSend(mode:.queue) != nil) == (plain || tag == "post-queue" || tag == "post-queueIdle"),tag)
                precondition((target.finishedSend(mode:.steer) != nil) == (plain || tag == "post-steer"),tag)
                precondition(target.ancestorFocused(Focus(pid:pid,window:window,editor:node)))
                precondition(!target.ancestorFocused(Focus(pid:pid+1,window:window,editor:node)))
                precondition(!target.ancestorFocused(Focus(pid:pid,window:node,editor:node)))
                checked.insert(tag)
                continue
            }
            guard tag.hasPrefix("toolbar-") else { continue }
            let target = Focus(pid: pid, window: window, editor: item)
            if let send = target.dictationSend(), property(send,kAXDescriptionAttribute) as? String == "Send",
               target.stopControl() != nil { checked.insert(tag) }
        }
        guard let id = property(node, kAXIdentifierAttribute) as? String, id.hasPrefix("fixture-") else { continue }
        let target = Focus(pid: pid, window: window, editor: node)
        precondition(target.acceptsDictation == ["fixture-0", "fixture-5"].contains(id), id)
        checked.insert(id)
    }
}
child.waitUntilExit()
print("Verified", checked.count, "isolated AppKit controls")
if checked.count != 41 || child.terminationStatus != 0 { exit(1) }
