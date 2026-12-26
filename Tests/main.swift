import Foundation
var filter = PressFilter()
var count = 0
func check(_ result: Bool) {
    precondition(result, "failed test \(count + 1)")
    count += 1
}
check(!filter.accept(pressed: false, at: 0))
check(!filter.accept(pressed: true, at: 1))
check(!filter.accept(pressed: true, at: 1.02))
check(filter.accept(pressed: false, at: 1.1))
check(!filter.accept(pressed: true, at: 1.2))
check(!filter.accept(pressed: false, at: 1.25))
check(!filter.accept(pressed: true, at: 2))
check(!filter.accept(pressed: false, at: 3))
check(Route.select("com.openai.codex", systemOnly: false) == .codex)
check(Route.select("com.openai.codex", systemOnly: true) == .system)
check(Route.select("com.google.antigravity", systemOnly: false) == .system)
check(Route.select(nil, systemOnly: false) == .system)
check(!Submit.labels.contains("发送"))
check(!Submit.labels.contains("Send"))
check(Submit.labels.contains("Finish dictation and submit"))
for (enabled, same, age, n, expected) in [
    (true,true,1.0,1,true), (false,true,2,1,false), (true,false,2,1,false),
    (true,true,0.1,1,false), (true,true,301,1,false), (true,true,2,0,false), (true,true,2,2,false)
] {
    check(Submit.allowed(enabled: enabled, sameFocus: same, age: age, matches: n) == expected)
}
check(Submit.toolbar(["取消听写", "停止听写", "发送"]))
check(Submit.toolbar(["Cancel dictation", "Stop dictation", "Send"]))
check(!Submit.toolbar(["发送"]))
check(!Submit.toolbar(["取消听写", "发送"]))
check(!Submit.toolbar(["取消听写", "停止听写", "发送", "发送"]))
check(!Submit.toolbar(["添加文件等内容", "听写", "发送"]))
check(Submit.transcriptSwitch("隐藏实时转写文本"))
check(!Submit.transcriptSwitch("其他选项"))
let live = ["AXButton", "AXCheckBox", "AXButton", "AXButton"]
let labels = ["取消听写", "隐藏实时转写文本", "停止听写", "发送"]
check(ComposerPolicy.sendIndex(roles: live, labels: labels) == 3)
check(ComposerPolicy.sendIndex(roles: live, labels: ["取消听写", "显示实时转写文本", "停止听写", "发送"]) == 3)
check(ComposerPolicy.sendIndex(roles: live, labels: ["取消听写", "未知", "停止听写", "发送"]) == nil)
check(ComposerPolicy.sendIndex(roles: ["AXButton"], labels: ["发送"]) == nil)
check(ComposerPolicy.sendIndex(roles: ["AXButton"], labels: ["完成听写并提交"]) == 0)
check(ComposerPolicy.sendIndex(roles: ["AXButton","AXButton"], labels: ["完成听写并提交","完成听写并提交"]) == nil)
check(ComposerPolicy.sendIndex(roles: live, labels: []) == nil)
check(ComposerPolicy.canArm(count: 1, controls: ["听写","停止"]))
check(ComposerPolicy.canArm(count: 0, controls: ["听写","开始新的语音聊天"]))
check(!ComposerPolicy.canArm(count: 2, controls: ["听写","停止"]))
check(!ComposerPolicy.canArm(count: 1, controls: ["听写","排队"]))
check(!ComposerPolicy.canArm(count: 1, controls: ["听写","发送","停止"]))
check(!ComposerPolicy.canArm(count: nil, controls: ["听写","停止"]))
check(!ComposerPolicy.canArm(count: 0, controls: []))
check(ComposerPolicy.canRecover(role: "AXWebArea"))
check(ComposerPolicy.canRecover(role: "AXGroup"))
check(!ComposerPolicy.canRecover(role: "AXTextField"))
check(!ComposerPolicy.canRecover(role: "AXButton"))
for option in [false,true] {
    for shift in [false,true] {
        for other in [false,true] {
            let expected: MenuGesture
            switch (option, shift, other) {
            case (true,false,false): expected = .toggle
            case (false,true,false): expected = .test
            default: expected = .menu
            }
            check(MenuGesture.resolve(option: option, shift: shift, other: other) == expected)
        }
    }
}
print("\(count) checks passed")
