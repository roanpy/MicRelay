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
    static func allowed(enabled: Bool, sameFocus: Bool, age: Double, matches: Int) -> Bool {
        enabled && sameFocus && age >= 0.8 && age < 300 && matches == 1
    }
}
