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
check(!ComposerPolicy.canArm(count: 1, controls: ["听写","停止"]))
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
check(FnBinding.check(usage: 3, enabled: true, type: "modifier", params: [0x800000]) == .occupied)
check(FnBinding.check(usage: 0, enabled: true, type: "modifier", params: [0x800000]) == .occupied)
check(FnBinding.check(usage: 0, enabled: true, type: "standard", params: [0,42,0]) == .free)
check(FnBinding.check(usage: nil, enabled: false, type: nil, params: nil) == .unknown)
check(FnBinding.check(usage: 0, enabled: nil, type: nil, params: nil) == .unknown)
check(FnBinding.check(usage: 0, enabled: true, type: "standard", params: [0,63,0]) == .occupied)
var pair = FnPair()
func tap(_ t: Double, _ duration: Double = 0.08, _ keys: UInt32 = 0, _ modified: Bool = false) -> Bool {
    _ = pair.observe(fn: true, pressed: true, modified: modified, time: t, keys: keys)
    return pair.observe(fn: true, pressed: false, modified: modified, time: t+duration, keys: keys)
}
check(!tap(1))
check(tap(1.24))
check(!tap(2))
check(!tap(2.2,0.08,1))
check(!tap(3))
check(!tap(3.2,0.5))
check(!tap(4))
check(!tap(4.2,0.08,0,true))
check(!tap(5))
check(!tap(5.8))
check(!pair.observe(fn:false, pressed:true, modified:false, time:5.9, keys:0))
check(!tap(6))
check(tap(6.25))
for id in ["com.openai.codex", "com.google.antigravity", "com.apple.TextEdit", "com.anthropic.claudefordesktop"] {
    for system in [true,false] {
        check(Route.select(id, systemOnly: system, rule: .disabled) == .disabled)
        check(Route.select(id, systemOnly: system, rule: .system) == .system)
        check(Route.select(id, systemOnly: system, rule: .inherit) ==
              (id == "com.openai.codex" && !system ? .codex : .system))
    }
}
check(!Submit.allowed(enabled: true, sameFocus: true, age: 300, matches: 1))
check(Submit.allowed(enabled: true, sameFocus: true, age: 0.8, matches: 1))
var a = PressFilter()
var b = PressFilter()
check(!a.accept(pressed: true, at: 10))
check(!b.accept(pressed: false, at: 10.05))
check(a.accept(pressed: false, at: 10.1))
check(!a.accept(pressed: true, at: 11))
a = PressFilter()
check(!a.accept(pressed: false, at: 11.1))
var clock = SessionClock()
check(clock.sample(age: 0, toolbar: false) == .starting)
check(clock.sample(age: 2.99, toolbar: false) == .starting)
check(clock.sample(age: 3, toolbar: false) == .unavailable)
check(clock.confirmedAt == nil)
clock = SessionClock()
check(clock.sample(age: 0.6, toolbar: true) == .active(0))
check(clock.sample(age: 1.4, toolbar: true) == .active(0))
check(clock.sample(age: 1.8, toolbar: true) == .active(1))
check(clock.sample(age: 20, toolbar: false) == .ended)
check(clock.sample(age: 300, toolbar: true) == .expired)
check(SessionClock.stamp(0) == "00:00")
check(SessionClock.stamp(59) == "00:59")
check(SessionClock.stamp(60) == "01:00")
check(SessionClock.stamp(299) == "04:59")
for same in [false,true] {
    for toolbar in [false,true] {
        for armed in [false,true] {
            for age in [-1.0,0.35,0.799,0.8,2,299.99,300,301] {
                let choice = FollowUp.choose(sameFocus: same, toolbar: toolbar, armed: armed, age: age)
                let valid = same && toolbar && [0.8,2,299.99].contains(age)
                check(choice == (valid ? (armed ? .submit : .stop) : .cancel))
            }
        }
    }
}
check(Route.select("com.google.antigravity", systemOnly: false, rule: .antigravity) == .antigravity)
check(Route.select("com.google.antigravity", systemOnly: true, rule: .antigravity) == .system)
check(Route.select("com.example.terminal", systemOnly: false, rule: .antigravity) == .system)
check(CodexBinding.unchanged(Data("[]".utf8)))
check(!CodexBinding.unchanged(Data("invalid".utf8)))
check(!CodexBinding.unchanged(Data(#"[{"command":"composer.toggleDictation","key":"ctrl+k"}]"#.utf8)))
check(!CodexBinding.unchanged(Data(#"[{"command":"other","key":"cmd+shift+d"}]"#.utf8)))
check(CodexBinding.unchanged(Data(#"[{"command":"other","key":"cmd+j"}]"#.utf8)))
for source in [Trigger.receiver, .fn, .shortcut, .panel] {
    for flags in 0..<32 {
        let paused = flags & 1 != 0, test = flags & 2 != 0, usb = flags & 4 != 0
        let fn = flags & 8 != 0, key = flags & 16 != 0
        let result = source.allowed(suspended: paused, testing: test, receiverReady: usb, fnActive: fn, registered: key)
        switch source {
        case .panel: check(result == (!paused && !test))
        case .receiver: check(result == (!paused && usb))
        case .shortcut: check(result == (!paused && !test && key))
        case .fn: check(result == (!paused && !test && fn))
        }
    }
}
// No draft, focus, keyboard or audio data is required for these regressions.
for label in ["听写", "Dictate", "聽寫"] {
    for n in [-1,0,1,2,99] {
        check(ComposerPolicy.canArm(count:n, controls:[label,"Stop"]) == (n == 0))
    }
    check(!ComposerPolicy.canArm(count:0, controls:[label,label,"Stop"]))
    for action in ["发送","Send","排队","Queue","提交","Submit","傳送","排隊"] {
        check(!ComposerPolicy.canArm(count:0, controls:[label,"Stop",action]))
    }
}
for name in Submit.labels {
    check(ComposerPolicy.sendIndex(roles:["AXButton"], labels:[name]) == 0)
    for extra in ["Send","发送",name,"Queue",""] {
        check(ComposerPolicy.sendIndex(roles:["AXButton","AXButton"],labels:[name,extra]) == nil)
    }
}
for role: String? in ["AXTextArea","AXTextField","AXComboBox","AXWebArea","AXButton","AXGroup","AXWindow",nil] {
    for enabled in [true,false] {
        for editable in [true,false] {
            let valid = ["AXTextArea","AXTextField","AXComboBox"].contains(role ?? "") && enabled && editable
            check(TextTarget.allows(role:role,subrole:nil,enabled:enabled,editable:editable) == valid)
            check(!TextTarget.allows(role:role,subrole:"AXSecureTextField",enabled:enabled,editable:editable))
        }
    }
}
for role in ["AXComboBox","AXTextArea","AXTextField"] {
    check(!TextTarget.allows(role:role,subrole:nil,enabled:nil,editable:nil))
}
for age in [-1,0,0.8,2.99,3.0,4.2,299.99,300,Double.infinity,Double.nan] {
    for confirmed in [false,true] {
        for same in [false,true] {
            for route in [false,true] {
                let valid = same && route && age >= 0 && age < 300 && (age < 3 || confirmed)
                check(SessionGuard.valid(age:age,confirmed:confirmed,sameFocus:same,sameRoute:route) == valid)
            }
        }
    }
}
for key in ["Cmd + Shift + D","Cmd+Shift+D","⇧D","⌘⇧D",""] {
    let data = try! JSONSerialization.data(withJSONObject:[["key":key,"command":"other"]])
    check(!CodexBinding.unchanged(data))
}
for late in [3.0,4.2,299] {
    var c = SessionClock()
    check(c.sample(age:late,toolbar:true) == .unavailable)
    check(c.confirmedAt == nil)
}
var inverted = PressFilter()
check(!inverted.accept(pressed:true,at:3))
check(!inverted.accept(pressed:false,at:2))
print("\(count) checks passed")
