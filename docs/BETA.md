# MicRelay 0.9.9 Beta · Build 68

当前开发线回到测试阶段，保留已有 GitHub 1.x 发布记录、校验文件和标签。0.9.x 是测试版编号，不是对 1.3.1 的自动升级。已安装用户无需降级。Build 号继续递增，后续公开版本不得重复使用已有标签。再次发布正式版时，版本号应高于既有公开版。

## Build 68

在 Build 64–67 的基础上，默认推荐 DSH 使用 Mac 系统听写（手动发送），原生按钮规则改为实验选项。DSH 0.4.0-rc.2 已能定位原生录音按钮，但实测点击后未启动录音，完整 Fn/DJI 启停仍待验证。Codex 规则不受影响。

Builds on Builds 64–67 by recommending macOS Dictation for DSH (manual send) and keeping native-button rules experimental. MicRelay can locate the recording button on DSH 0.4.0-rc.2, but clicking it did not start native recording. Full Fn/DJI start-stop checks remain pending. Codex rules are unaffected.

## Build 67

新增 DeepSeek Harness 中英文原生录音按钮配置。按应用启用，停止后由 DSH 转写，手动发送。未启用自动提交或插队。原有固定目标与 Codex 规则保持不变。

DeepSeek Harness can opt into native recording and transcription with Chinese or English controls. Review and send manually. Auto-send and steering remain disabled for DSH. Existing pins and Codex rules are unchanged.

## Build 66

固定 Codex 后切回应用时，如果系统暂时没有返回焦点，MicRelay 会在同一个窗口内短暂等待。仅在未锁定窗口、只有一个普通窗口且能确认输入框时继续。这次听写停止后保留文字，请手动发送。

When switching back to pinned Codex, MicRelay briefly waits in the same window if macOS reports missing focus. Recovery requires a single standard window, no window lock and a confirmed editor. Dictation recovered this way leaves the text for manual sending.

## Build 65

在「应用规则」选择已启用的应用，点「固定此应用」。在其他应用中双击 Fn、短按 DJI 或使用目标的快捷键，MicRelay 会先切回固定应用。点「跟随前台」即可取消固定，保留原有规则。例如，固定 Codex 后，若已有唯一窗口且当前对话输入框就绪，一次触发即可切回并开始听写。刚启动或无法确定窗口时，请选好对话、点入输入框再触发。使用系统听写的应用切回后需要再触发一次。固定应用不会固定对话，也不会开启自动发送。

In App rules, select an enabled app and click **Pin this app**. Double Fn, a short DJI press or the pinned app’s shortcut brings it forward from another app. Click **Follow active** to unpin it and keep its rules. With Codex pinned, one trigger can bring it forward and start dictation when a single window and its chat editor are ready. After launch or if the window is ambiguous, select the chat, focus the editor and trigger again. Apps using macOS Dictation need another trigger after switching. Pinning an app does not pin a chat or enable auto-send.

## Build 64

Codex 首次定位时，焦点在网页上就只查这一页。找不到输入框或同时找到多个时，请点入目标输入框。恢复焦点或检测到草稿时，停止后会短暂提示手动发送。具体原因可在「最近操作」查看。

When a Codex web view has focus, MicRelay looks for an editor only on that page. If it finds none or several, click the intended editor. After focus recovery or draft protection, a brief reminder asks you to send manually. Recent Activity shows why.

## Build 63

首次切回 Codex 时，若焦点短暂停在页面，MicRelay 会等待同一窗口中的输入框稳定。恢复后仅启停，保留文字供手动发送。新增桌面版 26.1218.102019 的 ⌘Return 插队支持，仍要求回车发送、默认排队且快捷键无冲突。

When Codex briefly focuses the page, MicRelay waits for a stable editor in the same window. Recovered sessions leave text for manual sending. Desktop 26.1218.102019 now supports ⌘Return to steer with Enter to send, Queue by default and no conflicting binding.

## Build 62

首次定位和短暂失焦共用同一套检查。已识别的输入框若被替换，立即取消。恢复焦点后保留文字，由你手动发送。正常启停、自动发送和插队的设置不变。

Initial focus and transient focus loss share the same checks. If a known editor changes, recovery stops immediately. Recovered sessions keep the draft for manual submission. Normal start, stop, auto-send and steering settings stay unchanged.

## Build 61

Codex 首次触发后，若原窗口短暂缺少焦点，MicRelay 会短暂等待同一输入框连续两次出现。恢复后仅启停听写，文字保留供手动发送。窗口、输入框或输入操作改变时取消。

