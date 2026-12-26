import Foundation

enum AppRule: String, CaseIterable {
    // Keep the old Antigravity value readable without applying it to other apps.
    case inherit, system, disabled, antigravity, buttons, nativeButton
    var title: String {
        switch self {
        case .nativeButton: return tr("按钮启动 · 手动发送", "Button · Manual send")
        case .antigravity: return tr("原生听写（实验）", "Native (experimental)")
        case .buttons: return tr("识别听写按钮（实验）", "Dictation buttons (beta)")
        case .inherit: return tr("跟随全局设置", "Use global setting")
        case .system: return tr("系统听写 · 手动发送", "macOS Dictation")
        case .disabled: return tr("停用", "Disabled")
        }
    }

    static func choices(for id: String?, systemOnly: Bool, saved: AppRule) -> [AppRule] {
        guard let id, Route.configurable(id) else { return [.inherit, .disabled] }
        var choices: [AppRule] = [.inherit, .system, .disabled]
        if NativeApp.presets.contains(where: { $0.rawValue == id }), !systemOnly || saved == .nativeButton {
            choices.append(.nativeButton)
        }
        if id != NativeApp.codex.rawValue {
            let option: AppRule = id == NativeApp.antigravity.rawValue ? .antigravity : .buttons
            if !systemOnly || saved == option { choices.append(option) }
        }
        return choices
    }
}

// Only built-in profiles can send shortcuts. A user-selected app gets
// an exact bundle match and the manual, control-only adapter.
struct NativeApp: Equatable {
    let rawValue: String
    let name: String
    let shortName: String
    private init(_ id: String, name: String, short: String) {
        self.rawValue = id
        self.name = name
        shortName = short
    }
    static let codex = NativeApp("com.openai.codex", name: "Codex", short: "Codex")
    static let antigravity = NativeApp("com.google.antigravity", name: "Antigravity", short: "AG")
    static let presets = [codex, antigravity]

    static func buttons(for id: String) -> NativeApp? {
        guard Route.configurable(id), !presets.contains(where: { $0.rawValue == id }) else { return nil }
        return NativeApp(id, name: id, short: tr("听写", "Voice"))
    }
    var route: Route { self == .codex ? .codex : .controls(self) }
    var canSubmit: Bool { self == .codex }
    var allowsControlM: Bool { self == .antigravity }
    func matches(_ bundle: String?, route: Route) -> Bool {
        bundle == rawValue && route == self.route
    }
}

enum VoiceControl: Equatable {
    case start, stop
    private static let starts: Set<String> = ["Start dictation", "Start voice input", "Start voice dictation",
        "开始听写", "开始语音输入", "開始聽寫", "開始語音輸入"]
    private static let stops: Set<String> = ["Stop dictation", "Stop voice input", "Stop voice dictation",
        "停止听写", "停止语音输入", "停止聽寫", "停止語音輸入"]

    // Only a shortcut advertised on the specific dictation control is trusted.
    // Control-M has terminal semantics. A generic mic, live call or mute is never eligible.
    struct Match: Equatable {
        let action: VoiceControl
        let shortcut: Bool
    }
    static func match(_ label: String, help: String = "") -> Match? {
        let shortcuts = ["Ctrl+M", "Control+M", "⌃M"]
        let name = label.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "Ctrl + M", with: "Ctrl+M")
            .replacingOccurrences(of: "Control + M", with: "Control+M")
        for (action, names) in [(VoiceControl.start, starts), (.stop, stops)] {
            if names.contains(name) {
                let key = help.replacingOccurrences(of: " ", with: "")
                return Match(action: action, shortcut: shortcuts.contains(key))
            }
            for key in shortcuts {
                for suffix in [" (" + key + ")", "（" + key + "）", " " + key] where name.hasSuffix(suffix) {
                    if names.contains(String(name.dropLast(suffix.count))) {
                        return Match(action: action, shortcut: true)
                    }
                }
            }
        }
        return nil
    }

    static func next(session: Bool, current: VoiceControl?, age: Double) -> VoiceControl? {
        if !session { return current == .start ? .start : nil }
        guard current == .stop, age >= 0.8, age < 300 else { return nil }
        return .stop
    }
}

