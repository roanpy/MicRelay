import AppKit

// The menu changes local preferences or requests navigation. It has no
// keyboard dispatch path and cannot grant permission to submit.
extension Controller {
    func setBusyMode(_ mode: BusyMode, for id: String? = NativeApp.codex.rawValue) {
        guard !trial, let policy = profile(for: id).submission, policy.enabled else { return }
        policy.setBusy(mode)
        reset()
    }

    var bookmark: CodexBookmark? {
        defaults.string(forKey: "codexBookmark").flatMap(CodexBookmark.init)
    }
    var quickActionsAvailable: Bool {
        allowsQuickActions && (fixedID == nil || fixedID == NativeApp.codex.rawValue)
            && route(for: NativeApp.codex.rawValue) == .codex
    }
    var showQuickBusy: Bool { quickActionsAvailable && auto && codexCanSubmit && !trial }
}

@MainActor
final class QuickActions: NSObject {
    private weak var owner: Controller?
    private var menuBookmark: CodexBookmark?

    func populate(_ menu: NSMenu, owner: Controller, allowNavigation: Bool) {
        self.owner = owner
        menuBookmark = nil
        guard owner.quickActionsAvailable else { return }
        if owner.showQuickBusy { menu.addItem(busyRow(mode: owner.busyMode)) }
        guard allowNavigation, !owner.needsLock, let bookmark = owner.bookmark else { return }
        menuBookmark = bookmark
        let title = tr("回到 Codex 常用对话", "Open saved Codex chat")
        let row = NSMenuItem(title: title, action: #selector(openBookmark), keyEquivalent: "")
        row.image = NSImage(systemSymbolName: "bookmark", accessibilityDescription: nil)
        row.target = self
        menu.addItem(row)
    }

    private func busyRow(mode: BusyMode) -> NSMenuItem {
        let title = tr("Codex 忙时", "Codex busy")
        let row = NSMenuItem(title: title, action: #selector(quickBusy(_:)), keyEquivalent: "")
        row.tag = 102
        row.target = self
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 274, height: 36))
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.frame = NSRect(x: 13, y: 10, width: 79, height: 17)
        let picker = NSSegmentedControl(labels: [tr("手动", "Manual"), tr("排队", "Queue"), tr("插队", "Steer")],
                                       trackingMode: .selectOne, target: self, action: #selector(quickBusy(_:)))
        picker.setAccessibilityLabel(title)
        picker.controlSize = .small
        picker.segmentStyle = .rounded
        picker.frame = NSRect(x: 93, y: 5, width: 170, height: 26)
        picker.autoresizingMask = [.width]
        picker.selectedSegment = mode.rawValue
        picker.toolTip = tr("只影响下次听写遇到的忙时操作，空闲时仍按自动发送设置处理。", "Applies to future dictation while busy. Idle auto-send is unchanged.")
        view.addSubview(label)
        view.addSubview(picker)
        row.view = view
        return row
    }
    @objc private func quickBusy(_ sender: Any) {
        guard let owner, let picker = sender as? NSSegmentedControl,
              let view = owner.menu.item(withTag: 102)?.view, view === picker.superview,
              owner.showQuickBusy, let mode = BusyMode(rawValue: picker.selectedSegment) else { return }
        owner.setBusyMode(mode)
        owner.menu.cancelTracking()
    }

    @objc private func openBookmark() {
        let id = NativeApp.codex.rawValue
        guard let owner, owner.quickActionsAvailable, !owner.needsLock,
              let saved = menuBookmark, saved == owner.bookmark,
              let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id),
              Bundle(url: app)?.bundleIdentifier == id,
              NSRunningApplication.runningApplications(withBundleIdentifier: id).count <= 1 else {
            owner?.show(tr("请手动选择对话", "Select the chat manually"))
            return
        }
        menuBookmark = nil
        owner.reset()
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = false
        config.activates = true
        owner.show(tr("请核对对话后再按", "Check chat before dictating"))
        // Opening a link does not establish which conversation is on screen.
        // Never continue into dictation, submission or a fallback new chat.
        NSWorkspace.shared.open([saved.url], withApplicationAt: app, configuration: config) { [weak owner] host, error in
            guard error != nil || host?.bundleIdentifier != id else { return }
            DispatchQueue.main.async {
                guard let owner, !owner.voice.observing, owner.bookmark == saved else { return }
                owner.show(tr("请手动选择对话", "Select the chat manually"))
            }
        }
    }
}