If focus briefly disappears after the first Codex trigger, MicRelay waits for two consecutive observations of the original editor in the same window. Recovered sessions leave text for manual submission. A different editor, window or new input cancels recovery.

## Build 60

「任务忙时」按当前前台应用或固定目标的能力显示。只有目标支持自动提交且已启用时才显示。标签与菜单文字对齐，手动、排队、插队三个按钮等宽。

The Busy picker follows the foreground app or pinned target. It appears only when the target supports auto-send and it is enabled. The label aligns with menu text, and Manual, Queue and Steer have equal widths.

## Build 59

未配置的应用显示加号，已停用的应用显示手掌。两者都不会因鼠标经过而展开。切换应用时若暂时找不到前台目标，浮窗显示等待状态，点按不会开始听写。窗口锁定失效时单独提示重新锁定。 发送保护和应用规则保持不变。

Unconfigured apps show a plus sign and disabled apps show a hand. Neither expands on hover. If the foreground app is unavailable during a switch, the panel waits and a click cannot start dictation. A lost window lock has its own prompt. Submission checks and app rules are unchanged.

## Build 58

- 手掌菜单可为当前应用启用系统听写或停用并静默提示。右键可停用。已停用应用不再悬停展开。修改规则不启动听写。
- 浮窗移开指针后更快收拢，贴边缩成水滴。录音、待确认和倒计时保持展开。支持「减少动态效果」。
- 首选麦克风列表按名称排序并移除重复的内置选项，补充无障碍说明。
- [验证范围](COMPATIBILITY.md#build-58) · [操作说明](WORKFLOWS.md#build-58) · [发布说明](../RELEASE.md)

## Build 57

- **首选麦克风配置**：在「操作与设备 → 听写收音 → 按触发方式」下新增「首选麦克风…」，可选用 Apple EarPods 或系统识别的其他输入。DJI 短按继续使用接收器，双击 Fn、快捷键和悬浮按钮使用首选设备，未配置时沿用内置麦克风。
- 首选设备离线时默认阻止启动，可勾选「离线时改用内置麦克风」；重连后下一次听写重新选回。设置只保存设备 UID 摘要与回退开关，不随应用规则导出。耳机线控暂未映射。

## Build 45

- 采用薄荷钛黑图标。通用安装包包含十个 macOS 图标规格和轻量界面资源。菜单栏使用独立的单色轮廓，动态声波沿用听写状态，不读取音量。
- 中文与英文封面、权限页、操作与设备、应用规则、悬浮窗和菜单动画已更新。参阅[发布说明](../RELEASE.md)和[测试范围](COMPATIBILITY.md#build-45)。
- 通过设置侧栏手动检查后续测试版。当前安装包为临时签名，未经 Apple 公证。

## Build 44

- 「权限与检查」列出辅助功能、DJI 输入监控、Fn 和快捷键。可打开对应设置、拖动当前副本、重新检查和重新打开应用。系统授权仍由本人操作。
- 「菜单栏 → 单色菜单栏图标」隐藏彩色状态点。确认听写后显示声波，减少动态效果时保持静止。应用图标暂时沿用原版。
- 「设置 → 检查更新」仅在用户点击时访问本项目的公开 GitHub 发布列表。只考虑更新的 0.x Beta。下载和安装分开，保留原版和回退包。
- 参阅[验证范围](COMPATIBILITY.md#build-44)和[使用说明](WORKFLOWS.md#build-44)。

## Build 43

- 听写测试期间，常用页、菜单和展开的悬浮窗显示测试状态。结束前会提示是否恢复 Codex 自动发送。按键计数和听写测试同时开启时，先结束计数，听写测试仍保留。
- 普通发送、排队按钮、插队按钮和快捷键插队共用提交前检查。若操作、输入、焦点或授权改变，取消本次提交，不自动重试。
- 超过一秒才收到的 Fn 手势不触发。同型号多接收器与断开分开提示。保留原有设备列表和规则格式。
- 本地候选，暂不替换运行版。参阅[验证范围](COMPATIBILITY.md#build-43)。

## Build 39–42

| 构建 | 目标 | 验收重点 |
| --- | --- | --- |
| 39 | 常用页引导下一步 | 权限、应用和测试入口，测试结束恢复发送偏好 |
| 40 | 拆分职责 | 控件识别、菜单、系统听写和规则文件独立维护 |
| 41 | 配置多个应用 | 分组导入导出、仅菜单听写、旧格式兼容 |
| 42 | 接收器保护 | 拒绝过期与乱序报告，断开清空，同型号多接收器暂停触发 |

仅本地候选。参阅[配置与回退](WORKFLOWS.md#build-42)和[验证范围](COMPATIBILITY.md#build-42)。公开基线仍为 Build 38。

## Build 38

本版处理 Codex 启动时焦点缺失和插队后的反馈。优先核对[当前测试证据](COMPATIBILITY.md#build-38)、[发布说明](../RELEASE.md)和[回归步骤](WORKFLOWS.md#build-38)。下方各节按历史版本保留。

## Build 29

- 新增按应用录入快捷键、菜单忙时快切和手动打开常用对话。默认继续跟随前台。应用快捷键、对话 UUID 和发送偏好不随规则导出。
- 双击 Fn 和 DJI 单次短按各完成仅启停、空闲自动发送、忙时自动插队一次。仅限已验证的 Codex 版本与设置，其他应用仍手动发送。
- [Build 29 发布说明](https://github.com/roanpy/MicRelay/releases/tag/v0.9.4-beta.29) · [自动化覆盖和真人验证](COMPATIBILITY.md) · [按应用设置](WORKFLOWS.md)

## Build 28

- 悬浮图标保留防风毛套、侧键和声波灯。高级页可调浮窗背景不透明度，默认 88%，系统「降低透明度」优先。
- 已发出请求但无法确认输入框恢复时，短暂显示请求类型和核对提醒。切换应用或输入框刷新都可能中断确认。没有服务端送达回执，切勿根据提示重复发送。
- [Build 28 发布说明](https://github.com/roanpy/MicRelay/releases/tag/v0.9.4-beta.28) · [自动化覆盖和真人验证](COMPATIBILITY.md)

## Build 27

- 0.9.4 的双击 Fn 和 DJI 两次独立短按均已由使用者确认可启停。Build 26 在 Codex 忙时只显示排队的场景中保留了转写，未提交。
- 自动发送开启且选择插队引导时，遇到唯一排队动作会核实 Codex 桌面版 26.1218.51550、明确的回车发送及默认排队设置、快捷键覆盖。通过才使用一次 ⌘Return 请求插队。其他版本和未知设置保留文字。匹配原生插队按钮时仍用该按钮。普通发送路径不变。
- [浮窗预览](previews/comparison-zh.png) 展示深浅色。外观跟随 macOS，启停测试不再把焦点变化显示为取消发送。
- Build 27 在 Codex 桌面版 26.1218.51550 上完成四次实测。双击 Fn 和短按 DJI 按键分别测试空闲自动发送、忙时插队，每次当前对话均收到一条消息，使用者确认没有手动发送。尚未验证其他版本及长期稳定性。

## Build 26

[功能清单、测试顺序及证据](STAGES.md) · [操作页预览](previews/actions-zh.png)

首次使用建议先打开“仅测试启停”，再依次验收再按确认和倒计时。退出后临时测试开关恢复。旧版已经授权自动提交的用户可能沿用核对后立即发送。窗口锁不能区分同一窗口内的多个会话。以下各节按版本保留，旧版行为以对应编号为准。

## 使用前

- 测试包临时签名、未经 Apple 公证。退出并备份旧版后再切换，不同时运行。两版使用相同应用标识和偏好。检查自动发送和忙时处理，不能假定旧用户也默认关闭。
- 第一次只用空白、没有附件的专用测试对话。敏感对话、录音时需要打字、切换窗口或粘贴内容时，关闭自动发送。已启动的听写由目标应用控制，退出 MicRelay 后也要确认波形消失。
- 如果只验证键盘，先确认辅助功能。使用 DJI 按键时再确认输入监控。不要因为麦克风能录音就认定按键已接管。

## 正式发布前的重点

| 优先级 | 当前缺口 | 通过条件 |
| --- | --- | --- |
| P0 | Build 29 已通过单轮真实发送，仍需多轮复测。系统接收回车和输入框恢复都无法证明服务端送达 | 在指定空白会话逐次核对 Fn 和 DJI 的实际送达数量，重复、错窗、未授权发送均为零 |
| P0 | 录音中的按键与粘贴可能混入转写。本版在启动前记录事件计数，不能识别所有软件注入、输入法和附件变化 | 验证中文输入法候选、粘贴、拖放、已有附件、单字草稿、录音中编辑。无法确定来源时降为手动。不得为此收集输入内容 |
| P0 | 切换会话可能复用编辑器，首页也可能出现可编辑框 | 对同窗换会话、侧栏切换、快捷键切换、未选会话和弹窗逐项验收。不能证明目标一致时仅停止 |
| P0 | 停止后丢失焦点、转写失败或提交后网络异常 | 不重复发送。区分录音未停止、未发送、请求结果未知，保留可恢复的文字 |
| P1 | 快捷键覆盖、队列和插队因客户端版本而异 | 分别测试空闲、回复中、取消任务、队列已有消息。只操作当次新输入，不推进旧队列 |
| P1 | 耳机、外接麦和系统输入设备可能独立切换 | 分开显示音频来源与按键连接。覆盖拔插、静音、睡眠、锁屏、重连和普通音量键恢复 |
| P1 | 临时签名升级反复授权 | 验证干净安装、旧偏好迁移、回退与撤销授权。发布前评估稳定签名及公证 |
| P1 | 第三方编辑器或嵌入终端无法可靠识别 | 分别验证 Antigravity、浏览器、微信、邮件、IDE。默认手动，无法识别时不触发。保留按应用停用 |
| P2 | 状态、可访问性及维护成本 | 验证 VoiceOver、键盘访问、深浅背景、多屏缩放、长文案截断。诊断只记录用户主动导出的非内容状态 |

## 版本决策

Build 22 新增录音期间输入保护、弹窗检查和输入框恢复复核。验收需确认正在运行 Build 22 或以上版本，旧版无法验证这些分支。P0 未完成前不承诺稳定自动提交，不扩大自动发送应用范围。详细步骤见[交互验收](INTERACTION.md)与[跨应用方案](WORKFLOWS.md)。

## Build 26 本地交付

本地 DMG 已只读挂载、核对应用与安装说明并推出。ZIP 已解包比对。两包均验证 SHA-256，应用双架构临时签名校验通过。未公证，未公开发布。更新时应保留原安装目录，只运行一个副本。回退时先退出新版，再恢复旧副本并复核原有自动提交选项。窗口锁和临时测试开关不能作为旧版保护。

## Build 25 验收范围

新应用可用系统听写或通用听写按钮规则，无须编译新版本。配置后关闭设置再打开，确认应用仍能选择。移除后核实已恢复对应默认方式。核对近似标识、终端、密码框、单行输入框、多个按钮、焦点切换、退出和睡眠。预设能力不得继承到新增应用。真实应用、按键及发送仍需独立验收。

## Build 24 验收范围

在高级设置中分别选择 Codex 和 Antigravity。仅切换选择器时不改变任一应用的规则。先验证两者的 Fn、DJI 同源开始和停止，随后验证切换到另一应用、同应用弹窗、无输入焦点、设备断开及停止超时。Antigravity 原生模式默认不启用，始终手动发送。不借用 Codex 的 Esc、Return、排队或插队。缺失明确语音操作时不猜测。实际表现尚待真人测试。

## Build 23 验收范围

默认仅 Codex 和显式配置的应用。实机需验证切到未配置应用时快捷键和 DJI 音量键释放，切回后恢复，跨应用不提交，Antigravity 单独开启后只听写。

## Build 22 验证记录

arm64 原生和 x86_64 经 Rosetta 各通过 2,068 项逻辑检查、中英文菜单和浮窗冒烟测试、30 个隔离 AppKit 控件检查。隔离编辑器在两种架构中各收到一个定向 Return，物理按键累计数在该次测试中未变。计数分支测试覆盖普通物理按键增量、鼠标增量、触发来源和计数回绕。弹窗规则使用模拟属性测试。实际设备在真实对话中的表现尚待确认。

通用包已解压比对，两个架构通过本机临时签名校验。未公证。尚未验证物理 Intel Mac、真实 Codex 送达、Fn 和 DJI 新版端到端行为，也未验证切换同窗复用编辑器时的所有情形。

## Build 24 本地验证记录

Apple Silicon 原生和 Rosetta x86_64 各通过 2,136 项逻辑检查、中英文菜单与设置检查、37 个隔离 AppKit 控件检查。分别在独立编辑器中收到一次定向 Return，物理按键计数未变。Control + M 仅检查生成事件的键码和修饰键，以及模拟控件的选择条件，没有向真实应用发键。通用 ZIP 已核对 SHA-256、解压内容、双架构及临时签名，未公证。未验证物理 Intel Mac、真实 Antigravity 工具栏、Codex 送达、双击 Fn、DJI 实体按键或系统重新授权。

## Build 25 本地验证记录

Apple Silicon 原生与 Rosetta x86_64 各通过 2,214 项逻辑检查、中英文设置测试和 39 个隔离 AppKit 控件检查。模拟第三方应用覆盖规则去重、设置重开、移除、近似应用标识及预设能力隔离。通用 ZIP 已核对 SHA-256、解压内容、架构与临时签名。未公证。尚未通过系统文件选择器和真实第三方应用完成按键实测。中英文规则预览使用虚构示例，不包含设备信息。
