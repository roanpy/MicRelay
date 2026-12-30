# MicRelay · 兼容性与验收 / Compatibility and verification

## Build 68

Apple Silicon · 打包时通过 3,875 项策略检查、双语界面、41 个隔离控件和 81 个模拟流程。提交前在外部应用高负载下复跑，个别非激活测试窗口出现间歇失焦，每次受影响项不同；流程源码与打包通过时一致。Intel 逻辑/界面与 41 个隔离控件检查通过。

Apple Silicon · Packaging passed 3,875 policy checks, bilingual UI, 41 isolated controls and all 81 synthetic flows. Pre-push reruns during external app load showed intermittent focus misses in nonactivating test windows with different cases affected each run. Flow code matched the passing package run. Intel logic/UI and 41 isolated controls passed.

**DSH 实机记录（0.4.0-rc.2）**

- 原生按钮模式：辅助功能可定位「开始录音」，但点击返回成功后 DSH 未进入录音状态。手动点击 DSH 自带麦克风同样无反应。系统「麦克风」权限已开启。完整 Fn/DJI 原生启停**未通过**。
- 系统听写模式：`Edit → 开始听写…` 可用，用户确认 DSH 能调用 Mac 系统听写。Fn 和 DJI 的完整启停收尾**未完整实测**。所有非 Codex 应用均手动发送。
- 个人 DSH 规则由用户本机设置保存，仓库示例推荐 `system`，提交不会改写运行中应用的用户规则。

## Build 67

Apple Silicon · 3,875 项策略检查、双语界面、41 个隔离控件和最终 81 个模拟流程通过。首次并行测试中设备移除场景未取得测试窗口，完整复跑通过。中英文 DSH 模拟分别使用 DJI 和 Fn，验证停止后异步转写，发送和插话均为零。通用 DMG 已检查双架构、临时签名、挂载内容、按钮配置和 SHA-256。

Apple Silicon · 3,875 checks, both UI languages, 41 isolated controls and all 81 final synthetic flows passed. The first concurrent run missed the test window in the device-removal case. A complete rerun passed. Chinese and English DSH fixtures simulated DJI and Fn respectively, with delayed transcription and no submission or steering. The universal DMG passed architecture, ad hoc signature, mounted content, button profile and SHA-256 checks.

DeepSeek Harness 0.4.0-rc.2 · 已静态核对 macOS 客户端内置语音插件的中英文录音按钮与提交逻辑。任务忙时，回车按应用偏好排队或插话，组合键可能执行相反动作。若输入框为空且有排队消息，组合键可能插话发送全部队列。MicRelay 不代发。真实插件、麦克风、Fn 和 DJI 联动仍待验收。

DeepSeek Harness 0.4.0-rc.2 · Static inspection of the installed macOS client confirmed the Chinese and English recording labels. Busy Enter behavior depends on app preferences. The alternate action can steer the entire queue when the editor is empty. MicRelay leaves submission to the user. Live plugin, microphone, Fn and DJI behavior still needs verification.

[VoiceButtons.json](../Resources/VoiceButtons.json) 随应用打包，仅按精确应用标识匹配输入框附近的启停按钮。新应用可加同类配置及测试后重新打包。用户导入的 `buttons` 规则不能指定任意操作或授予提交权限。

Bundled button profiles are scoped to exact bundle IDs and controls near the focused editor. Add a profile and tests, then rebuild. Imported `buttons` rules cannot define arbitrary actions or grant submission privileges.

## Build 66

Apple Silicon 本地候选版通过 3,854 项策略检查、中英文界面测试、41 个隔离控件和 79 个跨进程模拟场景。另用临时测试程序模拟前台应用身份，在单窗口和多窗口中分别检查焦点暂缺、就绪、新输入打断和后续失焦，共 8 项通过。通用安装包已核对双架构、临时签名及 SHA-256。本轮没有运行 Rosetta 或实机按键测试。

The local candidate passed 3,854 policy checks, bilingual UI tests, 41 isolated controls and 79 synthetic flows on Apple Silicon. A separate temporary harness simulated the foreground app and checked missing focus, a ready editor, interruption and subsequent focus loss with one and multiple windows. All eight checks passed. Both architectures, the ad hoc signature and SHA-256 were verified. Rosetta and live hardware tests remain pending for this build.

