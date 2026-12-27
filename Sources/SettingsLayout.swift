import AppKit

/// The sidebar uses real buttons so keyboard focus and VoiceOver work without
/// replacing the panel's first responder or intercepting shortcuts.
enum SettingsPage: Int, CaseIterable {
    case general, apps, actions, access
    var title: String {
        switch self {
        case .general: return tr("常用", "General")
        case .apps: return tr("应用规则", "App rules")
        case .actions: return tr("操作与设备", "Controls")
        case .access: return tr("权限与检查", "Access & keys")
        }
    }
    var detail: String {
        switch self {
        case .general: return tr("选择触发方式，调整悬浮窗的外观。", "Choose a trigger and adjust the floating control.")
        case .apps: return tr("按应用设置听写方式和快捷键。", "Choose how each app starts and finishes dictation.")
        case .actions: return tr("选择控制目标，测试麦克风按键。", "Choose a target and test the microphone button.")
        case .access: return tr("授权后返回这里检查，若未生效请重新打开应用。", "Return here after granting access. Relaunch if needed.")
        }
    }
    var symbol: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .apps: return "square.grid.2x2"
        case .actions: return "dot.radiowaves.left.and.right"
        case .access: return "checkmark.shield"
        }
    }
}

/// All pages use the same two card edges, text inset and control column.
/// Geometry is in AppKit points, measured from the bottom left of the page.
enum SettingsGrid {
    static let page = NSRect(x: 200, y: 56, width: 440, height: 424)
    static let window = NSRect(x: 0, y: 0, width: page.maxX + 24, height: page.maxY + 106)
    // Header actions share a trailing edge. Footer buttons use one size,
    // regardless of language or the page currently selected.
    static let headerAction = NSRect(x: page.maxX - 138, y: page.maxY + 54, width: 138, height: 32)
    static func footerAction(_ index: Int? = nil) -> NSRect {
        let width: CGFloat = 118
        let x = index.map { page.minX + CGFloat($0) * (width + 10) } ?? page.maxX - width
        return NSRect(x: x, y: 12, width: width, height: 32)
    }
    static let inset: CGFloat = 16
    static let trailing = page.width - inset
    static let controlWidth: CGFloat = 212
    static let column = trailing - controlWidth
    static let textWidth = trailing - inset
    static let first = NSRect(x: 0, y: 238, width: page.width, height: 156)
    static let second = NSRect(x: 0, y: 4, width: page.width, height: 190)
    static func heading(_ card: NSRect) -> CGFloat { card.maxY + 18 }
    static func text(_ y: CGFloat, _ height: CGFloat = 18) -> NSRect {
        NSRect(x: inset - 2, y: y, width: textWidth + 4, height: height)
    }
    static func finishCard(bottom: CGFloat) -> NSRect {
        NSRect(x: 0, y: bottom, width: page.width, height: second.maxY - bottom)
    }
    static var accent: NSColor {
        NSColor(name: nil) { appearance in
            MicMark.rgb(appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? 0x7ce7d4 : 0x00695e)
        }
    }
}

/// Subtle tonal glass card with a single hairline edge and delicate top sheen.
final class GlassCard: NSBox {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        boxType = .custom
        borderWidth = 0
        fillColor = .clear
        titlePosition = .noTitle
    }
    required init?(coder: NSCoder) { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let solid = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        let highContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let card = NSBezierPath(roundedRect: rect, xRadius: 14, yRadius: 14)

        let fill: NSColor
        if solid {
            fill = MicMark.rgb(dark ? 0x22282b : 0xf2f5f7)
        } else if dark {
            fill = NSColor.white.withAlphaComponent(0.052)
        } else {
            fill = NSColor(srgbRed: 0.955, green: 0.972, blue: 0.976, alpha: 0.92)
        }
        fill.setFill()
        card.fill()

        // Delicate top inner specular sheen along the flat upper edge.
        if !highContrast {
            let sheen = NSBezierPath()
            sheen.move(to: NSPoint(x: rect.minX + 13, y: rect.maxY - 0.8))
            sheen.line(to: NSPoint(x: rect.maxX - 13, y: rect.maxY - 0.8))
            sheen.lineWidth = 0.6
            NSColor.white.withAlphaComponent(dark ? 0.14 : 0.92).setStroke()
            sheen.stroke()
        }

        let borderAlpha: CGFloat = highContrast ? (dark ? 0.36 : 0.30) : (dark ? 0.11 : 0.085)
        let borderColor = dark ? NSColor.white.withAlphaComponent(borderAlpha)
                               : NSColor.black.withAlphaComponent(borderAlpha)
        borderColor.setStroke()
        card.lineWidth = 0.55
        card.stroke()
    }
}

final class SettingsSidebar: NSView {
    let icon = NSImageView()
    let updates = NSButton()
    let help = NSButton()
    private let brand = NSTextField(labelWithString: "MicRelay")
    private let subtitle: NSTextField
    private let quit = NSButton()
    private(set) var buttons = [NSButton]()
    var onSelect: ((SettingsPage) -> Void)?
    var selection = SettingsPage.general {
        didSet {
            for button in buttons { button.state = button.tag == selection.rawValue ? .on : .off; button.needsDisplay = true }
        }
    }

