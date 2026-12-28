# MicRelay 0.9.9 Beta · Build 56

**临时签名，未经 Apple 公证，macOS 可能阻止打开。**<br>
**Ad hoc signed and not notarized by Apple. macOS may block launch.**

macOS 14+ · Apple Silicon / Intel · [中文指南](https://github.com/roanpy/MicRelay/blob/v0.9.9-beta.56/README.md) · [English guide](https://github.com/roanpy/MicRelay/blob/v0.9.9-beta.56/README.en.md)

## 停止后更稳妥

- **保留草稿**　听写出现可提交文字后，如果失焦、无法确认已停止或稳定性检查中断达到 0.9 秒，本轮不自动提交。请先检查原对话，避免重复发送。
- **恢复停止操作**　手动模式也能容忍一次短暂的焦点缺失。只在同一窗口找回原输入框后恢复停止操作，文字留给你核对。
- **减少误触**　过滤 Fn 重复按下，开始前再次检查指定麦克风。只有 DJI 按键需要输入监控。使用 EarPods 等耳麦时，选择「跟随系统」并在 macOS 选择相应输入，耳机线控暂不映射。

<p><img width="47%" alt="常用设置" src="https://raw.githubusercontent.com/roanpy/MicRelay/v0.9.9-beta.56/docs/previews/settings-zh.png"> <img width="47%" alt="Input policy" src="https://raw.githubusercontent.com/roanpy/MicRelay/v0.9.9-beta.56/docs/previews/actions-en.png"></p>

## Safer stopping and submission

- Once a transcript is actionable, losing focus or stop confirmation, or a sampling gap of 0.9 seconds during stabilization, cancels automatic submission. Check the conversation before sending again.
- In manual mode, a brief focus gap can recover stop control in the original editor only. Text stays in place for review.
- Repeated Fn presses during a hold are discarded. MicRelay rechecks the selected input before dictation. For EarPods or another headset, choose **Follow system** and select the microphone in macOS. Inline buttons are not mapped.

## 安装与校验 / Install and verify

将下方两个附件下载到同一目录，在该目录执行以下命令。校验失败请勿安装。<br>
Download both assets into one folder. Run this command there and stop if verification fails.

```sh
shasum -a 256 -c MicRelay-0.9.9-beta-build56-universal.dmg.sha256
```

退出并备份旧版，把应用拖进 Applications，推出映像后打开。检查辅助功能和自动发送设置。仅 DJI 按键需要输入监控。要回退，退出新版并恢复备份。<br>
Quit and back up the old app. Drag MicRelay into Applications, eject the image and launch. Review Accessibility and auto-send settings. Only the DJI button needs Input Monitoring. To roll back, quit and restore the previous app.

## 验证范围 / Test coverage

Build 56 在 Apple Silicon 上通过 3,852 项策略检查、中英文界面测试、39 个隔离控件和 76 项跨进程模拟。未复测真实按键和发送。<br>
Build 56 passed 3,852 policy checks, bilingual UI tests, 39 isolated controls and 76 simulated flows on Apple Silicon. Physical triggers, live delivery and Intel execution were not retested. [测试记录 / Test notes](https://github.com/roanpy/MicRelay/blob/v0.9.9-beta.56/docs/COMPATIBILITY.md#build-55--56)
