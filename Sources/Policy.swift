import Foundation

enum Route: String {
    case codex, system
    static func select(_ bundle: String?, systemOnly: Bool) -> Route {
        !systemOnly && bundle == "com.openai.codex" ? .codex : .system
    }
}

struct PressFilter {
    private var down: Double?
    private var last = -1.0
    mutating func accept(pressed: Bool, at now: Double) -> Bool {
        if pressed {
            if down == nil { down = now }
            return false
        }
        defer { down = nil }
        guard let start = down, now - start < 0.8, now - last >= 0.35 else { return false }
        last = now
        return true
    }
}

enum Submit {
    static let labels: Set<String> = [
        "Finish dictation and submit", "Finish dictation and send",
        "完成听写并提交", "结束听写并提交", "完成听写并发送", "结束听写并发送",
        "完成语音输入并提交", "结束语音输入并提交", "完成語音輸入並提交", "完成聽寫並提交"
    ]
    // This Codex layout identifies its submit action by the whole dictation toolbar.
    static func transcriptSwitch(_ title: String) -> Bool {
        ["隐藏实时转写文本", "显示实时转写文本", "Hide live transcript", "Show live transcript"].contains(title)
    }

    static func toolbar(_ names: [String]) -> Bool {
        names == ["取消听写", "停止听写", "发送"] ||
        names == ["Cancel dictation", "Stop dictation", "Send"]
    }

    static func allowed(enabled: Bool, sameFocus: Bool, age: Double, matches: Int) -> Bool {
        enabled && sameFocus && age >= 0.8 && age < 300 && matches == 1
    }
}

// Codex exposes its empty contenteditable as one trailing newline in some builds.
// Inspect counts and control names only, never read editor text.
enum ComposerPolicy {
    static func canArm(count: Int?, controls: [String]) -> Bool {
        guard let count, (0...1).contains(count) else { return false }
        let emptyActions = ["停止", "Stop", "开始新的语音聊天", "Start a new voice chat", "Start voice chat"]
        return controls.contains(where: emptyActions.contains) &&
            !controls.contains(where: ["发送", "Send", "排队", "Queue", "提交", "Submit"].contains)
    }

    static func canRecover(role: String) -> Bool {
        ["AXWebArea", "AXGroup", "AXScrollArea"].contains(role)
    }

    static func sendIndex(roles: [String], labels: [String]) -> Int? {
        guard roles.count == labels.count else { return nil }
        if roles == ["AXButton", "AXButton", "AXButton"], Submit.toolbar(labels) { return 2 }
        if roles == ["AXButton", "AXCheckBox", "AXButton", "AXButton"],
           Submit.transcriptSwitch(labels[1]), Submit.toolbar([labels[0], labels[2], labels[3]]) {
            return 3
        }
        let direct = labels.indices.filter { roles[$0] == "AXButton" && Submit.labels.contains(labels[$0]) }
        return direct.count == 1 ? direct.first : nil
    }
}

enum MenuGesture {
    case menu, toggle, test

    static func resolve(option: Bool, shift: Bool, other: Bool) -> MenuGesture {
        guard !other, option != shift else { return .menu }
        return option ? .toggle : .test
    }
}

enum PanelState: Equatable {
    case off, waiting, blocked, testing(Int), ready, recording(Bool), requested, check

    var display: (title: String, hint: String, icon: String) {
        switch self {
        case .off: return ("按键已关闭", "点按启用 MicRelay", "power")
        case .waiting: return ("等待接收器", "点按重新检查连接", "arrow.clockwise")
        case .blocked: return ("需要检查", "点按授权或重试", "lock.open")
        case .testing(let count): return ("按键测试 · \(count)", "点按结束测试", "checkmark")
        case .ready: return ("DJI 已连接", "点按切换听写", "mic.fill")
        case .recording(true): return ("Codex 听写中", "点按结束并尝试提交", "paperplane.fill")
        case .recording(false): return ("Codex 听写中", "点按结束，手动发送", "stop.fill")
        case .requested: return ("请求已发出", "请查看当前应用", "mic.fill")
        case .check: return ("请检查输入框", "点入输入框后重试", "arrow.clockwise")
        }
    }
}

// Fn is a modifier, also used in many system combinations. A tap must be
// a clean press and release without any intervening ordinary key events.
struct FnPair {
    private var down: Double?
    private var released: Double?
    private var count: UInt32 = 0

    mutating func observe(fn: Bool, pressed: Bool, modified: Bool, time: Double, keys: UInt32) -> Bool {
        guard fn && !modified else { self = FnPair(); return false }
        if pressed {
            if down != nil || count != keys { released = nil }
            down = time
            count = keys
            return false
        }
        guard let start = down, keys == count, (0..<0.38).contains(time - start)
        else { self = FnPair(); return false }
        down = nil
        if let previous = released, (0.035...0.4).contains(start - previous) {
            self = FnPair()
            return true
        }
        released = time
        return false
    }
}

enum FnBinding {
    case occupied, free, unknown
    static func check(usage: Int?, enabled: Bool?, type: String?, params: [Int]?) -> Self {
        guard let usage, let enabled else { return .unknown }
        guard usage == 0 else { return .occupied }
        if !enabled { return .free }
        guard let type, let params, !params.isEmpty else { return .unknown }
        if type == "modifier", let first = params.first {
            return first & 0x800000 == 0 ? .free : .occupied
        }
        if type == "standard", params.count >= 3 {
            return params[1] == 63 || params[2] & 0x800000 != 0 ? .occupied : .free
        }
        return .unknown
    }
}