struct ManualStopGate {
    enum Outcome { case waiting, stopped, unknown }
    private var idleAt: Double?
    mutating func sample(age: Double, sameFocus: Bool, control: VoiceControl?) -> Outcome {
        guard sameFocus, age >= 0, age < 5 else { return .unknown }
        guard control == .start else { idleAt = nil; return .waiting }
        guard let idleAt else { self.idleAt = age; return .waiting }
        return age - idleAt >= 0.25 ? .stopped : .waiting
    }
}

enum Route: Equatable {
    case codex, system, disabled, controls(NativeApp)
    static let antigravity = Route.controls(.antigravity)
    var native: NativeApp? {
        switch self {
        case .codex: return .codex
        case .controls(let app): return app
        case .system, .disabled: return nil
        }
    }

    static func configurable(_ id: String) -> Bool {
        !id.isEmpty && id == id.trimmingCharacters(in: .whitespacesAndNewlines) &&
            !id.contains("/") && !terminal(id) && id != "io.github.roanpy.MicRelay"
    }
    static func terminal(_ bundle: String?) -> Bool {
        ["com.apple.Terminal","com.googlecode.iterm2","com.mitchellh.ghostty","dev.warp.Warp-Stable"].contains(bundle ?? "")
    }

    static func select(_ bundle: String?, systemOnly: Bool, rule: AppRule = .inherit, scoped: Bool = false) -> Route {
        if rule == .nativeButton {
            guard let host = NativeApp.presets.first(where: { $0.rawValue == bundle }) else { return .disabled }
            return systemOnly ? .system : host.route
        }
        if rule == .buttons {
            guard let bundle, let app = NativeApp.buttons(for: bundle) else { return .disabled }
            return systemOnly ? .system : app.route
        }
        if scoped {
            guard let bundle, !bundle.isEmpty else { return .disabled }
            if rule == .inherit && bundle != NativeApp.codex.rawValue { return .disabled }
            if rule == .antigravity && bundle != NativeApp.antigravity.rawValue { return .disabled }
        }
        if rule == .disabled { return .disabled }
        if !systemOnly && rule == .antigravity && bundle == NativeApp.antigravity.rawValue { return .antigravity }
        return !systemOnly && rule != .system && bundle == NativeApp.codex.rawValue ? .codex : .system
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
        guard names.count == 3, ComposerAction(names[2]) != nil else { return false }
        return names.prefix(2) == ["取消听写", "停止听写"] ||
               names.prefix(2) == ["Cancel dictation", "Stop dictation"] ||
               names.prefix(2) == ["取消聽寫", "停止聽寫"]
    }

    static func allowed(enabled: Bool, sameFocus: Bool, age: Double, matches: Int) -> Bool {
        enabled && sameFocus && age >= 0.8 && age < 300 && matches == 1
    }
}

// Never press a Queue button to steer. Alternate submission is a distinct keyboard route.
// A local bookmark is data, never an arbitrary URL, command or prompt.
struct CodexBookmark: Equatable {
    let id: String
    private static let prefix = "codex://threads/"
    var url: URL { URL(string: Self.prefix + id)! }
    init?(_ value: String) {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let raw = text.hasPrefix(Self.prefix) ? String(text.dropFirst(Self.prefix.count)) : text
        guard raw.utf8.count == 36, let uuid = UUID(uuidString: raw),
              uuid.uuidString.lowercased() == raw.lowercased() else { return nil }
        id = uuid.uuidString.lowercased()
    }
}

enum BusyMode: Int, CaseIterable {
    case manual, queue, steer
    var title: String {
        switch self {
        case .manual: return tr("手动处理", "Manual")
        case .queue: return tr("排队", "Queue")
        case .steer: return tr("插队引导", "Steer")
        }
    }
}

enum ComposerAction: Equatable {
    case send, queue, steer
    init?(_ label: String) {
        switch label {
        case "发送", "发送消息", "Send", "Send message", "傳送", "傳送訊息": self = .send
        case "排队", "排隊", "Queue", "Queue message", "加入队列", "添加到队列": self = .queue
        case "插队", "引导", "引導", "Steer", "Steer message": self = .steer
        default: return nil
        }
    }

