import Foundation

/// Display guidance only. Re-evaluate on click, without treating a summary as a permission grant.
enum SetupStep: CaseIterable {
    case paused, counter, endTrial, accessibility, target, app, trigger, input, receiver, tryDictation

    struct State {
        var active = true, counting = false, trial = false, accessible = true
        var lockExpired = false, appEnabled = true, hasTrigger = true
        var hasIndependentTrigger = false
        var usesDJI = false, inputAllowed = false, knownReceiver = true

        var next: SetupStep {
            if counting && active { return .counter }
            if trial { return .endTrial }
            if !active { return .paused }
            if !accessible { return .accessibility }
            if lockExpired { return .target }
            if !appEnabled { return .app }
            if !hasTrigger { return .trigger }
            if hasIndependentTrigger { return .tryDictation }
            if usesDJI && !knownReceiver { return .receiver }
            if usesDJI && !inputAllowed { return .input }
            return .tryDictation
        }
    }

    var title: String {
        switch self {
        case .paused: return tr("恢复语音控制", "Resume control")
        case .counter: return tr("结束计数", "Stop counting")
        case .endTrial: return tr("结束测试", "End test")
        case .accessibility: return tr("允许辅助功能…", "Accessibility…")
        case .target: return tr("重新选择窗口", "Choose window")
        case .app: return tr("选择听写应用", "Choose app")
        case .trigger: return tr("设置快捷键", "Set shortcut")
        case .input: return tr("允许输入监控…", "Input Monitoring…")
        case .receiver: return tr("选择接收器", "Select receiver")
        case .tryDictation: return tr("测试听写", "Test dictation")
        }
    }
    var hint: String {
        switch self {
        case .paused: return tr("恢复后沿用原有触发和发送设置", "Resume with your saved send settings")
        case .counter: return tr("当前仅统计按键，不启动听写", "Counting taps only. Dictation is paused.")
        case .endTrial: return tr("测试中不发送，结束或退出后恢复原设置", "Sending paused. End test or quit to restore.")
        case .accessibility: return tr("允许后才能控制当前输入框", "Allow access to control the editor.")
        case .target: return tr("原窗口已失效，请重新选择", "The saved window is unavailable.")
        case .app: return tr("选择要使用听写的应用和方式", "Choose an app and dictation mode.")
        case .trigger: return tr("也可以直接开启悬浮按钮", "Or turn on the floating button.")
        case .input: return tr("仅 DJI 按键需要输入监控", "Only DJI buttons need Input Monitoring.")
        case .receiver: return tr("检查接收器型号，避免接管错误设备", "Check the selected receiver model.")
        case .tryDictation: return tr("点入空输入框，触发两次测试启停，不发送", "Start and stop in an empty editor. No send.")
        }
    }
}
