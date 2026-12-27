import AppKit
import UniformTypeIdentifiers

extension Preferences {
    func fileError(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = tr("无法处理应用规则", "Cannot process app rules")
        switch error {
        case RuleFile.Invalid.tooMany:
            alert.informativeText = tr("应用规则最多 100 条。请先移除不用的规则。", "Limit of 100 app rules. Remove unused rules first.")
        case RuleFile.Invalid.duplicate:
            alert.informativeText = tr("应用标识重复。请确保每个应用只出现在一处。", "List each app ID only once across all groups.")
        case RuleFile.Invalid.stale:
            alert.informativeText = tr("本机规则已变化，请重新导入。", "Local rules changed. Review the import again.")
        default:
            alert.informativeText = tr("请检查文件权限、格式和应用标识。支持 MicRelay/1 和 /2，最多 100 条、64 KB。", "Check file access, format and bundle IDs. Use MicRelay/1 or /2 with up to 100 rules and 64 KB.")
        }
        alert.runModal()
    }

    @objc func importRules() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { throw RuleFile.Invalid.format }
            let file = try FileHandle(forReadingFrom: url)
            defer { try? file.close() }
            let profile = try RuleFile(data: file.read(upToCount: RuleFile.limit + 1) ?? Data())
            let merge = try profile.plan(in: owner.defaults)
            let alert = NSAlert()
            let added = merge.added.count, changed = merge.replaced.count
            if added + changed == 0 {
                alert.messageText = tr("应用规则已是最新", "App rules are up to date")
                alert.runModal()
                return
            }
            alert.messageText = tr("新增 \(added) 条，更新 \(changed) 条？", "Add \(added) rules and update \(changed)?")
            alert.informativeText = tr("同名规则会更新。不会导入触发键、固定目标或发送权限。", "Matching rules will be updated. Triggers, targets and send permissions stay local.")
            let preview = NSScrollView(frame: NSRect(x: 0, y: 0, width: 350, height: 115))
            let list = NSTextView(frame: preview.bounds)
            list.isEditable = false
            list.isVerticallyResizable = true
            list.string = (merge.added + merge.replaced).map { id in
                let previous = merge.before[id].flatMap(AppRule.init)?.title ?? tr("新增", "New")
                let next = merge.after[id].flatMap(AppRule.init)?.title ?? ""
                return id + "\n" + previous + "  →  " + next
            }.joined(separator: "\n\n")
            preview.hasVerticalScroller = true
            preview.documentView = list
            alert.accessoryView = preview
            alert.addButton(withTitle: tr("取消", "Cancel"))
            alert.addButton(withTitle: tr("合并", "Merge"))
            guard alert.runModal() == .alertSecondButtonReturn else { return }
            try merge.apply(to: owner.defaults)
            for id in profile.rules.keys.sorted() { insertApp(id, id: id) }
            owner.configure()
            refresh()
        } catch { fileError(error) }
    }
    @objc func exportRules() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "MicRelay-rules.json"
        panel.message = tr("文件包含应用标识与听写方式。分享前请检查。", "Includes bundle IDs and modes. Review before sharing.")
        do {
            let rules = try RuleFile(owner.defaults.dictionary(forKey: "appRules") as? [String: String] ?? [:])
            let groups = NSButton(checkboxWithTitle: tr("按听写方式分组（MicRelay/2）", "Group by mode (MicRelay/2)"), target: nil, action: nil)
            groups.state = rules.requiresGroups ? .on : .off
            groups.isEnabled = !rules.requiresGroups
            groups.sizeToFit()
            panel.accessoryView = groups
            guard panel.runModal() == .OK, let url = panel.url else { return }
            try rules.data(grouped: groups.state == .on).write(to: url, options: .atomic)
        } catch { fileError(error) }
    }
}
