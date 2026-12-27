import AppKit

/// On-demand read-only diagnostics. A missing or unreadable file never
/// authorizes submission. The dispatcher always does its own checks.
struct ShortcutReport {
    typealias Row = SetupCheck.Row
    let global: Row
    let fn: Row
    let codex: Row
    let details: [Row]

    static func keyRow(_ key: Shortcut?, saved: Bool, system: SystemShortcuts,
                       codex: Shortcut.BindingMatch?, title: String) -> Row {
        guard let key else {
            return saved ? Row(.review, title, tr("格式无效，请重新录入", "Invalid shortcut · Record again"))
                         : Row(.info, title, tr("未设置 · 可用 Fn 或悬浮窗", "Optional · Use Fn or the panel"))
        }
        let prefix = key.title + "  ·  "
        if let conflict = key.conflict(in: system) {
            return Row(.review, title, prefix + conflict.message)
        }
        if codex == .conflict { return Row(.review, title, prefix + Shortcut.Conflict.codexCustom.message) }
        if codex == .unknown { return Row(.review, title, prefix + tr("无法核对 Codex 配置", "Check Codex bindings")) }
        if !system.readable { return Row(.info, title, prefix + tr("无法读取系统设置", "System bindings unknown")) }
        return Row(.matched, title, prefix + tr("未见已知冲突", "No known conflict"))
    }

    static func fnStatus(enabled: Bool, access: Bool, failed: Bool, listening: Bool, received: Bool) -> Row {
        let name = tr("双击 Fn", "Double Fn")
        if !enabled { return Row(.info, name, tr("可用 · 未开启", "Available · Off")) }
        if !access { return Row(.review, name, tr("已开启 · 等待辅助功能", "On · Allow Accessibility")) }
        if failed { return Row(.review, name, tr("监听失败 · 请重新打开应用", "Monitor failed · Relaunch")) }
        if listening { return Row(.matched, name, tr("正在监听", "Listening")) }
        if received { return Row(.info, name, tr("已收到过双击 · 监听暂停", "Double tap detected · Paused")) }
        return Row(.info, name, tr("已开启 · 在目标应用中测试", "On · Test in target app"))
    }

    @MainActor
    init(owner: Controller) {
        let id = NativeApp.codex.rawValue
        let system = SystemShortcuts.current
        let globalKey = Shortcut(owner.defaults)
        let selection = owner.shortcutSelection(for: id)
        let separate = selection.source != .global
        let local = selection.key
        let match = local?.codexMatch()
        global = Self.keyRow(globalKey, saved: owner.defaults.object(forKey: "shortcut") != nil, system: system,
            codex: separate ? nil : match, title: tr("全局快捷键", "Global shortcut"))
        let config = FnShortcut.configuration
        let name = tr("双击 Fn", "Double Fn")
        switch config.binding {
        case .free:
            fn = Self.fnStatus(enabled: owner.fnEnabled, access: AXIsProcessTrusted(),
                               failed: owner.fn.registrationFailed, listening: owner.fn.listening,
                               received: owner.fn.receivedPair)
        case .occupied:
            fn = Row(owner.fnEnabled ? .review : .info, name, config.nativeDoubleFn
                ? tr("系统听写正在使用", "Used by macOS Dictation") : tr("系统占用 · 检查地球仪键", "Check the Globe key action"))
        case .unknown:
            fn = Row(.review, name, tr("无法核实 · 请检查键盘设置", "Unknown · Check Keyboard"))
        }

        let profile = owner.profile(for: id)
        let info = AppSuggestion.installedInfo(id)
        var rows: [Row] = []
        rows.append(separate ? Self.keyRow(local, saved: true, system: system, codex: match,
            title: tr("Codex 专属触发键", "Codex shortcut")) : global)
        if info == nil {
            rows.append(Row(.review, "Codex", tr("未找到 Codex 桌面版", "Codex desktop not found")))
        } else if profile.submission == nil {
            rows.append(Row(.info, "Codex", tr("当前规则不使用默认原生方式", "Default native rule inactive")))
        } else {
            let start = tr("听写  ·  ⇧⌘D", "Dictation  ·  ⇧⌘D")
            if system.contains(2, [.command, .shift]) {
                rows.append(Row(.review, start, tr("系统占用，改用原生听写按钮", "Used by macOS · Use the dictation button")))
            } else if !CodexBinding.usesDefault {
                rows.append(Row(.review, start, tr("有重映射或配置不可读，需识别听写按钮", "Remapped or unreadable · Use the dictation button")))
            } else {
                rows.append(Row(.info, start, tr("未见覆盖，仍需在空输入框验证", "No override found · Test in an empty editor")))
            }
            rows.append(Self.returnRow(steer: false, result: CodexBinding.plainCheck(), system: system))
            rows.append(Self.returnRow(steer: true, result: CodexBinding.steerCheck(
                version: info?["CFBundleShortVersionString"] as? String), system: system))
        }
        details = rows
        let problems = rows.filter { $0.level == .review }.count
        codex = Row(problems == 0 ? .info : .review, "Codex", problems == 0 ? profile.summary(trial: owner.trial)
            : tr("\(problems) 项需检查", "\(problems) to review"))
    }

    static func returnRow(steer: Bool, result: CodexBinding.ReturnCheck, system: SystemShortcuts) -> Row {
        let title = steer ? tr("插队快捷键  ·  ⌘↩", "Steer shortcut  ·  ⌘↩") : tr("普通发送  ·  ↩", "Send  ·  ↩")
        if system.contains(36, steer ? [.command] : []) {
            return Row(.review, title, tr("macOS 已占用，请检查系统键盘快捷键", "Assigned in macOS · Check Keyboard shortcuts"))
        }
        switch result {
        case .verified:
            return Row(.matched, title, steer ? tr("回车发送、默认排队与版本匹配", "Enter, queue mode and version match")
                : tr("已确认回车发送设置", "Enter-to-send setting verified"))
        case .version, .identity:
            return Row(.review, title, tr("未验证此桌面版，禁用组合键插队", "Unverified desktop version · Shortcut disabled"))
        case .settings:
            return Row(.review, title, steer ? tr("检查回车发送与默认排队设置", "Check Enter-to-send and queue mode")
                : tr("检查 Codex 是否设为回车发送", "Check Enter-to-send in Codex"))
        case .binding:
            return Row(.review, title, tr("按键被重映射或配置不可读，请手动处理", "Remapped or unreadable · Use manual controls"))
        }
    }
}
