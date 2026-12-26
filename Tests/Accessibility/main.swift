import Cocoa

// Self-contained AX regression. No key events, action presses or field values.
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
    window.orderFrontRegardless()
    _ = Timer.scheduledTimer(withTimeInterval: 4, repeats: false) { _ in NSApp.terminate(nil) }
    app.run()
    exit(0)
}

func property(_ node: AXUIElement, _ key: String) -> CFTypeRef? {
    var result: CFTypeRef?
    guard AXUIElementCopyAttributeValue(node, key as CFString, &result) == .success else { return nil }
    return result
}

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
while child.isRunning && checked.count < 7 && ProcessInfo.processInfo.systemUptime < deadline {
    Thread.sleep(forTimeInterval: 0.12)
    guard let window = (property(client, kAXWindowsAttribute) as? [AXUIElement])?.first,
          let views = property(window, kAXChildrenAttribute) as? [AXUIElement] else { continue }
    for node in views {
        guard let id = property(node, kAXIdentifierAttribute) as? String, id.hasPrefix("fixture-") else { continue }
        let target = Focus(pid: pid, window: window, editor: node)
        precondition(target.acceptsDictation == ["fixture-0", "fixture-5"].contains(id), id)
        checked.insert(id)
    }
}
child.waitUntilExit()
print("Verified", checked.count, "isolated AppKit controls")
if checked.count != 7 || child.terminationStatus != 0 { exit(1) }
