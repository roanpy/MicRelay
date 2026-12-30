import Foundation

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
              labels.filter(ComposerPolicy.dictateLabels.contains).count == 1,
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
    case unobservable, device, disabled, recovered, editor, unknownCount, blankLine, draft, controls, toolbar, noSession, menu, interaction, editing, attachment
    var message: String {
        switch self {
        case .unobservable: return tr("无法跟踪改动，请手动发送", "Cannot track edits · Send manually")
        case .device: return tr("设备已变", "Device changed")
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
        case .menu: return tr("已打开菜单", "Menu opened")
        case .interaction: return tr("期间有点击", "Click detected")
        case .noSession: return tr("未跟踪本次录音", "Untracked session")
        }
    }
}

enum ComposerPolicy {
    // A recognizable stop control is enough to stop, never enough to send.
    static let dictateLabels: Set<String> = ["听写", "Dictate", "聽寫"]
    static let stopLabels: Set<String> = ["Stop dictation", "停止听写", "停止聽寫"]
    static func recording(strict: Bool, stop: Bool, start: Bool, armed: Bool) -> PanelState? {
        guard !start, strict || stop else { return nil }
        return .recording(strict && armed)
    }

    private static let removalLabels = ["移除", "删除", "刪除"].flatMap { verb in
        ["附件", "文件", "档案", "檔案", "图片", "圖片", "图像", "圖像", "照片"].map { verb + $0 }
    } + ["remove ", "delete "].flatMap { verb in
        ["attachment", "file", "image", "photo"].map { verb + $0 }
    }

    static func attachmentControl(_ label: String) -> Bool {
        let name = label.lowercased().split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return removalLabels.contains { name.hasPrefix($0) }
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
        guard controls.filter(ComposerPolicy.dictateLabels.contains).count == 1,
              !controls.contains(where: { ComposerAction($0) != nil || Submit.labels.contains($0)
                  || stopLabels.contains($0) || ["提交","Submit","取消听写","Cancel dictation","取消聽寫"].contains($0) })
        else { return .controls }
        return nil
    }

    // The dispatch target may become focused asynchronously in Electron.
    @MainActor
    static func waitForFocus(_ probe: () -> Bool?,
                             pause: () async throws -> Void = { try await Task.sleep(nanoseconds: 20_000_000) }) async -> Bool {
        let deadline = ProcessInfo.processInfo.systemUptime + 0.4
        for attempt in 0...8 {
            guard !Task.isCancelled, ProcessInfo.processInfo.systemUptime < deadline,
                  let focused = probe(), ProcessInfo.processInfo.systemUptime < deadline else { return false }
            if focused { return !Task.isCancelled }
            if attempt < 8 {
                do { try await pause() } catch { return false }
            }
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
    private var lastSample: Double?
    private var stableRevision: UInt64 = 0
    // Losing readiness restarts the quiet period, never the recording lifecycle.
    private(set) var sawCandidate = false
    private var stableCount: Int?
    mutating func restartStability() { stableCount = nil }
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

    mutating func sample(elapsed: Double, unchanged: Bool, stopped: Bool, count: Int?, sendReady: Bool, revision: UInt64 = 0) -> Outcome {
        guard !finished, unchanged, elapsed >= 0, elapsed < 5 else {
            finished = true
            return .cancel
        }
        // Like ReviewGate, do not count a stalled run loop as observed stability.
        if let lastSample, sawCandidate, !(0..<0.9).contains(elapsed - lastSample) {
            finished = true
            return .cancel
        }
        lastSample = elapsed
        guard stopped else {
            if sawCandidate { finished = true; return .cancel }
            return .wait
        }
        guard submit else { finished = true; return .manual }
        guard let count, count > 1, sendReady else {
            stableCount = nil
            return .wait
        }
        sawCandidate = true
        if stableCount != count || stableRevision != revision {
            stableRevision = revision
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

enum PanelState: Equatable {
    case off, waiting, multiple, blocked, testing(Int), ready, recording(Bool), requested, check, unconfirmed, excluded

    var display: (title: String, hint: String, icon: String) {
        switch self {
        case .excluded: return (tr("此应用未启用", "Off for this app"), tr("点手掌设置听写", "Click for app options"), "hand.raised.fill")
        case .off: return (tr("快捷听写", "Dictation"), tr("点按切换听写", "Toggle dictation"), "power")
        case .multiple: return (tr("接收器过多", "Multiple receivers"), tr("只保留一个同型号设备", "Keep one connected"), "xmark")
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

    mutating func observe(fn: Bool, pressed: Bool, modified: Bool, time: Double, keys: UInt32,
                          receivedAt: Double? = nil) -> Bool {
        // Ignore queued gestures after a stall, and abort any partial pair.
        if let now = receivedAt, !(0..<1).contains(now - time) { self = FnPair(); return false }
        guard fn && !modified else { self = FnPair(); return false }
        if pressed {
            // A repeated down must not turn the tail of a hold into a new tap.
            guard down == nil else { self = FnPair(); return false }
            if count != keys { released = nil }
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

/// Last common decision for direct Queue/Steer and targeted key events.
/// No fallback path when a key pair could not be constructed.
struct SubmissionCheck {
    let visible: ComposerAction
    let intent: ComposerAction
    let count: Int
    let input: InputCounts

    func permits(action: ComposerAction, mode: BusyMode, sameControl: Bool, characters: Int?,
                 sameEditor: Bool, permitted: Bool, modifiersClear: Bool, current: InputCounts,
                 timely: Bool) -> Bool {
        permitted && timely && sameEditor && sameControl && modifiersClear &&
            visible == action && action.intent(mode) == intent &&
            count > 1 && characters == count && current == input
    }
}

enum ComposerWindow {
    static func allows(role: String?, subrole: String?, modal: Bool?, hasSheet: Bool) -> Bool {
        guard role == "AXWindow", modal != true, !hasSheet else { return false }
        return subrole == nil || subrole == "AXStandardWindow"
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

/// Match only an explicit macOS dictation command under Edit. A generic
/// microphone may start a call or send audio, so never infer a command from it.
enum SystemDictationCommand: Equatable {
    case start, stop

    static let editMenus: Set<String> = ["Edit", "编辑", "編輯"]

    init?(_ title: String) {
        var label = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if label.hasSuffix("…") { label.removeLast() }
        else if label.hasSuffix("...") { label.removeLast(3) }
        switch label.trimmingCharacters(in: .whitespaces) {
        case "Start Dictation", "开始听写", "開始聽寫": self = .start
        case "Stop Dictation", "停止听写", "停止聽寫": self = .stop
        default: return nil
        }
    }

    enum Selection: Equatable {
        case missing, blocked
        case item(Int, SystemDictationCommand)
    }
    static func select(titles: [String], startOnly: Bool) -> Selection {
        var selection = Selection.missing
        for (index, label) in titles.enumerated() {
            guard let action = SystemDictationCommand(label) else { continue }
            guard selection == .missing, !startOnly || action == .start else { return .blocked }
            selection = .item(index, action)
        }
        return selection
    }

    var message: String {
        self == .start ? tr("已请求听写 · 手动发送", "Start requested · Manual send")
            : tr("已请求停止 · 手动发送", "Stop requested · Manual send")
    }
}
