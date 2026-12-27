# MicRelay 0.9.9 Beta · Build 38

**临时签名，未经 Apple 公证，macOS 可能阻止打开。**
**Ad hoc signed. Not notarized by Apple. macOS may block this build.**

macOS 14+ · Apple Silicon / Intel · MIT · [中文说明](https://github.com/roanpy/MicRelay/blob/v0.9.9-beta.38/README.md) · [English guide](https://github.com/roanpy/MicRelay/blob/v0.9.9-beta.38/README.en.md)

## 同一按键开始和停止听写

双击 Fn、短按一次 DJI Mic Mini 2 配对键，或使用全局快捷键和悬浮麦克风。开始与停止请用同一种方式。无需 DJI 也能使用。

- **第一次启动**　Codex 窗口已就绪但系统没有返回输入焦点时，短暂等待原窗口内同一输入框。恢复后可以继续听写，这一轮手动发送。不会新建对话。
- **忙时插队**　发出一次请求后，若工具栏短暂接管焦点，继续观察原输入框。无法确认清空时提示查看当前对话。没有服务端回执，不自动重试。
- **按应用设置**　在「应用规则」选择 Codex 默认原生听写，配置自动发送、忙时行为与提交时机。普通发送需要明确的回车设置。其他应用可配置系统听写，手动发送。新增兼容性自检、规则导入预览、设备状态和最近操作。
- **更新前**　备份并退出旧版。校验安装包，将应用拖入「应用程序」，推出映像后打开。沿用原偏好，可能需要重新授权辅助功能和输入监控。先用「操作与设备 → 仅测试启停」验证空输入框。

![插队后的浮窗反馈示例](https://raw.githubusercontent.com/roanpy/MicRelay/v0.9.9-beta.38/docs/previews/delivery-zh.png)

## Use the same trigger to start and stop

Double-tap Fn, tap the link button once on DJI Mic Mini 2, use a shortcut or click the floating mic. DJI hardware is optional.

- **First use.** When Codex has a window but no focused element, MicRelay briefly waits for a stable editor in that window. Recovered starts require manual submission. No new chat is created.
- **Busy steering.** If a toolbar briefly takes focus after a request, MicRelay continues observing the original editor. It asks you to check the chat when it cannot verify clearing. There is no delivery receipt and no retry.
- **Per-app settings.** Choose native Codex under App rules to configure auto-send, timing and busy behavior. Normal sending requires explicit Enter-to-send. Other apps can use macOS Dictation with manual submission. Check setup, preview imports and review recent activity locally.
- **Before switching.** Back up and quit the old copy. Verify the download, drag the app into Applications, eject the image and launch. Settings carry over. Renew Accessibility and Input Monitoring if prompted. Start with Controls → Test without sending in an empty editor.

![Examples of feedback after steering](https://raw.githubusercontent.com/roanpy/MicRelay/v0.9.9-beta.38/docs/previews/delivery-en.png)

## 校验 / Verify

```sh
shasum -a 256 -c MicRelay-0.9.9-beta-build38-universal.dmg.sha256
```

SHA-256

```text
890784f2b4026426cd25f60c658b6f8a359c6e8dc99d936883e660517e96cc67  MicRelay-0.9.9-beta-build38-universal.dmg
```

## 验证范围 / Coverage

Build 38 在 Apple Silicon 和 Rosetta 下分别完成逻辑、双语界面、隔离控件及模拟流程验证。Fn 与 DJI 的六项真人测试来自 Build 37，包括启停、普通发送和忙时插队，四次提交各收到一次。Build 38 仍需真人复测。详见[验收记录](https://github.com/roanpy/MicRelay/blob/v0.9.9-beta.38/docs/COMPATIBILITY.md#build-38)。

Build 38 was checked with automated tests on Apple Silicon and under Rosetta. The six live start/stop, send and steer tests with Fn and DJI were on Build 37. Each of four submissions arrived once. Live verification on Build 38 and physical Intel hardware remains outstanding.
