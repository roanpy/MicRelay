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
