import Foundation

/// Only explicit adapter selections are portable. Device grants, activation and
/// send policy always stay local. Decode and validate the entire file first.
struct RuleFile {
    enum Invalid: Error { case format, rule }
    static let limit = 65536
    let rules: [String: String]

    init(_ rules: [String: String]) throws {
        guard !rules.isEmpty, rules.count <= 100 else { throw Invalid.format }
        for (id, raw) in rules {
            guard id.utf8.count <= 200, Route.configurable(id),
                  id.range(of: #"^[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$"#, options: .regularExpression) != nil,
                  let rule = AppRule(rawValue: raw), rule != .inherit,
                  AppRule.choices(for: id, systemOnly: false, saved: .inherit).contains(rule)
            else { throw Invalid.rule }
        }
        self.rules = rules
    }
    init(data: Data) throws {
        guard data.count <= Self.limit,
              let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              Set(root.keys) == ["format", "rules"], root["format"] as? String == "MicRelay/1",
              let rules = root["rules"] as? [String: String] else { throw Invalid.format }
        try self.init(rules)
    }
    func data() throws -> Data {
        try JSONSerialization.data(withJSONObject: ["format": "MicRelay/1", "rules": rules],
                                   options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }
    func apply(to defaults: UserDefaults) {
        var updated = defaults.dictionary(forKey: "appRules") ?? [:]
        for (id, rule) in rules { updated[id] = rule }
        defaults.set(updated, forKey: "appRules")
    }
}
