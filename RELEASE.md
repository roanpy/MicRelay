# MicRelay 1.3.1

**临时签名，未经 Apple 公证。macOS 可能阻止打开。**

**Ad hoc signed. Not notarized by Apple. macOS may block this build.**

macOS 14+ · Apple Silicon / Intel · MIT

## 1.3.1 修复与兼容性

- 仅在可编辑输入框字符数明确为 0 时允许自动提交。单字符草稿、重复发送动作、焦点变化、权限失效和迟到的听写工具栏均不会自动提交。部分客户端空行也会计为 1 个字符，此时请手动发送。
- 加强密码框、只读控件、改键和超时检查。不会模拟回车或数字键盘 Enter 发送消息。
- 仅提供 macOS 通用安装包。Windows 键盘接 Mac 时可选自定义组合键。暂无 Windows 原生版。

## 更简单的语音控制

- 菜单保留语音控制、悬浮按钮、设置和退出。取消“启用语音控制”可暂停 MicRelay 的全部触发方式，释放接收器和快捷键，恢复时沿用原设置。正在进行的听写请在原应用结束。
- 空闲时只显示一个可拖动的麦克风。识别到 Codex 听写后显示计时和停止按钮。方块只请求停止，不发送。用悬浮按钮开始、已开启自动提交且符合条件时，点纸飞机才会尝试提交。
- 在“常用”设置快捷键、双击 Fn、DJI 按键、Codex 提交、登录启动和悬浮按钮。在“高级”选择应用规则与接收器，测试按键或检查权限。
- 无需外接麦克风。DJI 按键、双击 Fn 和自动提交默认关闭，升级保留已有选择。

## 1.3.1 fixes and compatibility

- Automatic submission requires a writable editor and a confirmed zero character count. A single character, competing send actions, changed focus, revoked permissions or a late toolbar prevent automatic submission. If the editor counts a blank line as one character, send manually.
- Improved checks for secure and read-only fields, key overrides and timeouts. No Return or keypad Enter is synthesized to send.
- macOS only. Use a custom shortcut with a PC keyboard on Mac. No Windows installer.

## Simpler voice controls

- Four menu actions control activation, visibility, settings and quitting. Turn off voice control to release the receiver and shortcut without losing preferences. Finish ongoing dictation in its original app.
- Drag the idle microphone to move it. Confirmed Codex sessions show a timer and a stop button. The square only requests a stop. The paper plane requests submission for eligible sessions started from the floating button with submission enabled.
- General contains shortcuts, double Fn, DJI control, Codex submission, login and the floating button. Advanced contains app rules, device selection, button testing and permission checks.
- No external mic is required. DJI control, double Fn and submission default to off. Existing choices are preserved.

## 安装与校验 / Installation

下载 DMG 和校验文件后运行下方命令。请先退出并备份旧版。若系统拦截，请审查源码后在本机构建。升级后可能需要重新授权。

Download the DMG and checksum together. Run the command below in the download folder. Quit and back up your previous copy first. If blocked, review the source and build locally. macOS may ask for permissions again.

```sh
shasum -a 256 -c MicRelay-1.3.1-universal.dmg.sha256
```

```text
f40462a0231ffac3d77e2717d4863bcb68fe49aa58a807ff0df1bf29adda278f  MicRelay-1.3.1-universal.dmg
```

## 验证范围 / Verification

- arm64 原生与 x86_64（Rosetta）分别通过 581 项逻辑检查、中英文界面和 7 种独立 AppKit 控件测试。已在 Apple Silicon 上从 DMG 安装启动，并解压验证旧版备份。
- Native arm64 and x86_64 under Rosetta each passed 581 policy checks, bilingual UI tests and seven isolated AppKit controls. Installed from the DMG on Apple Silicon and verified the extracted rollback copy.
- 未实测实体 Intel Mac、Windows 键盘、真人按键、实时语音、Codex 真实发送或 Antigravity 原生听写。
- Physical Intel hardware, PC keyboards, physical gestures, live speech, Codex delivery and native Antigravity dictation remain unverified.

[兼容性与复测步骤 / Compatibility and test instructions](https://github.com/roanpy/MicRelay/blob/v1.3.1/docs/COMPATIBILITY.md)
