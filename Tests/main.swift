import Foundation
var count = 0
var reads = 0
let harnessID = "com.deepseek.dsh"
let harnessLabels = VoiceButtons.profiles[harnessID]!
let harnessFile = try RuleFile(data: Data(contentsOf: URL(fileURLWithPath: "Examples/deepseek-harness.json")))
check(harnessFile.rules[harnessID] == "system")
check(VoiceButtons.profiles[harnessID] != nil)
check(NativeApp.buttons(for: harnessID)?.canSubmit == false)
for label in ["Cancel", "取消", "Retry", "Insert", "Send", "Start dictation", "Stop recording", "Start recording (Ctrl+M)"] {
    check(VoiceControl.match(label, profile: harnessLabels) == nil)
}
for label in harnessLabels.start.union(harnessLabels.stop) {
    check(VoiceControl.match(label) == nil)
    check(VoiceControl.match(label, help: "Ctrl+M", profile: harnessLabels)?.shortcut == false)
}
for title in ["Start Dictation…", "Start Dictation...", "開始聽寫", " 开始听写 "] {
    check(SystemDictationCommand.select(titles: ["Copy", title], startOnly: true) == .item(1, .start))
    check(SystemDictationCommand.select(titles: [title, title], startOnly: false) == .blocked)
    check(SystemDictationCommand.select(titles: [title, "Stop Dictation"], startOnly: false) == .blocked)
}
for title in ["停止听写", "停止聽寫", "Stop Dictation…"] {
    check(SystemDictationCommand.select(titles: [title], startOnly: true) == .blocked)
    check(SystemDictationCommand.select(titles: [title], startOnly: false) == .item(0, .stop))
}
for title in ["Voice", "Mic", "Start dictation and send", "Voice Call", "Start… Dictation", "Dictate", "开始语音聊天", "发送语音", ""] {
    check(SystemDictationCommand.select(titles: [title], startOnly: false) == .missing)
}
let chatID = "12345678-abcd-4abc-b123-0123456789ab"
let chatURL = "codex://threads/" + chatID
check(CodexBookmark(chatID.uppercased())?.url.absoluteString == chatURL)
check(CodexBookmark(" \n" + chatURL + " ")?.id == chatID)
for invalid in ["", "codex://threads/new", "codex://new", "https://threads/" + chatID,
                chatURL + "?q=test", chatURL + "#test", chatURL + "/more", chatID + "\u{0}",
                "codex://threads/%2F" + chatID, chatURL + "?hostId=test", chatID + chatID] {
    check(CodexBookmark(invalid) == nil)
}
for role: String? in [nil, "AXWindow", "AXDialog", "AXSheet"] {
    for subrole: String? in [nil,"AXStandardWindow","AXDialog","AXSystemDialog","AXFloatingWindow"] {
        for modal: Bool? in [true,false,nil] {
            for sheet in [true,false] {
                let valid = role == "AXWindow" && (subrole == nil || subrole == "AXStandardWindow") && modal != true && !sheet
                check(ComposerWindow.allows(role:role,subrole:subrole,modal:modal,hasSheet:sheet) == valid)
            }
        }
    }
}
for intent in [ComposerAction.send, .queue, .steer] {
    let sent = StopPhase.dispatched(intent)
    let cleared = StopPhase.cleared(intent)
    check(sent != cleared && sent.title == cleared.title && sent.detail != cleared.detail)
    check(!sent.needsReview && !cleared.needsReview)
}
check(StopPhase.steerRequested.detail == tr("请查看当前对话", "Check the conversation"))
check(StopPhase.queueRequested.detail == tr("请查看队列", "Check the queue"))
check(StopPhase.textRemaining.needsReview && StopPhase.uncertain.needsReview)
var retained = RestoreGate()
check(retained.sample(age: 2.1, intact: true, empty: false, actionable: true) == .waiting)
check(retained.sample(age: 3.0, intact: true, empty: false, actionable: true) == .retained)
for age in [0.2, 0.8, 2.9] {
    var gate = RestoreGate()
    check(gate.sample(age: age, intact: true, empty: false, actionable: true) == .waiting)
    check(gate.sample(age: age + 0.01, intact: true, empty: false) == .waiting)
    check(gate.sample(age: 3.0, intact: true, empty: false, actionable: true) == .uncertain)
    check(gate.sample(age: age, intact: false, empty: false, actionable: true) == .uncertain)
}
var replaced = RestoreGate()
check(replaced.sample(age: 0.1, intact: true, empty: true) == .waiting)
check(replaced.sample(age: 1, intact: true, empty: false, actionable: true) == .waiting)
check(replaced.sample(age: 3, intact: true, empty: false, actionable: true) == .uncertain)
var restored = RestoreGate()
check(restored.sample(age:0.01,intact:true,empty:true) == .waiting)
check(restored.sample(age:0.2,intact:true,empty:false) == .waiting)
check(restored.sample(age:0.4,intact:true,empty:true) == .waiting)
check(restored.sample(age:0.6,intact:true,empty:true) == .waiting)
check(restored.sample(age:0.7,intact:true,empty:true) == .restored)
for age in [Double.nan, -1, 3, 4, Double.infinity] {
    var late = RestoreGate()
    check(late.sample(age:age,intact:true,empty:true) == .uncertain)
}
for empty in [true,false] {
    var changed = RestoreGate()
    check(changed.sample(age:0.5,intact:false,empty:empty) == .uncertain)
}
for base in [UInt32(0), 12, UInt32.max] {
    let start = InputCounts(keys:base,clicks:base)
    for source: Trigger? in [nil,.receiver,.fn,.shortcut,.panel] {
        for dk in UInt32(0)...3 {
            for dc in UInt32(0)...3 {
                let end = InputCounts(keys:base &+ dk,clicks:base &+ dc)
                let result = start.interference(at:end,completing:source)
                let typed = source == .shortcut ? dk != 1 : dk != 0
                let clicked = source == .panel ? dc > 1 : dc != 0
                check(result == (typed ? .editing : clicked ? .interaction : nil))
                var gate = StopGate(submit:result == nil)
                let first = gate.sample(elapsed:0.1,unchanged:true,stopped:true,count:8,sendReady:true)
                check(first == (result == nil ? .wait : .manual))
                check((gate.sample(elapsed:0.8,unchanged:true,stopped:true,count:8,sendReady:true) == .send) == (result == nil))
            }
        }
    }
}
for id in ["com.apple.Terminal","com.googlecode.iterm2","com.mitchellh.ghostty","dev.warp.Warp-Stable"] {
    check(Route.terminal(id))
}
for id in ["com.openai.codex","com.google.antigravity","com.apple.TextEdit"] { check(!Route.terminal(id)) }
let verifiedVersion = "26.1218.102019"
let desktopOptions = "[desktop]\ncomposerEnterBehavior = \"enter\"\nfollowUpQueueMode = \"queue\"\n"
check(CodexBinding.supportsAlternate(version: "26.1218.51550", settings: desktopOptions))
check(!CodexBinding.supportsAlternate(version: "26.1218.102020", settings: desktopOptions))
// Normal Return needs explicit desktop evidence even when no override exists.
check(CodexBinding.plainCheck(binding: { false }, settings: { fatalError() }) == .binding)
check(CodexBinding.plainCheck(binding: { true }, settings: { nil }) == .settings)
for mode in ["cmdAlways", "cmdIfMultiline", "", "unknown"] {
    let options = desktopOptions.replacingOccurrences(of: "\"enter\"", with: "\"\(mode)\"")
    check(CodexBinding.plainCheck(binding: { true }, settings: { options }) == .settings)
}
for text in [desktopOptions, "[desktop]\ncomposerEnterBehavior = \"enter\" # explicit",
             desktopOptions.replacingOccurrences(of: "\"queue\"", with: "\"steer\"")] {
    check(CodexBinding.plainCheck(binding: { true }, settings: { text }) == .verified)
}
for text in ["", "[other]\ncomposerEnterBehavior = \"enter\"",
             desktopOptions + "composerEnterBehavior = \"enter\"",
             desktopOptions + "[desktop]\n", desktopOptions + "\"composerEnterBehavior\" = \"cmdAlways\"",
             "doc = \"\"\"\n" + desktopOptions + "\"\"\"",
             "doc = " + String(repeating: "'", count: 3) + "\n" + desktopOptions + String(repeating: "'", count: 3)] {
    check(CodexBinding.plainCheck(binding: { true }, settings: { text }) == .settings)
    check(!CodexBinding.supportsAlternate(version: verifiedVersion, settings: text))
}
for key in ["", "   ", "⌤", " ENTER ", "↩", "⏎", "Return"] {
    let data = try JSONSerialization.data(withJSONObject: [["command": "other", "key": key]])
    check(!CodexBinding.hasPlainReturn(data))
}
check(!CodexBinding.hasPlainReturn(Data(#"[{"command":"Composer.Submit","key":"cmd+p"}]"#.utf8)))
check(CodexBinding.supportsAlternate(version: verifiedVersion, settings: desktopOptions))
check(CodexBinding.steerCheck(version: verifiedVersion, binding: { true }, settings: { desktopOptions }) == .verified)
check(CodexBinding.steerCheck(version: verifiedVersion, binding: { false }, settings: { fatalError() }) == .binding)
check(CodexBinding.steerCheck(version: verifiedVersion, binding: { true }, settings: { nil }) == .settings)
check(CodexBinding.steerCheck(version: verifiedVersion, binding: { true }, settings: { "" }) == .settings)
check(CodexBinding.steerCheck(version: "unknown", binding: { fatalError() }, settings: { fatalError() }) == .version)
check(CodexBinding.steerCheck(version: nil, binding: { fatalError() }, settings: { fatalError() }) == .version)
for invalid in ["", desktopOptions + desktopOptions, desktopOptions.replacingOccurrences(of:"[desktop]",with:"[other]"),
                desktopOptions.replacingOccurrences(of:"\"queue\"",with:"\"steer\""),
                desktopOptions.replacingOccurrences(of:"\"enter\"",with:"\"cmdAlways\""),
                desktopOptions.replacingOccurrences(of:"\"enter\"",with:"\"cmdIfMultiline\""),
                desktopOptions.replacingOccurrences(of:"followUp",with:"[other]\nfollowUp"),
                desktopOptions + "followUpQueueMode = \"steer\"",
                "doc = \"\"\"\n" + desktopOptions + "\"\"\""] {
    check(!CodexBinding.supportsAlternate(version: verifiedVersion, settings: invalid))
}
check(!CodexBinding.supportsAlternate(version: nil, settings: desktopOptions))
check(!CodexBinding.supportsAlternate(version: "unknown", settings: desktopOptions))
check(CodexBinding.hasAlternateReturn(Data("[]".utf8)))
check(CodexBinding.hasAlternateReturn(Data(#"[{"command":"other","key":"cmd+p"}]"#.utf8)))
for bad in ["invalid","[{}]",#"[{"command":"composer.submit","key":"cmd+p"}]"#,
            #"[{"command":"other","key":"CmdOrCtrl+Enter"}]"#,
            #"[{"command":"other","key":"⌘↩"}]"#,#"[{"command":"other","key":"return"}]"#] {
    check(!CodexBinding.hasAlternateReturn(Data(bad.utf8)))
}
for mode in BusyMode.allCases {
    check(ComposerAction.send.intent(mode) == .send)
    check(ComposerAction.queue.intent(mode) == (mode == .manual ? nil : mode == .steer ? .steer : .queue))
    check(ComposerAction.steer.intent(mode) == (mode == .steer ? .steer : nil))
}
check(CodexBinding.hasPlainReturn(Data("[]".utf8)))
check(!CodexBinding.hasPlainReturn(Data("invalid".utf8)))
check(!CodexBinding.hasPlainReturn(Data(#"[{"command":"composer.submit","key":"cmd+enter"}]"#.utf8)))
check(!CodexBinding.hasPlainReturn(Data(#"[{"command":"other","key":"Enter"}]"#.utf8)))
check(CodexBinding.hasPlainReturn(Data(#"[{"command":"other","key":"cmd+shift+d"}]"#.utf8)))
for enabled in [true, false] {
    for count: Int? in [nil,-1,0,1,2,1000] {
        let before = reads
        let valid = StopGate.singleNewline(enabled:enabled,count:count) { reads += 1; return "\n" }
        check(valid == (enabled && count == 1))
        check(reads - before == (valid ? 1 : 0))
    }
}
for unit: String? in [nil,"", " ", "\t","a","字","\u{200B}","\nX","\r\n","\n","\r"] {
    let isBreak = StopGate.singleNewline(enabled:true,count:1) {unit}
    check(isBreak == (unit == "\n" || unit == "\r"))
    check((ComposerPolicy.manualReason(count:1,controls:["听写","停止"],newline:isBreak) == nil) == isBreak)
}
check(ComposerPolicy.manualReason(count:2,controls:["听写","停止"],newline:true) == .draft)
check(ComposerPolicy.manualReason(count:1,controls:["听写","发送"],newline:true) == .controls)
check(StopGate.validRow(["听写","发送"]))
check(StopGate.validRow(["Dictate","Send"]))
for labels in [["发送"],["听写"],["听写","发送","发送"],["听写","排队"],["听写","发送","停止听写"],["听写","取消听写","发送"]] {
    check(!StopGate.validRow(labels))
}
for submit in [true,false] {
    for same in [true,false] {
        for stopped in [true,false] {
            for ready in [true,false] {
                for n: Int? in [nil,0,1,2,40] {
                    var gate = StopGate(submit:submit)
                    let first = gate.sample(elapsed:0.1,unchanged:same,stopped:stopped,count:n,sendReady:ready)
                    check(first != .send)
                    let decision = gate.sample(elapsed:0.7,unchanged:same,stopped:stopped,count:n,sendReady:ready)
                    check((decision == .send) == (submit && same && stopped && ready && (n ?? 0) > 1))
                    check(gate.sample(elapsed:5,unchanged:true,stopped:true,count:10,sendReady:true) == .cancel)
                    check(gate.sample(elapsed:1,unchanged:true,stopped:true,count:10,sendReady:true) == .cancel)
                }
            }
        }
    }
}
for mode in BusyMode.allCases {
    for (label, allowed) in [("排队",mode == .queue),("Queue",mode == .queue),("插队",mode == .steer),("Steer",mode == .steer),("引导",mode == .steer),("发送",true),("Send",true)] {
        check(StopGate.validRow(["听写",label],mode: mode) == allowed)
        check(!ComposerPolicy.canArm(count:0,controls:["听写","停止",label]))
        check(!StopGate.validRow(["听写","发送",label],mode:mode))
        check(!StopGate.validRow(["Dictate","Queue",label],mode:mode))
        check(!StopGate.validRow(["Dictate","Steer",label],mode:mode))
        check(!StopGate.validRow(["听写","停止听写",label],mode:mode))
        check(!StopGate.validRow([label],mode:mode))
    }
}
check(Submit.toolbar(["取消听写","停止听写","排队"]))
check(Submit.toolbar(["Cancel dictation","Stop dictation","Steer"]))
check(!Submit.toolbar(["Cancel dictation","Stop dictation","Submit"]))
for controls in [["听写"], ["Dictate","Voice"], ["聽寫","語音"]] {
    check(ComposerPolicy.canArm(count: 0, controls: controls))
    check(ComposerPolicy.manualReason(count:1,controls:controls,newline:true) == nil)
    for count: Int? in [nil, -1, 1, 2, 200] {
        check(!ComposerPolicy.canArm(count:count,controls:controls))
    }
    for label in ["听写","Stop dictation","取消听写","完成听写并发送","Send","Queue","插队","Submit"] {
        check(!ComposerPolicy.canArm(count:0,controls:controls+[label]))
    }
}
for label in ["移除附件", "Remove attachment", "移除文件", "Remove image", "刪除附件", "删除图片",
              "Delete file", "  DELETE  IMAGE  ", "刪除檔案", "删除文件", "刪除圖片", "Remove photo"] {
    check(ComposerPolicy.manualReason(count:0,controls:["听写",label]) == .attachment)
    check(!StopGate.validRow(["听写","发送",label]))
}
for remounted in [false, true] {
    var gate = StopGate(submit: true)
    check(gate.sample(elapsed: 0.1, unchanged: true, stopped: true, count: 4, sendReady: true) == .wait)
    if remounted { gate.restartStability() }
    check(gate.sample(elapsed: 0.2, unchanged: true, stopped: true, count: nil, sendReady: false) == .wait)
    check(gate.sample(elapsed: 0.3, unchanged: true, stopped: false, count: nil, sendReady: false) == .cancel)
    for time in [0.4, 1.0] {
        check(gate.sample(elapsed: time, unchanged: true, stopped: true, count: 4, sendReady: true) == .cancel)
    }
}
for stalled in [0.05, 1.1, 4.8] {
    var gate = StopGate(submit: true)
    check(gate.sample(elapsed: 0.1, unchanged: true, stopped: true, count: 4, sendReady: true) == .wait)
    check(gate.sample(elapsed: stalled, unchanged: true, stopped: true, count: 4, sendReady: true) == .cancel)
}
var remount = StopGate(submit: true)
check(remount.sample(elapsed: 0.1, unchanged: true, stopped: true, count: 4, sendReady: true) == .wait)
remount.restartStability()
check(remount.sample(elapsed: 0.7, unchanged: true, stopped: true, count: 4, sendReady: true) == .wait)
check(remount.sample(elapsed: 1.3, unchanged: true, stopped: true, count: 4, sendReady: true) == .send)
var corrected = StopGate(submit: true)
for (time, revision, expected) in [(0.1, UInt64(0), StopGate.Outcome.wait), (0.6, 1, .wait), (1, 1, .wait), (1.1, 1, .send)] {
    check(corrected.sample(elapsed: time, unchanged: true, stopped: true, count: 2, sendReady: true, revision: revision) == expected)
}
var changing = StopGate(submit:true)
check(changing.sample(elapsed:0.1,unchanged:true,stopped:true,count:2,sendReady:true) == .wait)
check(changing.sample(elapsed:0.6,unchanged:true,stopped:true,count:3,sendReady:true) == .wait)
check(changing.sample(elapsed:1.3,unchanged:false,stopped:true,count:3,sendReady:true) == .cancel)
check(changing.sample(elapsed:1.5,unchanged:true,stopped:true,count:3,sendReady:true) == .cancel)
MainActor.assumeIsolated {
    var probes = 0
    let acquired = runIsolated {
        await ComposerPolicy.waitForFocus({ probes += 1; return probes == 4 }, pause: {})
    }
    check(acquired && probes == 4)
    probes = 0
    let moved = runIsolated {
        await ComposerPolicy.waitForFocus({ probes += 1; return probes == 2 ? nil : false }, pause: {})
    }
    check(!moved && probes == 2)
    probes = 0
    let expired = runIsolated {
        await ComposerPolicy.waitForFocus({ probes += 1; return false }, pause: {})
    }
    check(!expired && probes == 9)
    probes = 0
    let cancelled = runIsolated {
        await ComposerPolicy.waitForFocus({ probes += 1; return probes > 1 }, pause: {
            withUnsafeCurrentTask { $0?.cancel() }
        })
    }
    check(!cancelled && probes == 1)
    var otherWork = false
    let responsive = runIsolated {
        Task { @MainActor in otherWork = true }
        return await ComposerPolicy.waitForFocus { otherWork }
    }
    check(responsive && otherWork)
}
check(ComposerPolicy.manualReason(count:nil, controls:[]) == .unknownCount)
check(ComposerPolicy.manualReason(count:1, controls:["听写","停止"]) == .blankLine)
check(ComposerPolicy.manualReason(count:2, controls:["听写","停止"]) == .draft)
check(ComposerPolicy.manualReason(count:0, controls:["听写","开始语音聊天"]) == nil)
check(ComposerPolicy.manualReason(count:0, controls:["听写","开始语音聊天","发送消息"]) == .controls)
var filter = PressFilter()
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
for id in ["org.example.chat", "com.example.Writer", "com.openai.codex.other", "com.google.antigravity.beta"] {
    let profile = NativeApp.buttons(for: id)!
    check(!profile.canSubmit && !profile.allowsControlM)
    check(profile.route.native == profile)
    check(profile.matches(id, route: .controls(profile)))
    check(!profile.matches(id, route: .codex))
    check(!profile.matches(id + ".other", route: profile.route))
    check(!profile.matches(id, route: .antigravity))
    check(!profile.matches(id, route: .controls(.codex)))
    for scoped in [true, false] {
        check(Route.select(id, systemOnly: false, rule: .buttons, scoped: scoped) == .controls(profile))
        check(Route.select(id, systemOnly: true, rule: .buttons, scoped: scoped) == .system)
        check(Route.select(id, systemOnly: false, rule: .disabled, scoped: scoped) == .disabled)
    }
    check(AppRule.choices(for: id, systemOnly: false, saved: .inherit).contains(.buttons))
    check(!AppRule.choices(for: id, systemOnly: false, saved: .inherit).contains(.antigravity))
}
for id in ["", " ", "com.apple.Terminal", "com.googlecode.iterm2", "io.github.roanpy.MicRelay", "com.openai.codex", "com.google.antigravity", "a/b"] {
    check(NativeApp.buttons(for: id) == nil)
    check(Route.select(id, systemOnly: false, rule: .buttons, scoped: true) == .disabled)
}
check(NativeApp.antigravity.allowsControlM && !NativeApp.codex.allowsControlM)
check(!NativeApp.codex.matches(NativeApp.codex.rawValue, route: .controls(.codex)))
for app in NativeApp.presets {
    check(app.route.native == app)
    check(app.matches(app.rawValue, route: app.route))
    check(!app.matches(nil, route: app.route))
    check(!app.matches(app.rawValue + ".helper", route: app.route))
    check(!app.matches(app.rawValue, route: .system))
    check(app.canSubmit == (app == .codex))
}
check(Route.disabled.native == nil && Route.system.native == nil)
check(!NativeApp.antigravity.matches(NativeApp.codex.rawValue, route: .antigravity))
for text in ["Start voice chat", "Mute microphone", "Send", "Voice mode", "Stop", "Ctrl+M", "Terminal (Ctrl+M)", "Start dictation (Ctrl+Enter)"] {
    check(VoiceControl.match(text) == nil)
}
check(VoiceControl.match("Start dictation") == .init(action: .start, shortcut: false))
check(VoiceControl.match("Stop voice input", help: "Ctrl + M") == .init(action: .stop, shortcut: true))
check(VoiceControl.match("Stop dictation", help: "Ctrl+Enter")?.shortcut == false)
check(VoiceControl.match("开始听写（⌃M）") == .init(action: .start, shortcut: true))
check(VoiceControl.match("停止语音输入 (Ctrl+M)") == .init(action: .stop, shortcut: true))
for action in [VoiceControl.start, .stop, nil] {
    check(VoiceControl.next(session: false, current: action, age: 0) == (action == .start ? .start : nil))
    check(VoiceControl.next(session: true, current: action, age: 2) == (action == .stop ? .stop : nil))
    for age in [-1.0, 0.79, 300, Double.nan] {
        check(VoiceControl.next(session: true, current: action, age: age) == nil)
    }
}
var manualStop = ManualStopGate()
check(manualStop.sample(age: 0.1, sameFocus: true, control: .stop) == .waiting)
check(manualStop.sample(age: 0.2, sameFocus: true, control: .start) == .waiting)
check(manualStop.sample(age: 0.4, sameFocus: true, control: nil) == .waiting)
check(manualStop.sample(age: 0.6, sameFocus: true, control: .start) == .waiting)
check(manualStop.sample(age: 0.9, sameFocus: true, control: .start) == .stopped)
check(manualStop.sample(age: 1, sameFocus: false, control: .start) == .unknown)
check(manualStop.sample(age: 5, sameFocus: true, control: .start) == .unknown)

check(Route.select("com.openai.codex", systemOnly: false) == .codex)
check(Route.select("com.openai.codex", systemOnly: true) == .system)
check(Route.select("com.google.antigravity", systemOnly: false) == .system)
check(Route.select(nil, systemOnly: false) == .system)
for id in [nil, "", "com.example.editor", "com.google.antigravity", "com.apple.Terminal", "com.openai.codex.extra"] as [String?] {
    check(Route.select(id, systemOnly: false, scoped: true) == .disabled)
    check(Route.select(id, systemOnly: false, rule: .system, scoped: true) == ((id ?? "").isEmpty ? .disabled : .system))
}
check(Route.select("com.openai.codex", systemOnly: false, scoped: true) == .codex)
check(Route.select("com.openai.codex", systemOnly: false, rule: .disabled, scoped: true) == .disabled)
check(Route.select("com.google.antigravity", systemOnly: false, rule: .antigravity, scoped: true) == .antigravity)
check(Route.select("other", systemOnly: false, rule: .antigravity, scoped: true) == .disabled)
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
for mask in [0x100010, 0x800000] {
    let stored: [String: Any] = ["type": "modifier", "parameters": [NSNumber(value: mask), NSNumber(value: ~UInt64(mask))]]
    check(FnBinding.check(usage: 0, enabled: true, type: "modifier", params: FnBinding.parameters(stored)) == (mask == 0x800000 ? .occupied : .free))
}
check(FnBinding.parameters(["type": "modifier", "parameters": [NSNumber(value: UInt64.max)]]) == nil)
check(FnBinding.check(usage: 3, enabled: true, type: "modifier", params: [0x800000]) == .occupied)
check(FnBinding.check(usage: 0, enabled: true, type: "modifier", params: [0x800000]) == .occupied)
check(FnBinding.check(usage: 0, enabled: true, type: "standard", params: [0,42,0]) == .free)
check(FnBinding.check(usage: nil, enabled: false, type: nil, params: nil) == .unknown)
check(FnBinding.check(usage: 0, enabled: nil, type: nil, params: nil) == .unknown)
check(FnBinding.check(usage: 0, enabled: true, type: "standard", params: [0,63,0]) == .occupied)
// Exercise both key paths and both button paths without a window server.
func checkLastSubmissionBoundary() {
    let initial = InputCounts(keys: 4, clicks: 2)
    for (action, intent, mode) in [(ComposerAction.send, ComposerAction.send, BusyMode.manual),
                                   (.queue, .queue, .queue), (.queue, .steer, .steer), (.steer, .steer, .steer)] {
        let proof = SubmissionCheck(visible: action, intent: intent, count: 4, input: initial)
        func allows(_ change: String) -> Bool {
            proof.permits(action: change == "action" ? (action == .queue ? .steer : .queue) : action,
                          mode: change == "mode" ? .manual : mode, sameControl: change != "button",
                          characters: change == "missing" ? nil : change == "edited" ? 3 : 4,
                          sameEditor: change != "editor", permitted: change != "revoked",
                          modifiersClear: change != "modifier",
                          current: InputCounts(keys: change == "key" ? 5 : 4, clicks: change == "click" ? 3 : 2),
                          timely: change != "expired")
        }
        check(allows("unchanged"))
        for change in ["action", "button", "missing", "edited", "editor", "revoked", "modifier", "key", "click", "expired"] {
            check(!allows(change))
        }
        if action != .send { check(!allows("mode")) }
    }
}
checkLastSubmissionBoundary()
var pair = FnPair()
func tap(_ t: Double, _ duration: Double = 0.08, _ keys: UInt32 = 0, _ modified: Bool = false) -> Bool {
    _ = pair.observe(fn: true, pressed: true, modified: modified, time: t, keys: keys)
    return pair.observe(fn: true, pressed: false, modified: modified, time: t+duration, keys: keys)
}
check(!pair.observe(fn: true, pressed: true, modified: false, time: 0, keys: 0))
check(!tap(0.5))
check(!tap(0.7))
pair = FnPair()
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
check(!tap(7))
check(!pair.observe(fn: true, pressed: true, modified: false, time: 7.2, keys: 0, receivedAt: 8.4))
check(!pair.observe(fn: true, pressed: false, modified: false, time: 7.3, keys: 0, receivedAt: 8.4))
check(!pair.observe(fn: true, pressed: true, modified: false, time: 8.5, keys: 0, receivedAt: 8.51))
check(!pair.observe(fn: true, pressed: false, modified: false, time: 8.6, keys: 0, receivedAt: 8.62))
check(!pair.observe(fn: true, pressed: true, modified: false, time: 8.7, keys: 0, receivedAt: 8.75))
check(pair.observe(fn: true, pressed: false, modified: false, time: 8.8, keys: 0, receivedAt: 8.82))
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
for armed in [true, false] {
    check(ComposerPolicy.recording(strict: false, stop: true, start: false, armed: armed) == .recording(false))
    check(ComposerPolicy.recording(strict: false, stop: false, start: false, armed: armed) == nil)
    check(ComposerPolicy.recording(strict: true, stop: true, start: true, armed: armed) == nil)
    check(ComposerPolicy.recording(strict: true, stop: true, start: false, armed: armed) == .recording(armed))
}
check(!ComposerPolicy.stopLabels.contains("停止") && !ComposerPolicy.stopLabels.contains("Send"))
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
for standard in [true,false] {
    for enabled in [true,false] {
        for focused in [true,false] {
            for stop in [true,false] {
                let method = CodexStart.choose(defaultBinding: standard, enabled: enabled, sameFocus: focused, stopping: stop)
                check(method == (enabled && focused && !stop ? (standard ? .shortcut : .button) : .reject))
            }
        }
    }
}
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
for key in ["Cmd + Shift + D","Cmd+Shift+D","⇧D","⌘⇧D","⇧⌘D",""] {
    let data = try! JSONSerialization.data(withJSONObject:[["key":key,"command":"other"]])
    check(!CodexBinding.unchanged(data))
}
for late in [3.0,4.2,299] {
    var c = SessionClock()
    check(c.sample(age:late,toolbar:true) == .unavailable)
    check(c.confirmedAt == nil)
}
func checkReceiverEvents(_ profile: ReceiverProfile) {
    var buttons = ReceiverButtons<Int>(profile: profile)
    func event(_ value: Int, _ time: Double, device: Int = 1, page: Int? = nil, usage: Int? = nil,
               now: Double? = nil, link: ReceiverLink = .ready) -> Bool {
        buttons.accept(device, page: page ?? profile.page, usage: usage ?? profile.usage,
                       value: value, event: time, now: now ?? time, link: link)
    }
    check(!event(1, 1, page: 7) && !event(0, 1.2))
    check(!event(1, 2, usage: 0xea) && !event(0, 2.2))
    check(!event(1, 3) && !event(0, 3.1, device: 2) && event(0, 3.2))
    check(!event(1, 3.25) && !event(0, 3.3))
    check(!event(1, 4, now: 4.92) && !event(0, 4.9, now: 4.93))
    check(!event(1, 5) && !event(0, 5.1, now: 6.4))
    check(!event(1, 7) && !event(0, 7.2, link: .ambiguous) && !event(0, 7.3))
    check(!event(1, 8) && !event(0, 8.1, link: .waiting) && !event(0, 8.2))
    check(!event(1, 9))
    buttons.reset()
    check(!event(0, 9.1))
    check(!event(1, 10) && !event(2, 10.1) && !event(0, 10.2))
    check(!event(1, 11) && !event(0, 10.9) && !event(0, 11.1))
    check(!event(1, .nan) && !event(1, .infinity) && !event(1, 12, now: 11.8))
    check(!event(1, 13) && event(0, 13.15))
}
check(ReceiverLink(count: 0) == .waiting && ReceiverLink(count: 1) == .ready && ReceiverLink(count: 2) == .ambiguous)
check(Set(ReceiverProfile.supported.map(\.id)).count == ReceiverProfile.supported.count)
for preset in ReceiverProfile.supported { checkReceiverEvents(preset) }
var inverted = PressFilter()
check(!inverted.accept(pressed:true,at:3))
check(!inverted.accept(pressed:false,at:2))
// Fixed targets never fall back to the wrong front app.
let codexID = NativeApp.codex.rawValue
for locked in [false, true] {
    for valid in [false, true] {
        for inProgress in [true, false] {
            for instances in 0...3 {
                for front in [nil, codexID, "org.example.Other"] {
                    let result = TargetDecision.resolve(fixed: codexID, front: front, enabled: true, running: instances,
                                                        pinned: locked, pinValid: valid, session: inProgress)
                    if locked && !valid { check(result == .unavailable) }
                    else if front == codexID { check(result == .current) }
                    else if inProgress { check(result == .unavailable) }
                    else if instances == 0 { check(result == (locked ? .unavailable : .launch)) }
                    else { check(result == (instances == 1 || locked ? .activate : .selectWindow)) }
                    check(TargetDecision.resolve(fixed: codexID, front: front, enabled: false, running: instances,
                                                 pinned: locked, pinValid: valid, session: inProgress) == .unavailable)
                }
            }
        }
    }
}
check(TargetDecision.resolve(fixed: nil, front: "org.example.App", enabled: true, running: 0,
                             pinned: false, pinValid: false, session: false) == .current)
check(TargetDecision.resolve(fixed:"com.apple.Terminal", front: nil, enabled: true, running: 1,
                             pinned:false, pinValid:false, session:false) == .unavailable)

for timing in [Delivery.confirm, .five, .ten] {
    for action in [ComposerAction.send, .queue, .steer] {
        let gate = ReviewGate(delivery: timing, count: 4, action: action, now: 100)
        for bad in [Double.nan, 99.9, 101, 140, Double.infinity] {
            var test = gate
            check(test.sample(now: bad, count: 4, action: action, sameButton: true, modifiersClear: true) == .cancel)
            check(test.sample(now: 100.3, count: 4, action: action, sameButton: true, modifiersClear: true) == .cancel)
        }
        for replacement in [nil, ComposerAction.send, .queue, .steer] where replacement != action {
            var test = gate
            check(test.sample(now: 100.3, count: 4, action: replacement, sameButton: true, modifiersClear: true) == .cancel)
        }
        for n in [nil, 0, 1, 3, 5, 10] {
            var test = gate
            check(test.sample(now: 100.3, count: n, action: action, sameButton: true, modifiersClear: true) == .cancel)
        }
        var gone = gate
        check(gone.sample(now: 100.2, count: 4, action: action, sameButton: false, modifiersClear: true) == .cancel)
        var active = gate
        for tick in 1..<Int(timing.seconds * 4) {
            check(active.sample(now: 100 + Double(tick) * 0.25, count: 4, action: action, sameButton: true, modifiersClear: true) == .wait)
        }
        var modified = active
        check(modified.sample(now: active.deadline, count: 4, action: action, sameButton: true, modifiersClear: false) == .cancel)
        check(active.sample(now: active.deadline, count: 4, action: action, sameButton: true, modifiersClear: true) == (timing == .confirm ? .cancel : .send))
        check(active.sample(now: active.deadline + 0.1, count: 4, action: action, sameButton: true, modifiersClear: true) == .cancel)
        var accepted = gate
        check(accepted.confirm(at: 100.2) == (timing == .confirm))
        check(!accepted.confirm(at: 100.21))
        check(accepted.sample(now: 100.3, count: 4, action: action, sameButton: true, modifiersClear: false) == .wait)
        check(accepted.sample(now: 100.5, count: 4, action: action, sameButton: true, modifiersClear: true) == (timing == .confirm ? .send : .wait))
    }
}
for suffix in ["\n", "\r", "\r\n", "\u{2028}", "\u{0}"] {
    check((try? RuleFile(["com.example.App" + suffix: "system"])) == nil)
}
let systemExample = try RuleFile(data: Data(contentsOf: URL(fileURLWithPath: "Examples/system.json")))
check(systemExample.rules == ["com.apple.Notes":"system", "com.apple.TextEdit":"system"])
let assistants = try RuleFile(data: Data(contentsOf: URL(fileURLWithPath: "Examples/assistants.json")))
check(assistants.rules.count == 4)
check(assistants.rules.values.allSatisfy { $0 == "system" })
check(NativeApp.presets.allSatisfy { assistants.rules[$0.rawValue] == nil })
for id in assistants.rules.keys {
    check(Route.select(id, systemOnly: false, rule: .system, scoped: true) == .system)
    check(Route.select(id, systemOnly: false, scoped: true) == .disabled)
}
let manualExample = try RuleFile(data: Data(contentsOf: URL(fileURLWithPath: "Examples/manual.json")))
check(manualExample.rules[NativeApp.codex.rawValue] == AppRule.nativeButton.rawValue)
check(manualExample.rules[NativeApp.antigravity.rawValue] == AppRule.antigravity.rawValue)
check(manualExample.rules["com.apple.TextEdit"] == AppRule.system.rawValue)
let portable = try RuleFile(["org.example.App": "buttons", NativeApp.antigravity.rawValue: "antigravity", codexID: "system"])
let exported = try portable.data()
let imported = try RuleFile(data: exported)
check(portable.rules == imported.rules)
for badID in ["com.apple.Terminal", "io.github.roanpy.MicRelay", "a..b", "", "org.command/exec", ".test", "A\nB.C", "noDots", "org.app;open"] {
    check((try? RuleFile([badID: "system"])) == nil)
}
for corrupt in [[:], [codexID:"buttons"], [codexID:"inherit"], ["org.app":"antigravity"], ["org.app":"script"],
                [NativeApp.antigravity.rawValue:"buttons"], Dictionary(uniqueKeysWithValues: (0...100).map { ("org.\($0)","disabled") })] {
    check((try? RuleFile(corrupt)) == nil)
}
for raw in [#"{"format":"MicRelay/1","rules":{"com.app":"system"},"submit":true}"#,
            #"{"format":"MicRelay/2","rules":{"com.app":"system"}}"#,
            #"{"format":"MicRelay/1","rules":{"com.app":"system","com.other":{}}}"#,
            #"{"format":"MicRelay/1","rules":{"com.app":"system"},"fixedApp":"com.other"}"#,
            "[]", String(repeating: " ", count: RuleFile.limit) + String(decoding: exported, as: UTF8.self)] {
    check((try? RuleFile(data: Data(raw.utf8))) == nil)
}
let groupedExample = try RuleFile(data: Data(contentsOf: URL(fileURLWithPath: "Examples/groups.json")))
check(groupedExample.requiresGroups && groupedExample.rules.count == 3)
check(groupedExample.rules["com.apple.Notes"] == "menuOnly")
let v2 = try groupedExample.data()
let v2Again = try RuleFile(data: v2).data()
check(v2Again == v2)
let manualGroups = try manualExample.data(grouped: true)
let regrouped = try RuleFile(data: manualGroups)
check(!regrouped.requiresGroups && regrouped.rules == manualExample.rules)
for bad in [#"{"format":"MicRelay/2","groups":[]}"#,
            #"{"format":"MicRelay/2","groups":[{"mode":"system","apps":[]}]}"#,
            #"{"format":"MicRelay/2","groups":[{"mode":"system","apps":["org.a","org.a"]}]}"#,
            #"{"format":"MicRelay/2","groups":[{"mode":"system","apps":["org.a"]},{"mode":"disabled","apps":["org.a"]}]}"#,
            #"{"format":"MicRelay/2","groups":[{"mode":"menuOnly","apps":["com.apple.Terminal"]}]}"#,
            #"{"format":"MicRelay/2","groups":[{"mode":"system","apps":["org.a"],"key":"Return"}]}"#,
            #"{"format":"MicRelay/2","groups":[{"mode":"menuOnly","apps":["org.a"]}],"submit":true}"#,
            #"{"format":"MicRelay/2","groups":[{"mode":"inherit","apps":["org.a"]}]}"#,
            #"{"format":"MicRelay/1","rules":{"org.a":"menuOnly"}}"#] {
    check((try? RuleFile(data: Data(bad.utf8))) == nil)
}
for count in [100, 101] {
    let ids = (0..<count).map { "org.app-\($0)" }
    let file = try JSONSerialization.data(withJSONObject: ["format":"MicRelay/2","groups":[["apps":ids,"mode":"system"]]])
    check(((try? RuleFile(data: file)) != nil) == (count == 100))
}
func checkRuleMerge() throws {
    let id = "io.github.roanpy.MicRelay.test." + UUID().uuidString
    let suite = UserDefaults(suiteName: id)!
    defer { suite.removePersistentDomain(forName: id) }
    suite.set(["org.other":"disabled"], forKey: "appRules")
    suite.set("org.pinned", forKey: "fixedApp")
    let localKeys = [codexID: [1, 786432]]
    suite.set(localKeys, forKey: "appShortcuts")
    let bookmark = UUID().uuidString
    suite.set(bookmark, forKey: "codexBookmark")
    suite.set(BusyMode.steer.rawValue, forKey: "busyMode")
    for id in [codexID, NativeApp.antigravity.rawValue, "org.example.Other"] {
        let profile = AppProfile(id: id, rule: .menuOnly, systemOnly: false, scoped: true, defaults: suite)
        check(profile.route == .system && profile.submission == nil && !profile.supportsBookmark)
    }
    try groupedExample.plan(in: suite).apply(to: suite)
    check(suite.dictionary(forKey: "appRules")?["com.apple.Notes"] as? String == "menuOnly")
    try systemExample.plan(in: suite).apply(to: suite)
    check(suite.dictionary(forKey: "appRules")?[codexID] == nil)
    check(suite.dictionary(forKey: "appRules")?["com.apple.Notes"] as? String == "system")
    for toggle in [true,false] {
        suite.set(toggle, forKey: "submit")
        try imported.plan(in: suite).apply(to: suite)
        check(suite.dictionary(forKey: "appShortcuts") as? [String:[Int]] == localKeys)
        check(suite.string(forKey: "codexBookmark") == bookmark)
        check(suite.integer(forKey: "busyMode") == BusyMode.steer.rawValue)
        check(suite.bool(forKey: "submit") == toggle && suite.string(forKey: "fixedApp") == "org.pinned")
        check(suite.dictionary(forKey: "appRules")?["org.other"] as? String == "disabled")
        check(suite.dictionary(forKey: "appRules")?["org.example.App"] as? String == "buttons")
        check(suite.object(forKey: "shortcut") == nil && suite.object(forKey: "enabled") == nil)
    }
    let unchanged = try imported.plan(in: suite)
    check(unchanged.added.isEmpty && unchanged.replaced.isEmpty)
    let patch = try RuleFile(["org.new": "system", "org.other": "system"])
    let plan = try patch.plan(in: suite)
    check(plan.added == ["org.new"] && plan.replaced == ["org.other"])
    let full = Dictionary(uniqueKeysWithValues: (1...100).map { ("org.app\($0)", "system") })
    suite.set(full, forKey: "appRules")
    check((try? plan.apply(to: suite)) == nil)
    check((try? patch.plan(in: suite)) == nil)
    check(suite.dictionary(forKey: "appRules") as? [String: String] == full)
    let replaceOnly = try RuleFile(["org.app1": "disabled"]).plan(in: suite)
    try replaceOnly.apply(to: suite)
    check(suite.dictionary(forKey: "appRules")?.count == 100)
    suite.set(["org.broken": false], forKey: "appRules")
    check((try? patch.plan(in: suite)) == nil)
    check(suite.dictionary(forKey: "appRules")?["org.broken"] as? Bool == false)

    suite.set(true, forKey: "submit")
    let codex = LocalSubmission.codex(suite)
    check(codex.enabled && codex.delivery == .immediate && codex.mode == .steer)
    codex.setTiming(.ten)
    codex.setEnabled(false)
    codex.setTiming(.five)
    codex.setBusy(.queue)
    check(!codex.enabled && codex.delivery == .ten && codex.mode == .steer)
    codex.setEnabled(true)
    check(suite.bool(forKey: "submit") && suite.string(forKey: "delivery") == Delivery.ten.rawValue)
    check(LocalSubmission.forAdapter(.antigravity, defaults: suite) == nil)
    for id: String? in [nil, codexID, codexID + ".Helper", NativeApp.antigravity.rawValue, "org.app1", "com.apple.Terminal"] {
        for rule in AppRule.allCases {
            for system in [true, false] {
                for scoped in [true, false] {
                    let profile = AppProfile(id: id, rule: rule, systemOnly: system, scoped: scoped, defaults: suite)
                    let allowed = id == codexID && rule == .inherit && !system
                    check((profile.submission?.enabled == true) == allowed)
                    check(!profile.supportsBookmark || (id == codexID && profile.route == .codex))
                }
            }
        }
    }
}
try checkRuleMerge()

private func checkDamagedSettings() throws {
    let name = "MicRelay.storage." + UUID().uuidString
    let d = UserDefaults(suiteName: name)!
    defer { d.removePersistentDomain(forName: name) }
    let policy = LocalSubmission.codex(d)
    let store = AppRuleStore(defaults: d)
    let id = NativeApp.codex.rawValue
    check(store.rule(for: id) == .inherit)
    for malformed: Any in ["true", 1, "YES", [true]] {
        d.set(malformed, forKey: "submit")
        check(!policy.enabled && policy.delivery == .confirm)
    }
    d.set(true, forKey: "submit")
    check(policy.enabled && policy.delivery == .immediate)
    for malformed: Any in [true, "2", 1.5, -1, 999, [1]] {
        d.set(malformed, forKey: "busyMode")
        d.set(malformed, forKey: "delivery")
        check(policy.mode == .manual && policy.delivery == .confirm)
    }
    d.set("unexpected", forKey: "appRules")
    check(store.rule(for: id) == .disabled)
    check((try? store.save(.inherit, for: id)) == nil)
    check(d.string(forKey: "appRules") == "unexpected")
    d.set(["org.future": "future", id: "inherit"], forKey: "appRules")
    check(store.rule(for: id) == .disabled)
    try store.save(.system, for: id)
    check(store.rule(for: id) == .system && store.entries?["org.future"] as? String == "future")
    check((try? store.save(.buttons, for: id)) == nil && store.rule(for: id) == .system)
    d.set(Dictionary(uniqueKeysWithValues: (0..<100).map { ("org.app" + String($0), "system") }), forKey: "appRules")
    check((try? store.save(.system, for: id)) == nil)
    try store.save(.menuOnly, for: "org.app0")
    try store.save(.inherit, for: "org.app1")
    try store.save(.system, for: id)
    let saved = store.entries as! [String: String]
    check(saved.count == RuleFile.maxRules && (try? RuleFile(saved)) != nil)
}
try checkDamagedSettings()
for command in ConversationCommand.names {
    check(ConversationCommand.index(["New Window",command], enabled:[true,true]) == 1)
    check(ConversationCommand.index([command], enabled:[false]) == nil)
    check(ConversationCommand.index([command,"New Chat"], enabled:[true,false]) == nil)
    check(ConversationCommand.index([command], enabled:[]) == nil)
    check(ConversationCommand.index([command + "…"], enabled:[true]) == nil)
}
for unknown in ["New Window", "Send", "New", "Start voice chat", "New Project", "New Tab"] {
    check(ConversationCommand.index([unknown], enabled: [true]) == nil)
}
func checkDevices() {
    let id = "io.github.roanpy.MicRelay.test." + UUID().uuidString
    let defaults = UserDefaults(suiteName: id)!
    defer { defaults.removePersistentDomain(forName: id) }
    check(ReceiverProfile.configured(defaults) == .mini)
    defaults.set(true, forKey: "legacy")
    check(ReceiverProfile.configured(defaults) == .experimental)
    defaults.set("unknown", forKey: "receiverProfile")
    check(ReceiverProfile.configured(defaults) == nil)
    for profile in ReceiverProfile.supported {
        defaults.set(profile.id, forKey: "receiverProfile")
        check(ReceiverProfile.configured(defaults) == profile)
        check(profile.vendor == 0x2ca3 && [0x4008,0x4011].contains(profile.product))
        check(profile.collection == 1 && profile.page == 0x0c && profile.usage == 0xe9)
    }
}
checkDevices()
for host in NativeApp.presets {
    check(Route.select(host.rawValue, systemOnly: false, rule: .nativeButton, scoped: true) == host.route)
    check(Route.select(host.rawValue, systemOnly: true, rule: .nativeButton, scoped: true) == .system)
    check((try? RuleFile([host.rawValue: "nativeButton"])) != nil)
}
check((try? RuleFile(["org.other": "nativeButton"])) == nil)
check(Route.select("org.other", systemOnly: false, rule: .nativeButton) == .disabled)
var held = ReviewGate(delivery: .confirm, count: 3, action: .send, now: 100)
check(held.confirm(at: 100.01))
check(held.sample(now:100.8, count:3, action:.send, sameButton:true, modifiersClear:false) == .wait)
check(held.sample(now:101.1, count:3, action:.send, sameButton:true, modifiersClear:true) == .cancel)
check(!held.confirm(at:101.2))
print("\(count) checks passed")
