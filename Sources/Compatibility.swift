import AppKit

/// A one-shot, read-only explanation of the selected rule. These values never
/// reach the dispatcher. A matching app on disk need not be the running copy.
struct SetupCheck {
    enum Level { case review, info, matched }
    struct Row {
        let level: Level
        let title: String
        let detail: String
        init(_ level: Level, _ title: String, _ detail: String) {
            self.level = level
            self.title = title
            self.detail = detail
        }
    }

    enum Target { case missing, disabled, paused, counting, other, stale, selected }
    enum Receiver { case off, permission, model, pending, ambiguous, connected }
    let target: Target
    let accessible: Bool
    let triggers: TriggerSummary
    let fnConflict: Bool
    let invalidKey: Bool
    let receiver: Receiver
    let route: Route
    let finish: String
    let defaultBinding: Bool
    let plainReturn: CodexBinding.ReturnCheck?
    let steer: CodexBinding.ReturnCheck?
    var keyWarning: String? = nil

    var rows: [Row] {
        [targetRow, accessRow, triggerRow, receiverRow, routeRow, finishRow]
    }
    private var targetRow: Row {
        let title = tr("控制目标", "Target")
        switch target {
        case .missing: return Row(.review, title, tr("未找到匹配的应用。请重新选择应用。", "No matching app found. Choose the app again."))
        case .disabled: return Row(.review, title, tr("当前规则停用。请先选择听写方式。", "This rule is off. Choose a dictation mode."))
        case .paused: return Row(.review, title, tr("已暂停。请在菜单栏启用语音控制。", "Enable voice control in the menu bar."))
        case .counting: return Row(.review, title, tr("正在测试 DJI 按键。请先结束计数。", "End the DJI button test before dictating."))
        case .other: return Row(.review, title, tr("已固定其他应用。请在「操作与设备」更改目标。", "Another app is pinned. Change the target in Controls."))
        case .stale: return Row(.review, title, tr("锁定的窗口已失效。请重新锁定。", "The pinned window is unavailable. Lock it again."))
        case .selected: return Row(.matched, title, tr("已找到应用，当前规则允许使用。", "App found and enabled by this rule."))
        }
    }
    private var accessRow: Row {
        Row(accessible ? .matched : .review, tr("辅助功能", "Accessibility"),
            accessible ? tr("已允许控制界面。", "Access granted.") :
                tr("前往「权限与检查」授权后重新检查。", "Grant access in Access & keys and check again."))
    }
    private var triggerRow: Row {
        let title = tr("触发方式", "Triggers")
        if invalidKey { return Row(.review, title, tr("快捷键无效。请检查应用规则与全局快捷键。", "Invalid shortcut. Check App rules and General.")) }
        if let keyWarning { return Row(.review, title, keyWarning) }
        if fnConflict { return Row(.review, title, tr("双击 Fn 被占用或不可用。检查键盘设置或改用快捷键。", "Double Fn unavailable. Check Keyboard settings or use a shortcut.")) }
        if triggers.isEmpty { return Row(.review, title, tr("请在「常用」中启用至少一种触发方式。", "Enable a trigger in General.")) }
        return Row(.info, title, triggers.detail)
    }
    private var receiverRow: Row {
        switch receiver {
        case .off: return Row(.info, "DJI", tr("已关闭。键盘和悬浮窗无需接收器。", "Off. Keyboard and panel work without a receiver."))
        case .permission: return Row(.review, "DJI", tr("请在「权限与检查」授权输入监控。仅影响 DJI。", "Allow Input Monitoring in Access & keys for DJI only."))
        case .model: return Row(.review, "DJI", tr("请在「操作与设备」选择接收器型号。", "Select a receiver in Controls."))
        case .ambiguous: return Row(.review, "DJI", ReceiverLink.ambiguous.message)
        case .pending: return Row(.info, "DJI", tr("回到目标应用后检查连接，短按一次测试。", "Return to the app and check the receiver connection."))
        case .connected: return Row(.matched, "DJI", tr("接收器在线。收音来源由目标应用决定。", "Connected. The app chooses the audio source."))
        }
    }
    private var routeRow: Row {
        let title = tr("听写方式", "Dictation")
        switch route {
        case .disabled: return Row(.info, title, tr("停用", "Off"))
        case .system: return Row(.info, title, tr("在系统键盘设置中检查听写和语言。用系统控件结束。", "Check Dictation and language in Keyboard settings. Stop with macOS controls."))
        case .controls: return Row(.info, title, tr("实验性适配。需在目标输入框验证听写控件。", "Experimental. Verify dictation controls in the editor."))
        case .codex:
            return defaultBinding ? Row(.info, title, tr("Codex 原生听写。需在输入框验证启停。", "Codex dictation. Verify start and stop in the editor.")) :
                Row(.review, title, tr("无法确认默认听写键，需识别原生按钮。", "Default shortcut unconfirmed. A dictation button is needed."))
        }
    }
    private var finishRow: Row {
        let title = tr("停止后", "After stopping")
        if let plainReturn, plainReturn != .verified {
            let detail = plainReturn == .settings
                ? tr("无法确认 Codex 使用回车发送。请手动发送。", "Codex Enter-to-send unconfirmed. Send manually.")
                : tr("回车键被占用或无法读取。请手动发送。", "Check Return bindings. Send manually.")
            return Row(.review, title, detail)
        }
        if let steer, steer != .verified {
            let reason: String
            switch steer {
            case .version, .identity: reason = tr("版本未核实", "Unverified version")
            case .binding: reason = tr("组合键被占用或无法读取", "Check key bindings")
            case .settings: reason = tr("回车或队列设置不匹配", "Check Return and queue settings")
            case .verified: return Row(.info, title, finish)
            }
            return Row(.review, title, reason + tr("，请手动插队。", ". Steer manually."))
        }
        return Row(.info, title, finish)
    }
}

