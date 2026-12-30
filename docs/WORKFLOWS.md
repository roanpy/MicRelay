# MicRelay 跨应用操作与验收计划

## Build 66

沿用 [Build 65 实机步骤](#build-65)。第一轮从另一个应用切回时记录是否首次出现波形。若恢复焦点，即使已开启自动发送也应保留文字。用已聚焦的空输入框重新开始一轮，单独检查正常发送。

Use the [Build 65 hardware checks](#build-65). Note whether the first trigger from another app starts dictation. Recovered focus must leave text for manual review even with auto-send enabled. Start a separate run in an empty, focused editor to check normal sending.

## Build 65

**实机待验收**　先在「权限与检查」核对辅助功能和快捷键，使用 DJI 时再核对输入监控。记下当前目标、收音方式和发送设置。用专门的测试对话，避开已有草稿、附件和正在处理实际工作的任务。

1. **先只测启停。** 开启「操作与设备 → 仅测试启停」。在「应用规则」固定 Codex，让唯一窗口的空输入框获得焦点，再切到其他应用。双击 Fn，确认切回原对话并出现波形，等文字稳定后再双击 Fn。应停止并保留文字。只清掉测试文字，改用 DJI 单次短按开始、单次短按结束。选用「按触发方式」时核对两轮的系统输入。
2. **测试目标保护。** 刚启动或有多个未锁定的窗口时，应提示选择目标。取消固定后，再从一个未启用的应用触发，不应跳回 Codex。更改应用快捷键也不应自动固定目标。
3. **最后测发送。** 仅在允许发送测试消息时结束启停测试。点入空输入框，分别用 Fn 和 DJI 在空闲时测普通发送、在测试任务进行时测「插队引导」。每轮只应收到一条。焦点经恢复或已有测试草稿时，文字应保留。回执不明时先查看对话和队列，避免重发。

完成后恢复原设置。若异常，记录构建号、触发来源和「最近操作」的状态即可。

**Pending hardware checks**　Check Accessibility and shortcuts in **Access & keys**. For DJI, check Input Monitoring too. Note the original target, microphone policy and send settings. Use a dedicated test chat without attachments, personal drafts or active work.

1. **Start and stop only.** Enable **Controls → Test without sending**. Pin Codex in **App rules**, focus the empty editor in its only window and switch away. Double-press Fn to return and start. Once text settles, double-press Fn again. The waveform should disappear and the text should remain. Clear only the test text. Repeat with one short DJI press at each end. With **By trigger**, check the system input on each run.
2. **Check targeting.** On launch or with multiple unlocked windows, expect a prompt to select the target. Unpin Codex and trigger from a disabled app. Codex should stay in the background. Assigning an app shortcut must not pin it.
3. **Check delivery last.** Only leave test mode for delivery checks when authorized to send test messages. Start in an empty, focused editor. Test Fn and DJI separately with an idle chat and with **Steer** during a test task. Expect one message per run. Recovered focus or an existing test draft should leave text for review. Check the conversation and queue before retrying an uncertain delivery.

Restore the original settings. For issues, report only the build, trigger and status from Recent activity.

<a id="build-68"></a>

## Build 68

**DSH 推荐路径（系统听写）**

1. 在系统「键盘」打开听写，在 MicRelay「应用规则」为 DSH 选「系统听写」。
2. 在 DSH 空输入框聚焦，双击 Fn 启动，再双击 Fn 停止；单独一轮用 DJI 短按重复。确认系统听写图标消失且文字保留，再手动发送。
3. 原生按钮属实验选项，DSH 0.4.0-rc.2 本机实测未启动原生录音，不作为默认验收项。

**DSH recommended path (macOS Dictation)**

1. Enable Dictation in macOS Keyboard settings and choose **System Dictation** for DSH in **App rules**.
2. Focus an empty DSH prompt. Double-press Fn to start and stop. In a separate run, tap DJI once at each end. Check that the macOS indicator disappears and text remains, then send manually.
3. Native buttons are experimental. DSH 0.4.0-rc.2 did not start native recording in live testing, so they are not part of the default acceptance path.

<a id="build-59"></a>

## Build 59

**快速设置当前应用**　未配置的应用显示加号，已停用的应用显示手掌。两者都不会因鼠标经过而展开。切换应用时若暂时找不到前台目标，浮窗显示等待状态，点按不会开始听写。窗口锁定失效时单独提示重新锁定。

跟随前台应用时，点加号，选择「启用系统听写」或「停用并静默提示」。启用只保存规则，下一次触发才开始听写，文字由你手动发送。右键悬浮窗可在当前应用停用听写。停用后经过图标不再展开，点水滴再点手掌可重新设置。要恢复 Codex 原生听写，请在「应用规则」里选择「原生听写（默认）」。

开启「空闲时收起悬浮窗」后，移开指针约 0.55 秒，未启用提示开始收拢。靠近左右边缘时缩成水滴，其他位置缩成圆钮。系统开启「减少动态效果」时直接收起。

**Quick app controls**　Unconfigured apps show a plus sign and disabled apps show a hand. Neither expands on hover. If the foreground app is unavailable during a switch, the panel waits and a click cannot start dictation. A lost window lock has its own prompt.

When following the foreground app, click the plus sign and choose **Enable macOS Dictation** or **Disable and mute hover**. Enabling only saves a rule. Trigger again to dictate and send manually. Right-click the floating control to disable dictation in that app. Hovering no longer expands it. Click the droplet, then the hand to change the rule. To restore native Codex dictation, select **Native (default)** in **App rules**.

With **Collapse when idle** enabled, the off-for-this-app notice starts folding about 0.55 seconds after the pointer leaves. Near either side it folds into a droplet. Elsewhere it becomes a round button. Reduce Motion skips the animation.

快速设置仅用于空闲、未固定目标且可配置的前台应用。菜单打开后会复核进程和规则。切换目标、未知规则或受限应用不会被快速改写。静默通过已有的应用停用规则保存，仍可通过设置修改。

Quick edits are limited to eligible foreground apps when idle and unpinned. The process and rule are checked again on selection. A different target, an unknown rule or a restricted app blocks the edit. Muting uses the existing disabled rule, which can also be changed in Settings.

## Build 57

**首选麦克风**　在「操作与设备 → 听写收音」选择「按触发方式」，点「首选麦克风…」。耳机接入后选择它并保存。双击 Fn、全局或应用快捷键、悬浮按钮会在开始听写时选择该设备。DJI 按键仍使用接收器。未配置时沿用内置麦克风。列表默认项代表内置麦克风，不重复列出系统内置设备。选回「内置麦克风（默认）」可清除首选项。

- 首选设备离线时默认不启动。可勾选「离线时改用内置麦克风」。重连后下次开始时重新识别。遇到重复标识或切换过程中设备发生变化，取消启动。同名但标识不同的设备显示后缀以便区分。录音开始后改变系统输入或拔出首选设备，沿用设备变更保护并取消本轮自动提交。
- 设置只在本机保存设备 UID 摘要与回退开关，不随应用规则导出。更换端口或转换器导致标识变化时，请重新选择。耳机线控不映射。系统默认输入切换后保持不变，应用可另行指定输入。

**Preferred microphone**　In Controls, set Input policy to By trigger and open Preferred mic. Connect the headset and save your selection. Fn, global and app hotkeys, and the floating control select it at dictation start. The DJI button still selects its receiver. Choose Built-in microphone (default) to clear the preference.

- A missing device blocks startup unless you opt into built-in fallback. Reconnection takes effect at the next start. Duplicate identifiers or a change of target during switching cancel startup.
- Only a device UID digest and the fallback choice are saved locally, outside exported app rules. Reselect the device if a different port or adapter changes its UID. Inline buttons are not mapped. System input changes persist and apps can override them.

## Build 56

**窗口检查**　无法读取窗口子控件、窗口内控件角色或输入框附近的按钮组时，MicRelay 不再根据残缺的控件列表判断可以提交。请检查原窗口是否有弹窗或录音波形，核对文字后再操作。

**Window checks**　When the window hierarchy, child roles or nearby control groups are unavailable, MicRelay does not authorize submission based on a partial list. Check the original window for a dialog or active recording and review the text before proceeding.

## Build 55

**停止后保护**　首次同时看到已停止、有效文字长度和可用提交动作后，如果焦点或停止状态丢失，或稳定性检查相隔至少 0.9 秒，取消本轮自动提交。按钮重新加载时重新计时，不会清除已看到可提交内容的记录。请核对原对话后再决定是否手动发送。

**After stopping** the first actionable transcript starts protected observation. Losing focus or stopped status, or a sampling gap of at least 0.9 seconds during stabilization, cancels submission. A remounted button restarts the quiet interval without resetting the session history. Check the original conversation before sending manually.

## Build 54

**仅停止也能恢复**　关闭自动发送或使用「仅测试启停」时，已确认的 Codex 录音也允许一次短暂的焦点缺失。下一次采样须在一秒内找回同一窗口的原输入框，期间不能有新的键盘或鼠标输入。恢复后只允许停止，文字留给你检查。启动时已出现焦点缺失的会话不会再获得一次宽限。若切换窗口、超时或再次失焦，请在原对话检查波形，必要时手动停止。

**Stop-only recovery** also applies when automatic sending is off or start/stop testing is active. During confirmed Codex recording, the next sample must find the original editor in the same window within one second, without intervening keyboard or mouse input. Recovery only permits stopping. A missing focus value at startup consumes this allowance. If the window changes, time expires or focus drops again, check the original conversation and stop manually if needed.

## Build 53

**首次打开**　新用户直接进入「常用」。先允许辅助功能，再选应用和触发方式。若已有可用的双击 Fn、快捷键或悬浮按钮，可以先点「测试听写」。只有使用 DJI 按键才需要输入监控。试用时在空输入框触发两次，确认停止后文字留在原处。结束测试或退出应用会恢复原发送设置。已完成引导的用户沿用偏好。

**设置刷新**　一次重绘共享当前应用的规则读取结果。权限和登录状态标签最多复用一秒。重新进入页面、窗口恢复焦点或点「重新检查」会重新读取。启动和提交仍检查实时状态，不使用显示缓存。

**First launch** opens General for new users. Grant Accessibility, select an app and test with double Fn, an available shortcut or the floating button. Only the DJI button requires Input Monitoring. Test mode leaves the text for review. Ending the test or quitting restores the saved send policy.

**Settings refresh** reuses rule data within one render. Permission and login labels can reuse a snapshot for up to one second. Returning to the page, refocusing Settings or choosing Recheck invalidates it. Action and submission guards still use live checks.

## Build 52

**短暂失焦**　Codex 录音已确认且允许自动提交时，如系统明确报告同窗口缺失焦点值，观察器允许等待下一次采样，最多一秒。只接受原编辑器，取消本轮自动提交。切换到另一输入框、窗口或应用，超时，或发生其他输入时，检查原应用中的波形并手动处理。不会自动切回窗口或重发按键。

**发送反馈**　提交后只观察原编辑器。清空后再次出现文字，或可提交的文字长度与原提交不同，都不能证明原文字仍在。界面仅报告请求状态，请核对当前对话。不会重试。等长文字仅凭长度无法区分。

**Transient focus loss** during confirmed Codex dictation can pause observation for one sample (up to one second) if the same window explicitly reports a missing focus value. Only the original editor may recover stop control. This cancels automatic submission for that recording. Switching editors or windows still interrupts tracking.

**Submission feedback** uses local evidence only. Seeing an empty editor followed by text, or a different character count, no longer qualifies as a retained draft warning. A matching count cannot establish content identity. Check the conversation before resending. MicRelay never retries.

## Build 51

**更新检查**　遇到 [GitHub 限流](https://docs.github.com/en/rest/using-the-rest-api/rate-limits-for-the-rest-api) 时，检查结果显示可重试的本地时间。可直接打开 GitHub 发布页。在同一次运行内，手动和每周检查共用等待时间，到期不会自行下载或重试。普通访问失败仍显示网络提示。

**收音和发送**　重复唤醒通知不会推迟已安排的恢复。休眠与用户会话暂停重叠时，两者都恢复后再监听。开始听写时若系统默认输入监听未建立，会尝试重新注册一次。仍不可用时只保留手动发送。收到输入切换通知时立即核对设备，确认后发生断连也会取消待提交动作。提交前依次核对唯一可用动作、设备和快捷键状态、原输入框和用户操作。提交后不重试。

**复测**　先在无附件的空输入框测试 Fn 与 DJI 启停。用隔离测试核对断连、取消和已有草稿。仅在允许发送的测试对话验证普通发送与忙时插队。唤醒后先看是否恢复监听，再发起新一轮，旧任务不得续发。硬件断连和系统睡眠需在真机另测。

**Update checks** show a local retry time when GitHub reports a rate limit. Manual and weekly checks share an in-memory cooldown. GitHub Releases remains accessible. Expiry alone never starts a request.

**Recovery and sending** wait for both system and login-session pauses to end. Duplicate wake notifications leave the existing recovery schedule intact. If monitoring the default input fails, the next start attempts registration again. Automatic submission needs an active monitor and the original input. A detected disconnect after confirmation cancels the pending send. The final check resolves the available action before verifying device state, shortcuts, the original editor and user activity.

**Verification** starts with stop-only trials in an empty editor. Use isolated fixtures for disconnects, cancellation and draft protection. Use an approved test conversation for real sends and steering. Verify that wake restores listening without resuming an earlier submission. Simulated events do not establish physical USB or sleep behavior.

## Build 50

**操作与设备 → 听写收音 / Controls → Input policy**

| 模式 / Mode | 触发时的选择 / At dictation start |
| --- | --- |
| 跟随系统 / Follow system | 默认。沿用系统输入，包括耳机。 / Default. Keep the current input, including a headset. |
| 按触发方式 / By trigger | DJI 短按用接收器。Fn、快捷键和浮窗用首选麦克风，默认内置。 / DJI uses the receiver. Fn, hotkeys and the floating control use the preferred mic (built-in by default). |
| 优先 DJI / Prefer DJI | 优先选可识别的 DJI USB 输入。找不到时选内置麦克风。 / Use a recognized DJI USB input, otherwise use the built-in input. |
| 仅用内置麦克风 / Built-in only | 所有触发方式均选内置麦克风。 / Select the built-in input for every trigger. |

**发射器换设备时**　接收器仍在线，Mac 可能继续显示 DJI。推荐「按触发方式」，用 Fn 在电脑上开始。不要通过静音时长猜测断连。浮窗短暂显示系统输入类别，不能证明目标应用正在用这支麦克风。可通过接收器指示灯或 [DJI Mimo](https://support.dji.com/help/content?customId=01700043678&spaceId=17) 核对无线连接。

**切换边界**　首次选择非默认模式需确认。只在确认了开始操作和原输入框时切换，不在停止、倒计时或重连时改动。系统听写需要明确的开始菜单项，非默认模式禁用无法区分启停的 Fn 模拟。目标输入不唯一、Mac 没有内置麦克风且策略需要它、切换被拒绝或未能确认时，取消启动。设备切换后若焦点变化，即便启动取消，系统输入也可能已改变。恢复「跟随系统」只停止后续切换，需在系统声音设置恢复之前的输入。

**识别与验证**　读取 Core Audio 的设备类型、可用性及元数据。泛用的 Wireless Mic Rx 名称还要匹配 DJI 厂商信息。未识别的型号请用跟随系统并手动选择。实测时先启用「仅测试启停」，分别用耳机、DJI 与内置麦克风验证。模拟发射器切走但接收器仍在线，按 Fn 应选内置输入。再在录音时切换系统输入，确认本轮只停不发。

**Limits.** A USB receiver may remain visible when the transmitter switches devices. Use By trigger and double Fn on the Mac. The brief indicator reports the macOS input category. The receiving app may use its own input. A generic Wireless Mic Rx name also requires DJI manufacturer metadata. For unidentified hardware, use Follow system and select the mic in Sound settings. Other modes require confirmation and an explicit start control. An ambiguous input, missing required mic, denied change or failed readback cancels startup. A system-wide change may persist even if the app loses focus. Switching back to Follow system stops future changes. Restore the previous input in macOS Sound settings.

## Build 49

目标是让异常情况下的结果可预测。只要不能确认发送条件，就把文字留在原处。以下保护在 Build 50 中继续生效。

- **提交前**　Esc 停止后，字数和原输入框的内容变更计数都要保持稳定。收到等长改写通知也会重新计时。进入确认倒计时后再收到变更通知，直接取消本轮提交。无法注册通知时仅停止。发送和插队仍然互斥，最多请求一次。
- **设备变更**　检测到默认输入切换，或本轮用到的 DJI 接收器断开，本轮不再自动提交。恢复连接不会补发。若仍在录音且原输入框还在，可以再触发停止。否则请在目标应用内停止。
- **恢复监听**　双击 Fn 被占用、配置无法确认或监听注册失败时，依次等待 1、3、8、20、45 秒重新检查，关闭后取消。只恢复监听，不补做按键。睡眠和用户会话切换重叠时，两者都恢复才继续。新副本无法获得实例锁时退出，保留原进程。
- **更新**　每周检查默认关闭。成功后七天内不自动查询。若已开始的自动检查失败或取消，至少一小时后再打开设置才有机会重查，保留上次提示。手动检查随时可用。旧版本号即使构建号更高也不会被推荐。最高可用构建号重复时暂停推荐。
- **真机验收**　分别用 Fn 和 DJI 检查仅启停、普通发送、忙时插队。再测倒计时换设备、断开重连、切换窗口和已有草稿，均不得自动提交。若原应用静默改写或在同一输入框切换对话，辅助功能可能无法识别，敏感内容请手动发送。

**Build 49.** A value-change notification restarts the stability check even when the character count stays the same. During review it cancels submission. If monitoring cannot start, review the draft manually. A detected change of default input or loss of the active receiver disarms this session even after reconnection. Fn recovery retries only registration and never replays the gesture. Sleep and user switching must both end before resuming. A second copy that cannot acquire the lock exits. Optional update checks run on opening Settings, after seven days on success or at least one hour after a failed or cancelled attempt. Manual checks remain available. Verify both triggers on hardware for stop, send and steer. Test draft protection, device changes, reconnects and focus loss separately.

## Build 48

- **听写与菜单**　已确认录音时打开菜单，本轮改为仅停止。关闭菜单后若仍是原输入框，可用原按键停止。不会恢复本轮自动发送。打开设置、切应用、权限失效或操作已进入停止或核对阶段时，请回原窗口确认状态。已发出的请求无法撤销。
- **授权与 Fn**　在「权限与检查」打开系统授权页后，最多检查两分钟。切换到系统设置不会因重新配置接收器而中断检查。辅助功能用于控制目标输入框，输入监控只用于 DJI。设置获得焦点时暂停监听，回到目标应用后重新核对。收到过双击只表示本次启动识别过手势，不代表发送成功。
- **检查更新**　在检查结果中勾选「打开设置时每周检查 GitHub 更新」。默认关闭。启用后每七天至多在新打开的设置窗口里自动查询一次，侧栏提示可用版本。可以跳过当前版本的提醒，仍可手动检查、下载并校验。若取消或网络失败，随时可以手动检查。关闭选项会清除提醒记录。
- **真机验收**　分别用 Fn 和 DJI 验证启停、普通发送及忙时插队。增加录音时打开菜单、关闭后再按，只停不发的测试。已有草稿必须保留。切换应用后先检查原窗口，禁止自动重试。

**Build 48.** Opening the menu disarms submission for the current recording. After closing the menu, repeat the trigger to stop if the original editor is still tracked. Switching apps or opening Settings can end tracking. Check the original window before acting again. The permissions page distinguishes a configured shortcut from a detected gesture. To opt in to weekly checks, use the checkbox in the update result. A newly opened Settings window can check GitHub once every seven days. The sidebar displays a notice. Skipping that build leaves manual checks available. Disabling reminders clears the local check history. Verify both triggers on hardware, including stop-only after opening the menu and protection of existing drafts.

## Build 47

「设置 → 检查更新」仅在点按时查询最近 30 条公开发布，忽略旧 1.x、草稿和不高于当前构建的 Beta。Build 47 起，发现可用新版后有两种选择。

- **下载并校验**。先比对同名 .sha256 文件和 GitHub API 摘要，再计算 DMG 的 SHA-256。只允许该项目的发布链接和 GitHub 发布文件服务器。安装包上限 32 MiB。可取消下载。验证通过后保存到“下载”，同名文件另存副本。首次保存时系统可能询问访问下载文件夹的权限。
- **GitHub 发布页**。用浏览器查看更新说明或手动下载。自行下载时按发布页说明核验。校验不一致请停止安装。网络不通或没有可用更新时仍可查看发布记录。

两种方式都需要手动安装。退出旧版、保留备份，再替换应用。下载校验无法替代 Apple 公证。DJI 按键的「开始计数」只检测短按次数。「测试听写」则验证启停并暂时禁止发送。

**Settings → Check for updates** checks recent public 0.x betas on demand. Choose **Download & verify** to compare the checksum file, API digest and package SHA-256. The app saves verified DMGs up to 32 MiB in Downloads, keeps existing files and shows the result in Finder. You can cancel during transfer. Choose **GitHub Releases** to read notes or download manually. Verify browser downloads yourself. Stop if the checksum differs. Quit and back up the old copy before installing manually. The beta is not notarized by Apple.

## Build 46 · 应用规则与恢复

在「应用规则」选定应用，标题下方会显示它在哪种情况下生效、使用哪一类组合键以及停止后的处理方式。设置窗口获得焦点时，触发键仍暂停。检查真实可用性请用「兼容性自检」，再到目标窗口空输入框试用。

| 需要做什么 | 选择 | 保留什么 |
| --- | --- | --- |
| 取消某个应用的专属按键 | 快捷键旁的「恢复全局」，或录入时按 Delete | 应用听写方式、固定目标和发送偏好。没有全局组合键时，不会自动分配新键 |
| 放弃本次快捷键录入 | Esc | 所有原有值 |
| 重置整个应用规则 | 「移除规则」 | 清除该应用的方式和组合键，保留全局设置与本机发送偏好。Codex 恢复默认原生方式时，原有自动发送偏好也会重新生效 |
| 固定的应用被停用 | 在「应用规则」重新启用，或到「操作与设备」改为跟随前台 | 固定目标仍在列表里。移除规则不会自行改为控制其他前台窗口 |

**维护边界**

- 应用标识和方式由 `AppRuleStore` 与 `RuleFile` 共用校验，界面新增和导入合并均限制 100 条。单项修改保留无关条目，遇到无法识别的规则停用对应应用。整个表不可读取时保留原值并暂停相关功能，先核对配置来源，勿删除整个偏好域。
- `ShortcutSelection` 区分未设置、全局、专属与不可读状态。损坏的快捷键不会回落到另一组按键。显示、注册和自检使用同一选择逻辑。显示文案不能授权发送。
- `LocalSubmission` 只接受布尔值开启提交，忙时模式异常按手动处理。旧版已开启自动发送但没有提交时机时沿用旧行为，已有时机字段无法解析则需再次确认。没有新增偏好键，保留 MicRelay/1、MicRelay/2 与旧版读写方式。
- 新应用优先使用现有系统听写或手动按钮适配。只有出现无法用现有模式表达的动作，且有可重复的启停、失焦和防误发测试，才新增适配器。本版不扩大发送范围。

**App rules and recovery** — Select an app to see when its rule applies. **Use global** removes only its shortcut override. Esc cancels recording a shortcut. **Remove rule** also resets the dictation mode. Returning Codex to its native default can reactivate your saved auto-send preference. A disabled pinned target remains editable and never silently switches to the frontmost app. Invalid shortcut overrides stay inactive. Test in an empty editor after making changes.

## Build 45

图标母版位于 `Resources/MintMic.png`。`./build.sh` 和测试均从同一文件生成 Finder、Dock 和应用内部的小图。状态栏模板由 `MicMark.drawMenuMic` 绘制，动态帧共用 `MenuPulse.frames`。设置与浮窗截图来自隔离的 AppKit 控件。执行 `./Tools/preview.sh`，核对 `.build/previews` 和 `.build/brand` 的语言、示例状态、隐私和小尺寸辨识度后，选择需要的图加入 `docs/previews`。

The build and tests share a single master image. The menu animation uses the same frames as the app. Run `./Tools/preview.sh` to stage both languages locally. Review example data and labels before copying selected previews to the public documentation.

## Build 44

1. 在「权限与检查」查看授权。辅助功能用于操作原输入框，输入监控只用于 DJI 按键。点对应的「打开设置」，在 macOS 中允许 MicRelay。找不到应用时，可把小卡片上的图标拖到授权列表。系统拒绝拖放时，点卡片在访达显示当前副本，再用系统的「＋」选择它。若开关已开却无效，先确认是否旧副本。重新添加后回到应用检查，必要时重新打开。测试中需先结束测试。
2. 快捷键检查会比对 macOS 已启用的系统快捷键、双击 Fn 的键盘设置及 Codex 自定义组合键。选「Codex → 查看详情」核对听写、回车和组合键插队，再到「应用规则」查看实际行为。其他应用可用「兼容性自检」。某些全局监听器和应用内部快捷键不在系统列表，注册成功也需通过空输入框验证。录入冲突会保留旧值。检查不触发快捷键或发送。
3. 菜单栏中的单色开关独立保存。识别到录音状态后显示三条声波，停录、失焦或测试结束后恢复待机。声波仅表示状态，不采集音量。只收到启动请求时不显示录音动画。
4. 「检查更新」读取 [GitHub Releases](https://github.com/roanpy/MicRelay/releases) 最近 30 条公开记录。仅接受本仓库符合 `v0.x.y-beta.N` 格式、构建号较高且版本不降低的 Beta。安装包需有对应的 SHA-256 文件和摘要。Build 44 至 46 由浏览器下载，请自行比对。退出旧版，保留一份可恢复副本，再将校验过的应用拖入应用程序文件夹。若需回退，先退出新版，再放回旧版。两版共用偏好设置，切勿同时启动。

**Access & keys** shows permissions, shortcut conflicts and the Codex setup. Use **Open settings**, add the running copy by dragging it or using the system + button, then enable it yourself. Return to recheck. Some app-specific shortcuts and third-party monitors cannot be detected. Verify start and stop in an empty editor before enabling submission. Menu bar waves show confirmed dictation state without sampling audio.

**Check for updates** queries the 30 most recent public GitHub releases on demand. Only newer 0.x beta builds qualify. Builds 44–46 rely on the browser to download the DMG. Verify SHA-256 yourself before installing. Quit the old app and keep a backup. Restore that copy to roll back.

## Build 43

1. 在「常用」点「测试听写」。查看琥珀色状态条和暂停图标，回到目标窗口的空输入框。仅当目标应用正在听写时才说话。先用同一种触发方式停止，核对文字保留。
2. 在听写结束后，右键悬浮窗或点菜单栏图标。若原来开启了自动发送，菜单明确提示即将恢复。结束测试只影响后续操作，不会提交当前草稿。DJI 按键计数仅用于诊断，计数结束后仍需单独结束听写测试。
3. 自动提交仅限已验证的 Codex 默认原生方式。按键和按钮都要求在提交前再次确认同一可用操作、同一编辑器、未检测到新的键鼠输入且未超时。DJI 来源额外核对按键对应的接收器仍是唯一接入的匹配设备。单个应用无法对其他进程的焦点和提交做原子锁定，敏感内容建议手动发送。
4. 维护时保持 `SubmissionCheck` 独立于 AppKit，新增触发源必须在 `canSubmitNow` 明确处理。验证时同时检查用户偏好未变化、提交次数和原输入框状态。不要只依据浮窗提示判断送达。

Start in General → Test dictation. The pause icon and amber summary identify the test. Finish dictation first, then right-click the floating control or use the menu bar to restore your saved send settings. Ending the test does not submit an existing draft. When testing DJI tap counts, exit counting before ending the dictation test. Use manual sending for sensitive material.

## Build 42

### 首次使用

1. 打开目标应用和空白输入框，再打开 MicRelay 设置。「常用」右上角只显示当前最需要的一步。系统权限仍需本人开启。应用选择仅用于设置，不会启动听写或打开新对话。
2. 点「测试听写」后回到空白输入框。用同一触发方式开始和停止。支持系统听写的应用可能需要在系统控件里停止。测试期间不自动发送。选择「结束测试」或退出后恢复原发送设置。
3. 只测 DJI 短按次数时，在「操作与设备」点「测试 DJI 按键」。这项测试不会听写。若同时接入多个同型号接收器，请只保留一个，避免混淆操作来源。

### 应用规则与回退

在「应用规则」底部导入 [groups.json](../Examples/groups.json)。预览新增和替换的应用，取消不保存。每个应用标识只写一次。导入将分组展开为每个应用的独立规则，之后修改一项不影响其他应用。分组不保存名称、继承关系或优先级。

| 方式 | 适用情形 | 执行边界 |
| --- | --- | --- |
| `system` | 普通输入框 | 优先编辑菜单，在系统快捷键明确可用且允许切换时可回退到系统双击 Fn |
| `menuOnly` | 希望完全避免模拟 Fn 的应用 | 只调用唯一、可用的编辑菜单听写命令。没有命令就提示，手动发送 |
| `disabled` | 不希望被控制的应用 | 禁用该应用的听写 |
| `buttons` | 有独立听写按钮的普通应用 | 实验性控件匹配，手动发送 |
| `nativeButton`、`antigravity` | 限定内置应用 | 沿用应用专属校验，手动发送 |

默认导出兼容的 `MicRelay/1`。勾选「按听写方式分组」导出 `MicRelay/2`。存在 `menuOnly` 时强制新版格式，避免静默放宽为普通听写。两种格式均限制 64 KB、100 个应用，只有显式规则参与导出。导入不会覆盖触发键、设备、窗口、常用对话或发送偏好。回退到 Build 38 前，先将仅菜单规则改为停用或普通系统听写，取消分组再导出。旧版将无法识别的本地规则视为停用。

### Setup and migration

Open General from the target app. Follow the suggested action and grant only the permissions you need. Test dictation pauses automatic sending until End test or quit. Test DJI button in Controls only counts taps. Connect one matching receiver at a time.

Import [groups.json](../Examples/groups.json) from App rules. Preview changes before merging. List each bundle ID once. Groups expand into independent rules. Use `menuOnly` to require an explicit Edit menu command, without simulated Fn. Use `system` for regular macOS Dictation. Both require manual sending. Grouped export uses `MicRelay/2` and is required for menu-only rules. Files are limited to 64 KB and 100 apps. Shortcuts, hardware, targets and send permissions stay local. For Build 38, switch menu-only apps to disabled or system, then export with grouping off.

### 维护与验证

- 新应用先复用已有方式与精确标识。只有新行为才扩展 `AppRules.swift` 和 `Profiles.swift`，用同一套选择项校验导入、设置和运行。文件读写界面在 `RuleTransfer.swift`。新增模式需同时测试旧格式导入、往返、拒绝越权、合并冲突和手动发送。
- `EditorFocus.swift` 负责窗口、控件和焦点证据。`Dictation.swift` 管理听写会话和发送保护。`SystemDictation.swift` 处理受限菜单操作。发送仍限默认原生 Codex。普通规则无法提升权限。
- `ReceiverProfile.swift` 管理内置接口、时序和纯报告解析，`USBReceiver.swift` 负责 IOKit。核对厂商、产品、消费控制接口和真实报告后才能增加型号。先测错页、长按、重复、延迟、乱序、断连和多接收器，再测实机退出和恢复。暂不支持外部文件声明 HID 接口。
- `SetupStep.swift` 根据当前状态提供下一步，点击时重查。新增步骤需覆盖中英文按钮宽度、快捷键录入互斥和偏好保护。菜单渲染归 `StatusMenu.swift`。

## Build 38

1. 在空白测试对话中只测启停，分别使用 Fn 和 DJI。首次焦点暂缺时只能恢复同一普通窗口中的稳定输入框。若已恢复，确认这轮无法自动提交。切换应用、输入或取消不得触发延迟动作。
2. 关闭仅测试启停。空闲和忙时各用两种触发方式，先核对是否从原输入框发出，再由收件侧检查一次且仅一次。已有草稿、换来源、焦点变化等分开验证，切勿用真实敏感内容。
3. 在插队后检查输入框短暂失焦与恢复。仅观察原编辑器，不补发。不确定时查队列与对话。应用最近操作只能证明请求或本地状态。记录版本、开关、结果和动作次数，不记录语音或文字。

[隔离验证与实机边界](COMPATIBILITY.md#build-38) · [用户说明](../README.md)

## 产品判断

适合需要边走边补充指令、在多个编辑器间切换、或用外置麦克风减少键盘操作的 Mac 用户。核心是同一个动作控制当前输入位置，沿用目标应用的语音能力。只偶尔口述几句话的用户可以直接使用系统听写。对这类用户，额外授权和维护的成本可能超过节省的操作。

先验证两次操作能否可靠完成一条指令。现阶段不承诺任意耳机、任意应用都能自动发送。耳机能作为音频输入，不代表按钮会发出可识别的 USB 报告。双击 Fn、用户设定的组合键、已支持的 DJI 单次短按共用前台应用判断。DJI 不使用快速双击或长按。

## 哪些应用需要开发适配

1. **先配规则。** 在“应用规则”页（Build 29 为“高级”）选择应用，或在同页底部（Build 29 为“操作”页）导入 [系统听写示例](../Examples/system.json)。普通输入框用系统听写。应用有独立听写按钮时，可选实验性按钮识别。两者都手动提交。
2. **再选触发键。** Fn、DJI、应用快捷键和悬浮按钮都进入同一条控制流程。应用快捷键是用户按下的键。各应用实际收到的按键或控件操作由适配代码决定。
3. **最后判断是否开发。** 新设备协议、特殊的开始或停止命令、会话链接、自动发送和忙时行为需要单独适配。浏览器按应用标识匹配，不能按网址区分。不要给第三方规则添加任意脚本、自动回车或提交授权。

## 0.9.8 起的阶段目标

| 阶段 | 交付与验收 | 进入下一步之前 |
| --- | --- | --- |
| 0.9.8 · Build 36 本地候选 | 应用规则页按所选标识只读自检。停用、固定目标冲突、缺少授权、无触发、测试模式及版本未知有明确反馈。核对中英文、外观、刷新开销、双架构、镜像与回退。 | 保留日用版本。真实验收分开进行，模拟成功不代表送达。 |
| 0.9.9 · Build 37 本地候选与日用稳定性 | 依照下方“推进和验收”记录 Fn、DJI 的启停、普通发送和插队。再测权限撤回、唤醒、拔插、切窗和错窗保护。 | 错发、重复或跨来源提交均阻断发布。对照运行空闲能耗和连续使用开销。 |
| 0.10 · 常用应用 | 优先验证 Antigravity，再测一个文档编辑器、一个聊天软件、一个带终端的开发工具。记录版本、入口、停止和人工确认路径。 | 普通规则默认手动发送。只有无法靠配置稳定完成的场景才引入新适配器。 |
| 0.11 · 可分发性 | 逐项验证设置迁移、回退、签名及权限保留，补齐最低系统版本和实体 Intel 验收记录。 | 签名与公证依赖可用证书。未核验的组合在兼容表中单列。 |
| 0.12 · Windows 可行性 | 在真实 Windows 上先验证设备枚举、按键归属、系统听写和退出后音量恢复。 | 完成硬件实测后再决定是否提供独立客户端。 |

### Build 37 的实现和复测边界

1. `CodexBinding.swift` 管理两种回车检查。普通发送与忙时反向插队读取同一桌面设置格式，分别验证各自需要的条件。设置自检只解释当前状态。运行时在原输入框、原进程、无草稿、已停止、转写稳定、目标动作唯一且输入计数未变时才继续。显示确认或倒计时后，发键前重新执行检查。无法确认时不重试。
2. `TriggerRunner.swift` 每次只处理一项触发，固定进程、输入框和输入计数。设置、菜单、切换应用、暂停或睡眠触发重置时取消等待，旧任务不得更新新会话。恢复只请求一次，等待期间让出主线程。页面查找在节点之间分段，单次辅助功能调用仍可能耗时。停止后的焦点请求由下一次状态检查确认。
3. 在可访问桌面的 Mac 上按下方双架构命令测试。流程测试默认 synthetic，独立子进程使用临时配置，不能指向用户 Codex 配置。新增用例分别检查回车设置缺失、非普通发送、按键覆盖及确认中途变更均零提交，控件迟到时只启动一次，取消、重置、输入变化后零操作。主线程等待测试覆盖任务让出和重叠请求。仅测试工具使用的同步等待封装不得编入安装包。
4. 先保留原应用与上一候选。通过隔离回归后才安排真人复测。检查当前窗口普通发送和忙时插队、录音中途切换、系统授权变化、外设拔插、睡眠唤醒及空闲开销。仅在空白测试区且用户明确允许时做真实发送。

### Build 36 的实现和复测边界

- 目录和自检共用精确标识查询。触发键与实际注册共用应用覆盖优先规则。固定其他目标时，报告明确指出冲突，不改变控制对象。检查只按用户操作生成，不定时扫描，不保存结果。自检不接收脚本，不判断实际送达，也不授予发送权限。
- 菜单和悬浮窗同一轮显示只按需读取一次每种权限。设备页只在连续刷新时复用不足一秒的显示值，进入页面和恢复焦点时失效。实际按键、发送、权限监视和自检仍现场核对。测量时区分连续刷新、首次打开页面和实际操作延迟。
- 用下方双架构命令复测，流程测试指定 synthetic。macOS 登录会话需可访问测试子窗口。若控件数为零或初始输入框不可用，记录失败并在正常桌面复验，不能放宽断言。预览以模拟偏好生成，不能作为本机授权状态的证据。
- 打包在支持相应参数的系统上使用 diskutil 只读挂载并推出，旧系统保留 hdiutil。挂载失败直接退出。验证架构、签名、应用目录、安装说明、镜像校验和挂载清理。

### Build 35 常用应用与性能验收

- `AppDirectory.swift` 只负责展示。增加目录项需要精确 bundle ID、名称、分类。不预置动作，不能改变 `NativeApp.presets`。本地查找按需执行，未安装、找不到或标识不符时仍可手选。目录外的普通应用也可以不用改代码，直接导入经校验的 `MicRelay/1` 规则。
- `ManualRuleCard.swift` 管理提示、键盘设置入口和应用级听写选择。选择应用不改偏好。“选用系统听写”走与下拉框相同的规则数量限制和持久化逻辑。切换页面不能把旧按钮动作应用到当前应用。
- `SystemDictationCommand` 只识别“编辑”菜单中的明确听写命令，按下前复核可用性、标题、进程、可编辑状态、焦点和授权。多项、禁用或首次唤起时只见停止项均拒绝。没有匹配命令时，只有明确配置为系统听写的双 Fn 路径可按原有逻辑回退，且不用于仅启动请求。测试构建禁用此全局回退。普通应用永远不使用 Codex 的定向提交键。
- `Preferences` 仅在设备页刷新设备、授权与目标下拉框。菜单复用只依据页面状态，不能作为运行时授权。切换范围、目标或规则后要重新计算。主开关、暂停、快捷键与发起实际动作时的实时检查保留。
- 运行上一代的双架构验收步骤。新增六项系统菜单用例在独立进程构造测试菜单，系统自带条目不能参与操作。真人复测另用空白输入区，先查授权与语言、菜单命令、可编辑状态，最后核对文字有无保留。不得以发现条目代替现场验收。

完成 `./build.sh test` 后可按需使用以下本地检查。第一项仅输出匹配总数和耗时。第二项在独立偏好中预热，再对各页执行 31 次刷新，报告中位数与第 95 百分位。对比时用相同编译选项、语言和负载，避免将速度断言写死为与硬件相关的固定阈值。

```sh
MICRELAY_DIRECTORY_CHECK=1 .build/menu-test -AppleLanguages "(en)"
MICRELAY_BENCHMARK=1 .build/menu-test -AppleLanguages "(en)"
```

### Build 34 候选版的验收目标

按“识别目标 → 判断应用能力 → 检查提交条件 → 一次操作 → 只读观察”的顺序排查。Build 33 四轮真人结果只作基线。新版是否降低真实插队误提示，要另记已收、重复、未收和本地反馈四项。

1. **控制哪个应用**　固定目标优先，否则按触发时的前台应用。设置页显示打开时的快照。再次主动打开时更新来源，后台切换不应改掉正在编辑的规则。无可配置目标时去“操作与设备”。固定窗口失效须重新锁定，不回退到别的窗口。
2. **能做什么**　由 `AppProfile` 根据精确标识、全局范围及本机规则解析。摘要和执行共用此结果。只有 Codex 默认原生方式能使用本机提交策略。Antigravity、通用按钮和系统听写均手动发送。系统听写由系统控件结束。增加模式时覆盖已停用、仅系统、仅启用、无目标、未知应用和不可配置目标。规则文件不接收脚本、按键序列、设备权限或发送授权。
3. **是否允许操作**　守住原草稿、单字、附件、同一窗口和输入焦点、权限、同一触发来源、转写与唯一动作稳定、修饰键和版本检查。只有本机已开启 Codex 自动提交且长度恰为 1 时可瞬时判断换行，不保存该字符。切换来源只允许请求停止。忙时反向插队沿用已核实的版本清单与键位检查，失败不得改成普通回车或排队。
4. **请求后能证明什么**　`Dictation` 丢弃待提交任务后才观察。观察阶段没有待执行的按钮或按键。原输入框连续观测为空且跨度至少 250 毫秒才显示清空。最多观察 3 秒。忙时仅在观察阶段容许唯一且明确禁用的排队或插队按钮。缺少证据、焦点切走或观察中断，保留“已请求”。超时仍持续观察到多字符及可用动作至少 500 毫秒才提示“文字仍在”。动作本身结果不明时提示核对。不补发，不读取聊天记录，也不将清空当作送达。
5. **如何复验**　以下流程使用测试偏好和独立子进程。两架构顺序执行，勿并行写入同一构建目录。Intel 测试在 Apple Silicon 上需要 Rosetta。预览仅含测试界面，非真人回执。

```sh
mkdir -p .build/preview/panel
MICRELAY_RULE_PREVIEW="$PWD/.build/preview" MICRELAY_PREVIEW="$PWD/.build/preview/panel" ./build.sh test
./build.sh test-intel
for arch in arm64 x86_64; do
  ./Tools/test-accessibility.sh "$arch" || exit 1
  ./Tools/test-flow.sh "$arch" synthetic || exit 1
done
./build.sh
./Tools/package.sh
```

发布前用空白测试对话分别核对 Fn 和 DJI 的普通发送、忙时插队，每轮只出现一条且无手动操作。另测单字草稿、附件、切窗、跨来源、撤权、未知版本、排队及回执丢失。记录来源、动作计数和结果即可。检查深浅外观、增强对比度、减少动态效果、键盘焦点和 VoiceOver。发生误发或重复立即停用自动提交并回退。旧版与候选共用偏好，禁止并行运行。

### Build 31 运行与验收

以下规则更新了 Build 30 的设置窗、跨来源停止与设备恢复策略。

- 设置窗非模态，重复打开复用同一窗口。设置获得焦点时中止待提交任务，快捷键录入期间不触发听写。切回目标后检查 Fn 和应用快捷键。关闭设置不得把其他前台应用切走。
- 在同一目标、路由和焦点下，已确认的听写允许改用另一来源停止。只停止，禁止跨来源自动发送、排队、插队。切换焦点或已有草稿时必须保留文字。原来源的 Codex 版本验证、键位检查和单次提交约束不变。
- 最近操作只保留内存中的 15 条时间、来源和状态，可清空。不要写入文件、复制文本或收集输入。DJI 提示音默认关闭，不调整系统音量。默认输入提醒依据系统设备名推断，应用可另选输入，提示不等于实际音源检测。
- 正常热插拔沿用 HID 通知。设备打开失败时有限重试，断开、休眠、撤权、切换设备和暂停时检查旧回调不会重新接管。实机验收包含睡眠唤醒、重插、默认设备变化、提示音启停和两种交叉停止顺序。模拟用例不替代真机。

### Build 30 配置边界与回退

Build 29 和 Build 30 的 MicRelay/1 文件只保存应用标识与听写方式。通用值为 `system`、`disabled` 和普通第三方应用可用的 `buttons`。内置应用还可选 `nativeButton`，Antigravity 可选 `antigravity`。未提供的应用保留本机规则。要恢复默认方式，在应用列表中移除该应用规则，这也会移除它的专属快捷键。

常用页显示触发、目标与结束方式的配置摘要。跟随前台时以打开设置前的应用为参考，固定目标优先。此摘要不代表已获得焦点、接收器在线或消息送达。选择应用只编辑规则，固定目标才会改变控制对象。

应用规则页和实际触发共用 AppProfile。按精确 bundle ID、全局范围和所选听写方式解析能力。LocalSubmission 仅向 Codex 默认原生模式提供自动发送策略。沿用同一套本机 submit、delivery、busyMode，避免迁移副本与回退版本分歧。改用按钮、系统听写或停用时原授权暂停，恢复默认模式后原设置仍有效。切换应用不转移授权。新增适配器必须另测草稿、焦点、停止、重复提交和错窗。

导入先整体校验，再列出新增和替换项。合并前重新比对原规则，已变化、合并后超过 100 条或本机值异常时不写入。重复导入同一文件不修改偏好。示例 manual.json 会将 Codex 改为手动按钮模式，仅测试通用系统听写时用 system.json。

### Build 30 验证与工程边界

- 插队组合键由已验证版本表、回车模式、队列偏好及快捷键覆盖共同约束。当前版本表包含 26.1218.51550 和 26.1218.102019。后者使用本机已安装版本的实际按键处理函数和隔离提交回调验证，未验证真实送达。版本、目标身份、快捷键和配置校验失败时分别提示，均不派发。新增版本需先在该版本实测，保留未知版本拒绝用例。
- 主界面预览使用隔离偏好，测试入口在 Tests/AppSmokeTests.swift。透明度以滑块旁的预览为准。空闲图标和水滴跟随滑块，指针移近时提高可见度，展开、停止和提交按钮保持清晰。设置侧栏图标不随滑块变化。
- 贴边水滴可见 20×48 pt，命中区 28×56 pt。点水滴只展开。右键仍打开菜单。停止回执用细环区分操作键，回执不能证明服务端收到了消息。
- 设置窗仍是模态。录入快捷键、权限弹窗、目标回切和提交检查共用模态状态。改非模态前必须分别测试这些状态，不允许在录键时启动或发送。控件树查找已有 0.9 秒时限，后续先量测节点数与耗时，再确定数量上限。遍历不完整时不能判定唯一。
- 真机复测应覆盖同窗口切换对话、单字草稿、连续触发、切换触发方式、授权后重开、USB 热插拔与休眠唤醒、退出后音量恢复、不同默认麦克风、跨屏、不同缩放比例和浅深背景。每种触发方式分别测仅停止、普通发送和忙时插队。没有单独确认前只测计数与隔离控件。
- 暂缓跨来源自动停止、改变默认输入、录音提示音、诊断复制与自动重试。设备打开失败和设备尚未插入要区分处理。诊断如需持久化或写剪贴板，应先重新审查隐私约定。签名身份可通过现有 SIGNING_IDENTITY 配置，禁止将证书或凭据入库。

## Build 29 扩展约定与验收

| 变更 | 复用位置 | 验收边界 |
| --- | --- | --- |
| 触发键 | `Shortcut.swift` 的应用覆盖和全局回退 | 固定目标优先，否则取前台应用。一次只注册一组。停用、失效、冲突、切换应用均不得触发其他动作。 |
| 应用能力 | `Policy.swift`、`Profiles.swift` | 用 bundle ID 和明确能力匹配。新增应用默认手动发送。导入仅合并听写规则，拒绝未识别字段、任意按键脚本和链接。 |
| 菜单 | `QuickActions.swift`、`Preferences.swift` | 菜单与设置共用偏好。无自动提交许可时不显示忙时选项。新应用不得继承 Codex 的发送键。 |
| 对话定位 | `Target.swift`、`CodexBookmark` | 进程、窗口、输入框和会话是不同身份。仅允许本机 UUID，拒绝参数与新建。跳转和录音分开，不能据打开成功判断对话正确。 |
| 提交 | `Dictation.swift` | 按原会话检查空框、焦点、停止、转写稳定与唯一动作。失败保留草稿，不重试。锁定窗口不保证锁定对话。 |

**回归要求**　先跑中英文菜单、快捷键注册与规则隔离，再跑两个架构的独立窗口测试。测试子进程只接受父进程的按键，初始控件和字符数需连续两次一致。草稿、未停、控件歧义、其他输入和倒计时取消都要验证零提交。真人送达另验，不能用模拟计数替代。

**待处理的技术债**　现有对话链接没有可验证的到达回执，同一窗口切换会话可能复用输入框。获得可靠的会话标识之前不做跳转后自动录音。适配第二个具备忙时操作的应用时再抽取共用动作接口。若需共享快捷键，单独设计新版本格式和导入冲突预览，保持 MicRelay/1 兼容。macOS 27 的打包工具已提示挂载与卸载命令弃用，后续迁移需保留 macOS 14 兼容路径，并重复只读挂载、签名及内容比对。

## Build 28 行为

参见[分阶段交付和验收表](STAGES.md)。跟随前台是默认模式。固定应用、锁定窗口、仅测试启停、再按确认、倒计时和合并规则均在“操作”页。只有主动点击菜单才会请求新建对话。下方 Build 25 是历史基线，固定应用时按键可跨应用调用。

## Build 25 的行为和边界

设置中的“添加应用”按应用标识建立本地规则，不持久化路径和聊天内容。新增应用不需要加入预设表。通用按钮模式复用 Antigravity 的听写状态判断与停止确认，但没有定向按键和提交能力。需要独立动作或快捷键的程序才考虑新增内置适配。浏览器规则对所有站点生效，建议只用手动发送。

默认仅 Codex 和已配置应用响应触发。系统权限与前台规则分开，后者仅是程序自律。应用激活时重配监听，触发时复查应用标识，提交时再次检查原进程、窗口和焦点。离开范围时释放自定义快捷键和 DJI 消费控制接口，设备测试模式例外。切换期间不保证硬件音量事件无缝交接。网页按浏览器应用匹配，不区分站点。

参考 [Apple 前台激活通知](https://developer.apple.com/documentation/appkit/nsworkspace/didactivateapplicationnotification)、[Apple 权限范围](https://support.apple.com/en-us/149699) 和 [Karabiner 前台应用条件](https://karabiner-elements.pqrs.org/docs/json/complex-modifications-manipulator-definition/conditions/frontmost-application/)。

| 按键时的场景 | 程序行为 | 用户如何确认 |
|---|---|---|
| Codex 当前输入框空白（含结构换行） | 原触发方式再操作一次。Esc 请求停止。确认原编辑器、工具栏、稳定转写和唯一普通发送动作后，向原进程发送一次 Return | 波形消失后检查对话是否新增一条。界面恢复不证明送达 |
| 有原草稿、可识别的附件、控件冲突 | 只停止，手动发送 | 查看黄色提示和草稿。辅助功能无法识别全部附件，敏感内容先关闭自动发送 |
| Codex 正忙 | 普通发送跟随 Codex。排队或插队只请求对应按钮。选择插队但只显示排队时，Build 27 还支持核实桌面版与配置后定向发一次 ⌘Return，否则保留文字 | 检查队列或当前任务是否收到引导。不能靠箭头外观判断 |
| Codex 未运行，其他程序在前台 | 不拉起 Codex，未配置的应用不触发 | 已启用的应用按规则听写，手动提交 |
| Codex 前台但没有可识别的输入框 | 提示选择对话并点入输入框，不自动新建 | 先选目标对话或自行打开新对话 |
| 已显示新对话页且存在可用编辑器 | 与普通编辑器相同，无法据此证明已有具体会话 | 若不希望发起新对话，先选已有会话或关闭自动发送 |
| 多窗口、失焦 | 只尝试恢复原窗口原编辑器。切换应用、目标变化或有干扰输入时取消或转手动 | 先在原应用检查录音和草稿，避免重复按键 |
| Antigravity 桌面版 | 默认不触发。高级设置可选系统听写或实验性原生听写，识别原编辑器旁唯一听写控件，仅当控件明示快捷键且附近存在唯一普通发送动作时才定向使用 Control + M，其余仅操作已识别的听写按钮 | 手动发送。语音通话静音和听写分开 |
| 文档、邮件、微信、网页、Godot、VS Code | 启用后在可识别的可编辑区域请求系统听写，不自动回车，不模拟运行命令 | 以目标程序的听写指示为准。自绘编辑器或不提供编辑属性时需手动输入 |
| Terminal、iTerm2、Ghostty、Warp 的已列出标识 | 阻止自动触发并提示手动听写 | 嵌入式终端无法全部识别，建议对相关 IDE 使用按应用停用 |
| 密码框、只读框、无焦点 | 无法确认普通可编辑属性时不自动输入 | 点入普通输入框再操作 |
| 缺权限或接收器断开 | 取消本轮提交。分别检查辅助功能和 DJI 输入监控 | 可用键盘代替接收器，仍需辅助功能 |

## 为什么改变实现

旧版在空框判断中依赖语音按钮文案，导致正常空框被拦截。另有多次辅助功能按压请求成功但文字仍留在输入框。两者需分别验证。禁止固定时间盲发的规则保留，普通发送改为状态确认后的一次定向回车。发现提交快捷键覆盖、焦点改变、按下修饰键或结果不明时不补发。最后一刻界面变化仍有风险。

## 产品方案（分步实施，已实现范围见上表）

**选择前台应用，再确认输入位置。** 用户只要记住一套手势。第一次请求听写，第二次请求停止并按已选策略处理。MicRelay 不自行录音，不把文本转交另一个模型，也不把打开新对话当作恢复失败的手段。

### 用户如何配置

1. 常用页保留触发方式、启用应用、停止后的动作。保留现有开关和偏好，提供“添加当前应用”与“选取应用”两种入口。使用应用标识匹配，名称和图标只用于显示。预置规则不等于启用应用。
2. 每行显示应用、听写方式和停止后行为。默认仅启用 Codex，保留用户已有显式规则。新增应用先手动发送。排队和插队放在 Codex 高级选项，互斥单选，默认手动。没有对应能力时隐藏动作，不增加并列开关。
3. 添加应用时检查系统冲突、已注册快捷键、触发键与目标快捷键重合、已知键位覆盖。无法检测的显示“需试按”。提供“只测开始和停止”，不提交、不关闭已存在的录音。首次试按使用空白输入框，区分接收到按键、目标已开始、目标已停止三个结果。
4. 悬浮窗直接告诉用户再按会做什么。例如“再按停止”“再按停止并尝试发送”。有草稿时显示“已保留草稿，手动发送”。没有可用输入框时提示点入对话，不抢焦点。没有发送回执时只报告实际观测到的状态，不自动重试。

### 技术选择

| 方案 | 收益 | 代价及采用条件 |
| --- | --- | --- |
| 当前内置分支 | 改动小，适合验证 Codex | 每加一个应用都要改主流程。作为回退路径保留 |
| 应用预设和独立适配器（推荐） | 共用触发、权限、状态和安全检查，每个应用只定义不同动作 | 先把现有行为迁入内部接口，用两个差异明显的应用验证边界 |
| 全部用宏或模拟键 | 快速覆盖有稳定快捷键的应用 | 不能证明按键作用于正确会话，也不能确认停止和送达。只用于可确认输入位置的听写 |
| 每个应用单独装插件 | 宿主可能提供编辑器、命令和会话信息 | 仅当公开接口能改善焦点或状态判断时再开发。评估版本维护和安装成本 |
| 全部走系统听写 | 用户无须学习另一套操作 | 依赖系统语言、听写设置和可编辑控件。适合作为用户明确选择的兼容方式，手动发送 |

**一次触发只执行一次动作。** 先选能操作当前会话的官方命令，其次是已核对的应用快捷键、能唯一定位的辅助功能控件，最后是用户开启的系统听写。只有在动作发出前发现不可用，才可另选已允许的方法。发出后结果不明，停止自动化。不要把 API 新建的后台会话当作当前桌面对话。

- 触发入口与应用命令分离。Fn 双击、DJI 单次短按、自定义组合键和悬浮按钮产生统一的操作请求。不要把用户按的键原样转发给所有应用。DJI 不模拟长按、双击或其他设备键。
- 规则只保存应用标识、启用状态、适配器、支持的输入区域、已有快捷键映射、停止和忙时策略、已核实版本。初期仅内置适配器，设置界面写入本地偏好。Build 25 的通用规则只保存标识和模式。导入预设若将来开放，只接受可校验的声明值，禁止脚本、任意命令、按键序列及预设自行启用发送。
- 适配器负责判断可否开始、请求开始、判断听写状态、请求停止并保留文字、识别可用的提交动作、报告已观察到的结果。区分切换键、独立停止键、取消键、按住说话。只有切换键且不知是否还在录音时，禁止再次盲按，避免反向启动录音。
- 主程序统一保管本次触发来源、进程、窗口、编辑器和可用的会话标识。自动提交条件由主程序决定，适配器和用户配置都不能放宽。初期仍仅限 Codex。工作区切换、同窗口切会话、用户打字、控件不确定、语言版本不匹配、切换输入法候选、附件或原草稿均需安全退出或保留手动处理。
- 权限页拆分显示系统授权范围、当前应用是否可操作、DJI 输入监控、接收器连接及系统音频来源。全局授权下仍只处理已启用的应用。系统单应用授权可以保留为可选路径。不能用全局信任布尔值代替目标可用性检查。诊断只在用户主动测试时显示阶段和失败原因，不采集聊天、按键内容、音频或剪贴板。

### 应用适配优先级

以下为候选调用方式。官方文档说明应用自身能力，不代表 MicRelay 已适配或用户本机仍是默认键位。

| 应用 | 推荐调用方式 | 进入下一阶段的条件 |
| --- | --- | --- |
| Codex | 沿用现有启动键检测与 Esc 停止验证。普通发送与忙时动作分别确认 | 先验证实际送达，再测试排队和插队。只有已确认专用命令才考虑组合键，不改用户设置 |
| Antigravity 桌面版 | 官方支持 Control + M 切换听写。Build 24 已加入条件式快捷键与按钮路径。需在普通消息框验证两者，分开记录结果 | 区分消息框、文档批注、代码、终端和实时通话。不能确认输入区域时不用 Control + M。仅手动发送。[官方语音转写](https://antigravity.google/docs/features/#voice-transcription) |
| VS Code 聊天 | 官方实验性聊天听写使用 Mac 的 Command + I 切换。Esc 会取消并移除本轮转写。编辑器另有命令 | 先测试聊天区域。需要区分终端和编辑器时，评估扩展能否获取必要上下文并调用受支持命令。不得假设衍生编辑器兼容。[语音文档](https://code.visualstudio.com/docs/configure/accessibility/voice) · [命令接口](https://code.visualstudio.com/api/extension-guides/command) |
| Gemini Mac | 当前聊天麦克风与跨应用 Speak to Window 是不同功能。后者可能占用 Fn 并向服务发送窗口上下文 | 只检查键位冲突，不自动启动跨应用功能，不推断用户已启用。[Google 帮助](https://support.google.com/gemini/answer/17011627?hl=en) |
| Claude Desktop、Cursor | Quick write 的按住输入和 Cursor 双向语音都有不同副作用 | 不模拟长按，不把通话当听写。先用可编辑区域的系统听写，逐项核实原生能力。[Claude 帮助](https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop) · [Cursor 语音说明](https://cursor.com/changelog/voice-chat) |
| 浏览器、Godot、其他编辑器 | 仅显式启用系统听写，手动发送 | 浏览器应用标识无法区分站点。如确需站点级支持，单独评估最小站点权限的浏览器扩展 |

### 推进和验收

1. **先验收现有包。** 不因测试失败连续换包。核实两项权限及本机有效键位，先在空闲测试对话关闭发送，分别测 Fn 和 DJI 各一次，再开启普通发送各一次。先定位失败阶段再做重复测试。上面四次通过后，普通发送每种来源累计各 10 次，每次只新增一条真实消息。以对话实际收到为准。遇到误发、重复或错窗立即停用自动发送。
2. **验证边界。** 逐项覆盖已有单字或多字、附件、空转写、终端、输入法候选、切换窗口或同窗换会话、弹窗、断连、睡眠和撤销权限。无对话时不启动新会话。切到未配置应用复核快捷键和 DJI 原始音量；切回重新验证。排队和插队单独验收，只有本次消息影响当前任务且任务继续，才算插队成功。
3. **验证第二种应用。** 先用 Antigravity 验证切换键和手动发送，确认修改一条规则不会改变 Codex 的行为。以现有预设对照验证后再提取通用接口。首批不提供任意脚本、后台自动发送或插件商店。
4. **决定是否开发插件。** 若快捷键和必要的焦点检查足以完成两次操作，维持现状。若无法区分聊天与终端，且扩展能可靠提供这个信号，优先做 VS Code 最小原型。若仍不能确认目标，维持手动操作。
5. **减少重授权。** 首次引导、应用内帮助和安装说明统一版本与默认范围。核对旧设置迁移、临时签名升级、撤权和回退。获得稳定签名身份后测试跨版本授权保留情况，不承诺永久免授权。

## 证据和参考

- [Codex 焦点丢失报告](https://github.com/openai/codex/issues/66537) 是用户报告，未证明本机故障有相同成因。
- [OpenAI 对 Queue 和 Steer 的区分](https://developers.openai.com/blog/mastering-codex-remote-for-engineering) 说明业务语义，未提供本机桌面版快捷键保证。
- [Antigravity 快捷键](https://antigravity.google/docs/cheatsheet/) 与 [语音模式](https://antigravity.google/docs/voice-mode/) 区分桌面 App 和 CLI。CLI 的 F5 不能推断为桌面版听写键。
- [Apple 听写故障排查](https://support.apple.com/zh-cn/guide/mac-help/mchlc480652b/27/mac/27) 涵盖麦克风来源、快捷键和设置。
- [VS Code 功能表](https://code.visualstudio.com/docs/agents/reference/ai-features-cheat-sheet) 区分语音模式和听写，需要按版本验证。

## 开源项目参考与取舍

以下是基于公开说明的设计建议，未做相同设备上的识别率或延迟对比。

| 参考 | 可借鉴的设计 | MicRelay 的下一步 |
| --- | --- | --- |
| [VoiceInk](https://github.com/Beingpax/VoiceInk) | 按应用或网址选用配置 | 优先按应用显示适用选项。网址识别涉及额外权限和隐私，暂不启用 |
| [MicFlow](https://github.com/Lucas-learner/MicFlow) | USB 与蓝牙连接切换，分别显示音频和按键状态 | 先验证 USB 拔插、唤醒和恢复音量键。蓝牙另做设备验证 |
| [Handy DJI Mic Trigger](https://github.com/drpedapati/handy-dji-mic-trigger) | 将接收器事件转换成听写触发信号 | 新设备只提供统一触发信号，复用前台判断和会话保护 |
| [Handy](https://github.com/cjpais/Handy) | 本机离线语音转写 | 优先复用已有听写工具，保持 MicRelay 不采集音频 |
