import Foundation

/// Short, local feedback for the app currently being edited. No hardware
/// probes or eligibility decisions here. The dispatcher checks live state.
struct RulePresentation {
    let hint: String
    let keyTitle: String
    let needsAttention: Bool

    init(selection: ShortcutSelection, profile: AppProfile, id: String, fixedID: String?,
         trial: Bool, rulesReadable: Bool) {
        let fixed = id == fixedID
        let otherTarget = !fixed && fixedID != nil
        let disabled = profile.route == .disabled
        needsAttention = !rulesReadable || selection.invalid || otherTarget || (disabled && fixed)
        if selection.invalid {
            keyTitle = selection.source == .global ? tr("全局快捷键无效", "Invalid global shortcut")
                                                  : tr("快捷键无效", "Invalid shortcut")
        } else if disabled && selection.source == .global {
            keyTitle = tr("请先启用应用", "Enable app first")
        } else if let key = selection.key {
            keyTitle = selection.source == .app ? key.title : tr("全局 · ", "Global · ") + key.title
        } else {
            keyTitle = tr("录入专属快捷键", "Record app shortcut")
        }

        if !rulesReadable {
            hint = tr("无法读取应用规则，已暂停听写。原设置已保留。", "Rules unreadable. Dictation paused. Saved data kept.")
        } else if selection.source == .unreadable {
            hint = tr("无法读取快捷键设置，未启用组合键。", "Shortcut settings unreadable. Shortcuts are inactive.")
        } else if selection.invalid {
            hint = selection.source == .global
                ? tr("请在「常用」中重新设置全局快捷键。", "Set the global shortcut again in General.")
                : tr("专属快捷键无效，请重新录入或恢复全局。", "Invalid app shortcut. Record it again or use the global setting.")
        } else if otherTarget {
            hint = tr("已固定其他应用。要使用此规则，请在「操作与设备」切换目标。", "Another app is pinned. Change the target in Controls to use this rule.")
        } else if disabled {
            hint = fixed ? tr("固定目标已停用。请选择听写方式，或切回跟随前台。", "Pinned app is off. Choose a dictation mode or follow the active app.")
                         : tr("选择听写方式即可启用此应用。", "Choose a dictation mode to enable this app.")
        } else {
            let scope = fixed ? tr("固定目标", "Pinned") : tr("前台生效", "When active")
            var parts = [scope]
            if selection.key != nil {
                parts.append(selection.source == .app ? tr("专属快捷键", "App shortcut") : tr("全局快捷键", "Global shortcut"))
            }
            if trial || profile.submission != nil { parts.append(profile.summary(trial: trial)) }
            else { parts.append(tr("停止后保留文字", "Review before sending")) }
            hint = parts.joined(separator: "  ·  ")
        }
    }
}
