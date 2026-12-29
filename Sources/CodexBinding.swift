import Foundation

enum CodexBinding {
    static var usesDefault: Bool { checkFile(unchanged) }
    // A missing keybindings file only establishes that there is no override.
    // Both the report and the last live gate require a positive desktop setting.
    private static func desktopSettings() -> String? {
        try? String(contentsOf: home.appendingPathComponent("config.toml"), encoding: .utf8)
    }

    static func plainCheck(binding: () -> Bool = { checkFile(hasPlainReturn) },
                           settings: () -> String? = desktopSettings) -> ReturnCheck {
        guard binding() else { return .binding }
        guard let text = settings(), matchesDesktop(text, requireQueue: false) else { return .settings }
        return .verified
    }

    static func hasPlainReturn(_ data: Data) -> Bool {
        guard let rows = try? JSONSerialization.jsonObject(with:data) as? [[String:Any]] else { return false }
        for row in rows {
            guard let cmd = row["command"] as? String, let key = row["key"] as? String else { return false }
            let value = key.lowercased().trimmingCharacters(in:.whitespacesAndNewlines)
            let command = cmd.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if command.isEmpty || command == "composer.submit" ||
                ["", "return", "enter", "↩", "⏎", "⌤"].contains(value) { return false }
        }
        return true
    }

    private static var home: URL {
        ProcessInfo.processInfo.environment["CODEX_HOME"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
    }

    // Only the verified desktop Enter/Queue combination uses Command-Return.
    // Don't infer defaults from missing fields or from extension documentation.
    static let verifiedSteerVersions: Set<String> = ["26.1218.51550", "26.1218.102019"]

    enum ReturnCheck {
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
        guard let version, verifiedSteerVersions.contains(version) else { return false }
        return matchesDesktop(settings, requireQueue: true)
    }

    // Recognize only explicit, single-line desktop options. Do not infer a
    // default from omitted fields or accept a second, ambiguous definition.
    private static func matchesDesktop(_ text: String, requireQueue: Bool) -> Bool {
        guard !text.contains(String(repeating: "\"", count: 3)),
              !text.contains(String(repeating: "'", count: 3)) else { return false }
        var desktop = false, seen = false
        var enter: String?, queue: String?
        for raw in text.split(whereSeparator: { $0.isNewline }) {
            let line = raw.prefix(while: { $0 != "#" }).trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line.hasPrefix("[") {
                desktop = line == "[desktop]"
                if desktop && seen { return false }
                seen = seen || desktop
                continue
            }
            let pair = line.split(separator: "=", maxSplits: 1,
                                  omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            guard let key = pair.first else { continue }
            if key.contains("composerEnterBehavior") || key.contains("followUpQueueMode") {
                guard desktop, pair.count == 2, !pair[1].isEmpty else { return false }
                switch key {
                case "composerEnterBehavior" where enter == nil: enter = pair[1]
                case "followUpQueueMode" where queue == nil: queue = pair[1]
                default: return false
                }
            }
        }
        return enter == #""enter""# && (!requireQueue || queue == #""queue""#)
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
                           settings: () -> String? = desktopSettings) -> ReturnCheck {
        guard let version, verifiedSteerVersions.contains(version) else { return .version }
        guard binding() else { return .binding }
        guard let value = settings(), supportsAlternate(version: version, settings: value) else { return .settings }
        return .verified
    }

    static func checkFile(_ check: (Data) -> Bool) -> Bool {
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
