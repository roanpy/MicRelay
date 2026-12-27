import AppKit

extension Controller {
    // A window can resign key after the activation notification. Reconcile once
    // after AppKit settles. Do not replace a working monitor or split a pair.
    func resumeKeyboardIfNeeded() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.active, !self.suspended, !self.testing, !self.settingsBusy,
                  !self.menuOpen, !self.runner.busy, !self.voice.observing, self.inScope else { return }
            if self.shortcut.current != self.effectiveShortcut ||
                (self.fnEnabled && !self.fn.listening && AXIsProcessTrusted()) {
                self.syncKeyboard()
            }
        }
    }

    private var effectiveShortcut: Shortcut? {
        triggerShortcut(front: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
    }
    func syncKeyboard() {
        fn.stop()
        guard active && !suspended && !testing && !settingsBusy && inScope else { shortcut.stop(); return }
        shortcut.action = { [weak self] in self?.press(.shortcut) }
        if let key = effectiveShortcut {
            let target = fixedID ?? NSWorkspace.shared.frontmostApplication?.bundleIdentifier
            if target == NativeApp.codex.rawValue && key.codexMatch() == .conflict {
                shortcut.stop()
            } else if !shortcut.replace(key) { shortcut.stop() }
        } else { shortcut.stop() }
        if fnEnabled && AXIsProcessTrusted() { registerFn(attempt: 0) }
    }

    private func registerFn(attempt: Int) {
        fn.start(attempt: attempt, recover: { [weak self] next in
            guard let self, self.fnEnabled, self.active, !self.suspended, !self.testing,
                  !self.settingsBusy, self.inScope, AXIsProcessTrusted() else { return }
            self.registerFn(attempt: next)
            if self.fn.listening && self.keyboardWarning && !self.enabled && !self.voice.observing {
                self.showKeyboardStatus()
            }
        }, action: { [weak self] in self?.press(.fn) })
    }

    func showKeyboardStatus() {
        keyboardWarning = true
        if fnEnabled && fn.registrationFailed && !settingsBusy {
            show(tr("Fn 监听失败，请重新打开", "Fn unavailable · Relaunch"))
        } else if effectiveShortcut != nil && shortcut.current == nil {
            show(tr("快捷键冲突，请重新设置", "Shortcut unavailable"))
        } else if !panelShown && !fnEnabled && shortcut.current == nil {
            show(tr("请在常用中设置触发方式", "Choose a trigger in General"))
        } else if fnEnabled && FnShortcut.binding != .free {
            show(tr("双击 Fn 不可用，请检查键盘设置", "Double Fn unavailable · Check Keyboard"))
        } else {
            keyboardWarning = false
            show(tr("就绪", "Ready"))
        }
    }
}
