import AppKit

/// Keep a source for the drag above System Settings without taking focus.
@MainActor
final class GrantHelper: NSPanel {
    init(input: Bool, screen: NSScreen?) {
        let frame = NSRect(x: 0, y: 0, width: 260, height: 70)
        super.init(contentRect: frame, styleMask: [.titled, .closable, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        title = input ? tr("输入监控", "Input Monitoring") : tr("辅助功能", "Accessibility")
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
        contentView?.addSubview(AppDragTile(frame: frame.insetBy(dx: 8, dy: 8), compact: true))
        if let bounds = screen?.visibleFrame {
            setFrameOrigin(NSPoint(x: bounds.minX + 20, y: bounds.minY + 20))
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 120) { [weak self] in self?.orderOut(nil) }
    }
}

extension Controller {
    @objc func relaunch() {
        guard canRelaunch, let url = AppDragTile.appURL else { return }
        relaunching = true
        preferences?.dashboard.restart.isEnabled = false
        let options = NSWorkspace.OpenConfiguration()
        options.createsNewApplicationInstance = true
        options.allowsRunningApplicationSubstitution = false
        options.addsToRecentItems = false
        options.activates = false
        options.arguments = ["--micrelay-reopen", String(getpid())]
        NSWorkspace.shared.openApplication(at: url, configuration: options) { app, _ in
            Task { @MainActor in
                guard let app, app.processIdentifier != getpid(), app.bundleURL == url, !app.isTerminated else {
                    self.relaunching = false
                    self.preferences?.refreshChecks()
                    let alert = NSAlert()
                    alert.messageText = tr("无法重新打开，请手动退出并重开。", "Relaunch failed. Quit and reopen manually.")
                    alert.runModal()
                    return
                }
                NSApp.terminate(nil)
            }
        }
    }

    // Let Launch Services finish opening the new instance, but never acquire
    // the USB interface while the previous process still owns it.
    func awaitExit(_ previous: NSRunningApplication?, until deadline: TimeInterval) {
        if previous?.isTerminated != false {
            startRelay()
            settings()
            preferences?.show(.access)
        } else if ProcessInfo.processInfo.systemUptime >= deadline {
            NSApp.terminate(nil)
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.awaitExit(previous, until: deadline)
            }
        }
    }
}
