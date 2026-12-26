import AppKit
import ServiceManagement

// All secondary controls stay on one page. Capture the originating app before
// the preferences window receives focus.
@MainActor
final class Preferences: NSPanel, NSWindowDelegate {
    private unowned let owner: Controller
    private let appID: String?
    let route = NSPopUpButton()
    let rule = NSPopUpButton()
    let submit = NSSwitch()
    let fn = NSSwitch()
    let automatic = NSSwitch()
    let login = NSSwitch()
    let receiver = NSPopUpButton()
    let help = NSButton()
    private let approve = NSButton()
    private let fnLabel = NSTextField(labelWithString: "")

    init(owner: Controller, app: NSRunningApplication?) {
        self.owner = owner
        let target = app?.processIdentifier == getpid() ? nil : app
        appID = target?.bundleIdentifier
        super.init(contentRect: NSRect(x: 0, y: 0, width: 426, height: 430),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = tr("MicRelay 设置", "MicRelay Settings")
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        delegate = self
        let view = contentView!
        func group(_ title: String, _ top: CGFloat, extra: CGFloat = 0) {
            let heading = NSTextField(labelWithString: title)
            heading.font = .systemFont(ofSize: 12, weight: .semibold)
            heading.textColor = .secondaryLabelColor
            heading.frame = NSRect(x: 24, y: top, width: 370, height: 18)
            view.addSubview(heading)
            let box = NSBox(frame: NSRect(x: 18, y: top - 133 - extra, width: 390, height: 126 + extra))
            box.boxType = .custom
            box.cornerRadius = 12
            box.borderWidth = 1
            box.borderColor = .separatorColor
            box.fillColor = .controlBackgroundColor
            view.addSubview(box)
        }
        func row(_ text: String, _ control: NSControl, _ y: CGFloat, _ action: Selector,
                 _ field: NSTextField? = nil) {
            let label = field ?? NSTextField(labelWithString: "")
            label.stringValue = text
            label.lineBreakMode = .byTruncatingTail
            label.frame = NSRect(x: 34, y: y - 9, width: control is NSSwitch ? 304 : 155, height: 19)
            label.toolTip = text
            view.addSubview(label)
            control.target = self
            control.action = action
            control.setAccessibilityLabel(text)
            control.sizeToFit()
            let w: CGFloat = control is NSSwitch ? control.frame.width : 194
            control.frame = NSRect(x: 393 - w, y: y - control.frame.height/2, width: w, height: control.frame.height)
            view.addSubview(control)
        }
        group(tr("听写", "Dictation"), 394)
        route.addItems(withTitles: [tr("自动选择", "Automatic"), tr("仅 macOS 听写", "macOS Dictation only")])
        row(tr("默认方式", "Default mode"), route, 366, #selector(changeRoute))
        rule.addItems(withTitles: AppRule.allCases.map(\.title))
        row(target?.localizedName ?? tr("当前应用", "Current app"), rule, 324, #selector(changeRule))
        rule.isEnabled = appID != nil
        rule.toolTip = tr("仅对打开设置时的应用生效。停用听写不会释放接收器。", "Applies to the app active when Settings opened. Disabling dictation keeps receiver control.")
        row(tr("Codex 再按提交", "Second tap submits in Codex"), submit, 282, #selector(changeSubmit))

        group(tr("通用", "General"), 236, extra: 42)
        row(tr("双击 Fn 控制听写", "Double Fn for dictation"), fn, 208, #selector(changeFn), fnLabel)
        row(tr("登录时启动", "Launch at login"), login, 166, #selector(changeLogin))
        approve.title = tr("前往批准…", "Approve…")
        approve.bezelStyle = .rounded
        approve.target = owner
        approve.action = #selector(Controller.approve)
        approve.frame = NSRect(x: 212, y: 150, width: 124, height: 32)
        view.addSubview(approve)
        row(tr("悬浮窗自动收放", "Auto-collapse and expand"), automatic, 124, #selector(changePanelMode))
        automatic.toolTip = tr("空闲 5 秒收起，悬停展开。关闭后用箭头固定大小。", "Collapse after 5s and expand on hover. Turn off to keep the selected size.")
        receiver.addItems(withTitles: ["DJI Mic Mini 2", tr("DJI 4008（实验）", "DJI 4008 (experimental)")])
        row(tr("接收器", "Receiver"), receiver, 82, #selector(changeReceiver))
        help.title = tr("帮助与版本更新…", "Help and updates…")
        help.bezelStyle = .inline
        help.target = owner
        help.action = #selector(Controller.help)
        help.sizeToFit()
        help.setFrameOrigin(NSPoint(x: 20, y: 20))
        view.addSubview(help)
        let done = NSButton(title: tr("完成", "Done"), target: self, action: #selector(finish))
        done.bezelStyle = .rounded
        done.keyEquivalent = "\r"
        done.frame = NSRect(x: 316, y: 11, width: 96, height: 34)
        view.addSubview(done)
        refresh()
    }

    func refresh() {
        route.selectItem(at: owner.systemOnly ? 1 : 0)
        rule.selectItem(at: AppRule.allCases.firstIndex(of: owner.rule(for: appID)) ?? 0)
        submit.state = owner.auto ? .on : .off
        submit.isEnabled = !owner.systemOnly && owner.rule(for: "com.openai.codex") == .inherit
        submit.toolTip = submit.isEnabled ? nil : tr("请先恢复 Codex 自动听写", "Restore automatic mode for Codex first")
        fn.state = owner.fnEnabled ? .on : .off
        fnLabel.stringValue = FnShortcut.binding == .free
            ? tr("双击 Fn 控制听写", "Double Fn for dictation")
            : tr("双击 Fn · 系统占用或不可用", "Double Fn · In use or unavailable")
        automatic.state = owner.defaults.bool(forKey: "manualPanel") ? .off : .on
        let status = SMAppService.mainApp.status
        login.state = status == .enabled ? .on : .off
        approve.isHidden = status != .requiresApproval
        receiver.selectItem(at: owner.defaults.bool(forKey: "legacy") ? 1 : 0)
    }

    @objc func changeRoute() {
        if route.indexOfSelectedItem == 0 { owner.useAuto() } else { owner.useSystem() }
        refresh()
    }
    @objc func changeRule() {
        guard let appID, AppRule.allCases.indices.contains(rule.indexOfSelectedItem) else { return }
        owner.setRule(AppRule.allCases[rule.indexOfSelectedItem], for: appID)
        refresh()
    }
    @objc func changeReceiver() {
        if (receiver.indexOfSelectedItem == 1) != owner.defaults.bool(forKey: "legacy") { owner.changeDevice() }
        refresh()
    }
    @objc func changeSubmit() { if submit.isEnabled { owner.submit() }; refresh() }
    @objc func changeFn() { owner.fnSettings(); refresh() }
    @objc func changePanelMode() {
        owner.defaults.set(automatic.state == .off, forKey: "manualPanel")
        owner.updatePanelMode()
    }
    @objc func changeLogin() { owner.login(); refresh() }
    @objc func finish() { close() }
    override func cancelOperation(_ sender: Any?) { close() }
    func windowDidBecomeKey(_ notification: Notification) { refresh() }
    func windowWillClose(_ notification: Notification) {
        if NSApp.modalWindow === self { NSApp.stopModal() }
    }
}
