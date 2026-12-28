import AppKit
import CoreAudio

/// A fresh device list on every open. Changing this sheet never switches audio.
@MainActor
final class PreferredMicPicker: NSView {
    let inputs = NSPopUpButton()
    let fallback = NSButton(checkboxWithTitle: tr("离线时改用内置麦克风", "Use built-in mic when unavailable"),
                            target: nil, action: nil)

    init(saved: PreferredMic?, devices: [MicInput], name: (AudioDeviceID) -> String?) {
        super.init(frame: NSRect(x: 0, y: 0, width: 300, height: 64))
        inputs.frame = NSRect(x: 0, y: 36, width: 300, height: 26)
        inputs.setAccessibilityLabel(tr("首选麦克风", "Preferred microphone"))
        inputs.toolTip = tr("Fn、快捷键和悬浮按钮使用的麦克风。单击开始听写时切换，结束后不切回。",
                            "Microphone for Fn, hotkeys and the floating control. Switched at dictation start and left selected.")
        inputs.setAccessibilityHelp(inputs.toolTip)
        inputs.addItem(withTitle: tr("内置麦克风（默认）", "Built-in microphone (default)"))
        let groups = Dictionary(grouping: devices, by: { $0.identity })
        let options = devices.compactMap { device -> (String, String)? in
            // The first item already represents the built-in microphone.
            guard device.kind != .builtIn, let key = device.identity, groups[key]?.count == 1,
                  let label = name(device.id), !label.isEmpty else { return nil }
            return (key, label)
        }.sorted { $0.1.localizedCaseInsensitiveCompare($1.1) == .orderedAscending }
        for (key, label) in options {
            let title = options.filter { $0.1 == label }.count > 1 ? label + " · " + key.prefix(6) : label
            let item = NSMenuItem(title: String(title), action: nil, keyEquivalent: "")
            item.representedObject = key
            inputs.menu?.addItem(item)
        }
        if let saved {
            if let item = inputs.itemArray.first(where: { $0.representedObject as? String == saved.identity }) {
                inputs.select(item)
            } else {
                let item = NSMenuItem(title: tr("已保存的设备（不可用）", "Saved device (unavailable)"), action: nil, keyEquivalent: "")
                item.representedObject = saved.identity
                inputs.menu?.addItem(item)
                inputs.select(item)
            }
            fallback.state = saved.fallback ? .on : .off
        }
        inputs.target = self
        inputs.action = #selector(sync)
        fallback.toolTip = tr("首选麦克风不在时改用 Mac 内置麦克风；不勾选时保持停止状态。",
                              "Use the Mac’s built-in mic while the preferred device is unavailable. Leave off to block startup.")
        fallback.setAccessibilityHelp(fallback.toolTip)
        fallback.frame = NSRect(x: 2, y: 3, width: 298, height: 24)
        addSubview(inputs)
        addSubview(fallback)
        sync()
    }

    required init?(coder: NSCoder) { nil }

    @objc func sync() { fallback.isEnabled = selection != nil }

    var selection: PreferredMic? {
        guard let key = inputs.selectedItem?.representedObject as? String else { return nil }
        return PreferredMic(identity: key, fallback: fallback.state == .on)
    }
}
