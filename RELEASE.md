# MicRelay 0.9.4 Beta · Build 29

**临时签名，未经 Apple 公证。macOS 可能阻止打开。**
**Ad hoc signed. Not notarized by Apple. macOS may block this build.**

macOS 14+ · Apple Silicon / Intel · MIT

## 一键听写，按应用切换

双击 Fn、短按一次 DJI Mic Mini 2 配对键，或使用自定快捷键。用同一方式再次触发即可停止。

- **应用快捷键**　在设置的高级页选择并启用应用。可分别为 Codex、Antigravity 和其他应用录入触发键。删除键恢复全局键。
- **忙时快切**　启用 Codex 原生听写和自动发送后，在菜单栏或浮窗右键菜单选择手动、排队或插队。录音前设置。已有草稿只停止，不自动发送。
- **常用对话**　在操作页保存一个本机 Codex 对话链接。通过菜单打开后请先核对目标，再按键听写。链接和快捷键不会导出。
- **通用听写**　可为其他应用选系统听写，或试用听写按钮识别。其他应用均手动发送。

![Codex 忙时快捷选择](https://raw.githubusercontent.com/roanpy/MicRelay/v0.9.4-beta.29/docs/previews/busy-zh.png)

[中文说明与截图](https://github.com/roanpy/MicRelay/blob/v0.9.4-beta.29/README.md) · [通用规则示例](https://github.com/roanpy/MicRelay/blob/v0.9.4-beta.29/Examples/system.json)

## Dictation controls for each app

Double-tap Fn, tap the DJI Mic Mini 2 link button once or use a shortcut. Repeat the same gesture to stop.

- **App shortcuts** — Choose an enabled app in Advanced to record a trigger for it. Delete restores the global binding.
- **Codex busy actions** — Enable native Codex dictation and auto-send, then choose Manual, Queue or Steer before dictating. Use the menu bar or right-click the floating control. A pre-existing draft blocks automatic submission.
- **Saved Codex chat** — Save a local chat link under Actions. Open it from the menu, check the destination and trigger dictation separately. Rule exports exclude the link and shortcuts.
- **Other apps** — Choose macOS Dictation or try dictation button detection. Send manually.

![Codex busy actions](https://raw.githubusercontent.com/roanpy/MicRelay/v0.9.4-beta.29/docs/previews/busy-en.png)

[English guide and screenshots](https://github.com/roanpy/MicRelay/blob/v0.9.4-beta.29/README.en.md) · [Compatibility and test coverage](https://github.com/roanpy/MicRelay/blob/v0.9.4-beta.29/docs/COMPATIBILITY.md)

## 安装与校验 / Installation

下载 DMG 和同名校验文件，在同一目录运行下方命令。退出并备份旧版，再将应用拖入应用程序目录。只运行一个副本。旧版偏好会保留，更新后可能需要重新授权辅助功能和输入监控。首次使用建议先开启“仅测试启停”。

Download the DMG and checksum into one directory and run the command below. Quit and back up the previous copy before installing. Run one copy only. Existing preferences carry over. macOS may require Accessibility and Input Monitoring again. Start with Test without sending.

```sh
shasum -a 256 -c MicRelay-0.9.4-beta-build29-universal.dmg.sha256
```

## 真人测试 / Live verification

Codex 桌面版 26.1218.51550 使用回车发送、默认排队。双击 Fn 和 DJI 短按分别验证了仅启停、空闲自动发送、忙时插队。每种组合一次，四条提交各收到一次。按键控制与音频来源独立。实体 Intel Mac、长期稳定性和 Antigravity 原生听写仍待验证。

On Codex desktop 26.1218.51550 with Enter to send and Queue as the default, both triggers passed stop-only, idle send and busy steering once each. All four messages arrived once. The button does not select the audio input. Physical Intel Macs, long-term reliability and native Antigravity dictation still need verification.

## SHA-256

```text
5e0292e0a9860b48d837153576ab2f8ddadf3c7e214240f76421e6b9c69571b9  MicRelay-0.9.4-beta-build29-universal.dmg
```
