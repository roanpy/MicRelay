import Foundation

/// Only explicit adapter selections are portable. Device grants, activation and
/// send policy always stay local. Decode and validate the entire file first.
struct RuleFile {
    enum Invalid: Error { case format, rule, tooMany, stale, duplicate }
    static let limit = 65536
    static let maxRules = 100
    let rules: [String: String]

    init(_ rules: [String: String]) throws {
        guard !rules.isEmpty, rules.count <= Self.maxRules else { throw Invalid.format }
        for (id, raw) in rules {
            guard id.utf8.count <= 200, Route.configurable(id),
                  id.range(of: #"^[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+\z"#, options: .regularExpression) != nil,
                  let rule = AppRule(rawValue: raw), rule != .inherit,
                  AppRule.choices(for: id, systemOnly: false, saved: .inherit).contains(rule)
            else { throw Invalid.rule }
        }
        self.rules = rules
    }
    init(data: Data) throws {
        guard data.count <= Self.limit,
              let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Invalid.format }
        switch root["format"] as? String {
        case "MicRelay/1":
            guard Set(root.keys) == ["format", "rules"], let rules = root["rules"] as? [String: String],
                  !rules.values.contains(AppRule.menuOnly.rawValue) else { throw Invalid.format }
            try self.init(rules)
        case "MicRelay/2":
            guard Set(root.keys) == ["format", "groups"],
                  let groups = root["groups"] as? [[String: Any]] else { throw Invalid.format }
            var expanded = [String: String]()
            for group in groups {
                guard Set(group.keys) == ["mode", "apps"], let mode = group["mode"] as? String,
                      let apps = group["apps"] as? [String], !apps.isEmpty else { throw Invalid.format }
                for id in apps {
                    guard expanded[id] == nil else { throw Invalid.duplicate }
                    guard expanded.count < Self.maxRules else { throw Invalid.tooMany }
                    expanded[id] = mode
                }
            }
            // All adapters and local restrictions are checked after expansion.
            try self.init(expanded)
        default: throw Invalid.format
        }
    }

    var requiresGroups: Bool { rules.values.contains(AppRule.menuOnly.rawValue) }

    func data(grouped: Bool = false) throws -> Data {
        let root: [String: Any]
        if grouped || requiresGroups {
            let byMode = Dictionary(grouping: rules, by: \.value)
            let groups: [[String: Any]] = byMode.keys.sorted().map {
                ["mode": $0, "apps": byMode[$0, default: []].map(\.key).sorted()]
            }
            root = ["format": "MicRelay/2", "groups": groups]
        } else {
            root = ["format": "MicRelay/1", "rules": rules]
        }
        return try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }
    struct Merge {
        let before: [String: String]
        let after: [String: String]
        let added: [String]
        let replaced: [String]

        func apply(to defaults: UserDefaults) throws {
            guard try RuleFile.current(defaults) == before else { throw Invalid.stale }
            if before != after { defaults.set(after, forKey: "appRules") }
        }
    }

    private static func current(_ defaults: UserDefaults) throws -> [String: String] {
        guard let stored = defaults.object(forKey: "appRules") else { return [:] }
        guard let current = stored as? [String: String] else { throw Invalid.rule }
        return current
    }

    func plan(in defaults: UserDefaults) throws -> Merge {
        let before = try Self.current(defaults)
        let after = before.merging(rules) { _, new in new }
        guard after.count <= Self.maxRules else { throw Invalid.tooMany }
        // Every successful import must still be exportable.
        _ = try RuleFile(after)
        let changed = rules.keys.filter { rules[$0] != before[$0] }.sorted()
        return Merge(before: before, after: after, added: changed.filter { before[$0] == nil },
                     replaced: changed.filter { before[$0] != nil })
    }
}

/// Resolve both settings and execution from the same local adapter, never from
/// the displayed app name or a capability claimed by an imported rule.
struct AppProfile {
    let rule: AppRule
    let route: Route
    let submission: LocalSubmission?
    let supportsBookmark: Bool

    init(id: String?, rule: AppRule, systemOnly: Bool, scoped: Bool, defaults: UserDefaults) {
        self.rule = rule
        if let id, Route.configurable(id),
           AppRule.choices(for: id, systemOnly: false, saved: .inherit).contains(rule) {
            route = Route.select(id, systemOnly: systemOnly, rule: rule, scoped: scoped)
        } else {
            route = .disabled
        }
        supportsBookmark = id == NativeApp.codex.rawValue && route == .codex
        if let adapter = route.native, adapter.rawValue == id, adapter.canSubmit, rule == .inherit {
            submission = LocalSubmission.forAdapter(adapter, defaults: defaults)
        } else {
            submission = nil
        }
    }