extension Controller {
    func setupCheck(for id: String, lookup: ((String) -> [String: Any]?)? = nil) -> SetupCheck {
        let info = (lookup ?? AppSuggestion.installedInfo)(id)
        let profile = profile(for: id)
        let target: SetupCheck.Target
        if info == nil { target = .missing }
        else if profile.route == .disabled { target = .disabled }
        else if !active || suspended { target = .paused }
        else if testing { target = .counting }
        else if let fixedID, fixedID != id { target = .other }
        else if needsLock && windowLock?.valid != true { target = .stale }
        else { target = .selected }

        let device: SetupCheck.Receiver
        if !enabled { device = .off }
        else if !USBReceiver.hasPermission { device = .permission }
        else if ReceiverProfile.configured(defaults) == nil { device = .model }
        else {
            switch listening ? receiver.link : .waiting {
            case .ambiguous: device = .ambiguous
            case .ready: device = .connected
            case .waiting: device = .pending
            }
        }

        let selection = shortcutSelection(for: id)
        let key = selection.key
        let system = SystemShortcuts.current
        let warning = key?.conflict(in: system)?.message ??
            (id == NativeApp.codex.rawValue && key?.codexMatch() == .conflict ? Shortcut.Conflict.codexCustom.message : nil)
        let native = info != nil && profile.submission != nil
        let send = native && !trial && profile.submission?.enabled == true
        let checkSteer = send && profile.submission?.mode == .steer
        return SetupCheck(target: target, accessible: AXIsProcessTrusted(),
            triggers: TriggerSummary(fn: fnEnabled, receiver: enabled, shortcut: key?.title, panel: panelShown),
            fnConflict: fnEnabled && FnShortcut.binding != .free,
            invalidKey: selection.invalid,
            receiver: device, route: profile.route, finish: profile.summary(trial: trial),
            defaultBinding: !native || (CodexBinding.usesDefault && !system.contains(2, [.command, .shift])),
            plainReturn: send ? (system.contains(36, []) ? .binding : CodexBinding.plainCheck()) : nil,
            steer: checkSteer ? (system.contains(36, [.command]) ? .binding :
                CodexBinding.steerCheck(version: info?["CFBundleShortVersionString"] as? String)) : nil,
            keyWarning: warning)
    }
}

@MainActor
enum SetupSheet {
    static func make(_ check: SetupCheck, name: String, id: String) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = name
        alert.informativeText = tr("仅检查当前配置。请回到目标应用，在空输入框中测试启停。", "Setup only. Test start and stop in an empty editor in the app.")
        alert.accessoryView = content(check.rows, id: id)
        alert.addButton(withTitle: tr("完成", "Done"))
        alert.addButton(withTitle: SettingsPage.access.title)
        return alert
    }

    static func content(_ rows: [SetupCheck.Row], id: String) -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 404, height: CGFloat(rows.count) * 54 + 26))
        let identifier = NSTextField(labelWithString: id)
        identifier.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        identifier.textColor = .secondaryLabelColor
        identifier.lineBreakMode = .byTruncatingMiddle
        identifier.frame = NSRect(x: 0, y: view.bounds.height - 17, width: 404, height: 17)
        identifier.toolTip = id
        view.addSubview(identifier)
        for (index, row) in rows.enumerated() {
            let y = CGFloat(rows.count - index - 1) * 54
            let symbol: String
            let color: NSColor
            let label: String
            switch row.level {
            case .matched: (symbol, color, label) = ("checkmark.circle.fill", .systemTeal, tr("已确认", "Checked"))
            case .info: (symbol, color, label) = ("info.circle", .secondaryLabelColor, tr("说明", "Note"))
            case .review: (symbol, color, label) = ("exclamationmark.triangle.fill", .systemOrange, tr("需检查", "Review"))
            }
            let icon = NSImageView(frame: NSRect(x: 0, y: y + 31, width: 18, height: 18))
            icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
            icon.contentTintColor = color
            let title = NSTextField(labelWithString: row.title)
            title.font = .systemFont(ofSize: 13, weight: .semibold)
            title.frame = NSRect(x: 26, y: y + 31, width: 378, height: 18)
            let detail = NSTextField(wrappingLabelWithString: row.detail)
            detail.font = .systemFont(ofSize: 12)
            detail.textColor = .secondaryLabelColor
            detail.frame = NSRect(x: 26, y: y, width: 378, height: 31)
            detail.toolTip = row.detail
            for item in [icon, title, detail] { view.addSubview(item) }
        }
        return view
    }
}
