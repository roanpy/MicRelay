# MicRelay 0.9.9 Beta · Build 45

**临时签名，未经 Apple 公证。macOS 可能阻止打开。**

**Ad hoc signed, not notarized by Apple. macOS may block this build.**

macOS 14+ · Apple Silicon / Intel · [中文说明](https://github.com/roanpy/MicRelay/blob/v0.9.9-beta.45/README.md) · [English guide](https://github.com/roanpy/MicRelay/blob/v0.9.9-beta.45/README.en.md) · MIT

![MicRelay](https://raw.githubusercontent.com/roanpy/MicRelay/v0.9.9-beta.45/docs/previews/cover-zh.png)

## 从 Beta 38 升级

- **薄荷钛黑图标**　Dock、访达、设置与悬浮按钮共用一套图形。菜单栏可选单色，确认听写后显示动态声波。开启「减少动态效果」后保持静止。
- **第一次使用**　打开「权限与检查」，分别查看辅助功能和 DJI 所需的输入监控。拖入当前应用或用「＋」添加，在系统设置中确认后返回复查。选「常用 → 测试听写」，先在空输入框验证启停。
- **快捷键与规则**　检查双击 Fn、系统快捷键与 Codex 绑定。可预览分组规则，给不同应用指定不同的触发方式。Codex 以外的应用仍手动发送。
- **保护草稿**　提交前复查原窗口、输入框、键鼠操作、权限和目标按钮。操作不明确就保留文字，不会重试。看到「已请求」请先核对对话与队列。
- **更新入口**　设置侧栏新增「检查更新」。只在点按时查询 roanpy/MicRelay 的公开 Beta 版本。下载后自行核验和安装。

## Changes since Beta 38

- **Mint Mic artwork** across Finder, the Dock, Settings and the floating control. A monochrome menu option and animated bars show confirmed dictation. Reduce Motion keeps the bars still.
- **Access & keys** links to the relevant privacy panes. Drag the running copy or use + to add it, grant access in macOS, then recheck. Try General → Test dictation in an empty editor first.
- **Shortcut checks** cover Double Fn, system bindings and Codex overrides. Preview grouped rules before applying them. Other apps still require manual sending.
- **Draft protection** checks the original window, editor, user input, permissions and action immediately before submission. An uncertain result never triggers a retry. Check the chat and queue before resending.
- **Check for updates** looks up public roanpy/MicRelay betas on demand. Download, verify and install manually.

![Light and dark menu icons](https://raw.githubusercontent.com/roanpy/MicRelay/v0.9.9-beta.45/docs/previews/menu-en.gif)

## 安装与回退 / Install and roll back

下载下方同名 DMG 和 .sha256 文件，在下载目录运行以下命令。校验失败请停止。退出并备份旧版，拖入应用程序目录。新旧版共用偏好设置，首次启动请检查自动发送和授权。回退前先退出新版，再恢复原副本。

Download both files below and run the command in the download directory. Stop if verification fails. Quit and back up your previous app before replacing it. Check permissions and auto-send settings after updating. To roll back, quit and restore the backup.

```sh
shasum -a 256 -c MicRelay-0.9.9-beta-build45-universal.dmg.sha256
```

**验证范围 / Test scope**　Apple Silicon 与 Rosetta 各通过 3,787 项逻辑检查、39 个隔离控件和 62 条模拟流程。未在本版实测真实 Fn、DJI 按键或消息发送。

Both architectures passed 3,787 policy checks, 39 isolated controls and 62 synthetic flows each. Live device and message delivery tests are pending. [Verification details](https://github.com/roanpy/MicRelay/blob/v0.9.9-beta.45/docs/COMPATIBILITY.md#build-45).
