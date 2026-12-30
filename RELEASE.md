# MicRelay 0.9.9 Beta · Build 68

**临时签名，未经 Apple 公证，macOS 可能阻止打开。**<br>
**Ad hoc signed and not notarized by Apple. macOS may block launch.**

macOS 14+ · Apple Silicon / Intel · [中文指南](README.md) · [English guide](README.en.md)

**状态 / Status**　Build 68 为本地候选版。README 顶部下载链接指向 Beta 56。详见[验证范围](docs/COMPATIBILITY.md#build-68)。<br>
**Build 68 is a local candidate.** The download in the README is Beta 56. See [verification results](docs/COMPATIBILITY.md#build-68).

## DeepSeek Harness / DSH

推荐在 DSH 中使用 Mac 系统听写并手动发送。应用目录附带 DSH 条目和可导入的 `system` 规则示例。中英文原生按钮标签配置作为实验选项保留。实测 DSH 0.4.0-rc.2 可定位按钮但未启动原生录音，且不启用自动发送或插队。用户本机当前选用哪种规则由用户设置决定，仓库不保存个人偏好。

macOS Dictation is recommended for DSH, with manual sending. App suggestions include DSH and an importable `system` rule example. Chinese and English native-button labels remain available as an experimental option. Live testing on DSH 0.4.0-rc.2 located the button but did not start native recording. Neither mode enables auto-send or steering. Local user preferences are never stored in the repository.

## 切回时的焦点恢复 / Focus recovery on return

固定 Codex 后切回应用时，如果系统暂时没有返回焦点，MicRelay 会在同一个窗口内短暂等待。仅在未锁定窗口、只有一个普通窗口且能确认输入框时继续。这次听写停止后保留文字，请手动发送。

When switching back to pinned Codex, MicRelay briefly waits in the same window if macOS reports missing focus. Recovery requires a single standard window, no window lock and a confirmed editor. Dictation recovered this way leaves the text for manual sending.

## 固定应用 / Pin an app

在「应用规则」选择已启用的应用，点「固定此应用」。在其他应用中双击 Fn、短按 DJI 或使用目标的快捷键，MicRelay 会先切回固定应用。点「跟随前台」即可取消固定，保留原有规则。例如，固定 Codex 后，若已有唯一窗口且当前对话输入框就绪，一次触发即可切回并开始听写。刚启动或无法确定窗口时，请选好对话、点入输入框再触发。使用系统听写的应用切回后需要再触发一次。固定应用不会固定对话，也不会开启自动发送。

In App rules, select an enabled app and click **Pin this app**. Double Fn, a short DJI press or the pinned app’s shortcut brings it forward from another app. Click **Follow active** to unpin it and keep its rules. With Codex pinned, one trigger can bring it forward and start dictation when a single window and its chat editor are ready. After launch or if the window is ambiguous, select the chat, focus the editor and trigger again. Apps using macOS Dictation need another trigger after switching. Pinning an app does not pin a chat or enable auto-send.

## 首次定位与停止提示 / Initial focus and stop feedback

Codex 首次定位时，焦点在网页上就只查这一页。找不到输入框或同时找到多个时，请点入目标输入框。恢复焦点或检测到草稿时，停止后会短暂提示手动发送。具体原因可在「最近操作」查看。

When a Codex web view has focus, MicRelay looks for an editor only on that page. If it finds none or several, click the intended editor. After focus recovery or draft protection, a brief reminder asks you to send manually. Recent Activity shows why.
