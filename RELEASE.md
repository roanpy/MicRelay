# MicRelay 1.2.0

**临时签名，未经 Apple 公证。macOS 可能阻止打开。**
**Ad hoc signed. Not notarized by Apple. macOS may block this build.**

macOS 14+ · Apple Silicon / Intel · MIT

## 不接 DJI 也能听写

- 点悬浮麦克风，或打开 **设置 → 触发方式 → 全局快捷键**。按下至少两个修饰键加字母、数字或空格。再次点选后按删除键清除，Esc 取消。冲突时保留原设置。
- 双击 Fn 默认关闭。系统占用时可直接改设其他组合键。设置页显示系统默认输入设备，实际麦克风由接收应用决定。
- DJI 开关仅控制接收器。要停用全部触发方式，请退出应用。听写需要辅助功能，DJI 按键还需要输入监控。
- Codex 优先使用当前输入框的听写按钮。自动提交默认关闭。开始和结束请使用同一种方式。反重力桌面版的原生听写为实验选项，默认调用系统听写，手动发送。

## Dictate without a DJI receiver

- Click the floating microphone or open **Settings → Triggers → Global shortcut**. Use two or more modifiers plus a letter, digit or Space. Click again and press Delete to clear or Esc to cancel. A conflict keeps your previous shortcut.
- Double Fn is optional and off by default. Keep the macOS binding and choose another shortcut if needed. Settings shows the system default input. The receiving app controls audio capture.
- The DJI switch controls the receiver only. Quit to stop all triggers. Dictation uses Accessibility. DJI buttons also need Input Monitoring.
- Codex prefers the current editor’s dictation button. Automatic submission is off by default. Use the same trigger to start and finish. Antigravity desktop offers experimental native dictation. The default remains macOS Dictation with manual submission.

## 安装与校验 / Installation

下载 DMG 和同名校验文件，在下载目录运行下方命令。请先退出并备份旧版。系统拦截时建议审查源码后在本机构建。更新后可能需重新授权。

Download both files and run the command in the download folder. Quit and back up your previous copy first. If blocked, review the source and build locally. You may need to grant permissions again.

```sh
shasum -a 256 -c MicRelay-1.2.0-universal.dmg.sha256
```

```text
08feb4e58c4da6ff2fd7c2307bd2c2e1f233557197c25935777c225f954d2018  MicRelay-1.2.0-universal.dmg
```

## 验证范围 / Verification

- 319 项逻辑检查、中英文界面测试和双进程快捷键冲突测试通过。已模拟快捷键录入、重复事件、睡眠唤醒和清除。两种架构通过签名验证，已从安装包在 Apple Silicon 上升级启动。
- 319 policy checks, bilingual UI checks and a two-process hotkey conflict test passed. Simulated recording, repeat events, sleep/wake and shortcut removal. Verified both signatures and installed the DMG build on Apple Silicon.
- 未实测 Intel 运行、实体按键及双击 Fn、真实语音、Codex 发送和 Antigravity 原生听写。部分应用内快捷键冲突无法检测。
- Intel execution, physical button and keyboard gestures, live dictation, Codex submission and native Antigravity dictation remain unverified. Some app-local shortcut conflicts cannot be detected.
