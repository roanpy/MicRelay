# MicRelay 0.9.4 Beta · Build 28

**临时签名，未经 Apple 公证。macOS 可能阻止打开。**
**Ad hoc signed. Not notarized by Apple. macOS may block this build.**

macOS 14+ · Apple Silicon / Intel · MIT

## 用同一个按键开始和结束听写

- 双击 Fn、短按 DJI Mic Mini 2 配对键，或使用自定义快捷键。跟随前台应用，也可固定目标或临时锁定窗口。
- 在 Codex 的空白输入框使用。默认手动发送。可开启停止后自动发送，选择再按确认、倒计时或核对后立即提交。忙时另选手动、排队或插队引导。其他应用保持手动发送。
- 如果只显示排队，插队快捷键仅适用于已核实的 Codex 桌面版 26.1218.51550 及相应回车配置。看到「已请求插队」请先检查对话，程序不会补发。
- 新浮窗保留毛套和声波灯。背景跟随系统外观，在「设置 → 高级」调节不透明度，默认 88%。macOS「降低透明度」优先。

## Start and stop with the same trigger

- Double-tap Fn, tap the DJI Mic Mini 2 link button once or assign a shortcut. Follow the active app, pick a destination or lock a window.
- Start with an empty Codex composer. Sending is off by default. Opt in to confirm with another press, use a countdown or submit after checks. Choose Manual, Queue or Steer separately for busy conversations. Other apps require manual submission.
- When only Queue is visible, the alternate steering shortcut requires Codex desktop 26.1218.51550 and verified Enter settings. Check the conversation after “Steer requested”. MicRelay never retries.
- A new floating microphone shows a textured windscreen and waveform. Adjust the background under Settings → Advanced → Panel opacity. The default is 88%. macOS Reduce Transparency takes priority.

## 安装和校验 / Installation

这是独立测试版，保留原有 1.x 发布记录。下载 DMG 和同名校验文件，在同一目录运行下方命令。退出并备份旧版，将应用拖入应用程序目录。请只运行一个副本。更新后可能需要重新授予辅助功能和输入监控权限。旧版偏好会保留，先检查自动发送和忙时设置。

This beta shares preferences with earlier releases. Download the DMG and checksum to one directory. Run the command below, quit and back up the previous copy, then drag MicRelay into Applications. Run one copy only. Recheck auto-send and busy settings. macOS may require Accessibility and Input Monitoring again.

```sh
shasum -a 256 -c MicRelay-0.9.4-beta-build28-universal.dmg.sha256
```

## 测试范围 / Verification

Build 27 在 Codex 26.1218.51550 上用 Fn 和 DJI 分别验证了普通发送和忙时插队，每种组合各一次。Build 28 更新了悬浮窗和请求反馈。控件恢复无法证明服务端送达。实体 Intel Mac、Antigravity 原生听写和长期稳定性仍待验证。

Build 27 passed one live idle send and one busy steering test with each trigger on Codex 26.1218.51550. Build 28 updates the panel and request feedback. Editor restoration cannot prove delivery. Physical Intel Macs, native Antigravity dictation and long-term reliability remain unverified.

[兼容性与验收 / Compatibility and test coverage](https://github.com/roanpy/MicRelay/blob/v0.9.4-beta.28/docs/COMPATIBILITY.md)

## SHA-256

```text
2410376c0882cdd02a232013a282646fcd6ea6b74f976fdd8058bde25608a1b9  MicRelay-0.9.4-beta-build28-universal.dmg
```