    var manualHint: String {
        if route == .system && rule == .menuOnly {
            return tr("只调用编辑菜单中的听写命令。找不到时不模拟 Fn，发送需手动确认。", "Use Dictation from Edit only. No Fn fallback. Review and send manually.")
        }
        switch route {
        case .disabled:
            return tr("此应用已停用。选择听写方式后，可单独设置触发键。", "This app is off. Choose a dictation mode to enable its shortcut.")
        case .system:
            return tr("在输入框中触发系统听写。用系统听写控件结束，检查文字后手动发送。", "Start macOS Dictation in a text field. Finish with the system controls, review the text and send manually.")
        case .codex:
            return tr("按钮模式用 Esc 停止，手动发送。选择默认原生听写可设置自动发送。", "Button mode stops with Esc. Send manually, or select default native dictation for auto-send.")
        case .controls(let app):
            return app.allowsControlM && rule != .nativeButton
                ? tr("使用原生听写（实验）。再次触发尝试停止，文字保留，手动发送。", "Native dictation (experimental). Trigger again to request stop. Review the text and send manually.")
                : tr("识别输入框旁的听写按钮。再次触发尝试停止，找不到唯一按钮时请手动操作。手动发送。", "Uses dictation buttons near the editor. Trigger again to stop. If the button is ambiguous, stop manually. Review and send yourself.")
        }
    }
}

/// A local, adapter-owned policy. Keep one source of truth for upgrades and
/// rollbacks. The old, unprefixed keys belong exclusively to native Codex.
struct LocalSubmission {
    private let defaults: UserDefaults
    static func codex(_ defaults: UserDefaults) -> Self { Self(defaults: defaults) }
    static func forAdapter(_ adapter: NativeApp, defaults: UserDefaults) -> Self? {
        adapter == .codex ? .codex(defaults) : nil
    }
    var enabled: Bool { defaults.bool(forKey: "submit") }
    var mode: BusyMode { BusyMode(rawValue: defaults.integer(forKey: "busyMode")) ?? .manual }
    var delivery: Delivery {
        if let value = defaults.string(forKey: "delivery") { return Delivery(rawValue: value) ?? .confirm }
        return enabled ? .immediate : .confirm
    }
    func setEnabled(_ value: Bool) {
        defaults.set(delivery.rawValue, forKey: "delivery")
        defaults.set(value, forKey: "submit")
    }
    func setTiming(_ value: Delivery) {
        guard enabled else { return }
        defaults.set(value.rawValue, forKey: "delivery")
    }
    func setBusy(_ value: BusyMode) {
        guard enabled else { return }
        defaults.set(value.rawValue, forKey: "busyMode")
    }
}

/// A summary of configured inputs, not a hardware, focus or permission probe.
struct TriggerSummary {
    let isEmpty: Bool
    let compact: String
    let detail: String

    init(fn: Bool, receiver: Bool, shortcut: String?, panel: Bool) {
        var labels: [String] = []
        if fn { labels.append(tr("双击 Fn", "Double Fn")) }
        if receiver { labels.append(tr("短按 DJI", "Tap DJI")) }
        if let shortcut { labels.append(shortcut) }
        if panel { labels.append(tr("悬浮窗", "Panel")) }
        isEmpty = labels.isEmpty
        let none = tr("未设触发", "No trigger")
        let hardwareCount = labels.count - (panel ? 1 : 0)
        if hardwareCount > 1 {
            compact = fn && receiver && shortcut == nil ? "Fn / DJI" :
                tr("\(hardwareCount) 种按键", "\(hardwareCount) triggers")
        } else { compact = labels.first ?? none }
        detail = labels.isEmpty ? none : labels.joined(separator: " · ")
    }
}

extension AppProfile {
    var finishLabel: String {
        if route == .system && rule == .menuOnly { return tr("仅菜单 · 手动发送", "Menu · Manual send") }
        switch route {
        case .disabled: return tr("此应用未启用", "Off for this app")
        case .system: return tr("系统听写 · 手动发送", "macOS · Manual send")
        case .controls, .codex: return tr("手动发送", "Manual send")
        }
    }

    func summary(trial: Bool) -> String {
        guard route != .disabled else { return finishLabel }
        guard !trial else { return tr("仅测试启停", "Start/stop test") }
        guard let policy = submission, policy.enabled else { return finishLabel }
        let busy = policy.mode == .steer ? tr("插队", "Steer") : policy.mode == .queue ? tr("排队", "Queue") : tr("手动", "Manual")
        let timing: String
        switch policy.delivery {
        case .immediate: timing = tr("自动发送", "Auto-send")
        case .confirm: timing = tr("再按确认", "Confirm")
        case .five: timing = tr("5 秒后", "5 sec")
        case .ten: timing = tr("10 秒后", "10 sec")
        }
        return timing + tr(" · 忙时", " · Busy ") + busy
    }
}
