# MicRelay 0.9.9 Beta · Build 61

**临时签名，未经 Apple 公证，macOS 可能阻止打开。**<br>
**Ad hoc signed and not notarized by Apple. macOS may block launch.**

macOS 14+ · Apple Silicon / Intel · [中文指南](README.md) · [English guide](README.en.md)

**状态 / Status**　main 分支与本地安装包为 **Build 61**。GitHub Release 最新公开未公证安装包仍为 **Beta 56**，下载链接见 README 顶部。<br>
**main and the local installer are Build 61.** GitHub Releases still offers **Beta 56**. See the README for public download links.

## 首次触发 / Initial focus

Codex 首次触发后，若原窗口短暂缺少焦点，MicRelay 会短暂等待同一输入框连续两次出现。恢复后仅启停听写，文字保留供手动发送。窗口、输入框或输入操作改变时取消。

If focus briefly disappears after the first Codex trigger, MicRelay waits for two consecutive observations of the original editor in the same window. Recovered sessions leave text for manual submission. A different editor, window or new input cancels recovery.