    init(owner: Controller, height: CGFloat) {
        #if SMOKE_TEST
        let info = NSDictionary(contentsOfFile: "Info.plist") as? [String:Any]
        #else
        let info = Bundle.main.infoDictionary
        #endif
        let version = info?["CFBundleShortVersionString"] as? String
        let build = info?["CFBundleVersion"] as? String
        subtitle = NSTextField(labelWithString: version.map { $0 + "  ·  Beta " + (build ?? "") } ?? tr("语音控制", "Voice control"))
        super.init(frame: NSRect(x: 0, y: 0, width: 170, height: height))
        icon.imageScaling = .scaleProportionallyUpOrDown
        addSubview(icon)
        brand.font = .systemFont(ofSize: 16, weight: .semibold)
        addSubview(brand)
        subtitle.font = .systemFont(ofSize: 11, weight: .medium)
        subtitle.textColor = .secondaryLabelColor
        addSubview(subtitle)
        for page in SettingsPage.allCases {
            let button = SidebarItem()
            button.setButtonType(.pushOnPushOff)
            button.isBordered = false
            button.alignment = .left
            button.title = page.title
            button.font = .systemFont(ofSize: 13, weight: .medium)
            button.image = NSImage(systemSymbolName: page.symbol, accessibilityDescription: nil)
            button.symbolConfiguration = .init(pointSize: 14, weight: .medium)
            button.imagePosition = .imageLeading
            button.tag = page.rawValue
            button.setAccessibilityLabel(page.title)
            button.target = self
            button.action = #selector(choose(_:))
            button.state = page == selection ? .on : .off
            buttons.append(button)
            addSubview(button)
        }
        for (button, title, symbol, action) in [
            (updates, tr("检查更新", "Check for updates"), "arrow.down.circle", #selector(Preferences.checkUpdates)),
            (help, tr("使用帮助", "Help"), "questionmark.circle", #selector(Controller.help)),
            (quit, tr("退出 MicRelay", "Quit MicRelay"), "power", #selector(Controller.quit))
        ] {
            button.title = "  " + title
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            button.imagePosition = .imageLeading
            button.contentTintColor = .secondaryLabelColor
            button.font = .systemFont(ofSize: 12, weight: .medium)
            button.alignment = .left
            button.isBordered = false
            button.target = owner
            button.action = action
            button.setAccessibilityLabel(title)
            addSubview(button)
        }
        refreshIcon()
        layout()
    }
    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        let h = bounds.height
        icon.frame = NSRect(x: 16, y: h - 78, width: 40, height: 40)
        brand.frame = NSRect(x: 64, y: h - 58, width: 100, height: 22)
        subtitle.frame = NSRect(x: 64, y: h - 75, width: 100, height: 17)
        for button in buttons {
            button.frame = NSRect(x: 12, y: h - 145 - CGFloat(button.tag) * 42, width: 146, height: 36)
        }
        updates.frame = NSRect(x: 20, y: 84, width: 142, height: 28)
        help.frame = NSRect(x: 20, y: 50, width: 142, height: 28)
        quit.frame = NSRect(x: 20, y: 16, width: 142, height: 28)
    }

    private func refreshIcon() {
        icon.image = MicMark.appIcon
        icon.imageScaling = .scaleProportionallyUpOrDown
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshIcon()
        needsDisplay = true
    }

    @objc private func choose(_ sender: NSButton) {
        guard let page = SettingsPage(rawValue: sender.tag) else { return }
        onSelect?(page)
    }
    private var usesGlass = false
    func install(in root: NSView) {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView(frame: frame.insetBy(dx: 0, dy: 6).offsetBy(dx: 6, dy: 0))
            glass.cornerRadius = 20
            glass.style = .regular
            usesGlass = true
            frame = NSRect(origin: .zero, size: glass.bounds.size)
            glass.contentView = self
            root.addSubview(glass)
            layout()
            return
        }
        #endif
        let vibrancy = NSVisualEffectView(frame: frame)
        vibrancy.material = .sidebar
        vibrancy.blendingMode = .withinWindow
        vibrancy.state = .followsWindowActiveState
        vibrancy.autoresizingMask = [.height]
        frame = NSRect(origin: .zero, size: vibrancy.bounds.size)
        vibrancy.addSubview(self)
        root.addSubview(vibrancy)
        layout()
    }
    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let solid = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        if usesGlass { NSBezierPath(roundedRect: bounds, xRadius: 20, yRadius: 20).addClip() }
        let native = usesGlass && !solid
        NSColor.windowBackgroundColor.withAlphaComponent(native ? 0.10 : (solid ? 1 : 0.72)).setFill()
        bounds.fill()
        NSGradient(starting: NSColor.systemTeal.withAlphaComponent(dark ? 0.085 : 0.075),
                   ending: NSColor.systemBlue.withAlphaComponent(dark ? 0.015 : 0.012))?.draw(in: bounds, angle: -84)
        if usesGlass && !solid {
            let rim = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.75, dy: 0.75), xRadius: 19.25, yRadius: 19.25)
            NSColor.white.withAlphaComponent(dark ? 0.14 : 0.78).setStroke()
            rim.lineWidth = 0.65
            rim.stroke()
            let outer = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.25, dy: 0.25), xRadius: 19.75, yRadius: 19.75)
            NSColor.black.withAlphaComponent(dark ? 0.24 : 0.09).setStroke()
            outer.lineWidth = 0.5
            outer.stroke()
        }
        NSColor.separatorColor.setFill()
        if !native { NSRect(x: bounds.maxX - 1, y: 0, width: 1, height: bounds.height).fill() }
        NSRect(x: 20, y: 124, width: 130, height: 0.5).fill()
    }
}