    static func unique(_ labels: [String]) -> Self? {
        let actions = labels.compactMap(Self.init)
        guard actions.count == 1, !labels.contains(where: ComposerPolicy.attachmentControl),
              labels.filter({ ["听写","Dictate","聽寫"].contains($0) }).count == 1,
              !labels.contains(where: { ["提交","Submit","取消听写","Cancel dictation","取消聽寫"].contains($0)
                  || ComposerPolicy.stopLabels.contains($0) || Submit.labels.contains($0) }) else { return nil }
        return actions[0]
    }

    // The visible action is retained independently of the requested outcome.
    func intent(_ mode: BusyMode) -> ComposerAction? {
        if self == .queue && mode == .steer { return .steer }
        return allowed(mode) ? self : nil
    }

    func allowed(_ mode: BusyMode) -> Bool {
        self == .send || (self == .queue && mode == .queue) || (self == .steer && mode == .steer)
    }
}

// Default to manual unless a single structural newline was positively identified.
enum ManualReason: Equatable {
    case disabled, recovered, editor, unknownCount, blankLine, draft, controls, toolbar, noSession, interaction, editing, attachment
    var message: String {
        switch self {
        case .disabled: return tr("自动提交已关闭", "Auto-send off")
        case .recovered: return tr("已恢复焦点，请手动发送", "Refocused · Send manually")
        case .editor: return tr("输入框不可编辑", "Read-only editor")
        case .unknownCount: return tr("无法确认空输入框", "Empty state unknown")
        case .blankLine: return tr("空行或单字草稿", "Line or draft")
        case .draft: return tr("检测到已有草稿", "Existing draft")
        case .controls: return tr("输入框按钮冲突", "Conflicting controls")
        case .toolbar: return tr("未识别听写发送键", "No dictation send")
        case .attachment: return tr("可能有附件", "Possible attachment")
        case .editing: return tr("检测到按键", "Key input")
        case .interaction: return tr("期间有点击", "Click detected")
        case .noSession: return tr("未跟踪本次录音", "Untracked session")
        }
    }
}

enum ComposerPolicy {
    // A recognizable stop control is enough to stop, never enough to send.
    static let stopLabels: Set<String> = ["Stop dictation", "停止听写", "停止聽寫"]
    static func recording(strict: Bool, stop: Bool, start: Bool, armed: Bool) -> PanelState? {
        guard !start, strict || stop else { return nil }
        return .recording(strict && armed)
    }

    static func attachmentControl(_ label: String) -> Bool {
        ["移除附件", "删除附件", "移除文件", "移除图片", "移除圖片", "移除檔案", "Remove attachment",
         "Remove file", "Remove image", "Delete attachment"].contains { label.hasPrefix($0) }
    }

    static func canArm(count: Int?, controls: [String]) -> Bool {
        manualReason(count: count, controls: controls) == nil
    }

    static func manualReason(count: Int?, controls: [String], newline: Bool = false) -> ManualReason? {
        guard let count, count >= 0 else { return .unknownCount }
        guard count == 0 || (count == 1 && newline) else { return count == 1 ? .blankLine : .draft }
        if controls.contains(where: attachmentControl) { return .attachment }
        // Idle Codex may expose Dictate alone, a voice shortcut or a
        // disabled Send. A translated voice shortcut is not evidence of text.
        guard controls.filter({ ["听写","Dictate","聽寫"].contains($0) }).count == 1,
              !controls.contains(where: { ComposerAction($0) != nil || Submit.labels.contains($0)
                  || stopLabels.contains($0) || ["提交","Submit","取消听写","Cancel dictation","取消聽寫"].contains($0) })
        else { return .controls }
        return nil
    }

