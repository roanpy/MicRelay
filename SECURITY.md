# 安全与隐私 · Security and privacy

[简体中文说明](README.md) · [English guide](README.en.md)

## 权限和数据

- 仅在用户触发 Codex 原生听写且系统返回焦点元素缺失时，MicRelay 可请求当前 Codex 进程开启增强辅助功能（`AXEnhancedUserInterface`）。它可能持续到该进程退出。不会改写系统权限或快捷键。通过此路径恢复的听写只允许手动发送。

- “常用对话”只在本机偏好中保存用户填写的 Codex 对话 UUID。菜单跳转会将该 ID 交给 Codex。需要清除时，在“应用规则 → Codex → 常用对话 → 编辑或移除”选择“移除”。此 ID 和应用快捷键均不写入规则文件。
- 固定目标后，其他应用在前台时也会响应已启用的触发方式。锁定只保留当前运行期间的窗口引用，关闭或重启后需重新锁定。无法校验同一窗口内的具体会话。
- 规则文件含应用标识和模式，仅在手动导出时写入所选位置。合并前请核对更改。规则不包含提交授权、按键脚本、设备或窗口信息。临时启停测试在退出后恢复原有发送偏好。
- 默认关闭按键接管和自动提交。仅在测试或启用时请求输入监控，用于匹配选定 DJI USB 接收器的消费控制接口。测试只计数。
- 全局快捷键默认未设置。在设置窗口主动录入时，只保存所选键位和修饰键。平时使用系统注册，不监听普通字符。设置页读取默认输入设备名。Codex 启动听写时会检查本机 keybindings.json，不记录文件内容。
- 可选的双击 Fn 功能只监听修饰键状态变化，并比较系统按键事件总数以排除组合键，不获取普通按键内容。悬浮窗偏好和手动配置的应用标识及规则默认仅保存在本机。
- 启用听写控制还需辅助功能，以识别当前窗口、输入焦点、字符数量和相关控件，并调用快捷键或按钮。系统授权范围较广，请只对核实来源的构建授权。
- 程序不收录音频，不保存对话，不使用剪贴板。默认只在点「检查更新」时通过临时会话读取 GitHub 上 roanpy/MicRelay 的公开发布列表。Build 48 可自行开启每周检查。开启后仅在打开设置时按需查询，本机保存检查时间、可用构建号及跳过的构建号，关闭后清除。GitHub 可看到网络请求及 IP 地址。Build 47 起，点「下载并校验」后应用才向 GitHub 及其发布文件服务器请求校验文件和安装包。核对发布摘要、校验文件与 DMG 的 SHA-256 后保存到下载文件夹，并保留 macOS 隔离标记。也可通过 GitHub 发布页手动下载。校验信息来自同一发布源，无法独立证明发布者身份。应用不自动安装。拖动授权卡片仅通过系统拖放传递当前应用的文件地址。系统听写和目标应用有各自的数据处理规则。处理敏感信息前，请检查其设置。
- Build 50 默认跟随系统。主动选择其他收音方式并确认后，才会在明确开始听写前尝试更改 macOS 默认输入。切换可能影响其他应用，退出后不会自动恢复。默认仅保存模式，不保存音频、设备名或设备标识。Build 57 起，配置首选麦克风时会在本机保存设备 UID 的 SHA-256 摘要和离线回退开关，用于匹配该设备；不保存设备名称、原始 UID 或音频。该首选项不参与应用规则导入或导出，可在首选麦克风面板选回默认项清除。收音设置不参与应用规则导入。
- Build 49 在可能自动提交时，从请求停止到提交或取消，临时监听原输入框的变更通知。仅在内存里计数，不读取通知中的文本。通知可能延迟或缺失，辅助功能也无法保证识别同窗口切换对话。开启每周检查后，另存自动查询尝试时间以限制失败后的重试。实例锁文件不写入个人数据。
- 仅当 Codex 自动提交已启用且输入框报告长度为 1 时，应用在本机请求这一字符并判断是否为换行符。不会保存、显示或传输该字符。
- 排队和插队默认手动处理。选择插队引导且仅显示排队时，应用在本机检查 Codex 版本、keybindings.json 和 config.toml 的 desktop 回车及排队选项，不保存或传输内容。通过检查后可定向发一次 ⌘Return 请求插队，失败不再点击。焦点恢复仅限原窗口内的原编辑框。普通发送仅在确认停止后对原 Codex 进程发一次回车，不补发。焦点在最后一刻变化或自定义回车行为可能造成误操作。
- 录音和停止过程中只比较系统物理按键及鼠标按下事件的累计次数，不记录键值、点击位置或粘贴内容。无法保证识别所有软件注入、附件和同窗口会话切换。
- 自动提交默认关闭。面对敏感对话、附件、草稿或多人共用设备，请保持手动发送。辅助功能无法核实会话身份或内容。出现异常时退出 MicRelay，并在目标应用里停止听写。需要时在“系统设置 → 隐私与安全性”撤销权限。