private final class SidebarItem: NSButton {
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 10, yRadius: 10).fill()
    }
    override func draw(_ dirtyRect: NSRect) {
        let selected = state == .on
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let accent = SettingsGrid.accent
        if selected || isHighlighted {
            let pill = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 10, yRadius: 10)
            let color = selected ? accent : NSColor.labelColor
            color.withAlphaComponent(isHighlighted ? 0.23 : 0.14).setFill()
            pill.fill()
            if selected {
                accent.withAlphaComponent(dark ? 0.24 : 0.22).setStroke()
                pill.lineWidth = 0.75
                pill.stroke()
            }
        }
        let color = selected ? accent : NSColor.labelColor
        let style = NSImage.SymbolConfiguration(pointSize: 14, weight: selected ? .semibold : .regular)
            .applying(.init(paletteColors: [color]))
        if let icon = image?.withSymbolConfiguration(style) {
            let rect = NSRect(x: 21 - icon.size.width / 2, y: bounds.midY - icon.size.height / 2,
                              width: icon.size.width, height: icon.size.height)
            icon.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        let text = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: selected ? .semibold : .regular), .foregroundColor: color])
        text.draw(at: NSPoint(x: 39, y: (bounds.height - text.size().height) / 2))
    }
}

/// A summary is navigation only. No segment arms a recording or submits text.
final class RuleOverview: NSStackView {
    let trigger = NSTextField(labelWithString: "")
    let targetButton = NSButton()
    let finishButton = NSButton()
    private var testing = false

    func indicateTest(_ value: Bool) {
        guard testing != value else { return }
        testing = value
        finishButton.imagePosition = value ? .imageLeading : .noImage
        finishButton.image = value ? NSImage(systemSymbolName: "pause.circle", accessibilityDescription: nil) : nil
        finishButton.contentTintColor = value ? Self.testAccent : nil
        needsDisplay = true
    }

    private static let testAccent = NSColor(name: nil) { appearance in
        MicMark.rgb(appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? 0xffda87 : 0x744300)
    }
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        orientation = .horizontal
        spacing = 6
        alignment = .centerY
        distribution = .fill
        edgeInsets = NSEdgeInsets(top: 4, left: 14, bottom: 4, right: 14)
        trigger.font = .systemFont(ofSize: 12, weight: .semibold)
        trigger.textColor = .labelColor
        trigger.lineBreakMode = .byTruncatingTail
        trigger.widthAnchor.constraint(lessThanOrEqualToConstant: 96).isActive = true
        addArrangedSubview(trigger)
        for button in [targetButton,finishButton] {
            let arrow = NSImageView(image: NSImage(systemSymbolName: "arrow.right", accessibilityDescription: nil)!)
            arrow.contentTintColor = SettingsGrid.accent
            arrow.symbolConfiguration = .init(pointSize: 10, weight: .medium)
            addArrangedSubview(arrow)
            button.bezelStyle = .rounded
            button.controlSize = .small
            button.font = .systemFont(ofSize: 11.5, weight: .medium)
            button.cell?.lineBreakMode = .byTruncatingTail
            button.widthAnchor.constraint(lessThanOrEqualToConstant: button === targetButton ? 114 : 178).isActive = true
            addArrangedSubview(button)
        }
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        addArrangedSubview(spacer)
    }
    required init?(coder: NSCoder) { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let solid = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        let highContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        let pill = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 10, yRadius: 10)
        let fill: NSColor
        if testing {
            fill = MicMark.rgb(dark ? 0x393126 : 0xfff4dc)
        } else {
            fill = solid ? MicMark.rgb(dark ? 0x20272a : 0xedf2f4)
                : (dark ? SettingsGrid.accent.withAlphaComponent(0.075) : MicMark.rgb(0xe0f3ef).withAlphaComponent(0.72))
        }
        fill.setFill()
        pill.fill()
        let strokeColor = dark ? NSColor.white.withAlphaComponent(highContrast ? 0.34 : 0.11)
                               : NSColor.black.withAlphaComponent(highContrast ? 0.28 : 0.085)
        strokeColor.setStroke()
        pill.lineWidth = 0.55
        pill.stroke()
    }
}