    // The dispatch target may become focused asynchronously in Electron.
    static func waitForFocus(_ probe: () -> Bool?, pause: () -> Void) -> Bool {
        for attempt in 0...8 {
            guard let focused = probe() else { return false }
            if focused { return true }
            if attempt < 8 { pause() }
        }
        return false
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

// ESC is a stop request, never evidence of a successful stop.
struct StopGate {
    enum Outcome: Equatable { case wait, manual, cancel, send }
    let submit: Bool
    private var stableCount: Int?
    private var since: Double = 0
    private var finished = false

    init(submit: Bool) { self.submit = submit }

    static func singleNewline(enabled: Bool, count: Int?, read: () -> String?) -> Bool {
        guard enabled, count == 1, let unit = read() else { return false }
        return unit == "\n" || unit == "\r"
    }

    static func validRow(_ labels: [String], mode: BusyMode = .manual) -> Bool {
        ComposerAction.unique(labels)?.allowed(mode) == true
    }

    mutating func sample(elapsed: Double, unchanged: Bool, stopped: Bool, count: Int?, sendReady: Bool) -> Outcome {
        guard !finished, unchanged, elapsed >= 0, elapsed < 5 else {
            finished = true
            return .cancel
        }
        guard stopped else {
            if stableCount != nil { finished = true; return .cancel }
            return .wait
        }
        guard submit else { finished = true; return .manual }
        guard let count, count > 1, sendReady else {
            stableCount = nil
            return .wait
        }
        if stableCount != count {
            stableCount = count
            since = elapsed
            return .wait
        }
        guard elapsed - since >= 0.45 else { return .wait }
        finished = true
        return .send
    }
}

enum MenuGesture {
    case menu, toggle, test

    static func resolve(option: Bool, shift: Bool, other: Bool) -> MenuGesture {
        guard !other, option != shift else { return .menu }
        return option ? .toggle : .test
    }
}

enum StopPhase: CaseIterable {
    case stopping, checking, manual, returned, queued, steered, uncertain
    case sendRequested, queueRequested, steerRequested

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
    var title: String {
        switch self {
        case .stopping: return tr("正在停止", "Stopping")
        case .checking: return tr("正在核对", "Checking")
        case .manual: return tr("听写已停止", "Stopped")
        case .returned: return tr("已按回车", "Return sent")
        case .sendRequested: return tr("已请求发送", "Send requested")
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
        case .sendRequested, .steerRequested, .uncertain: return tr("请核对对话，勿重复", "Check chat first")
        case .queueRequested: return tr("请核对队列，勿重复", "Check queue first")
        default: return tr("输入框已恢复", "Editor restored")
        }
    }
    var symbol: String {
        switch self {
        case .stopping, .checking: return "hourglass"
        case .manual: return "pencil"
        case .returned, .sendRequested: return "return"
        case .queued, .queueRequested: return "clock"
        case .steered, .steerRequested: return "arrow.turn.up.right"
        case .uncertain: return "xmark"
        }
    }
}

enum PanelState: Equatable {
    case off, waiting, blocked, testing(Int), ready, recording(Bool), requested, check, unconfirmed, excluded

    var display: (title: String, hint: String, icon: String) {
        switch self {
        case .excluded: return (tr("此应用停用", "App excluded"), tr("点按修改应用设置", "Edit app setting"), "hand.raised.fill")
        case .off: return (tr("快捷听写", "Dictation"), tr("点按切换听写", "Toggle dictation"), "power")
        case .waiting: return (tr("无接收器", "No receiver"), tr("点按结束测试", "End test"), "arrow.clockwise")
        case .blocked: return (tr("需要检查", "Check access"), tr("点按授权或重试", "Click to grant or retry"), "lock.open")
        case .testing(let count): return (tr("按键测试 · \(count)", "Test · \(count)"), tr("点按结束测试", "Click to end test"), "checkmark")
        case .ready: return (tr("DJI 已连接", "DJI connected"), tr("点按切换听写", "Toggle dictation"), "mic.fill")
        case .recording(true): return (tr("听写中", "Dictating"), tr("点按结束并尝试提交", "Finish and submit"), "paperplane.fill")
        case .recording(false): return (tr("听写中", "Dictating"), tr("点按结束，手动发送", "Finish without sending"), "stop.fill")
        case .requested: return (tr("请求已发出", "Requested"), tr("请查看当前应用", "Check the active app"), "mic.fill")
        case .unconfirmed: return (tr("未确认听写", "Unconfirmed"), tr("请检查原应用", "Check original app"), "xmark")
        case .check: return (tr("请核对", "Review"), tr("关闭提示", "Dismiss"), "xmark")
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
    // macOS may store a complementary unsigned mask larger than Int.max
    // after the modifier. Only the first mask identifies the gesture.
    static func parameters(_ value: [String: Any]?) -> [Int]? {
        if value?["type"] as? String == "modifier" {
            guard let first = (value?["parameters"] as? [NSNumber])?.first as? Int,
                  first > 0 else { return nil }
            return [first]
        }
        return value?["parameters"] as? [Int]
    }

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

enum CodexStart: Equatable {
    case shortcut, button, reject

    static func choose(defaultBinding: Bool, enabled: Bool, sameFocus: Bool, stopping: Bool) -> Self {
        guard enabled, sameFocus, !stopping else { return .reject }
        return defaultBinding ? .shortcut : .button
    }
}

enum CodexBinding {
    static var usesDefault: Bool { checkFile(unchanged) }
    static var returnAvailable: Bool { checkFile(hasPlainReturn) }

    static func hasPlainReturn(_ data: Data) -> Bool {
        guard let rows = try? JSONSerialization.jsonObject(with:data) as? [[String:Any]] else { return false }
        for row in rows {
            guard let cmd = row["command"] as? String, let key = row["key"] as? String else { return false }
            let value = key.lowercased().trimmingCharacters(in:.whitespacesAndNewlines)
            if cmd == "composer.submit" || ["return","enter","↩","⏎"].contains(value) { return false }
        }
        return true
    }

    private static var home: URL {
        ProcessInfo.processInfo.environment["CODEX_HOME"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
    }

    // Only the verified desktop Enter/Queue combination uses Command-Return.
    // Don't infer defaults from missing fields or from extension documentation.
    static let verifiedSteerVersions: Set<String> = ["26.1218.51550"]

    enum SteerCheck {
        case verified, version, settings, binding, identity
        var message: String {
            switch self {
            case .verified: return ""
            case .version: return tr("版本未验证，未插队", "Unverified version")
            case .settings: return tr("检查回车与排队设置", "Check Enter & Queue")
            case .binding: return tr("插队键未核实，未发送", "Check steer binding")
            case .identity: return tr("目标未核实，未发送", "Check target app")
            }
        }
    }

    static func supportsAlternate(version: String?, settings: String) -> Bool {
        guard let version, verifiedSteerVersions.contains(version), !settings.contains(String(repeating: "\"", count: 3)),
              !settings.contains(String(repeating: "'", count: 3)) else { return false }
        var desktop = false, seen = false
        var required = ["composerEnterBehavior": #""enter""#, "followUpQueueMode": #""queue""#]
        for raw in settings.split(whereSeparator: { $0.isNewline }) {
            let line = raw.prefix(while: { $0 != "#" }).trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("[") {
                desktop = line == "[desktop]"
                if desktop && seen { return false }
                seen = seen || desktop
            } else if desktop {
                let pair = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                guard let field = pair.first, ["composerEnterBehavior","followUpQueueMode"].contains(field) else { continue }
                guard pair.count == 2, required.removeValue(forKey: field) == pair[1] else { return false }
            }
        }
        return required.isEmpty
    }

    static func hasAlternateReturn(_ data: Data) -> Bool {
        guard let rows = try? JSONSerialization.jsonObject(with: data) as? [[String:Any]] else { return false }
        for row in rows {
            guard let command = row["command"] as? String, let key = row["key"] as? String,
                  !key.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return false }
            let name = command.lowercased(), binding = key.lowercased()
            if ["submit","steer","queue","followup"].contains(where: name.contains) ||
               ["return","enter","↩","⏎","⌤"].contains(where: binding.contains) { return false }
        }
        return true
    }

    // Check identity and version before inspecting either local config file.
    // An unavailable result never authorizes an alternative key or a retry.
    static func steerCheck(version: String?, binding: () -> Bool = { checkFile(hasAlternateReturn) },
                           settings: () -> String? = {
                               try? String(contentsOf: home.appendingPathComponent("config.toml"), encoding: .utf8)
                           }) -> SteerCheck {
        guard let version, verifiedSteerVersions.contains(version) else { return .version }
        guard binding() else { return .binding }
        guard let value = settings(), supportsAlternate(version: version, settings: value) else { return .settings }
        return .verified
    }

    private static func checkFile(_ check: (Data) -> Bool) -> Bool {
        let url = home.appendingPathComponent("keybindings.json")
        do {
            return check(try Data(contentsOf: url))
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
            if cmd.lowercased().contains("dictat") || (compact.contains("⇧") && compact.contains("d")) || (parts.contains("d") && parts.contains("shift")) { return false }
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

// Aggregate HID counters only. Never inspect which key, text or pasteboard.
struct InputCounts: Equatable {
    let keys: UInt32
    let clicks: UInt32

    func interference(at end: Self, completing trigger: Trigger? = nil) -> ManualReason? {
        // Carbon dispatches a registered shortcut on its physical key-down.
        // Fn is a flags change. A DJI consumer report is not a typed key.
        let expectedKeys: UInt32 = trigger == .shortcut ? 1 : 0
        guard end.keys &- keys == expectedKeys else { return .editing }
        let touches = end.clicks &- clicks
        guard touches == 0 || (trigger == .panel && touches == 1) else { return .interaction }
        return nil
    }
}

enum ComposerWindow {
    static func allows(role: String?, subrole: String?, modal: Bool?, hasSheet: Bool) -> Bool {
        guard role == "AXWindow", modal != true, !hasSheet else { return false }
        return subrole == nil || subrole == "AXStandardWindow"
    }
}

// UI restoration can never establish server delivery. Require consecutive
// empty observations before reporting even a local editor reset.
struct RestoreGate {
    enum Outcome: Equatable { case waiting, restored, uncertain }
    private var firstEmpty: Double?
    mutating func sample(age: Double, intact: Bool, empty: Bool) -> Outcome {
        guard intact, age >= 0, age < 3 else { return .uncertain }
        guard empty else { firstEmpty = nil; return .waiting }
        guard let firstEmpty else { firstEmpty = age; return .waiting }
        return age - firstEmpty >= 0.25 ? .restored : .waiting
    }
}

enum SessionGuard {
    static func valid(age: Double, confirmed: Bool, sameFocus: Bool, sameRoute: Bool) -> Bool {
        sameFocus && sameRoute && age >= 0 && age < (confirmed ? 300 : 3)
    }
}

// Timing is only consulted after StopGate has independently authorized a submission.
enum Delivery: String, CaseIterable {
    case confirm, five, ten, immediate
    var title: String {
        switch self {
        case .immediate: return tr("核对后立即", "After checks")
        case .confirm: return tr("再按一次确认", "Press again to send")
        case .five: return tr("倒计时 5 秒", "5-second countdown")
        case .ten: return tr("倒计时 10 秒", "10-second countdown")
        }
    }
    var seconds: Double {
        switch self { case .five: return 5; case .ten: return 10; case .confirm: return 20; case .immediate: return 0 }
    }
}

struct ReviewGate {
    let delivery: Delivery
    let count: Int
    let action: ComposerAction
    let deadline: Double
    private var last: Double
    private var acceptedAt: Double?
    private var finished = false

    init(delivery: Delivery, count: Int, action: ComposerAction, now: Double) {
        self.delivery = delivery
        self.count = count
        self.action = action
        deadline = now + delivery.seconds
        last = now
    }
    mutating func confirm(at now: Double) -> Bool {
        guard delivery == .confirm, acceptedAt == nil, !finished, fresh(now) else { return false }
        acceptedAt = now
        return true
    }
    func fresh(_ now: Double) -> Bool {
        now >= last && now - last < 0.9 && now < deadline + (delivery == .confirm ? 0 : 0.9)
    }
    mutating func sample(now: Double, count: Int?, action: ComposerAction?, sameButton: Bool,
                         modifiersClear: Bool) -> StopGate.Outcome {
        guard !finished, delivery != .immediate, fresh(now), sameButton, self.count > 1,
              self.count == count, self.action == action else { finished = true; return .cancel }
        last = now
        if delivery == .confirm {
            guard let acceptedAt else { return .wait }
            guard now >= acceptedAt, now - acceptedAt < 1 else { finished = true; return .cancel }
            guard modifiersClear else { return .wait }
        } else if now < deadline { return .wait }
        finished = true
        return modifiersClear ? .send : .cancel
    }
    func display(now: Double, source: Trigger?) -> (title: String, hint: String, icon: String) {
        let seconds = Int(max(0, ceil(deadline - now)))
        let verb = action == .send ? tr("发送", "Send") : action == .queue ? BusyMode.queue.title : BusyMode.steer.title
        if delivery == .confirm {
            let trigger = source == .fn ? tr("双击 Fn", "Double Fn") : source == .receiver ? tr("短按 DJI", "Tap DJI") :
                          source == .panel ? tr("点按", "Click") : tr("再按快捷键", "Hotkey")
            return ("\(verb) · \(seconds)s", tr("\(trigger)确认提交", "\(trigger) to confirm"), source == .panel ? "paperplane.fill" : "xmark")
        }
        return (tr("\(seconds) 秒后\(verb)", "\(verb) in \(seconds)s"), tr("再按取消 · 保留文字", "Press again to cancel"), "xmark")
    }
}

// Resolve a requested app independently of any particular host's voice controls.
enum TargetDecision: Equatable {
    case current, activate, launch, selectWindow, unavailable
    static func resolve(fixed: String?, front: String?, enabled: Bool, running: Int,
                        pinned: Bool, pinValid: Bool, session: Bool) -> Self {
        guard enabled else { return .unavailable }
        guard let fixed else { return .current }
        guard Route.configurable(fixed), !pinned || pinValid else { return .unavailable }
        if fixed == front { return .current }
        guard !session else { return .unavailable }
        if running == 0 { return pinned ? .unavailable : .launch }
        return running == 1 || pinned ? .activate : .selectWindow
    }
}

// A new host command is user-invoked from the menu, never a fallback for a
// missing window or a failed dictation request.
enum ConversationCommand {
    static let names: Set<String> = [
        "New Chat", "New chat", "New Thread", "New thread", "New Conversation", "New conversation",
        "新建对话", "新对话", "新建会话", "新建聊天", "新增對話", "新對話"
    ]
    static func index(_ commands: [String], enabled: [Bool]) -> Int? {
        let indices = commands.indices.filter { names.contains(commands[$0]) }
        guard commands.count == enabled.count, indices.count == 1, let index = indices.first,
              enabled[index] else { return nil }
        return index
    }
}

// A receiver preset describes an exact USB consumer profile. Imported app rules
// cannot add devices, broaden HID matching, or authorize keyboard interfaces.
struct ReceiverProfile: Equatable {
    let id: String
    let title: String
    let vendor: Int
    let product: Int
    let page: Int
    let collection: Int
    let usage: Int
    private init(id: String, title: String, vendor: Int, product: Int, page: Int, collection: Int, usage: Int) {
        self.id = id
        self.title = title
        self.vendor = vendor
        self.product = product
        self.page = page
        self.collection = collection
        self.usage = usage
    }
    static let mini = Self(id: "dji-4011", title: "DJI Mic Mini 2", vendor: 0x2ca3, product: 0x4011,
                           page: 0x0c, collection: 1, usage: 0xe9)
    static let experimental = Self(id: "dji-4008", title: tr("DJI 4008（实验）", "DJI 4008 (beta)"),
                                   vendor: 0x2ca3, product: 0x4008, page: 0x0c, collection: 1, usage: 0xe9)
    static let supported = [mini, experimental]
    static func configured(_ defaults: UserDefaults) -> Self? {
        guard let id = defaults.string(forKey: "receiverProfile") else {
            return defaults.bool(forKey: "legacy") ? experimental : mini
        }
        return supported.first { $0.id == id }
    }
}