[复跑命令 / Rerun commands](#build-65) · [实机验收 / Hardware checks](WORKFLOWS.md#build-66)

## Build 65

**本地候选版 / Local candidate** · [实机验收步骤 / Hardware checks](WORKFLOWS.md#build-65)

| 检查项 / Check | Apple Silicon · arm64 | Rosetta · x86_64 |
| --- | --- | --- |
| 策略 / Policy | 3,854 / 3,854 | 3,854 / 3,854 |
| 界面 / UI | 中文、English ✓ | 中文、English ✓ |
| 隔离控件 / Isolated AppKit controls | 41 / 41 | 41 / 41 |
| 跨进程模拟 / Synthetic flows | 79 / 79 | 79 / 79 |

模拟覆盖首次焦点恢复、同一窗口多页面、草稿保留、提交前撤销和插队条件。固定应用与取消固定通过设置页测试。跨应用切换另做过 7 个模拟检查，使用替代对象，未操作真实应用。实际切回、Fn 与 DJI 按键、收音切换、消息送达及实体 Intel Mac 仍待验证。

The simulations cover initial focus recovery, multiple pages in one window, draft protection, cancellation before submission and steering conditions. UI tests cover pinning and unpinning. Seven separate mock checks exercised app switching. Live switching, physical Fn and DJI triggers, microphone changes, message delivery and Intel hardware remain unverified.

**复跑 / Rerun**　以下命令用于 Build 65 或 66 源码目录。跨进程测试需要已解锁的 Mac 和运行测试的终端具有辅助功能权限。第二组需安装 Rosetta。命令不包含上述临时模拟检查。

Run in the Build 65 or 66 source directory on an unlocked Mac. Cross-process tests require Accessibility for the terminal. The second group requires Rosetta. These commands exclude the separate mock checks.

```sh
./build.sh test
./Tools/test-accessibility.sh arm64
./Tools/test-flow.sh arm64 synthetic

./build.sh test-intel
./Tools/test-accessibility.sh x86_64
./Tools/test-flow.sh x86_64 synthetic
```

<a id="build-58"></a>

## Build 59

Apple Silicon 上通过 3,852 项策略检查、中英文界面测试、39 个隔离控件和 76 个跨进程模拟场景；通用 DMG 通过 arm64/x86_64 架构与签名校验。

- **悬浮窗**　隔离测试覆盖前台规则选项、过期目标和未知规则拒绝、前台暂缺、应用自身、窗口锁失效、未配置、停用和受限状态、左右吸附、录音中止收缩。真实鼠标交互和动画观感待体验。
- **已验证（模拟）**：首选麦克风按 UID 摘要匹配；同名设备可区分，重复标识阻止启动；Fn、快捷键和悬浮按钮与 DJI 按键分流；首选设备离线时阻止启动或回退内置麦克风；拔插与重连；旧配置未设置首选时沿用内置麦克风。首选列表不重复显示内置麦克风。
- **未验证（实机）**：EarPods 未连接，真实在线识别与切换、耳机拔插、录音中途拔掉耳机和重启后的真实设备切换未实测。耳机线控按键未映射，实体 Intel Mac 未验证。

On Apple Silicon, 3,852 policy checks, bilingual UI tests, 39 isolated controls and 76 synthetic flows passed. The universal DMG passed arm64/x86_64 architecture and signature verification.

- **Floating control**　Isolated checks cover rule choices, rejecting stale targets and unknown rules, missing foreground, self, invalid lock, unconfigured, disabled and restricted states, both edges and cancellation during recording. Live pointer interaction and animation quality remain unverified.
- **Verified in simulation**: UID-digest matching, duplicate names and identities, separation between Fn/hotkey/floating triggers and the DJI button, offline blocking or built-in fallback, unplug and reconnect, and legacy defaults without a preference using the built-in mic. The picker does not duplicate the built-in microphone.
- **Not verified on hardware**: EarPods were offline during checks. Live online selection, physical unplug/replug, unplugging during recording and switching after relaunch were not tested. Inline remote buttons are not mapped, and physical Intel Macs remain unverified.

## Build 55 / 56

Apple Silicon 上 3,852 项策略检查、中英文界面测试、39 个隔离控件和 76 个跨进程模拟场景通过。测试子进程运行时请求及时调度，保留原超时和断言。生产代码在窗口子控件或相邻控件角色读取不全时拒绝自动提交。

Build 55 锁屏时无法识别模拟窗口。解锁后两次完整模拟分别通过 74/76 和 75/76，回执判定两例和冷启动一例有间歇失败，定向复测分别通过 8/8 和 5/5。Build 56 的整轮通过不能证明间歇问题已消失。未测试真人按键、真实投递、物理睡眠或 Intel 运行。

Build 56 passed 3,852 policy checks, both UI languages, 39 isolated controls and all 76 synthetic flows on Apple Silicon. The fixture requests responsive scheduling without changing timeouts or assertions. The app rejects incomplete window and nearby control data.

Build 55 could not access test windows while locked. Two unlocked runs passed 74/76 and 75/76. Two receipt scenarios and one cold start were intermittent, with focused reruns passing 8/8 and 5/5. A clean Build 56 run does not establish long-term reliability. Physical triggers, live delivery, hardware sleep and Intel execution remain unverified.

## Build 54

Apple Silicon 本地验证通过 3,830 项策略检查、中英文界面冒烟测试、39 个隔离控件和 76 个模拟跨进程场景。新增手动模式失焦用例，恢复后仅停止一次，未触发提交。未验证真实设备、实际发送或 Intel 运行效果。

Local Apple Silicon checks passed for 3,830 policy assertions, Chinese and English UI smoke tests, 39 isolated controls and 76 synthetic cross-process scenarios. The manual focus recovery case stopped once without submitting. Physical triggers, live delivery and Intel execution remain unverified for this build.

## Build 52 / 53

本地候选版，临时签名，未经 Apple 公证。Build 52 调整焦点与提交反馈，Build 53 继承这些改动并优化设置。见[操作说明](WORKFLOWS.md#build-53)。

| 测试 / Test | Apple Silicon | x86_64 via Rosetta |
| --- | --- | --- |
| 策略检查与中英文界面 / Policy and bilingual smoke | 52、53 各 3,830 + UI | 53 通过 3,830 + UI |
| 隔离辅助功能控件 / AX controls | 39/39 | 39/39 |
| 两版共用的跨进程逻辑，最后串行复测 / Shared synthetic flows, final sequential run | 75/75 | 73/75 |

- 首轮 arm64 模拟窗口在草稿和未清空用例失焦。将非激活测试面板设为不随应用失活隐藏后，一轮 arm64 为 74/75，Rosetta 为 67/75。最后一轮结果见表。Rosetta 的 steer 未取得模拟输入框，alternateNoReceipt 只请求插队一次，但未判定文字仍在。与 recordingGap、alternateReplaced 一起定向复测三轮，12/12 通过。保留整轮失败，不能据此判定长期稳定。未放宽发送保护或测试断言。
- 模拟 100 条规则，每页预热后刷新 31 次，常用页中位耗时从 5.013 ms 降至 0.154 ms。不同页面变化不同。这只衡量同次访问的重复刷新，不代表冷启动或实际听写延迟。
- 两版均已验证双架构 DMG、签名及校验文件。未安装，尚未验证真实按键、发送、物理休眠、USB 拔插及 Intel 真机。

Both candidates are ad hoc signed and not notarized. The shared flow suite passed on Apple Silicon in the final run. Rosetta missed one fixture and one retained-text warning. Three targeted runs of four cases passed, but the full Rosetta suite remains intermittent. Warm General page refresh times exclude launch and dictation. Neither candidate has undergone live device or delivery tests.

## Build 51

本地候选版，临时签名，未经 Apple 公证。参见[操作和复测步骤](WORKFLOWS.md#build-51)。

| 验证项目 / Test | Apple Silicon | x86_64 via Rosetta |
| --- | --- | --- |
| 策略检查 / Policy | 3,827 | 3,827 |
| AppKit 设置、限流与唤醒模拟 / Settings, rate limit and wake simulation | 中文 + English | 中文 + English |
| 隔离辅助功能控件 / Isolated AX controls | 39/39 | 39/39 |
| 最终串行跨进程测试 / Final sequential synthetic flows | 73/73 | 73/73 |

- 每种语言模拟 1,000 轮系统休眠与会话暂停重叠，检查重复唤醒通知和输入监听生命周期。新增确认后接收器断开、确认后会话取消两种隔离流程，发送动作均为零。
- 早期的并行和串行测试都曾丢失模拟窗口焦点，涉及 alternateToolbar、alternateAttachment 和 disconnectConfirmed。调整测试进程的资源释放和失败汇总后，两种架构各完整通过一轮。没有放宽超时、断言或重试发送。失焦根因未确认，不能据此保证长期稳定。
- 限流模拟中连续三次检查只产生一次请求，到期不会主动重试。公开接口恢复后，用候选版的更新代码模拟 Build 49 检查并下载 Build 50，与公开存档一致。Build 51 未提示降级。
- 未替换运行中的 Build 50。本轮没有在候选版进行真人按键、真实发送、物理拔插、系统睡眠或实体 Intel Mac 验收。

**Local candidate, ad hoc signed and not notarized.** Simulations covered 1,000 overlapping pause and resume cycles per language. Neither a receiver disconnect nor a session cancellation after confirmation generated a send. Earlier parallel and sequential runs lost fixture focus intermittently. Both architectures passed a complete sequential run after per-case resource cleanup and failure reporting changes. The root cause remains open. The public update feed and verified download were exercised after a simulated cooldown test. Physical triggers, message delivery, USB removal, sleep and Intel hardware still require live verification on this build.

## Build 50

0.9.9 Beta，临时签名，未经 Apple 公证。详见[听写收音设置](WORKFLOWS.md#build-50)。

| 测试 / Test | Apple Silicon | x86_64 via Rosetta |
| --- | --- | --- |
| 策略逻辑 / Policy | 3,827 | 3,827 |
| 界面与收音策略模拟 / UI and simulated input routing | 中文 + English | 中文 + English |
| 隔离辅助功能控件 / AX controls | 39/39 | 39/39 |
| 跨进程模拟 / Synthetic flows | 71/71 | 70/71 诊断轮 / diagnostic run |

Rosetta 多次在不同环节出现焦点丢失。诊断轮仅在临时测试窗口调整事件循环和汇总方式，保留原断言，alternateFn 启动后焦点检查失败。使用原测试逻辑单独复查 alternateFn、five、returnOverride、swapFn，4 项通过。尚未取得整轮稳定通过的结果。双架构安装包通过只读挂载、包内内容、签名与 SHA-256 校验。

### 真机验证 / Live verification

在一台 Apple Silicon Mac 上使用 Codex 桌面版和 DJI Mic Mini 2 USB 接收器。先启用「仅测试启停」，再恢复普通发送和忙时插队。

| 触发 / Trigger | macOS 默认输入 / Default input | 启停 / Start & stop | 普通发送 / Send | 忙时插队 / Steer |
| --- | --- | --- | --- | --- |
| 双击 Fn / Double Fn | 内置 / Built-in | 通过 / Pass | 1 条 / Once | 1 条 / Once |
| DJI 短按 / Short press | Wireless Mic Rx | 通过 / Pass | 1 条 / Once | 1 条 / Once |

一次 DJI 启停测试在切换应用时中断，保持原输入框后补测通过。普通发送记录显示输入框已清空，插队记录显示已请求。结合当前对话实际收件及操作人反馈确认结果。收音验证依据系统默认输入和听写表现，未采集音频。应用独立输入、发射器无线链路检测和实体 Intel Mac 未验证。

Both triggers were exercised on one Apple Silicon Mac with Codex and a DJI Mic Mini 2 receiver. One DJI stop test was interrupted by an app switch and passed on a repeat with focus maintained. The send and steer results combine local event status, observed message arrival and operator feedback. No audio was captured by MicRelay. The selected system input does not prove which input a separately configured app uses.

The Rosetta diagnostic run kept the original assertions while adjusting the temporary test panel’s event loop and reporting. One case lost focus. All four affected cases passed in a separate targeted run. Full-suite reliability on Rosetta, physical Intel hardware and transmitter link detection remain unverified.

## Build 49

| 测试 / Test | Apple Silicon | x86_64 via Rosetta |
| --- | --- | --- |
| 策略逻辑 / Policy | 3,827 | 3,827 |
| 菜单、浮窗、设置 / AppKit smoke | 中文 + English | 中文 + English |
| 隔离辅助功能控件 / AX controls | 39/39 | 39/39 |
| 跨进程模拟 / Synthetic flows | 69/69 | 69/69 |

本地候选版，临时签名，未经 Apple 公证。该轮测试时的公开版本为 Beta 45。详见[异常处理与真机验收](WORKFLOWS.md#build-49)。

- **发送保护**　隔离编辑器模拟在倒计时内把 9 个字符替换成另 9 个字符。修复前请求提交 1 次，修复后收到变更通知便取消，提交 0 次。模拟接收器断开、核对中切换输入设备和无法注册编辑器监听，提交均为 0 次。
- **恢复与启动**　用模拟的 Fn 冲突验证取消旧任务及首次恢复检查。用独立进程验证第二份实例拿不到锁，首进程异常退出后可重新获取。睡眠与会话切换重叠通过状态测试。
- **更新与打包**　用项目的更新代码实连 GitHub，模拟 Build 44 可获取 Beta 45，下载文件与本地存档逐字节相同且保留隔离标记。Build 49 未提示降级。通用包通过双架构、临时签名、只读挂载、内容比对及 SHA-256 检查。

**Local candidate, ad hoc signed and not notarized.** An equal-length edit reported during the countdown now cancels the pending submission. Simulated device changes and observer failure also resulted in zero submissions. A separate process verified lock recovery after an abrupt exit. A live GitHub check downloaded the public Beta 45 for a simulated Build 44 and offered no downgrade for Build 49. The DMG matched the archived file and retained quarantine.

本轮没有向真实对话发键或提交。Fn、DJI、真实 Codex、实体 Intel Mac 和系统休眠唤醒仍需实机复测。 / Physical triggers, live Codex delivery, Intel hardware and an actual sleep/wake cycle remain unverified.

## Build 45

| 测试 / Test | Apple Silicon | x86_64 via Rosetta |
| --- | --- | --- |
| 策略逻辑 / Policy | 3,787 | 3,787 |
| 菜单、浮窗、设置 / AppKit smoke | 中文 + English | 中文 + English |
| 隔离辅助功能控件 / AX controls | 39/39 | 39/39 |
| 跨进程模拟 / Synthetic flows | 62/62 | 62/62 |

本次隔离窗口可用，复测了前两版因锁屏未能完成的跨进程流程。新增检查覆盖 10 个应用图标规格、透明边距和 12 帧模板尺寸。发布脚本验证双架构、临时签名、映像挂载、包内应用与安装说明及 SHA-256。没有对真实对话发键或提交。真实按键、系统授权拖放、实体 Intel Mac 和目标应用升级后的行为仍需验证。

The isolated fixture was available for this build. Icon checks cover ten renditions and twelve template frames. Synthetic flows do not establish actual delivery. Physical devices, permission drag and drop and a physical Intel Mac remain unverified.

## Build 44

本地候选，运行版未替换。Apple Silicon 与 Rosetta x86_64 分别运行策略测试和中英文 AppKit 测试。新增覆盖包括系统快捷键启用与禁用、Codex 自定义组合、错误配置、授权页按钮对齐、菜单栏动态与静态切换、更新版本筛选、非本仓库地址和不完整发布。测试只使用隔离偏好，不试发消息。

使用独立测试应用验证重启交接三次，确认不同进程启动后请求返回权限页。在线检查实连 GitHub，Build 37 对应可更新至 38，Build 44 当时没有更新的公开 Beta。独立更新窗口出现下载按钮。未覆盖真实安装、系统授权拖放或用户设备重启。

锁屏时两个架构的跨进程测试均未读取到隔离控件，流程停在首个模拟窗口。解锁后沿用下方 Build 43 的命令复测。Fn 和 DJI 的真实启停、发送和插队须另行验证。

Local candidate only. Isolated relaunch and live release lookup were exercised separately. Cross-process tests could not read the fixture while locked. Real permission changes, installation, hardware and delivery remain unverified.

## Build 43

**本地候选 / Local candidate · macOS 27.3.1**

| 验证 / Verification | Apple Silicon arm64 | x86_64 via Rosetta |
| --- | --- | --- |
| 逻辑 / Policy | 3,787 passed | 3,787 passed |
| 设置、菜单与浮窗 / UI smoke tests | 中文 + English | 中文 + English |
| 跨进程辅助功能控件 / AX controls | 0/39，待复测 | 0/39，待复测 |
| 隔离模拟 / Synthetic flows | 首个窗口不可用 | 首个窗口不可用 |

本轮锁屏时读不到隔离窗口，Build 42 的 arm64 对照也未能读取。Build 43 新增的提交前策略检查已独立通过。跨进程流程没有通过验收，不能用旧版成绩代替。解锁后依次运行下列命令。每种架构应读到 39 个控件并完成 62 条流程。新增用例覆盖普通发送、排队与两条插队路径在执行前失去许可或出现键鼠输入的情况。

The isolated child window was unavailable while the screen was locked, including the Build 42 arm64 comparison. Run the suites sequentially in an unlocked session. Expect 39 AX controls and 62 synthetic flows per architecture. Real Fn, DJI, Codex delivery, physical Intel and macOS 14 remain unverified.

```sh
./Tools/test-accessibility.sh arm64
./Tools/test-flow.sh arm64 synthetic
./Tools/test-accessibility.sh x86_64
./Tools/test-flow.sh x86_64 synthetic
```

## Build 42

**0.9.9 Beta · 本地候选 / Local candidate**　macOS 27.3.1

| 验证 / Verification | Apple Silicon arm64 | x86_64 via Rosetta |
| --- | --- | --- |
| 逻辑 / Policy | 3,733 passed | 3,733 passed |
| 设置、菜单 / Settings and menu | 中文 + English | 中文 + English |
| 隔离辅助功能控件 / Isolated AX controls | 39 passed | 39 passed |
| 独立进程模拟 / Synthetic flows | 57 passed | 57 passed |

- 两种架构分别串行跑模拟流程。新增的仅菜单用例验证能启动一次，缺少菜单项时零动作。模拟不发真实键盘事件。规则测试覆盖两种格式、重复项、越权字段、容量限制、旧规则冲突和发送隔离。
- 接收器测试使用合成事件，包含长按、延迟、乱序、断开和多个匹配接口。没有打开实物接收器。新增接收器仍需单独核实。打包工具验证双架构、临时签名、镜像、只读挂载内容和 SHA-256。
- 尚待实测真实 Fn、DJI、Codex 回执、规则文件选择器、热插拔和系统授权。实体 Intel 与 macOS 14 未复测。既有草稿保护和忙时操作的真人结果见 Build 37，仅作历史参考。
- The synthetic suite exercised both the explicit Edit command and the missing-command refusal. USB inputs were simulated. Real Fn and DJI, delivery, permission changes, file dialogs, hot plugging, physical Intel and macOS 14 remain unverified for this candidate. The universal image is ad hoc signed and has no Apple notarization.

## Build 38

**0.9.9 Beta · 公开基线 / Public baseline**

| 验证 / Verification | Apple Silicon arm64 | x86_64 via Rosetta |
| --- | --- | --- |
| 逻辑 / Policy | 3,636 passed | 3,636 passed |
| 菜单与设置 / Menu and settings | 中文 + English | 中文 + English |
| 隔离辅助功能控件 / Isolated AX controls | 39 passed | 39 passed |
| 独立进程模拟流程 / Synthetic child-process flows | 55 passed | 55 passed |

- macOS 27.3.1。首次并行测试中，Rosetta 有一轮未确认启动，工具栏已出现，无法确认具体原因。加入启动期间焦点缺失的保护并减少测试窗口重复查询后，两套完整流程分别串行通过。没有放宽发送、焦点身份或超时断言。真实冷启动、实体 Intel、macOS 14 和长时间运行仍需验证。
- 控件准备前只在原 Codex 进程的普通窗口内处理系统明确报告缺少焦点元素的情况。等待过程中更换输入框、出现安全字段或用户操作，均不能据此获得发送权限。出现启动焦点空档时本轮改为手动。模拟的恢复与启动空档均为一次启动、一次停止、零次提交。
- 插队后工具栏临时获得焦点的模拟流程只发出一次 ⌘Return。原输入框恢复且持续清空才显示清空。无法确认时显示查看对话，仍有可提交文字时提示核对。未读取对话内容或用服务器回执作判断。

On macOS 27.3.1 a parallel Rosetta run initially missed a startup confirmation despite an available toolbar. Its exact cause is unknown. After handling startup focus gaps and removing a redundant fixture lookup, both complete suites passed separately. Recovered starts stopped without submitting. Temporary toolbar focus after steering resulted in one Command-Return and no fallback. These tests do not establish live hardware support or message delivery.

**真人基线 / Live baseline · Build 37** — Codex 26.1218.51550, Enter to send, Queue by default. 双击 Fn 和单次短按 DJI 各验证启停、普通发送和插队。首次出现焦点识别失败，启停复测通过。四条提交由使用者确认全自动，各收到一次。两次插队都未确认本机输入框清空。The initial focus failure resolved on retest. Both Fn and DJI passed stop-only, idle sending and busy steering. All four submissions arrived once without manual input. Neither steer confirmed local clearing. Build 38 still requires live retesting.

## Build 29 · 历史覆盖 / Historical test environment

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

## Build 30

**工程取舍 / Platform policy.** Apple Silicon 为主要验证环境。继续发布通用构建的前提是同一套源码和工具链能完成双架构验证。Intel 只做兼容维护，若 SDK 不再支持、依赖要求分叉或无法验证，再评估停止新构建。Rosetta 模拟运行不等于实体机验收。Apple Silicon is primary. Keep Intel as a compatibility target while one toolchain can build and verify both slices. No physical Intel Mac validation is implied.

**外观 / Appearance.** macOS 26+ 搭配支持新 API 的 SDK 时，使用原生玻璃侧栏和展开面板材质。较早系统保留 AppKit 布局与矢量高光。水滴使用独立绘制的形状，保持贴边，点按时仅展开。降低透明度时使用不透明设置，减弱动态效果时停用弹性动画。静态预览不反映桌面背景的实时折射。Native glass requires macOS 26+ and a compatible SDK. Older systems keep the AppKit layout. The droplet is vector artwork. Check Reduce Transparency and Reduce Motion separately on device.

### Windows 11 x64 可行性 / Feasibility

**状态 / Status.** 只有只读检测工具，没有 Windows 客户端。以下是建议的实机验证顺序。The diagnostic is an inventory tool only. No Windows client, keyboard interception, speech processing or sending is provided.

1. **普通快捷键和应用匹配。** 借鉴 [PowerToys Keyboard Manager](https://learn.microsoft.com/en-us/windows/powertoys/keyboard-manager) 的按应用配置，使用 [RegisterHotKey](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-registerhotkey) 和 MOD_NOREPEAT。冲突时保留旧设置。前台进程、窗口和编辑器分别验证。不要把 macOS bundle ID、按键码或授权复制到 Windows。不要预设 Fn 可见。
2. **手动听写。** 先在普通文本框中验证 [Win + H](https://support.microsoft.com/en-us/accessibility/windows/use-voice-typing-to-talk-instead-of-type-on-your-pc)。需要联网、可用麦克风和输入焦点。按微软提供的听写控件停止，不依赖第二次按 Win + H。首阶段不自动提交。
3. **设备核实。** 在 Windows 本机会话中用 64 位 Python 3 运行下方命令，分别记录未接入、接入、拔出和重连后的匹配集合数。只查询 [设备列表](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getrawinputdevicelist) 和 [HID 信息](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getrawinputdeviceinfow)。仅匹配 DJI 2CA3、4011 或 4008，消费控制页 0C、集合 01。不读取序列号、音频、按键报告、窗口或文本。0 表示未匹配，多于 1 不自动选择。[Raw Input](https://learn.microsoft.com/en-us/windows/win32/inputdev/about-raw-input) 能区分设备，单独验证短按事件和系统音量副作用后再考虑接管。
4. **提交保护。** 以后单独验证 [UI Automation](https://learn.microsoft.com/en-us/windows/win32/winauto/uiauto-uiautomationoverview) 对编辑器、空草稿、录音状态和唯一操作的可见性。因 [SendInput 的权限限制](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendinput)，不对高权限窗口注入。不沿用 Mac 插队键，不提权补救，状态不明只保留文字。

Run the first command with 64-bit Python in a local Windows session. Compare counts before connecting, after connecting, and after unplugging. A match only identifies a candidate HID collection. The second command tests synthetic data without accessing hardware. No third-party packages are required.

~~~sh
py -3 Tools/windows_probe.py
python3 -B Tools/windows_probe.py --self-test
~~~

## Build 34 · 0.9.6 Beta · 本地候选 / Local candidate

| 能力 / Capability | 支持边界 / Scope |
| --- | --- |
| 前台 / Active app | 按触发时的前台应用解析，设置页显示打开时的快照。 Settings shows a snapshot. The trigger resolves the current target. |
| 固定 / Fixed target | 固定应用优先。窗口锁失效需重新选择。 A fixed target takes priority. An invalid window lock requires reselection. |
| Codex | 仅默认原生路径支持本机选择的自动提交。忙时从排队反向插队仍限定已验证版本和回车配置。 Only native default mode can submit. Alternate steering requires the verified build and binding. |
| Antigravity / Generic | 手动发送。系统听写由系统结束，按钮模式需要唯一可识别的控件。 Manual send only. Finish macOS Dictation via the system. Button mode requires an unambiguous control. |
| 回执 / Feedback | 请求和清空分开记录，无法证明服务端接收。切换前台不会再次提交。 A request and a cleared editor are distinct signals. Neither confirms server receipt. No retry on app change. |

以 Build 33 的两种来源、两种提交场景作为回归基线。Build 34 的原生 arm64 与 Rosetta x86_64 检查仅覆盖模拟控件和隔离子进程。真人听写、实体 Intel 设备、最低系统版本和 Windows 实机仍需独立验证。见[验收方法](WORKFLOWS.md)。

Build 33 is the four-run live baseline. Build 34 uses isolated controls and child processes on arm64 and x86_64 under Rosetta. Physical triggers, real delivery, an Intel Mac, the minimum OS and Windows hardware need separate checks. [Verification steps](WORKFLOWS.md).

## Build 35

**0.9.7 Beta · 本地候选 / Local candidate**　“添加应用”只在点开时按已知标识向 macOS 查找应用。目录有 30 项，不写入应用清单。选择条目不会启动应用或更改规则。已启用的全局范围和已有规则仍然生效。下表是建议路径，不能视为逐款真人验收。

The 30 entries are discovery hints. The lookup runs locally when Add app opens. Selecting an entry does not launch it or write preferences. Existing rules and global scope still apply. The following routes are recommendations, not per-app certification.

| 应用 / Apps | 推荐路径 / Recommended path | 边界 / Limits |
| --- | --- | --- |
| Codex | 原生默认 / Default native | 本机明确启用后才可提交，反向插队仍检查版本与键位。 Opt-in submission with existing checks. |
| Antigravity | 实验原生或系统听写 / Experimental native or macOS | 仅手动发送。 Manual send only. |
| ChatGPT、Gemini、Copilot、Claude、LM Studio、WorkBuddy AI | 系统听写 / macOS Dictation | 使用提示词输入框，不接管通话。 Use a prompt field, not a call. |
| 备忘录、文本编辑、Word、WPS、Obsidian、Notion | 系统听写 / macOS Dictation | 先定位正文。 Focus the document. |
| 微信、企业微信、飞书、钉钉、邮件、信息、Teams、Slack、Discord、Telegram、QQ | 系统听写 / macOS Dictation | 确认收件人，不代点发送。 Check recipients and send manually. |
| Safari、Chrome、Edge、Firefox | 系统听写 / macOS Dictation | 不区分站点。 Applies across websites. |
| VS Code、Cursor、OpenCode | 系统听写 / macOS Dictation | 仅普通编辑或对话输入区。避开内置终端。 Use text or chat fields. Avoid integrated terminals. |

同名应用按标识区分。目录中的 ChatGPT 使用 `com.openai.chat`，原生 Codex 路径仅匹配 `com.openai.codex`。若后者在系统里也显示 ChatGPT，请核对应用下拉框的标识提示。普通应用的“识别听写按钮”仅供明确的开始和停止听写控件使用。配置文件不能授权原生快捷键或自动发送。

Names may overlap. Check the identifier in the app selector tooltip. ChatGPT uses `com.openai.chat` in the directory. Only `com.openai.codex` selects the Codex adapter. Generic button detection requires explicit dictation controls. Importing rules cannot grant native key dispatch or submission.

系统听写依赖目标应用可编辑区域及系统支持。Apple 列出从“编辑”菜单启动听写的方式。[Apple 听写说明](https://support.apple.com/en-gb/guide/mac-help/mh40584/27/mac/27) Gemini 和 Copilot 也有各自的语音交互入口。目录中的系统听写规则不会启动这些语音会话。[Google Gemini Mac 帮助](https://support.google.com/gemini/answer/17011627?hl=en-8) · [Microsoft Copilot Voice](https://support.microsoft.com/en-us/microsoft-365-copilot/use-your-voice-to-chat-with-microsoft-365-copilot)

## Build 36

**0.9.8 Beta · 按应用自检 / Check setup**

在应用规则页选择一个应用，点右上角的“兼容性自检”。按报告顶部的应用标识确认对象。切换对象、更改快捷键或授权后重新打开报告。自检不会启动目标、切换窗口、注册按键、请求权限或试发消息。

| 检查项 / Check | 可核对 / Checked | 仍需现场验证 / Verify separately |
| --- | --- | --- |
| 目标 / Target | 注册应用的精确标识、规则、暂停、固定目标与窗口有效性。 Exact bundle match, rule and pin. | 同名副本、实际对话、光标。 Running copy, conversation and cursor. |
| 权限与设备 / Access & device | 辅助功能，启用 DJI 时的输入监控及已知接收器状态。 Accessibility and optional DJI access. | 接收器短按、收音、断连恢复。 Button, audio source and recovery. |
| 触发 / Trigger | 所选应用覆盖键、全局键、Fn 占用与悬浮按钮。 Shortcut priority, Fn conflict and panel. | 目标中的快捷键冲突、输入法和系统听写是否可用。 Live shortcut conflicts, input methods and macOS Dictation. |
| 听写与提交 / Dictation & submission | 当前方式、测试模式、发送策略和适用的 Codex 键位与版本检查。 Mode, test-only state and applicable Codex checks. | 控件、草稿、停止、焦点和实际送达。 Controls, drafts, stop, focus and receipt. |

Choose an app in App rules and click **Check setup**. Verify its bundle ID. Reopen the report after changes. The report never opens the target, switches windows, registers keys, requests permission or sends a message. An installed copy can differ from the running app. Start with **Controls → Test without sending** in an empty editor. All live checks still apply.

## Build 37

**0.9.9 Beta · 发送保护与焦点恢复 / Send protection and focus recovery**

- Codex 普通自动发送需在桌面端明确选择回车发送。自检和运行时共用同一检查。在当前支持的配置格式中，需有唯一的 `[desktop]` 和 `composerEnterBehavior = "enter"`。设置缺失、不明确、无法读取或有回车键冲突时，保留文字供手动确认。在应用设置里确认后再打开自检，无需手改配置文件。缺少用户快捷键文件本身不代表已选择回车发送。
- 普通发送不要求忙时排队。只有遇到唯一的排队动作且已选择插队时，才另外检查已验证桌面版本、排队设置和组合键。检查未通过不会改用另一种按键。确认或倒计时期间改变设置，最终发键前会重新检查。自检无法确认实际送达。
- 焦点恢复只请求一次。应用、窗口、输入、权限变化或重新触发取消等待时，请回到原对话核对录音和文字。取消等待不会替用户停止原有录音。窗口内换对话仍可能复用同一控件，切换前请结束听写。

Normal automatic sending requires an explicit Enter-to-send setting in the Codex desktop app and an available Return key. Check setup and dispatch share the same policy. Missing or ambiguous evidence leaves the draft for manual review. Busy steering via Command-Return also requires a verified app version, queue mode and bindings. The final decision is checked again after confirmation or a countdown. No fallback key is sent. If focus recovery is canceled, check the original recording and draft. Finish dictation before switching chats within one window.
