# MicRelay 1.0.0

**临时签名，未经 Apple 公证。macOS 可能阻止打开。**
**Ad hoc signed. Not notarized by Apple. macOS may block this build.**

macOS 14+ · Apple Silicon / Intel · MIT

## 中文

短按 DJI Mic Mini 2 发射器的配对键，在当前输入框开始听写，再按一次结束。不会自动新建或切换聊天。Codex 可以单独开启再按提交，其他应用默认使用 macOS 听写并手动发送。

- 菜单栏和可收起悬浮窗支持简体中文与英文。可在当前应用中选择跟随全局设置、仅使用系统听写或停用听写。
- 睡眠及用户会话切换时释放接收器并清除待提交状态，唤醒后重新检查连接。双击 Fn 默认关闭，系统占用时保留原快捷键。
- 下载 DMG 和校验文件。在下载目录运行下方命令。若被系统拦截，请审查源码后在本机构建。更新前退出并备份旧版，升级后可能需要重新授权。
- 首次先用按键测试。按键接管和自动提交默认关闭。自动提交依赖特定的 Codex 界面与焦点，可能受版本变化影响。涉及附件或敏感信息时建议手动发送。

## English

Tap the DJI Mic Mini 2 transmitter link button to start dictation in the current composer. Tap again to finish. MicRelay never opens or switches chats. Submission in Codex is optional. Other apps use macOS Dictation with manual submission.

- English and Simplified Chinese menu and collapsible floating controls. Set an app to follow the global choice, use system dictation or disable triggers.
- Sleep and user session changes release the receiver and clear pending submission. MicRelay checks again on wake. Optional double Fn respects the existing macOS binding.
- Download the DMG and checksum together. Run the command below in your download folder. If blocked, review the source and build locally. Quit and back up the previous version first. macOS may ask for permissions again.
- Start with button test mode. Receiver control and automatic submission default to off. Codex submission depends on UI labels and focus. Send manually when working with sensitive content or attachments.

## SHA-256

```sh
shasum -a 256 -c MicRelay-1.0.0-universal.dmg.sha256
```

```text
7e2537ffb5e4838eb0deb0036e9a0370c8a624ba0ea0d55437dd98f1a0228970  MicRelay-1.0.0-universal.dmg
```

## 验证范围 / Verification

- 通过 106 项逻辑检查、中英文菜单和模拟睡眠唤醒检查，已在 Apple Silicon 上从安装包升级并启动。两种架构均通过签名检查。
- 106 policy checks passed, plus bilingual menu and simulated sleep/wake checks. Installed and launched on Apple Silicon. Both executable slices passed signature verification.
- 本次尚未实测 Intel 运行、实际睡眠和热插拔、登录启动、双击 Fn，以及真人语音到自动提交的完整流程。
- Pending hardware verification includes Intel execution, physical sleep and reconnection, launch at login, double Fn and end-to-end dictation with submission.
