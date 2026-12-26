# 安全与隐私 · Security and privacy

[简体中文说明](README.md) · [English guide](README.en.md)

## 权限和数据

- 默认关闭按键接管和自动提交。仅在测试或启用时请求输入监控，用于匹配选定 DJI USB 接收器的消费控制接口。测试只计数。
- 全局快捷键默认未设置。在设置窗口主动录入时，只保存所选键位和修饰键。平时使用系统注册，不监听普通字符。设置页读取默认输入设备名。Codex 停止听写的后备路径会检查本机 keybindings.json，不记录文件内容。
- 可选的双击 Fn 功能只监听修饰键状态变化，并比较系统按键事件总数以排除组合键，不获取普通按键内容。悬浮窗偏好和手动配置的应用标识及规则仅保存在本机。
- 启用听写控制还需辅助功能，以识别当前窗口、输入焦点、字符数量和相关控件，并调用快捷键或按钮。系统授权范围较广，请只对核实来源的构建授权。
- 程序不收录音频，不保存对话，不使用剪贴板，不在后台联网。手动查看更新时由浏览器打开 GitHub。系统听写和目标应用有各自的数据处理规则。处理敏感信息前，请检查其设置。
- 自动提交默认关闭。面对敏感对话、附件、草稿或多人共用设备，请保持手动发送。辅助功能无法核实会话身份或内容。出现异常时退出 MicRelay，并在目标应用里停止听写。需要时在“系统设置 → 隐私与安全性”撤销权限。

## 报告问题

普通问题请提供脱敏后的版本号、接收器型号和复现步骤。安全问题如有 GitHub 私密报告入口，请优先使用。若入口不可用，请仅在 Issues 请求私密联系方式。请勿公开漏洞细节、账号、凭据、设备序列号、会话内容、完整日志或未脱敏截图。

## Permissions and data

- Receiver control and automatic submission default to off. Testing or enabling control requests Input Monitoring for the selected DJI USB consumer controls. Test mode only counts presses.
- Global shortcuts are opt-in. Only the chosen key code and modifiers are saved during explicit setup. System registration avoids monitoring ordinary typing. Settings reads the default input name. The Codex stop fallback checks local keybindings.json without logging its contents.
- Optional double Fn observes modifier changes and compares aggregate key event counts to reject chords. It does not capture ordinary key contents. Panel preferences and manually configured app identifiers and rules stay on the Mac.
- Dictation control also uses Accessibility to identify the current window, focus, character count and relevant controls, then invoke shortcuts or buttons. The system grants broad privileges. Grant them only to builds you trust.
- MicRelay does not capture audio, retain conversations, use the clipboard or make background network requests. Viewing releases opens GitHub in your browser. Check the receiving app and operating system policies before dictating sensitive information.
- Keep submission manual for sensitive conversations, attachments, drafts and shared devices. Accessibility cannot verify conversation identity or contents. If behavior is unexpected, quit MicRelay, stop dictation in the receiving app and revoke permissions in System Settings → Privacy & Security if needed.

## Reporting issues

For routine bugs, provide sanitized versions, receiver model and reproduction steps. Use private vulnerability reporting on GitHub when available. Otherwise, open an issue asking only for a private contact method. Do not publish vulnerability details, account data, credentials, serial numbers, conversations, full logs or unredacted screenshots.
