# MicRelay 0.9.9 Beta · Build 59

**临时签名，未经 Apple 公证，macOS 可能阻止打开。**<br>
**Ad hoc signed and not notarized by Apple. macOS may block launch.**

macOS 14+ · Apple Silicon / Intel · [中文指南](README.md) · [English guide](README.en.md)

**状态 / Status**　main 分支与本地安装包为 **Build 59**。GitHub Release 最新公开未公证安装包仍为 **Beta 56**，下载链接见 README 顶部。<br>
**main and the local installer are Build 59.** GitHub Releases still offers **Beta 56**. See the README for public download links.

## 悬浮窗快捷操作

**快速设置当前应用**　未配置的应用显示加号，已停用的应用显示手掌。两者都不会因鼠标经过而展开。切换应用时若暂时找不到前台目标，浮窗显示等待状态，点按不会开始听写。窗口锁定失效时单独提示重新锁定。

跟随前台应用时，点加号，选择「启用系统听写」或「停用并静默提示」。启用只保存规则，下一次触发才开始听写，文字由你手动发送。右键悬浮窗可在当前应用停用听写。停用后经过图标不再展开，点水滴再点手掌可重新设置。要恢复 Codex 原生听写，请在「应用规则」里选择「原生听写（默认）」。

开启「空闲时收起悬浮窗」后，移开指针约 0.55 秒，未启用提示开始收拢。靠近左右边缘时缩成水滴，其他位置缩成圆钮。系统开启「减少动态效果」时直接收起。

## 首选麦克风配置

- 「操作与设备 → 听写收音 → 按触发方式」新增「首选麦克风…」。可配置 Apple EarPods 或其他 Core Audio 输入。DJI 短按仍使用接收器；双击 Fn、快捷键和悬浮按钮使用首选设备，未配置时沿用内置麦克风。
- 只在本机保存设备 UID 摘要与回退开关，不随应用规则导出。设备离线时默认阻止开始听写；勾选「离线时改用内置麦克风」后回退。重新连接后下一次听写选回首选设备。
- 录音过程中改变系统输入或拔掉设备，沿用已有设备变更保护，取消本轮自动提交。耳机线控按键未映射。
- 保留 Build 56 的发送保护：出现可提交文字后，失焦、停止状态丢失或稳定性检查中断达到 0.9 秒都会取消本轮自动发送。

<p><img width="47%" alt="按触发方式收音" src="docs/previews/actions-zh.png"> <img width="47%" alt="By trigger input policy" src="docs/previews/actions-en.png"></p>

## Floating control

**Quick app controls**　Unconfigured apps show a plus sign and disabled apps show a hand. Neither expands on hover. If the foreground app is unavailable during a switch, the panel waits and a click cannot start dictation. A lost window lock has its own prompt.

When following the foreground app, click the plus sign and choose **Enable macOS Dictation** or **Disable and mute hover**. Enabling only saves a rule. Trigger again to dictate and send manually. Right-click the floating control to disable dictation in that app. Hovering no longer expands it. Click the droplet, then the hand to change the rule. To restore native Codex dictation, select **Native (default)** in **App rules**.

With **Collapse when idle** enabled, the off-for-this-app notice starts folding about 0.55 seconds after the pointer leaves. Near either side it folds into a droplet. Elsewhere it becomes a round button. Reduce Motion skips the animation.

## Preferred microphone

- **Controls → Input policy → By trigger** now offers **Preferred mic…** for Apple EarPods or another Core Audio input. A DJI press still uses the receiver; double Fn, hotkeys and the floating control use the preferred device. Without a saved preference, the built-in mic is used.
- Only a local device UID digest and the fallback choice are stored. The preference is not exported with app rules. When the preferred device is offline, startup is blocked by default; enable **Use built-in mic when unavailable** to fall back. After reconnection, the next dictation selects the preferred device again.
- Changing or unplugging the input during a recording triggers the existing device-change protection and cancels automatic submission for that session. Inline remote buttons are not mapped.
- Build 56 submission safeguards remain: once a transcript is ready, focus or stop-status loss, or a stability-sampling gap of 0.9 seconds, cancels automatic submission.

## 验证范围 / Test coverage

Build 59 在 Apple Silicon 上通过 3,852 项策略检查、中英文界面测试、39 个隔离控件和 76 个跨进程模拟；通用安装包通过双架构与签名校验。真实 EarPods 在线切换、耳机拔插、实体按键、真实发送及 Intel 实机尚未验证。<br>
Build 59 passed 3,852 policy checks, bilingual UI tests, 39 isolated controls and 76 simulated flows on Apple Silicon. The universal package passed architecture and signature checks. Live EarPods switching, physical unplugging, live delivery and Intel hardware remain unverified. [测试记录 / Test notes](docs/COMPATIBILITY.md#build-59)
