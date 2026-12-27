# MicRelay 0.9.9 Beta · Build 50

**临时签名，未经 Apple 公证，macOS 可能阻止打开。**<br>
**Ad hoc signed and not notarized by Apple. macOS may block launch.**

macOS 14+ · Apple Silicon / Intel · [中文指南](https://github.com/roanpy/MicRelay/blob/v0.9.9-beta.50/README.md) · [English guide](https://github.com/roanpy/MicRelay/blob/v0.9.9-beta.50/README.en.md)

## 根据按键选择麦克风

发射器切到了手机，USB 接收器还插在 Mac 上？在「设置 → 操作与设备 → 听写收音」选「按触发方式」。双击 Fn、使用快捷键或点悬浮按钮时用 Mac 内置麦克风。发射器重新连上后，短按 DJI 配对键就能切回接收器。

- 默认跟随系统，也可选「优先 DJI」或「仅用内置麦克风」。**切换的是系统默认输入，听写结束后仍然保留。** 接收器在线无法证明发射器已连接，应用也可能自行指定输入。
- 新安装默认保留文字。仅在支持的 Codex 原生规则中可选自动发送或忙时插队。已有草稿、焦点改变或检测到倒计时期间的编辑时，保留手动发送。提交请求只发一次，请先核对对话再决定是否重发。
- 「检查更新」可下载并校验新版，或打开 GitHub 发布页。每周提醒默认关闭。安装由你手动完成。

<p><img width="47%" alt="按触发方式收音" src="https://raw.githubusercontent.com/roanpy/MicRelay/v0.9.9-beta.50/docs/previews/actions-zh.png"> <img width="47%" alt="By trigger input policy" src="https://raw.githubusercontent.com/roanpy/MicRelay/v0.9.9-beta.50/docs/previews/actions-en.png"></p>

## Choose a microphone by trigger

If your transmitter is paired with your phone while the receiver stays plugged into your Mac, choose **Settings → Controls → Input policy → By trigger**. Double Fn, a shortcut or the floating button selects the built-in mic. Reconnect the transmitter and tap the DJI button once to switch back to the receiver.

- Follow system is the default. You can also prefer DJI or always use the built-in mic. **System input changes persist after dictation.** A connected receiver cannot confirm the wireless link. Apps may use their own input.
- Fresh installs keep text for review. Supported native Codex rules can opt into sending or steering a running task. Existing drafts, a focus change or a detected edit during the countdown prevent automatic submission. MicRelay makes one attempt. Check the conversation before resending.
- Check for updates can download and verify a new beta or open GitHub Releases. Weekly reminders are opt-in. Installation is manual.

## 安装与校验 / Install and verify

将下方两个附件下载到同一目录，在该目录执行以下命令。校验失败请勿安装。<br>
Download both assets into one folder. Run this command there and stop if verification fails.

```sh
shasum -a 256 -c MicRelay-0.9.9-beta-build50-universal.dmg.sha256
```

退出并备份旧版，把应用拖进 Applications，推出映像后打开。检查辅助功能和自动发送设置。仅 DJI 按键需要输入监控。要回退，退出新版并恢复备份。<br>
Quit and back up the old app. Drag MicRelay into Applications, eject the image and launch. Review Accessibility and auto-send settings. Only the DJI button needs Input Monitoring. To roll back, quit and restore the previous app.

## 验证范围 / Test coverage

在一台 Apple Silicon Mac 上用 Fn 和 DJI Mic Mini 2 验证了输入切换、启停、Codex 普通发送和忙时插队。Rosetta 跨进程测试偶发失焦，单项复测通过，整轮稳定性及实体 Intel Mac 仍待验证。<br>
Both triggers were tested on one Apple Silicon Mac for input switching, start/stop, send and steer in Codex. Rosetta occasionally lost focus in cross-process tests. Targeted reruns passed. Full-suite reliability and physical Intel Macs remain unverified. [测试记录 / Test notes](https://github.com/roanpy/MicRelay/blob/v0.9.9-beta.50/docs/COMPATIBILITY.md#build-50)
