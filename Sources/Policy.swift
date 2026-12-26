import Foundation

enum AppRule: String, CaseIterable {
    case inherit, system, disabled, antigravity
    var title: String {
        switch self {
        case .antigravity: return tr("原生听写（实验）", "Native (experimental)")
        case .inherit: return tr("跟随全局设置", "Use global setting")
        case .system: return tr("仅系统听写，手动发送", "macOS Dictation only")
        case .disabled: return tr("此应用停用听写", "Disable in this app")
        }
    }
}

enum Route: String {
    case codex, system, disabled, antigravity
    static func select(_ bundle: String?, systemOnly: Bool, rule: AppRule = .inherit) -> Route {
        if rule == .disabled { return .disabled }
        if !systemOnly && rule == .antigravity && bundle == "com.google.antigravity" { return .antigravity }
        return !systemOnly && rule != .system && bundle == "com.openai.codex" ? .codex : .system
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
        guard let start = down, (0..<0.8).contains(now - start), now - last >= 0.35 else { return false }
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

// A one-character draft cannot be distinguished from an editor newline without reading it.
// Inspect counts and control names only, never read editor text.
enum ComposerPolicy {
    static func canArm(count: Int?, controls: [String]) -> Bool {
        guard count == 0, controls.filter({ ["听写","Dictate","聽寫"].contains($0) }).count == 1 else { return false }
        let emptyActions = ["停止", "Stop", "开始新的语音聊天", "Start a new voice chat", "Start voice chat"]
        return controls.contains(where: emptyActions.contains) &&
            !controls.contains(where: ["发送", "傳送", "傳送訊息", "Send", "排队", "排隊", "Queue", "提交", "Submit"].contains)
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
        // Unknown extra controls may be independent Send actions. Never guess.
        guard roles == ["AXButton"], Submit.labels.contains(labels[0]) else { return nil }
        return 0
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
    case off, waiting, blocked, testing(Int), ready, recording(Bool), requested, check, excluded

    var display: (title: String, hint: String, icon: String) {
        switch self {
        case .excluded: return (tr("此应用停用", "App excluded"), tr("点按修改应用设置", "Edit app setting"), "hand.raised.fill")
        case .off: return (tr("快捷听写", "Dictation"), tr("点按切换听写", "Toggle dictation"), "power")
        case .waiting: return (tr("无接收器", "No receiver"), tr("点按结束测试", "End test"), "arrow.clockwise")
        case .blocked: return (tr("需要检查", "Check access"), tr("点按授权或重试", "Click to grant or retry"), "lock.open")
        case .testing(let count): return (tr("按键测试 · \(count)", "Test · \(count)"), tr("点按结束测试", "Click to end test"), "checkmark")
        case .ready: return (tr("DJI 已连接", "DJI connected"), tr("点按切换听写", "Toggle dictation"), "mic.fill")
        case .recording(true): return (tr("Codex 听写中", "Dictating"), tr("点按结束并尝试提交", "Finish and submit"), "paperplane.fill")
        case .recording(false): return (tr("Codex 听写中", "Dictating"), tr("点按结束，手动发送", "Finish without sending"), "stop.fill")
        case .requested: return (tr("请求已发出", "Requested"), tr("请查看当前应用", "Check the active app"), "mic.fill")
        case .check: return (tr("请检查输入框", "Check focus"), tr("点入输入框后重试", "Click a field and retry"), "arrow.clockwise")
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

struct SessionClock {
    private(set) var confirmedAt: Double?
    enum Phase: Equatable { case starting, active(Int), unavailable, ended, expired }

    mutating func sample(age: Double, toolbar: Bool) -> Phase {
        guard age.isFinite, age >= 0, age < 300 else { return .expired }
        if confirmedAt == nil && age >= 3 { return .unavailable }
        if !toolbar {
            if confirmedAt != nil { return .ended }
            return .starting
        }
        if confirmedAt == nil { confirmedAt = age }
        return .active(max(0, Int(age - (confirmedAt ?? age))))
    }

    static func stamp(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

enum FollowUp: Equatable {
    case submit, stop, cancel
    static func choose(sameFocus: Bool, toolbar: Bool, armed: Bool, age: Double) -> Self {
        guard sameFocus, toolbar, age >= 0.8, age < 300 else { return .cancel }
        return armed ? .submit : .stop
    }
}

enum Trigger: Equatable {
    case receiver, panel, shortcut, fn

    func allowed(suspended: Bool, testing: Bool, receiverReady: Bool, fnActive: Bool, registered: Bool) -> Bool {
        guard !suspended else { return false }
        guard !testing || self == .receiver else { return false }
        switch self {
        case .panel: return true
        case .shortcut: return registered
        case .fn: return fnActive
        case .receiver: return receiverReady
        }
    }
}

enum CodexBinding {
    static var usesDefault: Bool {
        let home = ProcessInfo.processInfo.environment["CODEX_HOME"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
        let url = home.appendingPathComponent("keybindings.json")
        do {
            return unchanged(try Data(contentsOf: url))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return true
        } catch { return false }
    }

    static func unchanged(_ data: Data) -> Bool {
        guard let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return false }
        for row in rows {
            guard let cmd = row["command"] as? String, let key = row["key"] as? String else { return false }
            let compact = key.lowercased().filter { !$0.isWhitespace }
            guard !compact.isEmpty else { return false }
            let parts = Set(compact.split(separator: "+").map(String.init))
            if cmd.lowercased().contains("dictat") || compact.contains("⇧d") || (parts.contains("d") && parts.contains("shift")) { return false }
        }
        return true
    }
}


enum TextTarget {
    static func allows(role: String?, subrole: String?, enabled: Bool?, editable: Bool?) -> Bool {
        guard let role, ["AXTextArea", "AXTextField", "AXComboBox"].contains(role),
              subrole != "AXSecureTextField", enabled != false else { return false }
        return editable == true
    }
}

enum SessionGuard {
    static func valid(age: Double, confirmed: Bool, sameFocus: Bool, sameRoute: Bool) -> Bool {
        sameFocus && sameRoute && age >= 0 && age < (confirmed ? 300 : 3)
    }
}
