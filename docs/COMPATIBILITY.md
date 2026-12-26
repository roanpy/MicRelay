# MicRelay 0.9.4 Beta · Build 29 · 兼容性与验收 / Compatibility and verification

## 本次覆盖 / Test environment

| 环境 / Platform | 结果 / Evidence |
| --- | --- |
| Apple Silicon · macOS 27.3.1 | 原生 arm64 运行。3,234 项逻辑检查、中英文界面测试、39 种 AppKit 控件均通过。 Native arm64 passed the policy, bilingual UI and isolated control tests. |
| Intel Mac · macOS 14+ | 通用包含 x86_64。在 Apple Silicon 上通过 Rosetta 运行相同检查。没有实体 Intel Mac 或 macOS 14 实测。 The x86_64 slice passed the same checks under Rosetta. Physical Intel hardware and the minimum OS remain untested. |
| Windows 键盘连接 Mac / PC keyboard on Mac | 可使用 macOS 识别的修饰键组合。以录入显示为准，键名按美式物理位置显示。键盘内部处理的 Fn 可能无法识别。 Use modifiers reported by macOS. Firmware-only Fn keys may be unavailable. External keyboard hardware was not tested. |
| Windows 10 / 11 | 无 Windows 版。DMG 不能在 Windows 上安装。Windows 可在文本框内使用系统的 Win + H，需要网络和麦克风。这不会启动 MicRelay 或自动提交。 No Windows build. Windows voice typing is separate and requires an internet connection, a text field and a working microphone. [Microsoft](https://support.microsoft.com/zh-cn/accessibility/windows/use-voice-typing-to-talk-instead-of-type-on-your-pc) |
| 远程桌面与虚拟机 / Remote and virtual sessions | 不承诺透传快捷键或识别远端控件。请在目标系统内操作。 Remote input routing and editor detection are unverified. Use the target system directly. |

## 链路复核 / Workflow review

| 场景 / Stage | 预期行为 / Expected result | 本次证据 / Coverage |
| --- | --- | --- |
| 启动、停用、恢复 / Lifecycle | 停用释放接收器和注册的快捷键，清除待提交状态。已有听写请在原应用结束。 Pausing releases control and clears submission eligibility. | 模拟状态、独立快捷键注册与恢复 / simulated state and isolated shortcut checks |
| DJI 2.4 GHz | 仅匹配所选 USB 消费控制接口。长按不触发听写，硬件配对仍可能发生。 Only the selected USB consumer interface is matched. | 检出 2ca3:4011，使用页 12、用途 1。Build 29 已实测单次短按启停。热插拔和音量恢复需另测。 Live short presses on Build 29. Hot-plug and volume restoration pending. |
| Fn、快捷键 / Keyboard | Fn 默认不接管。Return、数字键盘 Enter、Tab 和删除键不能设为听写触发键。 Neither Enter key can be registered. | Build 29 已实测双击 Fn。定向回车另有独立测试。 Live Fn gestures on Build 29 and targeted Return in isolation. |
| 悬浮按钮 / Floating control | 左右展开时停止按钮保留在麦克风位置。停止与发送分开。 Stop and send are distinct. | 左右边缘、跨中心布局、模拟计时和不抢焦点 / layout assertions and simulated states |
| macOS 听写 / System dictation | 仅允许可编辑文本框。若菜单操作失败，不重复触发。 Use editable fields. No retry after an uncertain menu action. | 真实独立控件，未调用真实听写 / isolated controls, no live system dictation |
| Codex | 仅当前会话可请求提交。原输入框必须为空或仅有已确认的结构换行，发起方式相同，原窗口和输入框一致，工具栏动作唯一。0.8 秒至不足 5 分钟。 Blank editor, unchanged focus and trigger, unique action, one targeted Return for verified normal Send. | Build 29 在 26.1218.51550 上分别用 Fn 和 DJI 实测空闲发送和忙时插队，各一次。敏感内容请手动发送。 Build 29 passed one live send and steer per trigger. Chat identity and attachments cannot always be verified. |
| Antigravity | 默认停用。可选系统听写。桌面端原生模式仅尝试明确标记的听写按钮，手动发送。 Disabled by default. Native desktop mode is experimental. | 路由检查，未实测原生听写和 CLI / routing tests only |
| 更新与回退 / Upgrade | 退出应用，恢复备份。升级或回退后可能需要重新授权。 Quit and restore a backup. Permissions may need renewal. | 双架构签名、DMG 挂载和内容比对。未覆盖所有系统权限组合。 Package integrity only. |

Build 29 在同一台 Mac 上分别用 Fn 与 DJI 验证了仅启停、空闲自动发送和忙时插队，每种组合一次。四条提交各收到一次。接收器按键与音频输入独立。休眠恢复、设备重连与多窗口选择已有模拟或隔离测试，真实长期运行、热插拔、同窗切换和常用链接到达仍待验证。详见[分阶段验收记录](STAGES.md)。

Build 29 passed one live stop-only, idle send and busy steering test per trigger. Each of the four submissions arrived once. Receiver control is independent of audio selection. Both architectures passed 3,234 checks, bilingual UI tests, 39 isolated AppKit controls and 29 isolated flows. Real sleep, hardware reconnection, long runs, switching chats inside one window and saved chat arrival still require verification.

## 复测 / Reproduction

在 Mac 上运行。辅助功能测试只查询自身创建的测试窗口，不触发按键、不读取输入值，未授权时以状态 2 退出。Intel 测试需要实体 Intel Mac 或支持 Rosetta 的 Mac。

Run on macOS. The optional AX tests inspect only the child fixture and exit with status 2 if access is unavailable. They do not press controls or read field values. Intel tests require an Intel Mac or Rosetta.

```sh
./build.sh test
./build.sh test-intel
./Tools/test-accessibility.sh arm64
./Tools/test-accessibility.sh x86_64
./Tools/test-flow.sh arm64 synthetic
./Tools/test-flow.sh x86_64 synthetic
./build.sh universal
```

实体 Intel Mac 跳过 arm64 执行项。两种架构的数量按相同用例统计，不累加。 Skip arm64 execution on Intel Macs. Counts refer to the same suite on both architectures.

真人验收请先关闭自动提交，在无敏感内容的临时输入框分别尝试启动、停止、切换焦点及拔插接收器。只在专用、获准发送的测试对话里验证提交。

For live verification, keep submission off and use a disposable editor for start, stop, focus changes and receiver reconnection. Test submission only in a dedicated conversation with explicit permission.
