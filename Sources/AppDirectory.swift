import AppKit

/// Presentation metadata only. An entry never registers a shortcut, selects
/// a native adapter, permits submission, launches an app or writes a rule.
struct AppSuggestion: Equatable {
    enum Category: CaseIterable {
        case assistant, writing, chat, browser, development
        var title: String {
            switch self {
            case .assistant: return tr("AI 助手", "AI assistants")
            case .writing: return tr("文档与笔记", "Writing and notes")
            case .chat: return tr("沟通与协作", "Messaging")
            case .browser: return tr("浏览器", "Browsers")
            case .development: return tr("开发工具", "Developer tools")
            }
        }
        var icon: String {
            switch self {
            case .assistant: return "sparkles"
            case .writing: return "doc.text"
            case .chat: return "bubble.left.and.bubble.right"
            case .browser: return "globe"
            case .development: return "chevron.left.forwardslash.chevron.right"
            }
        }
        var advice: String {
            switch self {
            case .assistant: return tr("在提示词输入框中听写，避开实时语音和通话。", "Dictate in the prompt field. Avoid live voice and calls.")
            case .writing: return tr("先在正文中放好光标，核对文字后再保存。", "Place the cursor in the document and review the text before saving.")
            case .chat: return tr("先确认收件人并点入文字框，不触发语音消息。", "Check the recipient and focus the text box. Avoid voice messages.")
            case .browser: return tr("规则对整个浏览器生效，无法限定网站或标签页。", "This rule applies to the entire browser, not a specific site or tab.")
            case .development: return tr("仅在编辑区或聊天框使用，避开内置终端。", "Use an editor or chat box. Avoid embedded terminals.")
            }
        }
    }
    let id: String
    let title: String
    let category: Category
    private init(_ id: String, _ title: String, _ category: Category) {
        self.id = id
        self.title = title
        self.category = category
    }

    static let all: [Self] = VoiceButtons.profiles.map { Self($0.key, $0.value.name, .assistant) }
        .sorted { $0.id < $1.id } + [
        .init("com.openai.chat", "ChatGPT", .assistant),
        .init("com.google.GeminiMacOS", "Gemini", .assistant),
        .init("com.microsoft.copilot-mac", "Copilot", .assistant),
        .init("com.anthropic.claudefordesktop", "Claude", .assistant),
        .init("ai.elementlabs.lmstudio", "LM Studio", .assistant),
        .init("com.workbuddy.workbuddy-ai", "WorkBuddy AI", .assistant),
        .init("com.apple.Notes", tr("备忘录", "Notes"), .writing),
        .init("com.apple.TextEdit", tr("文本编辑", "TextEdit"), .writing),
        .init("com.microsoft.Word", "Word", .writing),
        .init("com.kingsoft.wpsoffice.mac", "WPS Office", .writing),
        .init("md.obsidian", "Obsidian", .writing),
        .init("notion.id", "Notion", .writing),
        .init("com.tencent.xinWeChat", tr("微信", "WeChat"), .chat),
        .init("com.tencent.WeWorkMac", tr("企业微信", "WeCom"), .chat),
        .init("com.bytedance.macos.feishu", tr("飞书", "Lark"), .chat),
        .init("5ZSL2CJU2T.com.dingtalk.mac", tr("钉钉", "DingTalk"), .chat),
        .init("com.apple.mail", tr("邮件", "Mail"), .chat),
        .init("com.apple.MobileSMS", tr("信息", "Messages"), .chat),
        .init("com.microsoft.teams2", "Teams", .chat),
        .init("com.tinyspeck.slackmacgap", "Slack", .chat),
        .init("com.hnc.Discord", "Discord", .chat),
        .init("ru.keepcoder.Telegram", "Telegram", .chat),
        .init("com.tencent.qq", "QQ", .chat),
        .init("com.apple.Safari", "Safari", .browser),
        .init("com.google.Chrome", "Chrome", .browser),
        .init("com.microsoft.edgemac", "Edge", .browser),
        .init("org.mozilla.firefox", "Firefox", .browser),
        .init("com.microsoft.VSCode", "VS Code", .development),
        .init("com.todesktop.230313mzl4w4u92", "Cursor", .development),
        .init("ai.opencode.desktop", "OpenCode", .development)
    ]
    static func find(_ id: String?) -> Self? { all.first { $0.id == id } }

    static func displayName(_ id: String, fallback: String) -> String {
        if let preset = NativeApp.presets.first(where: { $0.rawValue == id }) { return preset.name }
        if id == "com.openai.chat", fallback.contains("Classic") { return "ChatGPT Classic" }
        return find(id)?.title ?? fallback
    }

    @MainActor static func installed() -> [Self] {
        all.filter { installedInfo($0.id) != nil }
    }

    @MainActor static func installedInfo(_ id: String) -> [String: Any]? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id),
              url.isFileURL, url.pathExtension == "app",
              let info = CFBundleCopyInfoDictionaryForURL(url as CFURL) as? [String: Any],
              info["CFBundleIdentifier"] as? String == id else { return nil }
        return info
    }
}

extension Preferences {
    // Resolve installed apps only after an explicit click. No launch-time
    // directory scan and no persistent inventory of installed applications.
    func suggestionMenu(_ entries: [AppSuggestion], owner: Controller) -> NSMenu {
        let menu = NSMenu()
        for category in AppSuggestion.Category.allCases {
            let items = entries.filter { $0.category == category }
            guard !items.isEmpty else { continue }
            let row = NSMenuItem(title: category.title, action: nil, keyEquivalent: "")
            row.image = NSImage(systemSymbolName: category.icon, accessibilityDescription: nil)
            let submenu = NSMenu(title: category.title)
            for entry in items {
                let option = submenu.addItem(withTitle: entry.title, action: #selector(Preferences.pickSuggested(_:)), keyEquivalent: "")
                option.representedObject = entry.id
                option.toolTip = entry.id
                option.target = self
                option.state = owner.route(for: entry.id) == .disabled ? .off : .on
            }
            row.submenu = submenu
            menu.addItem(row)
        }
        if !menu.items.isEmpty { menu.addItem(.separator()) }
        menu.addItem(withTitle: tr("浏览其他应用…", "Browse other apps…"), action: #selector(chooseApp), keyEquivalent: "").target = self
        return menu
    }
}
