import Cocoa

// Isolated defaults, native controls, no app navigation or event injection.
@MainActor
func testQuickActions() {
    let temp = "MicRelay.quick." + UUID().uuidString
    let data = UserDefaults(suiteName: temp)!
    defer { data.removePersistentDomain(forName: temp) }
    let client = Controller(defaults: data)
    defer {
        client.shortcut.stop()
        NSStatusBar.system.removeStatusItem(client.item)
    }
    let ui = Preferences(owner: client, app: nil)
    let codex = NativeApp.codex.rawValue, ag = NativeApp.antigravity.rawValue
    let fallback = Shortcut(code: 1, flags: [.control, .option, .shift])!
    let custom = Shortcut(code: 9, flags: [.control, .option, .shift])!
    data.set(fallback.stored, forKey: "shortcut")
    data.set([ag: "antigravity"], forKey: "appRules")
    data.set([codex: custom.stored], forKey: "appShortcuts")
    precondition(client.triggerShortcut(front: codex) == custom && client.triggerShortcut(front: ag) == fallback)
    precondition(client.triggerShortcut(front: "com.apple.Terminal") == nil)
    data.set(codex, forKey: "fixedApp")
    precondition(client.triggerShortcut(front: ag) == custom)
    data.removeObject(forKey: "fixedApp")
    ui.showAdvanced(true)
    ui.application.selectItem(at: ui.application.itemArray.firstIndex { $0.representedObject as? String == codex }!)
    ui.changeApplication()
    precondition(ui.appRecord.isEnabled && ui.appRecord.title == custom.title)
    ui.beginAppRecording()
    ui.capture(2, flags: [.command,.shift])
    precondition(client.appShortcut(codex) == custom)
    ui.capture(53, flags: [])
    ui.beginAppRecording()
    ui.capture(51, flags: [])
    precondition(client.appShortcut(codex) == nil && client.triggerShortcut(front: codex) == fallback)
    data.removeObject(forKey: "shortcut")
    client.shortcut.stop()
    // Exercise the actual registration path using an available test chord.
    let available = Shortcut.keys.keys.sorted().compactMap { Shortcut(code: $0, flags: Shortcut.modifiers) }
        .first { !($0.reserved) && client.shortcut.replace($0) }!
    ui.beginAppRecording()
    ui.capture(available.code, flags: available.flags)
    precondition(client.triggerShortcut(front: codex) == available && client.triggerShortcut(front: ag) == nil)
    precondition(Shortcut(data) == nil && ui.appRecord.title == available.title)
    ui.removeRule()
    precondition(client.triggerShortcut(front: codex) == nil && client.rule(for: ag) == .antigravity)
    data.set([codex: [12]], forKey: "appShortcuts")
    precondition(client.triggerShortcut(front: codex) == nil)
    data.removeObject(forKey: "appShortcuts")
    let saved = UUID().uuidString.lowercased()
    data.set(saved, forKey: "codexBookmark")
    precondition(client.bookmark?.id == saved)
    let linkTitle = tr("回到 Codex 常用对话", "Open saved Codex chat")
    @MainActor func picker() -> NSSegmentedControl? {
        client.menuNeedsUpdate(client.menu)
        precondition(client.menu.items.allSatisfy { $0.submenu == nil && $0.keyEquivalent.isEmpty })
        return client.menu.item(withTag: 102)?.view?.subviews.compactMap { $0 as? NSSegmentedControl }.first
    }
    precondition(picker() == nil && client.menu.item(withTitle: linkTitle) != nil)
    data.set(true, forKey: "submit")
    for mode in [BusyMode.queue, .manual, .steer] {
        let segment = picker()!
        segment.selectedSegment = mode.rawValue
        precondition(segment.sendAction(segment.action, to: segment.target))
        ui.refresh()
        precondition(client.busyMode == mode && client.auto && !client.voice.observing)
        precondition(ui.busy.indexOfSelectedItem == mode.rawValue && picker()?.selectedSegment == mode.rawValue)
    }
    if let folder = ProcessInfo.processInfo.environment["MICRELAY_RULE_PREVIEW"] {
        let view = picker()!.superview!
        let panel = NSPanel(contentRect: view.bounds, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.contentView = view
        try! renderPreview(view, name: "busy", folder: folder)
        ui.showAdvanced(false)
        ui.login.state = .off
        try! renderPreview(ui.contentView!, name: "settings", folder: folder)
    }
    @MainActor func renderPreview(_ view: NSView, name: String, folder: String) throws {
        view.layoutSubtreeIfNeeded()
        let image = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: image)
        let canvas = NSImage(size: view.bounds.size)
        canvas.lockFocus()
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            NSColor.windowBackgroundColor.setFill()
            view.bounds.fill()
        }
        image.draw(in: view.bounds, from: NSRect(origin: .zero, size: image.size),
                   operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
        canvas.unlockFocus()
        let file = name + (Language.chinese ? "-zh.png" : "-en.png")
        try NSBitmapImageRep(data: canvas.tiffRepresentation!)!.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: folder).appendingPathComponent(file))
    }
    let stale = picker()!
    client.trial = true
    stale.selectedSegment = 0
    precondition(stale.sendAction(stale.action, to: stale.target))
    precondition(client.busyMode == .steer && picker() == nil)
    client.trial = false
    client.testing = true
    precondition(picker() == nil)
    client.testing = false
    data.set(ag, forKey: "fixedApp")
    precondition(picker() == nil && client.menu.item(withTitle: linkTitle) == nil)
    data.set(codex, forKey: "fixedApp")
    data.set(true, forKey: "lockWindow")
    precondition(picker() != nil && client.menu.item(withTitle: linkTitle) == nil)
    data.set([codex: "nativeButton"], forKey: "appRules")
    precondition(picker() == nil)
    data.set("codex://threads/new", forKey: "codexBookmark")
    precondition(client.bookmark == nil)
}
