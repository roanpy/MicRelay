import Foundation

enum AppRule: String, CaseIterable {
    // Keep the old Antigravity value readable without applying it to other apps.
    case inherit, system, disabled, antigravity, buttons, nativeButton, menuOnly
    var title: String {
        switch self {
        case .nativeButton: return tr("按钮启动 · 手动发送", "Button · Manual send")
        case .antigravity: return tr("原生听写（实验）", "Native (experimental)")
        case .buttons: return tr("识别听写按钮（实验）", "Dictation buttons (beta)")
        case .inherit: return tr("跟随全局设置", "Use global setting")
        case .system: return tr("系统听写 · 手动发送", "macOS Dictation")
        case .menuOnly: return tr("仅用编辑菜单", "Edit menu only")
        case .disabled: return tr("停用", "Disabled")
        }
    }

    static func choices(for id: String?, systemOnly: Bool, saved: AppRule) -> [AppRule] {
        guard let id, Route.configurable(id) else { return [.inherit, .disabled] }
        var choices: [AppRule] = [.inherit, .system, .disabled, .menuOnly]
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

// Bundled labels only. Imported rules select a mode, never arbitrary AX actions.
struct VoiceButtons: Decodable {
    let name: String
    let start, stop: Set<String>

    static let profiles: [String: Self] = {
        guard let url = Bundle.main.url(forResource: "VoiceButtons", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let entries = try? JSONDecoder().decode([String: VoiceButtons].self, from: data) else { return [:] }
        return entries.filter { id, entry in
            NativeApp.buttons(for: id) != nil && !entry.name.isEmpty &&
                !entry.start.isEmpty && !entry.stop.isEmpty && entry.start.isDisjoint(with: entry.stop) &&
                entry.start.union(entry.stop).allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }
    }()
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
    static func match(_ label: String, help: String = "", profile: VoiceButtons? = nil) -> Match? {
        if let profile {
            if profile.start.contains(label) { return Match(action: .start, shortcut: false) }
            if profile.stop.contains(label) { return Match(action: .stop, shortcut: false) }
            return nil
        }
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
        if rule == .menuOnly { return .system }
        if !systemOnly && rule == .antigravity && bundle == NativeApp.antigravity.rawValue { return .antigravity }
        return !systemOnly && rule != .system && bundle == NativeApp.codex.rawValue ? .codex : .system
    }
}
