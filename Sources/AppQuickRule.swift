import AppKit

// A quick edit is scoped to the frontmost instance. Never convert an unknown
// rule, a pinned target or a terminal into a new dictation route.
struct AppQuickRule: Equatable {
    let id: String
    let pid: pid_t
    let saved: AppRule
    let enabled: Bool
    let next: AppRule

    init?(id: String, pid: pid_t, store: AppRuleStore, scoped: Bool, systemOnly: Bool) {
        guard let entries = store.entries, Route.configurable(id),
              (try? RuleFile([id: AppRule.system.rawValue])) != nil else { return nil }
        let rule = AppRuleStore.resolve(id, in: entries)
        guard entries[id] == nil || entries[id] as? String == rule.rawValue else { return nil }
        self.id = id
        self.pid = pid
        saved = rule
        enabled = Route.select(id, systemOnly: systemOnly, rule: rule, scoped: scoped) != .disabled
        next = enabled ? .disabled : .system
    }

    func title(_ name: String) -> String {
        enabled ? tr("在「\(name)」停用听写", "Disable dictation in \(name)")
                : tr("在「\(name)」启用系统听写", "Enable macOS Dictation in \(name)")
    }
}

extension Controller {
    func quickRule(for app: NSRunningApplication?) -> AppQuickRule? {
        guard allowsQuickActions, !switchingTarget, !trial, fixedID == nil, !needsLock,
              let app, app.processIdentifier != getpid(), app.isActive,
              app == NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier else { return nil }
        return AppQuickRule(id: id, pid: app.processIdentifier, store: ruleStore,
                            scoped: scoped, systemOnly: systemOnly)
    }

    func ruleItem(_ change: AppQuickRule, name: String, mute: Bool = false) -> NSMenuItem {
        let title = mute ? tr("停用并静默提示", "Disable and mute hover") : change.title(name)
        let item = NSMenuItem(title: title, action: #selector(applyQuickRule(_:)), keyEquivalent: "")
        item.image = NSImage(systemSymbolName: mute || change.enabled ? "hand.raised" : "mic", accessibilityDescription: nil)
        item.representedObject = change
        item.tag = mute ? 1 : 0
        item.target = self
        return item
    }

    @objc func applyQuickRule(_ item: NSMenuItem) {
        guard let requested = item.representedObject as? AppQuickRule,
              requested == quickRule(for: NSWorkspace.shared.frontmostApplication) else { return }
        if setRule(item.tag == 1 ? .disabled : requested.next, for: requested.id) != nil {
            showRuleSettings()
            return
        }
        preferences?.refresh()
    }

    @objc func showRuleSettings() {
        menuApp = NSWorkspace.shared.frontmostApplication
        settings()
        preferences?.editEffectiveRule()
    }
}
