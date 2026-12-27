import AppKit

/// Manual and unconfigured routes share the same space as the native policy.
/// This view never changes preferences. Actions are delegated to Preferences.
@MainActor
final class ManualRuleCard {
    private typealias Grid = SettingsGrid
    let keyboard = NSButton()
    let useSystem = NSButton()
    private let categoryIcon = NSImageView()
    private let categoryTitle = NSTextField(labelWithString: "")
    private let advice = NSTextField(wrappingLabelWithString: "")
    private let manualTitle = NSTextField(labelWithString: "")
    private let manualHint = NSTextField(wrappingLabelWithString: "")
    private var elements: [NSView] {
        [manualTitle, manualHint, categoryIcon, categoryTitle, advice, useSystem, keyboard]
    }

    func install(in view: NSView, target: Preferences, owner: Controller) {
        manualTitle.frame = Grid.text(154, 19)
        manualTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        view.addSubview(manualTitle)
        manualHint.frame = Grid.text(100, 48)
        manualHint.font = .systemFont(ofSize: 12)
        manualHint.textColor = .secondaryLabelColor
        view.addSubview(manualHint)
        categoryIcon.frame = NSRect(x: Grid.inset, y: 150, width: 22, height: 22)
        categoryIcon.contentTintColor = Grid.accent
        categoryIcon.setAccessibilityElement(false)
        view.addSubview(categoryIcon)
        categoryTitle.frame = NSRect(x: Grid.trailing - 128, y: 153, width: 128, height: 19)
        categoryTitle.alignment = .right
        categoryTitle.textColor = Grid.accent
        categoryTitle.font = .systemFont(ofSize: 11.5, weight: .medium)
        view.addSubview(categoryTitle)
        advice.frame = NSRect(x: Grid.inset, y: 16, width: Grid.textWidth, height: 36)
        advice.font = .systemFont(ofSize: 12)
        advice.textColor = .secondaryLabelColor
        view.addSubview(advice)
        useSystem.bezelStyle = .rounded
        useSystem.title = tr("选用系统听写", "Use macOS Dictation")
        useSystem.target = target
        useSystem.action = #selector(Preferences.enableSystem)
        useSystem.frame = NSRect(x: Grid.column, y: 16, width: Grid.controlWidth, height: 32)
        view.addSubview(useSystem)

        keyboard.bezelStyle = .rounded
        keyboard.title = tr("键盘设置…", "Keyboard settings…")
        keyboard.toolTip = tr("在系统设置中检查听写开关与快捷键", "Check Dictation and its shortcut in System Settings")
        keyboard.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: nil)
        keyboard.imagePosition = .imageLeading
        keyboard.imageHugsTitle = true
        keyboard.target = owner
        keyboard.action = #selector(Controller.openKeyboardSettings)
        keyboard.frame = NSRect(x: Grid.inset, y: 16, width: Grid.column - Grid.inset - 12, height: 32)
        view.addSubview(keyboard)
    }

    func hide() { elements.forEach { $0.isHidden = true } }

    /// Returns the lower edge in the settings grid. The bookmark row stays
    /// available to the Codex button adapter without overlapping shortcuts.
    func render(_ profile: AppProfile, id: String?, name: String) -> CGFloat {
        let general = id != nil && !NativeApp.presets.contains { $0.rawValue == id }
        let category = AppSuggestion.find(id)?.category
        let offer = general && profile.route == .disabled
        let settings = offer || profile.route == .system
        useSystem.isHidden = !offer
        keyboard.isHidden = !settings
        let bottom: CGFloat = category == nil ? 44 : Grid.second.minY
        keyboard.frame = NSRect(x: offer ? Grid.inset : Grid.column, y: bottom + 12,
                                width: offer ? Grid.column - Grid.inset - 12 : Grid.controlWidth, height: 32)
        useSystem.frame.origin.y = bottom + 12
        useSystem.setAccessibilityLabel(useSystem.title + " · " + name)
        manualTitle.isHidden = false
        manualHint.isHidden = false
        manualTitle.frame = Grid.text(154, 19)
        manualTitle.stringValue = profile.finishLabel
        manualHint.stringValue = offer
            ? tr("仅为此应用选择听写方式。请先在“键盘”设置里打开听写，口述后手动发送。", "Choose dictation for this app only. Turn on Dictation in Keyboard settings first. Send manually.")
            : profile.manualHint
        categoryTitle.isHidden = category == nil
        categoryIcon.isHidden = category == nil
        advice.isHidden = category == nil
        if let category {
            categoryIcon.image = NSImage(systemSymbolName: category.icon, accessibilityDescription: nil)
            categoryTitle.stringValue = category.title
            advice.stringValue = category.advice
            advice.frame.origin.y = 59
            manualTitle.frame = NSRect(x: Grid.inset + 30, y: 154, width: Grid.textWidth - 166, height: 19)
        }
        if settings { return bottom }
        if profile.supportsBookmark || category != nil { return 48 }
        return 88
    }
}