## 报告问题

普通问题请提供脱敏后的版本号、接收器型号和复现步骤。安全问题如有 GitHub 私密报告入口，请优先使用。若入口不可用，请仅在 Issues 请求私密联系方式。请勿公开漏洞细节、账号、凭据、设备序列号、会话内容、完整日志或未脱敏截图。

## Permissions and data

- When a user triggers native Codex dictation and the focused element is missing, MicRelay may request enhanced accessibility (`AXEnhancedUserInterface`) for the current Codex process. It may stay enabled until Codex exits. System permissions and shortcuts stay unchanged. Recovered starts require manual submission.

- Saved chat stores the supplied UUID in local preferences and passes that ID to Codex only when you open it from the menu. Clear it via App rules → Codex → Saved chat → Edit or remove → Remove. Neither this ID nor app shortcuts are included in exported rules.
- A fixed target keeps enabled triggers active across apps. Window references live in memory. Re-lock after a relaunch. A window can contain different conversations.
- Explicit exports contain app identifiers and modes. Review before merging or sharing. Files cannot authorize submission, run scripts or bind hardware or windows. The temporary no-send test ends on quit.
- Receiver control and automatic submission default to off. Testing or enabling control requests Input Monitoring for the selected DJI USB consumer controls. Test mode only counts presses.
- Global shortcuts are opt-in. Only the chosen key code and modifiers are saved during explicit setup. System registration avoids monitoring ordinary typing. Settings reads the default input name. The Codex start action checks local keybindings.json without logging its contents.
- Optional double Fn observes modifier changes and compares aggregate key event counts to reject chords. It does not capture ordinary key contents. Panel preferences and manually configured app identifiers and rules stay local by default.
- Dictation control also uses Accessibility to identify the current window, focus, character count and relevant controls, then invoke shortcuts or buttons. The system grants broad privileges. Grant them only to builds you trust.
- MicRelay does not capture audio, retain conversations or use the clipboard. Checks use an ephemeral session to fetch public roanpy/MicRelay releases from GitHub on request. Build 48 adds opt-in weekly checks when opening Settings. Turning this off clears the local check time and available and skipped build numbers. GitHub sees the request and IP address. From build 47, Download & verify fetches the checksum file and DMG from GitHub and its release CDN on request. It checks both against the release digest before saving to Downloads with macOS quarantine. GitHub Releases remains available in a browser. These checks share one source and do not independently authenticate the publisher. Installation is manual. Permission drag and drop shares only the current app file URL via the system drag session. Check the receiving app and operating system policies before dictating sensitive information.
- Aggregate key and mouse event counts guard against edits. No keys, positions or clipboard contents are logged. Software injection and reused editors may escape detection.
- Build 50 follows the system by default. A confirmed alternative can change the system-wide default input before an explicit dictation start. The change persists and may affect other apps. Only the policy is saved by default. No audio, device name or device ID is stored. From Build 57, saving a preferred microphone stores a local SHA-256 digest of the device UID and the offline fallback choice for matching. Device names, raw UIDs and audio are not stored. The preference is not imported or exported with app rules, and choosing the default item in the preferred microphone picker clears it. Rule imports cannot enable switching.
- Build 49 temporarily counts change notifications from the original editor in memory between a potential auto-send stop request and dispatch or cancellation. It does not inspect notification text. Notifications can be delayed or missing, and a conversation switch can reuse the same editor. Optional weekly checks also save the attempt time to limit retries. The instance lock stores no personal data.
- Busy actions require explicit selection. With Steer selected and only Queue available, MicRelay checks the Codex version, keybindings.json and the desktop Enter and follow-up options in config.toml locally. Nothing is stored or uploaded. A compatible setup allows one targeted ⌘Return to request steering. Focus recovery after starting targets only the original editor and window. Only verified normal Send uses one Return targeted to Codex. Last-moment focus changes or custom bindings can change the result. No retries.
- Only when Codex automatic submission is enabled and the editor length is one, the app checks that single character locally for a line break. It never saves, displays or transmits it.
- Keep submission manual for sensitive conversations, attachments, drafts and shared devices. Accessibility cannot verify conversation identity or contents. If behavior is unexpected, quit MicRelay, stop dictation in the receiving app and revoke permissions in System Settings → Privacy & Security if needed.

## Reporting issues

For routine bugs, provide sanitized versions, receiver model and reproduction steps. Use private vulnerability reporting on GitHub when available. Otherwise, open an issue asking only for a private contact method. Do not publish vulnerability details, account data, credentials, serial numbers, conversations, full logs or unredacted screenshots.
