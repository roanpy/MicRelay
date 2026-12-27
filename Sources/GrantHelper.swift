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
            guard startRelay() else { return }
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

extension Controller {
    func stopPermissionWatch() {
        permissionWatch?.invalidate()
        permissionWatch = nil
    }

    // Reconfiguring the receiver on a switch to System Settings must not
    // cancel this short, user-initiated watch. Never interrupt dictation.
    func watchPermission(input: Bool) {
        stopPermissionWatch()
        let end = ProcessInfo.processInfo.systemUptime + 120
        let watch = Timer(timeInterval: 1, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, timer === self.permissionWatch,
                      ProcessInfo.processInfo.systemUptime < end else { timer.invalidate(); return }
                guard input ? USBReceiver.hasPermission : AXIsProcessTrusted() else { return }
                guard !self.voice.observing, !self.runner.busy, !self.menuOpen, !self.switchingTarget else { return }
                self.stopPermissionWatch()
                self.dismissGrantHelper()
                self.preferences?.refreshChecks()
                self.configure()
            }
        }
        permissionWatch = watch
        RunLoop.main.add(watch, forMode: .common)
        RunLoop.main.add(watch, forMode: .modalPanel)
    }

    @objc func openAccessibility() { privacy(input: false) }
    @objc func openInput() { privacy(input: true) }

    func dismissGrantHelper() {
        grantHelper?.orderOut(nil)
        grantHelper = nil
    }

    private func privacy(input: Bool) {
        dismissGrantHelper()
        if preferences == nil {
            menuApp = NSWorkspace.shared.frontmostApplication
            settings()
        }
        preferences?.show(.access)
        let granted = input ? USBReceiver.hasPermission : AXIsProcessTrusted()
        if !granted {
            // Register the requesting app once per run. A denied prompt may never reappear.
            if input && !requestedInput {
                requestedInput = true
                USBReceiver.requestPermission()
            } else if !input && !requestedAX {
                requestedAX = true
                _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
            }
            watchPermission(input: input)
        }
        let pane = input ? "Privacy_ListenEvent" : "Privacy_Accessibility"
        DispatchQueue.main.async {
            for host in ["com.apple.preference.security", "com.apple.settings.PrivacySecurity.extension"] {
                if let url = URL(string: "x-apple.systempreferences:" + host + "?" + pane),
                   NSWorkspace.shared.open(url) {
                    if !granted, let panel = self.preferences {
                        let helper = GrantHelper(input: input, screen: panel.screen)
                        self.grantHelper = helper
                        helper.orderFrontRegardless()
                    }
                    return
                }
            }
            let alert = NSAlert()
            alert.messageText = tr("请打开系统设置 → 隐私与安全", "Open System Settings → Privacy & Security")
            alert.informativeText = input ? tr("输入监控 → MicRelay", "Input Monitoring → MicRelay")
                : tr("系统与 App 保护覆盖（辅助功能）→ MicRelay", "Accessibility → MicRelay")
            alert.runModal()
        }
    }
}
