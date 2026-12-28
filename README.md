<div align="center">

<img src="docs/previews/cover-zh.png" width="100%" alt="MicRelay · Mac 听写遥控器">

# MicRelay · Mac 听写遥控器

**简体中文** · [English](README.en.md)　·　[**下载通用安装包**](https://github.com/roanpy/MicRelay/releases/download/v0.9.9-beta.56/MicRelay-0.9.9-beta-build56-universal.dmg)　·　[SHA-256](https://github.com/roanpy/MicRelay/releases/download/v0.9.9-beta.56/MicRelay-0.9.9-beta-build56-universal.dmg.sha256)　·　[更新记录](https://github.com/roanpy/MicRelay/releases/tag/v0.9.9-beta.56)

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-142630?logo=apple)
![Universal](https://img.shields.io/badge/Apple_Silicon_%2B_Intel-Universal-13665d)
![Beta 56](https://img.shields.io/badge/0.9.9-Beta_56-13665d)
[![MIT](https://img.shields.io/badge/license-MIT-142630)](LICENSE)

</div>

用 Mac 自带麦克风就能开始。在 Codex 里双击 Fn，说完再双击。也可以用 DJI 发射器、自己设的组合键或悬浮按钮。**默认把文字留给你检查**，需要时再为 Codex 开启自动发送。

> **安装前请注意**　当前测试版采用临时签名，未经 Apple 公证。请先核对下载来源和校验值。

**Beta 56 的变化**　听写停止后，若已出现可提交文字，焦点或停止状态丢失、稳定性检查间隔达到 0.9 秒都会取消本轮自动发送。先看原对话，再决定是否手动发送。

[安装](#install) · [第一次听写](#start) · [听写收音](#input) · [菜单栏与悬浮窗](#menu) · [Codex 发送与插队](#codex) · [其他应用](#apps) · [常见问题](#faq)

| 我想做什么 | 怎么用 | 停止后 |
| --- | --- | --- |
| 给 Codex 口述一段需求 | 进入原对话，在空白输入框触发听写 | 默认保留草稿，可选确认后发送或倒计时 |
| Codex 工作时补充一句 | 录音前在菜单栏选择「排队」或「插队」 | 根据可用动作请求排队或引导当前任务 |
| 给备忘录或其他编辑器输入文字 | 在应用规则里启用系统听写 | 自己确认、编辑和发送 |
| 离开键盘也能启停 | 连接 DJI USB 接收器，每次短按一下配对键 | 可按触发方式切换系统输入，停止后沿用应用规则 |

下图使用示例配置展示同一次听写的两种结果。

<p align="center"><img src="docs/previews/comparison-zh.png" width="680" alt="自动发送和手动核对的浮窗示例"></p>

<a id="install"></a>

## 安装

macOS 14 及以上，通用 DMG 包含 Apple Silicon 和 Intel 两种架构。当前为独立测试版，保留 [1.3.1 历史版本](https://github.com/roanpy/MicRelay/releases/tag/v1.3.1)。暂无 Windows 客户端。

**临时签名，未经 Apple 公证。** macOS 可能阻止打开。下载 DMG 和同名校验文件，在下载目录执行以下命令。若校验不符，请勿安装。系统拦截时可审查源码后在本机构建。

```sh
shasum -a 256 -c MicRelay-0.9.9-beta-build56-universal.dmg.sha256
```

退出并备份原应用，打开映像，将 MicRelay 拖入「应用程序」，推出映像后启动。只运行一个副本。升级沿用已有偏好，**请先核对自动发送设置**。若需要回退，退出新版并恢复已备份的应用。

<a id="start"></a>

## 第一次使用

1. **授权。** 打开「设置 → 权限与检查」。启用辅助功能。只有使用 DJI 按键才需要输入监控。点「打开设置」，把授权卡片上的图标拖进列表，或用「＋」选择正在运行的 MicRelay。打开开关后回来点「重新检查」，必要时点「重新打开应用」。
2. **选一种触发方式。** 先试悬浮按钮，或在「常用」里打开双击 Fn。点「测试听写」暂时禁止自动发送。按键计数只用于检查接收器，不能代替听写测试。
3. **试一句话。** 回到已有对话，点空输入框。触发一次，看到波形后说话，等文字稳定再用同一种方式停止。波形消失且文字保留即通过。结束测试前核对原有发送设置。
4. **按应用检查。** 在「应用规则」里选中应用，点「兼容性自检」。也可以在「权限与检查」里查看 Codex 听写、回车发送和插队的按键设置。检查不会启动录音或发送消息。

<p align="center"><img src="docs/previews/settings-zh.png" width="48%" alt="常用设置"> <img src="docs/previews/access-light-zh.png" width="48%" alt="权限和快捷键检查"></p>

| 触发方式 | 设置与操作 |
| --- | --- |
| 双击 Fn / 🌐 | 在系统「键盘」里把单按设为无操作，听写改用其他快捷键，再在 MicRelay 启用。快速轻按两次，每次都松开。系统占用或状态不明时改用组合键。 |
| DJI Mic Mini 2 | 接入 USB 接收器，开启 DJI 按键，每次仅短按一次配对键。快速连按可能切换设备，[长按可能进入配对](https://dl.djicdn.com/downloads/MIC_MINI_2/20260421/UM/MINI2_um_en2.pdf#page=12)。若仍增加音量，检查输入监控与接收器选择。 |
| 全局或应用快捷键 | 在「常用」录入至少两个修饰键和一个字母、数字或空格。「应用规则」可为单个应用覆盖。Delete 清除，Esc 取消。部分第三方冲突无法检测。 |
| 悬浮按钮 | 点麦克风，方形键只停止。拖到屏幕边缘可收为水滴，点水滴只展开。右键打开菜单或退出。图标与浮窗不透明度可调 40%–100%。 |

<a id="input"></a>

## 听写收音

**发射器切到手机，接收器还插在电脑上？** 在「设置 → 操作与设备 → 听写收音」选择「按触发方式」。这时双击 Fn 会使用 Mac 内置麦克风。发射器连回接收器后，短按 DJI 就能切回无线收音。

<p align="center"><img src="docs/previews/actions-zh.png" width="550" alt="在操作与设备中选择按触发方式收音"></p>

| 收音方式 | 开始听写时 |
| --- | --- |
| 跟随系统（默认） | 保持当前输入，适合耳机和外置声卡。 |
| 按触发方式 | DJI 短按选接收器。双击 Fn、快捷键和悬浮按钮选内置麦克风。 |
| 优先 DJI | 找不到可识别的 DJI 输入时改用内置麦克风。 |
| 仅用内置麦克风 | 用 DJI 控制启停，也由 Mac 本机收音。 |

选择非默认模式需确认。**系统输入的变化会保留，也可能影响其他应用。** 目标应用可单独指定麦克风。接收器在线不保证发射器已连接。需要的麦克风缺失、候选不唯一或切换未确认时，不会开始听写。[设备识别与限制](docs/WORKFLOWS.md#build-50)

**用 Apple EarPods 收音**　先在 macOS「系统设置 → 声音 → 输入」选择耳机麦克风，再将 MicRelay 的「听写收音」设为「跟随系统」。用双击 Fn、快捷键或悬浮按钮启停。目标应用若指定了麦克风，也要检查它的设置。Build 56 不接管耳机线控。

<a id="menu"></a>

## 菜单栏与悬浮窗

勾选「单色菜单栏图标」让麦克风跟随菜单栏明暗。确认听写后，旁边的三条声波开始起伏。它们表示听写状态，不测量音量。系统开启「减少动态效果」时声波保持静止。

<p align="center"><img src="docs/previews/menu-zh.gif" width="490" alt="浅色和深色的待机与听写动画"></p>

截图使用示例偏好。全新安装默认关闭双击 Fn、DJI 按键与自动发送。菜单栏图标支持按住 Option 点按暂停或恢复，按住 Shift 点按进入或退出 DJI 计数测试。设置窗口获得焦点时暂停快捷键。只隐藏浮窗不会暂停控制。

<p align="center"><img src="docs/previews/surface-zh.png" width="620" alt="悬浮图标透明度和两侧收起状态"></p>

<a id="codex"></a>

## 在 Codex 中发送或插队

**设置 → 应用规则 → Codex → 原生听写（默认）**。在这里开启「停止后自动发送」。短指令可以选核对后立即发送，重要内容建议手动核对。录音前可从菜单栏或右键菜单快切忙时处理。

<p align="center"><img src="docs/previews/busy-zh.png" width="250" alt="忙时操作快切"></p>

| 选择 | 停止后的行为 |
| --- | --- |
| 关闭自动发送 | 只停止，文字留在输入框。 |
| 再按一次确认 | 检查通过后，20 秒内再次使用原触发方式才发送。 |
| 倒计时 5 秒或 10 秒 | 停止且转写稳定后计时，再按一次取消。 |
| 核对后立即 | 确认原输入框、转写和发送动作符合条件后，只执行一次。 |
| 任务进行中 | 可选手动、排队或插队引导。选择只对后续听写生效，不移动已经排队的内容。 |

<p align="center"><img src="docs/previews/codex-zh.png" width="570" alt="Codex 自动发送、插队引导和常用对话"></p>

<details>
<summary>展开查看启动、焦点和发送保护条件</summary>

- **启动与停止**　优先用 ⌘⇧D，检测到改键时可通过明确的听写按钮启动。再次触发会尝试用 Esc 停止。波形还在时，请点 Codex 的方形停止键。关闭 MicRelay 提示或退出程序不会结束目标应用的录音。
- **首次焦点缺失**　MicRelay 在当前 Codex 进程和原窗口内短暂等待，连续确认同一输入框才继续。通过缺失焦点恢复的这一轮只听写、手动发送。若仍提示点入输入框，先确认没有波形，再点原对话的输入框。不会自动新建聊天。
- **[核对期间的保护](docs/WORKFLOWS.md#build-49)**　如果确认倒计时内检测到改字、系统默认输入切换，或本轮使用的 DJI 接收器断开，文字将保留供手动发送。恢复连接不会补发。无法监听输入框变化时也只停止。
- **发送保护**　开始前应是无附件的空框。两次触发需使用同一来源，间隔至少 0.8 秒且少于 5 分钟。已有草稿、额外键鼠操作、跨设备停止、切换窗口或打开菜单会阻止自动提交或中止跟踪。已确认录音时只打开菜单再关掉，若原输入框仍匹配，可用原触发键停止，文字留给你检查。系统无法保证识别所有附件及同窗口内的对话切换。
- **操作选择**　停止后最多等 5 秒，核对文字长度大于 1 且至少稳定 450 毫秒、工具栏已退出、提交动作唯一可用。普通发送要求明确的回车发送设置且无冲突，定向发送一次 Return。排队或原生插队使用对应按钮。仅在唯一动作是排队、已选插队引导且 Codex 26.1218.51550 的回车、排队和快捷键设置均匹配时，才改用一次 ⌘Return。检查失败保留文字，绝不补发。
- **提交反馈**　「已请求」仅表示动作已发出。「输入框已清空」只说明本机观察到变化。插队后若工具栏短暂获得焦点，MicRelay 会继续观察原输入框，不会抢回焦点或发送第二次。看到「请查看当前对话」或「文字仍在」时先查对话和队列，避免重复。

<p align="center"><img src="docs/previews/delivery-zh.png" width="550" alt="已请求插队、输入框已清空、文字仍在和待核对的区别"></p>

</details>

<a id="apps"></a>

## 为其他应用配置规则

默认跟随前台，只响应已启用的应用。在 **应用规则 → 添加应用** 选择已安装应用，点「选用系统听写」，再到系统「键盘」启用听写。浏览器规则覆盖整个应用，不能区分网站。避开终端、密码框和敏感对话。

- 普通应用优先使用「编辑」菜单中唯一可用的听写命令。没有明确停止动作时请用系统控件结束。可试用「识别听写按钮」。**所有非 Codex 应用均手动发送**，包括 Antigravity 实验性原生听写。
- 可从[规则示例](Examples/assistants.json)导入，合并前先核对应用标识。导入不会授予发送权限，也不会覆盖快捷键、目标或常用对话。支持识别应用不代表已经完成真机适配。
- **操作与设备** 可固定应用或锁定刚才的窗口。固定后对应按键可跨应用唤起目标。若应用刚启动，请先选对话再触发。窗口锁重启后失效，也无法区分同窗对话。在 Codex 规则中可保存本机对话链接，从菜单单独打开，确认目标后再听写。

用[分组示例](Examples/groups.json)一次配置多款应用。导入前可预览，回退前请阅读[规则格式与迁移](docs/WORKFLOWS.md#build-42)。

<p align="center"><img src="docs/previews/manual-light-zh.png" width="48%" alt="Gemini 系统听写示例"> <img src="docs/previews/antigravity-zh.png" width="48%" alt="Antigravity 实验规则"></p>

<a id="faq"></a>

## 常见问题

| 现象 | 先检查这里 |
| --- | --- |
| 双击 Fn 没反应 | 先点「完成」，切回已启用的应用。「权限与检查」会区分已配置、监听失败和本次运行收到过双击。应用会尝试恢复监听，最多五次。若系统听写持续占用，请改用自定义组合键。 |
| DJI 按键还在调音量 | 核对输入监控、接收器型号和按键计数。能收音只说明音频连接正常。 |
| 已授权却仍提示未授权 | 用授权卡片点按定位当前副本。系统列表若指向旧副本，移除旧项后重新添加，再重启。 |
| 听写停了，文字还在 | 检查测试模式、原草稿、触发来源和忙时规则。去「操作与设备 → 最近操作」查看原因，先确认队列再决定是否手动发。 |
| 怎样在线更新 | 「设置 → 检查更新」可下载并校验新版，或跳转到 GitHub。安装需手动完成。每周提醒默认关闭。Beta 45 用户请从发布页下载。[更新与校验](docs/WORKFLOWS.md#build-47) |

## 隐私与验证

MicRelay 不录音、不使用剪贴板、不保存对话。默认只在你请求更新时联网。开启每周提醒后，打开设置时还会按需查询 GitHub。仅在自动发送已开启且输入框报告长度为 1 时，本机瞬时判断该字符是否为换行。设备、系统和目标应用有各自的隐私设置。最近 15 条操作仅保留在内存，可在「操作与设备」查看和清空。卸载前关闭登录启动，退出应用，移除程序并撤销授权。

优先支持 DJI USB `2ca3:4011`，`2ca3:4008` 为实验选项。接管选定的消费控制接口可能影响其他媒体键，关闭 DJI 或退出可释放。蓝牙直连、通用耳机按键和实体 Intel Mac 尚未验证。

**Build 56 验证范围**　Apple Silicon 上通过 3,852 项策略检查、中英文界面测试、39 个隔离控件和 76 个模拟流程。真实按键与发送仍需复测。[查看完整记录](docs/COMPATIBILITY.md#build-55--56)

Build 50 在 Apple Silicon Mac 上实测了双击 Fn 和 DJI Mic Mini 2 短按。两者均完成默认输入切换、听写启停、Codex 普通发送和忙时插队。Rosetta 跨进程测试仍有间歇性焦点丢失。详见[版本说明](RELEASE.md)、[验证范围](docs/COMPATIBILITY.md#build-50)、[工作流](docs/WORKFLOWS.md)和[隐私边界](SECURITY.md)。

## 从源码构建

使用 macOS、Swift 6.2 工具链，审查脚本后执行。`./build.sh` 在 `.build/MicRelay.app` 生成本机应用。`./Tools/package.sh` 在干净的源码目录生成通用 DMG 和校验文件。

```sh
git clone --branch v0.9.9-beta.56 https://github.com/roanpy/MicRelay.git
cd MicRelay
./build.sh test
./build.sh
./Tools/test-accessibility.sh arm64
./Tools/test-flow.sh arm64 synthetic
```

隔离测试只操作合成控件。贡献前请阅读 [AGENTS.md](AGENTS.md)。报告问题时附版本、设备型号和复现步骤，请勿附上聊天记录、设备序列号或未脱敏的截图。

运行 `./Tools/preview.sh` 可在 `.build` 内重建双语界面图、菜单栏动图和封面。应用图标的 10 个规格由同一张[薄荷钛黑母图](Resources/MintMic.png)生成。

## 许可与来源

采用 [MIT 许可证](LICENSE)。分发软件或其重要部分时，请保留版权声明及许可文本。USB 接收器模块改编自 [MicFlow USBReceiver.swift](https://github.com/Lucas-learner/MicFlow/blob/75ca29a2a9c84d8db4403dfbefaeff70bc04291f/USBReceiver.swift)，保留[原许可](ThirdParty/MicFlow-LICENSE)。本项目增加独占打开、可选产品编号、单键过滤与测试。旧款设备编号参考 [Handy DJI Mic Trigger](https://github.com/drpedapati/handy-dji-mic-trigger)。本项目与设备和客户端厂商无隶属关系。
