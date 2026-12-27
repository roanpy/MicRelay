import Foundation

/// Post-dispatch evidence only. There is deliberately no send or retry outcome.
/// A cleared editor says nothing about server delivery.
struct RestoreGate {
    enum Outcome: Equatable { case waiting, restored, uncertain, retained }
    private var firstEmpty: Double?
    private var firstActionable: Double?
    private var sawEmpty = false
    private static let timeout = 3.0

    mutating func sample(age: Double, intact: Bool, empty: Bool, actionable: Bool = false) -> Outcome {
        guard intact, age.isFinite, age >= 0, !(empty && actionable) else { return .uncertain }
        if age >= Self.timeout {
            // Warn only when the same editor still offered an action over a
            // sustained period. A missing AX response is not a failed send.
            if !sawEmpty, actionable, let firstActionable, age - firstActionable >= 0.5 { return .retained }
            return .uncertain
        }
        if actionable { firstActionable = firstActionable ?? age } else { firstActionable = nil }
        guard empty else { firstEmpty = nil; return .waiting }
        sawEmpty = true
        guard let firstEmpty else { firstEmpty = age; return .waiting }
        return age - firstEmpty >= 0.25 ? .restored : .waiting
    }
}

enum StopPhase: CaseIterable {
    case stopping, checking, manual, returned, queued, steered, uncertain
    case sendRequested, queueRequested, steerRequested, textRemaining

    // An event was dispatched. Losing sight of the editor does not tell us
    // whether the host accepted it. This classification never permits a retry.
    static func dispatched(_ intent: ComposerAction?) -> Self {
        switch intent {
        case .send: return .sendRequested
        case .queue: return .queueRequested
        case .steer: return .steerRequested
        case nil: return .uncertain
        }
    }
    var needsReview: Bool { self == .uncertain || self == .textRemaining }

    static func cleared(_ intent: ComposerAction) -> Self {
        switch intent {
        case .send: return .returned
        case .queue: return .queued
        case .steer: return .steered
        }
    }

    var message: String { title + " · " + detail }

    var title: String {
        switch self {
        case .stopping: return tr("正在停止", "Stopping")
        case .checking: return tr("正在核对", "Checking")
        case .manual: return tr("听写已停止", "Stopped")
        case .returned, .sendRequested: return tr("已请求发送", "Send requested")
        case .textRemaining: return tr("文字仍在", "Text remains")
        case .queued, .queueRequested: return tr("已请求排队", "Queue requested")
        case .steered, .steerRequested: return tr("已请求插队", "Steer requested")
        case .uncertain: return tr("请核对操作", "Check action")
        }
    }
    var detail: String {
        switch self {
        case .stopping: return tr("等待听写结束", "Waiting for dictation")
        case .checking: return tr("等待输入框恢复", "Waiting for editor")
        case .manual: return tr("请核对文字后手动发送", "Review and send manually")
        case .steerRequested: return tr("请查看当前对话", "Check the conversation")
        case .queueRequested: return tr("请查看队列", "Check the queue")
        case .sendRequested: return tr("请查看当前对话", "Check the conversation")
        case .textRemaining: return tr("先核对，避免重复发送", "Check before resending")
        case .uncertain: return tr("请核对对话，勿重复", "Check chat first")
        case .returned, .queued, .steered: return tr("输入框已清空", "Editor cleared")
        }
    }
    var symbol: String {
        switch self {
        case .stopping, .checking: return "hourglass"
        case .manual: return "pencil"
        case .sendRequested, .queueRequested, .steerRequested: return "info.circle"
        case .returned: return "return"
        case .queued: return "clock"
        case .steered: return "arrow.turn.up.right"
        case .uncertain, .textRemaining: return "xmark"
        }
    }
}
