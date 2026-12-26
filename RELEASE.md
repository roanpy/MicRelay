# MicRelay 1.1.0

**临时签名，未经 Apple 公证。macOS 可能阻止打开。**
**Ad hoc signed. Not notarized by Apple. macOS may block this build.**

macOS 14+ · Apple Silicon / Intel · MIT

## 中文

- 菜单栏图标跟随明暗变化，保留彩色状态点。主菜单精简为五项，权限或连接异常时提供额外入口。
- 悬浮窗空闲 5 秒后收起，悬停展开，拖到屏幕边缘自动吸附。关闭设置中的“悬浮窗自动收放”可手动固定大小。
- 识别到 Codex 听写工具栏后才开始计时。约 3 秒未确认时提示检查快捷键。5 分钟后停止跟踪，需在原应用核对听写状态。
- 输入框或工具栏变化会取消待提交状态。提交结果不确定时请手动核对，不会自动重试或再触发快捷键。

短按 DJI Mic Mini 2 发射器的配对键，在当前输入框开始听写，再按一次结束。不会自动新建或切换聊天。Codex 可以单独开启再按提交，其他应用默认使用 macOS 听写并手动发送。

- 菜单栏和可收起悬浮窗支持简体中文与英文。可在当前应用中选择跟随全局设置、仅使用系统听写或停用听写。
- 睡眠及用户会话切换时释放接收器并清除待提交状态，唤醒后重新检查连接。双击 Fn 默认关闭，系统占用时保留原快捷键。
- 下载 DMG 和校验文件。在下载目录运行下方命令。若被系统拦截，请审查源码后在本机构建。更新前退出并备份旧版，升级后可能需要重新授权。
- 首次先用按键测试。按键接管和自动提交默认关闭。自动提交依赖特定的 Codex 界面与焦点，可能受版本变化影响。涉及附件或敏感信息时建议手动发送。

## English

- The microphone follows the menu bar appearance and keeps its colored status dot. Five main actions stay visible. Troubleshooting appears when needed.
- The panel collapses after five idle seconds, expands on hover and snaps to screen edges. Disable automatic sizing in Settings to keep a fixed size.
- The timer starts only after the Codex dictation toolbar appears. Check the shortcut if unconfirmed after about three seconds. Tracking expires after five minutes. Check ongoing dictation in the app.
- A changed composer or missing toolbar blocks submission. Check ambiguous results manually. MicRelay will not retry or issue a fallback shortcut after a failed submission.

Tap the DJI Mic Mini 2 transmitter link button to start dictation in the current composer. Tap again to finish. MicRelay never opens or switches chats. Submission in Codex is optional. Other apps use macOS Dictation with manual submission.

- English and Simplified Chinese menu and collapsible floating controls. Set an app to follow the global choice, use system dictation or disable triggers.
- Sleep and user session changes release the receiver and clear pending submission. MicRelay checks again on wake. Optional double Fn respects the existing macOS binding.
- Download the DMG and checksum together. Run the command below in your download folder. If blocked, review the source and build locally. Quit and back up the previous version first. macOS may ask for permissions again.
- Start with button test mode. Receiver control and automatic submission default to off. Codex submission depends on UI labels and focus. Send manually when working with sensitive content or attachments.

## SHA-256

```sh
shasum -a 256 -c MicRelay-1.1.0-universal.dmg.sha256
```

```text
803d02f408896c29ae3e547d46afb28fb70edee8f667a7019bad1eef330a365c  MicRelay-1.1.0-universal.dmg
```

## 验证范围 / Verification

- 通过 183 项逻辑检查、中英文菜单和模拟睡眠唤醒检查，已在 Apple Silicon 上从安装包升级并启动。两种架构均通过签名检查。
- 183 policy checks passed, plus bilingual menu and simulated sleep/wake checks. Installed and launched on Apple Silicon. Both executable slices passed signature verification.
- 已枚举到 DJI 2ca3:4011 的 USB 消费控制接口。独立窗口测试覆盖定时收起、模拟悬停及模拟听写保持展开。
- Detected the DJI 2ca3:4011 USB consumer interface. An isolated panel passed timed collapse, synthetic hover and simulated dictation checks.
- 本次尚未实测 Intel 运行、实际睡眠和热插拔、登录启动、双击 Fn，实体按键以及真人语音到自动提交的完整流程。
- Pending hardware verification includes Intel execution, physical sleep and reconnection, launch at login, double Fn, physical taps and end-to-end dictation with submission.
