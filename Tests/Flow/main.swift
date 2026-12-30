import Cocoa

// The test build of Dictation only sees its own synthetic child. No real host,
// microphone, transcript, keyboard listener or global event dispatch is used.
#if SYNTHETIC_INPUT
// Isolate the synthetic editor from the user's mouse and keyboard. OS-level
// delivery to the child and the exact received event flags are still tested.
enum FixtureInput {
    static var keyCount: UInt32 = 0
    static var clickCount: UInt32 = 0
    static var modifiers: CGEventFlags = []
    static func counterForEventType(_ state: CGEventSourceStateID, eventType: CGEventType) -> UInt32 {
        eventType == .keyDown ? keyCount : eventType == .leftMouseDown ? clickCount : 0
    }
    static func flagsState(_ state: CGEventSourceStateID) -> CGEventFlags { modifiers }
}
#endif

var fixtureProcess: Process?
let voiceCases = ["dshZH": ["开始录音", "停止并识别", "取消"],
                  "dshEN": ["Start recording", "Stop and transcribe", "Cancel"]]
var fixtureHost = NativeApp.codex
var fixtureAllowsAlternate = false
var fixtureMissingFocus = false
let scenario = CommandLine.arguments.last!
if CommandLine.arguments.contains("--fixture") {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let panel = NSPanel(contentRect: NSRect(x: 10, y: 80, width: 310, height: 120),
                        styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.setAccessibilitySubrole(NSAccessibility.Subrole(rawValue: "AXStandardWindow"))
    // These are nonactivating fixtures. A different app becoming active
    // must not hide the synthetic window from its parent's AX queries.
    panel.hidesOnDeactivate = false
    panel.alphaValue = 0.02
    panel.ignoresMouseEvents = true
    let group = NSView(frame: panel.contentView!.bounds)
    group.setAccessibilityElement(true)
    group.setAccessibilityRole(.group)
    panel.contentView!.addSubview(group)
    let editor = NSTextView(frame: NSRect(x: 2, y: 52, width: 270, height: 60))
    editor.string = ["draft","alternateDraft","menuDraft"].contains(scenario) ? "x" : "\n"
    if scenario == "dshZH" {
        let wrapper = NSView(frame: group.bounds)
        wrapper.setAccessibilityElement(true)
        wrapper.setAccessibilityRole(.group)
        group.addSubview(wrapper)
        wrapper.addSubview(editor)
    } else { group.addSubview(editor) }
    final class Fixture: NSObject {
        var n = [0,0,0,0,0]
        let editor: NSTextView
        let group: NSView
        let mode: String
        init(_ editor: NSTextView, _ group: NSView, _ mode: String) {
            self.editor = editor
            self.group = group
            self.mode = mode
        }
        @objc func dictationItem(_ sender: NSMenuItem) {
            n[sender.tag] += 1
        }
        func buttons(_ names: [String]) {
            for v in group.subviews where v is NSButton { v.removeFromSuperview() }
            for (i,name) in names.enumerated() {
                let button = NSButton(title: "", target: self, action: #selector(clicked))
                button.frame = NSRect(x: i * 80, y: 4, width: 74, height: 30)
                button.setAccessibilityLabel(name)
                button.tag = i
                group.addSubview(button)
            }
        }
        @objc func clicked(_ sender: NSButton) {
            if sender.tag == 0 && n[0] == 0 { start() }
            else if voiceCases[mode] != nil && sender.tag == 1 { stop() }
            else if sender.tag == 0 && ["custom","agButton"].contains(mode) { stop() }
            else { n[3] += 1; clear() }
        }
        func start() {
            n[0] += 1
            if let labels = voiceCases[mode] { buttons([labels[2], labels[1]]); return }
            if ["ag","agButton","custom"].contains(mode) {
                buttons(["Stop voice input (Ctrl+M)", "Send"])
            } else { buttons(["Cancel dictation","Stop dictation","Send"]) }
            editor.string = "synthetic"
        }
        func stop() {
            n[1] += 1
            if let labels = voiceCases[mode] {
                buttons(["Cancel"])
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    self.editor.string = "synthetic"
                    self.buttons([labels[0], "Send"])
                }
                return
            }
            if mode == "wave" { return }
            if ["ag","agButton","custom"].contains(mode) {
                buttons(["Start voice input (Ctrl+M)", "Send"])
                return
            }
            let label = mode.hasPrefix("queue") || mode == "wrong" || mode.hasPrefix("alternate") ? "Queue" : mode.hasPrefix("steer") ? "Steer" : "Send"
            buttons(mode == "ambiguous" ? ["Dictate","Send","Queue"] : ["Dictate",label])
            if mode == "sameLength" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.45) {
                    // The nine UTF-16 units stay constant. Only the notification changes.
                    self.editor.string = "different"
                    NSAccessibility.post(element: self.editor, notification: .valueChanged)
                }
            }
            if mode == "mutation" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.editor.string = "changed" }
            }
        }
        func clear() {
            if mode == "no-receipt" || mode == "alternateNoReceipt" { return }
            if mode == "alternateReplaced" { editor.string = "new"; return }
            if mode == "alternateToolbar" {
                buttons(["Steer"])
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    self.editor.string = "\n"
                    self.buttons(["Dictate"])
                }
                return
            }
            if mode == "alternateDelayed" {
                buttons([])
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                    self.editor.string = "\n"
                    self.buttons(["Dictate"])
                }
                return
            }
            editor.string = mode == "alternateSingle" ? "x" : "\n"
            if mode == "alternateMissing" { buttons([]); return }
            if mode == "alternateAttachment" { buttons(["Dictate", "Remove attachment"]); return }
            if ["alternateDisabled","alternateEnabled"].contains(mode) {
                buttons(["Dictate", "Queue"])
                group.subviews.compactMap { $0 as? NSButton }.last?.isEnabled = mode == "alternateEnabled"
                return
            }
            buttons(["Dictate"])
        }
        func key(_ event: NSEvent) -> NSEvent? {
            // A nonactivating panel may still receive unrelated events.
            // Only the parent test process is permitted to drive this editor.
            guard event.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID) == Int64(getppid()) else { return nil }
            switch event.keyCode {
            case 2 where voiceCases[mode] == nil && mode != "codexButton" && event.modifierFlags.contains([.command,.shift]): start()
            case 46 where event.modifierFlags.contains(.control) && mode == "ag":
                if n[0] == 0 { start() } else { stop() }
            case 53 where voiceCases[mode] == nil && mode != "ag" && mode != "custom": stop()
            case 36:
                let flags = event.modifierFlags.intersection([.command,.shift,.option,.control,.function])
                if flags == .command { n[4] += 1 }
                else if flags.isEmpty { n[2] += 1 }
                else { n[2] += 100 }
                clear()
            default: return event
            }
            return nil
        }
    }
    let toolbar = NSView(frame: group.bounds)
    if voiceCases[scenario] != nil {
        toolbar.setAccessibilityElement(true)
        toolbar.setAccessibilityRole(.group)
        group.addSubview(toolbar)
    }
    let fixture = Fixture(editor, voiceCases[scenario] == nil ? group : toolbar, scenario)
    if scenario.hasPrefix("system") {
        let bar = NSMenu()
        let first = NSMenuItem(); first.submenu = NSMenu(); bar.addItem(first)
        let edit = NSMenu(title: "Fixture Edit")
        edit.autoenablesItems = false
        let parent = NSMenuItem(title: "Fixture Edit", action: nil, keyEquivalent: "")
        parent.submenu = edit
        bar.addItem(parent)
        let titles = scenario == "systemDuplicate" ? ["Start Dictation…", "Stop Dictation"] :
            [scenario == "systemStop" || scenario == "systemRecall" ? "Stop Dictation" :
                ["systemMissing", "systemMenuMissing"].contains(scenario) ? "Start Voice Call" : "Start Dictation…"]
        for title in titles {
            let item = edit.addItem(withTitle: "Fixture " + title, action: #selector(Fixture.dictationItem(_:)), keyEquivalent: "")
            item.target = fixture
            item.tag = title.hasPrefix("Stop") ? 1 : 0
            item.isEnabled = scenario != "systemDisabled"
        }
        app.mainMenu = bar
    }
    if !scenario.hasPrefix("focus") {
        if let labels = voiceCases[scenario] { fixture.buttons([labels[0], "Send"]) }
        else { fixture.buttons(["ag","agButton","custom"].contains(scenario) ? ["Start voice input (Ctrl+M)", "Send"] : ["Dictate"]) }
    }
    _ = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: fixture.key)
    if scenario == "windows" {
        let second = NSPanel(contentRect: NSRect(x: 10, y: 80, width: 310, height: 120),
                             styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
        second.hidesOnDeactivate = false
        second.alphaValue = 0.02
        second.ignoresMouseEvents = true
        second.orderFrontRegardless()
    }
    if scenario.hasPrefix("page") {
        // Two embedded pages in one window. Only the first one has focus.
        func container(_ parent: NSView, _ role: String) -> NSView {
            let view = NSView(frame: parent.bounds)
            view.setAccessibilityElement(true)
            view.setAccessibilityRole(.init(rawValue: role))
            parent.addSubview(view)
            return view
        }
        for child in group.subviews { child.removeFromSuperview() }
        let page = container(group, "AXWebArea")
        let sibling = container(group, "AXWebArea")
        func composer(in page: NSView) {
            let box = container(page, "AXGroup")
            box.addSubview(NSTextView(frame: box.bounds))
            let button = NSButton(frame: box.bounds)
            button.setAccessibilityLabel("Dictate")
            box.addSubview(button)
        }
        if scenario != "pageEmpty" { composer(in: page) }
        if scenario == "pageDuplicate" { composer(in: page) }
        composer(in: sibling)
    }
    panel.orderFrontRegardless()
    if !scenario.hasPrefix("page") { panel.makeFirstResponder(editor) }
    DispatchQueue.global().async {
        if scenario.hasPrefix("focus") {
            _ = FileHandle.standardInput.readData(ofLength: 1)
            DispatchQueue.main.async { fixture.buttons(["Dictate"]) }
        }
        _ = FileHandle.standardInput.readData(ofLength: 1)
        DispatchQueue.main.async {
            print(fixture.n.map(String.init).joined(separator: ","))
            exit(0)
        }
    }
    _ = Timer.scheduledTimer(withTimeInterval: 21, repeats: false) { _ in exit(4) }
    runFixture(app)
    exit(0)
}

requireFixtureSession()
guard AXIsProcessTrusted() else { print("AX unavailable. Nothing dispatched."); exit(2) }
// Only the parent reads binding preferences. Never use or mutate a real Codex home.
let home = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("fixture-" + UUID().uuidString)
try FileManager.default.createDirectory(at: home, withIntermediateDirectories: false)
defer { try? FileManager.default.removeItem(at: home) }
precondition(setenv("CODEX_HOME", home.path, 1) == 0)
let config = home.appendingPathComponent("config.toml")
let binding = home.appendingPathComponent("keybindings.json")
func writeEnter(_ value: String) throws {
    try "[desktop]\ncomposerEnterBehavior = \"\(value)\"".write(to: config, atomically: true, encoding: .utf8)
}
@MainActor func run(_ name: String) throws -> Bool {
    #if SYNTHETIC_INPUT
    FixtureInput.modifiers = []
    #endif
    let child = Process(), output = Pipe(), control = Pipe()
    child.standardOutput = output
    child.standardInput = control
    child.executableURL = Bundle.main.executableURL!
    child.arguments = ["--fixture", name]
    try child.run()
    fixtureProcess = child
    defer { fixtureProcess = nil; if child.isRunning { child.terminate() } }
    fixtureHost = voiceCases[name] != nil ? NativeApp.buttons(for: "com.deepseek.dsh")! : ["ag","agButton"].contains(name) ? .antigravity : name == "custom" ? NativeApp.buttons(for: "org.example.Writer")! : .codex
    if name.hasPrefix("page") {
        var page: Focus?
        for _ in 0..<25 {
            Thread.sleep(forTimeInterval: 0.08)
            if let live = Focus.current(), live.webArea, let parent = element(live.editor, kAXParentAttribute), children(parent).count == 2 {
                page = live
                break
            }
        }
        guard let page else { print(name, "page unavailable"); return false }
        let result = runIsolated { await page.composer(allowed: { true }) }
        let ok = name == "pageUnique" ? result?.ancestorFocused(page) == true : result == nil
        control.fileHandleForWriting.write(Data([1]))
        child.waitUntilExit()
        print(name, "scoped lookup", ok ? "PASS" : "FAIL")
        return ok
    }
    func ready(_ focus: Focus?) -> Bool {
        if name.hasPrefix("focus") { return focus?.composerTextArea == true && focus?.hasDictate == false }
        return fixtureHost == .codex ? focus?.hasDictate == true : focus?.voiceControl(in: fixtureHost)?.match.action == .start
    }
    let voice = name == "noObserver" ? Dictation(observeChanges: { _ in nil }) : Dictation()
    // The child can expose its controls before AppKit publishes the initial
    // accessibility text metrics. Require consecutive observations of the
    // fixture's known one-character baseline, including the draft scenarios.
    var previous: Focus?
    var stable: Focus?
    for _ in 0..<25 {
        Thread.sleep(forTimeInterval: 0.08)
        guard let current = Focus.current(), current.pid == child.processIdentifier,
              ready(current), current.characterCount == 1 else { previous = nil; continue }
        if previous == current { stable = current; break }
        previous = current
    }
    guard let focus = stable, Focus.current() == focus else {
        let current = Focus.current()
        print(name, "fixture unavailable", "controls", ready(current), "length", current?.characterCount as Any)
        return false
    }
    #if SYNTHETIC_INPUT
    if name.hasPrefix("focus") {
        // The child publishes its controls only after the main actor yields.
        // Cancel or invalidate that exact request before the controls appear.
        var yielded = false
        let result = runIsolated {
            let pending = Task { @MainActor in
                await voice.trigger(target: focus.pid, route: .codex, autoSend: true, source: .fn,
                                    expected: focus, startOnly: true)
            }
            try? await Task.sleep(nanoseconds: 8_000_000)
            yielded = true
            if name == "focusReset" { voice.reset() }
            if name == "focusCancel" { pending.cancel() }
            if name == "focusInput" { FixtureInput.clickCount &+= 1 }
            control.fileHandleForWriting.write(Data([1]))
            return await pending.value
        }
        Thread.sleep(forTimeInterval: 0.25)
        control.fileHandleForWriting.write(Data([1]))
        child.waitUntilExit()
        let counts = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let success = name == "focusReady"
        let ok = yielded && result.accepted == success && voice.observing == success &&
            counts == (success ? "1,0,0,0,0" : "0,0,0,0,0")
        print(name, counts, result.message, ok ? "PASS" : "FAIL")
        fflush(stdout)
        return ok
    }
    #endif
    if ["micUnavailable","micInterrupted"].contains(name) {
        var prepared = 0
        let result = runIsolated { await voice.trigger(target: focus.pid, route: .codex, autoSend: true, source: .fn,
                                   expected: focus, prepareInput: {
            prepared += 1
            await Task.yield()
            if name == "micInterrupted" { voice.reset(); return nil }
            return "no input"
        }) }
        control.fileHandleForWriting.write(Data([1]))
        child.waitUntilExit()
        let counts = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let ok = prepared == 1 && !voice.observing && !result.accepted && counts == "0,0,0,0,0"
        print(name, counts, result.message, ok ? "PASS" : "FAIL")
        fflush(stdout)
        return ok
    }
    if name.hasPrefix("system") {
        var prepared = 0
        let result = runIsolated { await voice.trigger(target: focus.pid, route: .system, autoSend: true, source: .fn,
                                   expected: focus, startOnly: name == "systemRecall",
                                   rule: name.hasPrefix("systemMenu") ? .menuOnly : .system,
                                   prepareInput: { prepared += 1; return nil }) }
        Thread.sleep(forTimeInterval: 0.25)
        control.fileHandleForWriting.write(Data([1]))
        child.waitUntilExit()
        let counts = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let expected = ["systemStart","systemMenuStart"].contains(name) ? "1,0,0,0,0" : name == "systemStop" ? "0,1,0,0,0" : "0,0,0,0,0"
        let strict = name != "systemMenuMissing" || result.message == tr("编辑菜单中未找到听写", "No Dictation command in Edit")
        let ok = prepared == (expected.hasPrefix("1,") ? 1 : 0) && strict && !voice.observing && counts == expected && result.accepted == (expected != "0,0,0,0,0")
        print(name, counts, result.message, ok ? "PASS" : "FAIL")
        fflush(stdout)
        return ok
    }
    if name == "windows" || name == "single" {
        // Launch Services can publish a child after AX has exposed its editor.
        // Pump the main run loop for that same PID only, never restart a case.
        let limit = ProcessInfo.processInfo.systemUptime + 2
        var registered = NSRunningApplication(processIdentifier: focus.pid)
        while registered == nil && child.isRunning && ProcessInfo.processInfo.systemUptime < limit {
            RunLoop.current.run(until: Date().addingTimeInterval(0.04))
            registered = NSRunningApplication(processIdentifier: focus.pid)
        }
        guard let app = registered, !app.isTerminated, child.isRunning,
              app.processIdentifier == child.processIdentifier, Focus.current() == focus else {
            print(name, "fixture registration or focus unavailable")
            return false
        }
        let lock = WindowLock(app: app, window: focus.window)
        guard let ready = Focus.snapshot(), ready.focus == focus else { return false }
        fixtureMissingFocus = true
        let missing = Focus.snapshot()
        fixtureMissingFocus = false
        guard let missing, missing.pid == focus.pid, CFEqual(missing.window, focus.window),
              missing.focus == nil else { return false }
        let ok = lock.valid && lock.matches(focus) && !lock.matches(missing.focus) &&
            !lock.matches(Focus(pid: focus.pid, window: focus.editor, editor: focus.editor)) &&
            TargetRouter.uniqueWindow(ready) == (name == "single") &&
            TargetRouter.uniqueWindow(missing) == (name == "single")
        control.fileHandleForWriting.write(Data([1]))
        child.waitUntilExit()
        print(name, "lock and window count", ok ? "PASS" : "FAIL")
        return ok
    }
    try writeEnter("enter")
    if FileManager.default.fileExists(atPath: binding.path) { try FileManager.default.removeItem(at: binding) }
    if name == "returnMissing" { try FileManager.default.removeItem(at: config) }
    if name == "returnChanged" { try writeEnter("cmdIfMultiline") }
    if name == "returnOverride" {
        try #"[{"command":"other","key":"Enter"}]"#.write(to: binding, atomically: true, encoding: .utf8)
    }
    fixtureAllowsAlternate = name.hasPrefix("alternate")
    let trigger: Trigger = ["dshZH","alternateDJI","queue","confirm","draft","swapDJI","menuDJI","deviceRemoved","disconnectConfirmed","interruptConfirmed"].contains(name) ? .receiver : .fn
    let auto = name != "manual" && name != "manualGap"
    let timing: Delivery = ["confirm","alternateConfirm","returnDuringReview","disconnectConfirmed","interruptConfirmed"].contains(name) ? .confirm : name == "ten" ? .ten :
        ["five","mutation","cancel","sameLength","inputReview"].contains(name) ? .five : .immediate
    let wantsSteer = name == "dshZH" || name.hasPrefix("steer") || name == "wrong" || (name.hasPrefix("alternate") && name != "alternateManual")
    let busy: BusyMode = name.hasPrefix("queue") ? .queue : wantsSteer ? .steer : .manual
    var prepared = 0
    let routeInput = voiceCases[name] != nil || ["send","ag","agButton","custom","codexButton","alternateDJI"].contains(name)
    let prepare: (() async -> String?)? = routeInput ? { prepared += 1; return nil } : nil
    let first = runIsolated { await voice.trigger(target: focus.pid, route: fixtureHost.route, autoSend: auto, source: trigger,
                              expected: focus, startOnly: true, recoveredFocus: name == "coldStart", rule: voiceCases[name] != nil ? .buttons : ["agButton","codexButton"].contains(name) ? .nativeButton : .inherit, prepareInput: prepare) }
    guard prepared == (routeInput ? 1 : 0) else { return false }
    if name == "startupGap" {
        fixtureMissingFocus = true
        defer { fixtureMissingFocus = false }
        guard !voice.retainsFocus, voice.trackingFocus(allowStartupGap: true) == .waiting,
              voice.manualReason == .recovered else { return false }
    }
    Thread.sleep(forTimeInterval: 0.95)
    // Match the app's bounded startup observation. Never resend the shortcut.
    let deadline = ProcessInfo.processInfo.systemUptime + 1.5
    var active = voice.activeState()
    while first.accepted && active == nil && voice.retainsFocus && ProcessInfo.processInfo.systemUptime < deadline {
        Thread.sleep(forTimeInterval: 0.1)
        active = voice.activeState()
    }
    guard first.accepted, active != nil else {
        // Diagnostics are restricted to the synthetic child. Never print field values.
        let current = Focus.current()
        print(name, "start failed", first.message, "window", focus.plainWindow,
              "toolbar", focus.recordingToolbar, "retained", voice.retainsFocus, "observing", voice.observing,
              "sameWindow", current.map { CFEqual($0.window, focus.window) } ?? false,
              "sameEditor", current.map { CFEqual($0.editor, focus.editor) } ?? false,
              "textArea", current?.composerTextArea == true)
        return false
    }
    if name == "startupGap" {
        fixtureMissingFocus = true
        defer { fixtureMissingFocus = false }
        guard voice.trackingFocus(allowStartupGap: true) == .lost else { return false }
    }
    if name == "recordingGap" || name == "manualGap" {
        fixtureMissingFocus = true
        defer { fixtureMissingFocus = false }
        guard voice.trackingFocus(allowStartupGap: true) == .waiting, voice.manualReason == (auto ? .recovered : .disabled) else { return false }
        fixtureMissingFocus = false
        guard voice.trackingFocus(allowStartupGap: true) == .matched,
              voice.activeState() == .recording(false) else { return false }
        fixtureMissingFocus = true
        guard voice.trackingFocus(allowStartupGap: true) == .lost else { return false }
    }
    if name == "menuFn" || name == "menuDJI" || name == "menuDraft" {
        let initial = voice.manualReason
        guard name == "menuDraft" ? initial == .blankLine : initial == nil,
              voice.preserveStopAfterMenu(), voice.preserveStopAfterMenu(),
              voice.activeState() == .recording(false),
              voice.manualReason == (initial ?? .menu) else { return false }
    }
    if name == "send" {
        // A fresh recall cannot take over another recording or stop it.
        let other = Dictation()
        let takeover = runIsolated { await other.trigger(target: focus.pid, route: .codex, autoSend: true,
                                     source: .fn, expected: focus, startOnly: true) }
        guard !takeover.accepted, !other.observing else { return false }
    }
    if name == "deviceRemoved" {
        guard voice.disarmForDeviceChange(), voice.activeState() == .recording(false) else { return false }
    }
    let stop: TriggerResult
    if name.hasPrefix("swap") {
        let other: Trigger = trigger == .fn ? .receiver : .fn
        guard !voice.stopOnlyAfterSwitch(from: trigger, to: trigger, pid: focus.pid, route: fixtureHost.route).accepted,
              !voice.stopOnlyAfterSwitch(from: trigger, to: other, pid: getpid(), route: fixtureHost.route).accepted,
              !voice.stopOnlyAfterSwitch(from: trigger, to: other, pid: focus.pid, route: .disabled).accepted else { return false }
        stop = voice.stopOnlyAfterSwitch(from: trigger, to: other, pid: focus.pid, route: fixtureHost.route)
    } else {
        stop = runIsolated { await voice.trigger(target: focus.pid, route: fixtureHost.route, autoSend: auto, source: trigger,
                                                prepareInput: { preconditionFailure("Input changed on stop") }) }
    }
    guard stop.accepted, voice.stopping else { print(name, "stop failed", stop.message); return false }
    #if SYNTHETIC_INPUT
    if name == "alternateClick" { FixtureInput.clickCount &+= 1 }
    if name == "alternateKey" { FixtureInput.keyCount &+= 1 }
    if name == "alternateModifier" { FixtureInput.modifiers = .maskShift }
    #endif
    let start = ProcessInfo.processInfo.systemUptime
    var result: TriggerResult?
    var reviewed = false
    var dispatchChecks = 0
    var elapsed = 0.0
    for _ in 0..<105 {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))
        result = voice.checkStop(auto: auto, mode: busy, delivery: timing) {
            dispatchChecks += 1
            #if SYNTHETIC_INPUT
            if name == "queueLateKey" { FixtureInput.keyCount &+= 1 }
            if name == "steerLateClick" { FixtureInput.clickCount &+= 1 }
            #endif
            return !name.hasSuffix("Revoked")
        }
        if let review = voice.review, !reviewed {
            reviewed = true
            if name == "returnDuringReview" { try writeEnter("cmdAlways") }
            if name == "cancel" { voice.reset(); break }
            if name == "inputReview" {
                guard voice.disarmForDeviceChange(), voice.review == nil, !voice.confirmReview(source: trigger) else { return false }
            }
            if name == "alternateConfirm" && review.action != .steer { break }
            if timing == .confirm && !voice.confirmReview(source: trigger) { break }
            if name == "disconnectConfirmed" {
                guard voice.disarmForDeviceChange(), !voice.disarmForDeviceChange(),
                      voice.review == nil, !voice.confirmReview(source: trigger) else { return false }
            }
            if name == "interruptConfirmed" {
                voice.reset()
                guard !voice.observing, !voice.confirmReview(source: trigger) else { return false }
                break
            }
            guard review.delivery == timing else { break }
        }
        if voice.awaitingReceipt && elapsed == 0 {
            elapsed = ProcessInfo.processInfo.systemUptime - start
            guard voice.review == nil, !voice.confirmReview(source: trigger),
                  !runIsolated({ await voice.trigger(target: focus.pid, route: fixtureHost.route, autoSend: true, source: trigger) }).accepted
            else { return false }
            #if SYNTHETIC_INPUT
            if name == "alternateAfterKey" { FixtureInput.keyCount &+= 1 }
            #endif
        }
        if result != nil { break }
    }
    for _ in 0..<3 { if voice.checkStop(auto: auto, mode: busy, delivery: timing, canDispatch: { preconditionFailure("Repeated dispatch") }) != nil { return false } }
    control.fileHandleForWriting.write(Data([1]))
    child.waitUntilExit()
    let counts = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    let expected: StopPhase? = ["send","five","ten","confirm"].contains(name) ? .returned :
        voiceCases[name] != nil || ["manual","manualGap","ag","custom","agButton","codexButton","swapDJI","swapFn"].contains(name) ? .manual : name == "queue" ? .queued : ["steer","alternateFn","alternateDJI","alternateConfirm","alternateDelayed","alternateDisabled","alternateToolbar"].contains(name) ? .steered :
        ["no-receipt","alternateNoReceipt"].contains(name) ? .textRemaining :
        ["alternateReplaced","alternateMissing","alternateAfterKey","alternateEnabled","alternateSingle","alternateAttachment"].contains(name) ? .steerRequested : nil
    let events = name.hasPrefix("alternate") && expected != nil ? "1,1,0,0,1" :
        expected == .returned || expected == .sendRequested || name == "no-receipt" ? "1,1,1,0,0" :
        expected == .queued || expected == .steered ? "1,1,0,1,0" : "1,1,0,0,0"
    if name == "coldStart" || name == "startupGap" || name == "recordingGap" {
        guard case .preserved(.recovered) = result else { print("cold start failed"); return false }
    }
    if name == "menuFn" || name == "menuDJI" {
        guard case .preserved(.menu) = result else { return false }
    }
    if name == "noObserver" {
        guard case .preserved(.unobservable) = result else { return false }
    }
    if ["deviceRemoved","inputReview","disconnectConfirmed"].contains(name) {
        guard case .preserved(.device) = result else { return false }
    }
    if name == "menuDraft" {
        guard case .preserved(.blankLine) = result else { return false }
    }
    let returnBlocked = !name.hasPrefix("return") ||
        (result?.accepted == false && result?.message == tr("请检查回车发送设置，未发送", "Check Enter-to-send · Not sent"))
    let blockedAtBoundary = name.hasSuffix("Revoked") || name == "queueLateKey" || name == "steerLateClick"
    let barrierOK = blockedAtBoundary
        ? dispatchChecks == 1 && result?.message == tr("提交条件变化，已保留文字", "State changed · Draft kept")
        : dispatchChecks == (events == "1,1,0,0,0" ? 0 : 1)
    let ok = barrierOK && returnBlocked && counts == events && expected == result?.phase && (timing == .immediate || reviewed) &&
        (name != "five" && name != "ten" || elapsed >= timing.seconds + 0.45) && !voice.observing
    print(name, counts, result?.message ?? "cancelled", ok ? "PASS" : "FAIL")
    fflush(stdout)
    return ok
}
var cases = ["disconnectConfirmed","interruptConfirmed","micUnavailable","micInterrupted","deviceRemoved","inputReview","noObserver","sameLength","menuFn","menuDJI","menuDraft","single","windows","swapFn","swapDJI","alternateFn","alternateDJI","alternateConfirm","alternateManual","alternateDraft","alternateNoReceipt","ag","agButton","custom","codexButton","send","draft","manual","confirm","queue","steer","wrong","cancel","mutation","no-receipt","wave","ambiguous","five","ten"]
#if SYNTHETIC_INPUT
print("Synthetic input counters + isolated AppKit child")
cases += ["pageUnique","pageEmpty","pageDuplicate"]
cases += ["queueLateKey","steerLateClick","queueRevoked","sendRevoked","alternateRevoked"]
cases += ["manualGap","recordingGap","alternateReplaced","coldStart","startupGap","alternateToolbar","focusReady","focusCancel","focusReset","focusInput","systemStart","systemStop","systemMissing","systemDuplicate","systemDisabled","systemRecall","systemMenuStart","systemMenuMissing"]
cases += ["returnMissing","returnChanged","returnOverride","returnDuringReview"]
cases += ["alternateDisabled","alternateDelayed","alternateEnabled","alternateMissing","alternateAfterKey","alternateSingle","alternateAttachment","alternateClick","alternateKey","alternateModifier"]
#endif
cases += voiceCases.keys.sorted()
let passed = try MainActor.assumeIsolated {
    // Each scenario creates its own process, AppKit objects and AX handles.
    // Drain them between cases. Report every failed scenario without retries.
    var failures: [String] = []
    for name in cases {
        requireFixtureSession { try? FileManager.default.removeItem(at: home) }
        let passed = try autoreleasepool { try run(name) }
        if !passed { failures.append(name) }
    }
    if !failures.isEmpty { print("Failed scenarios:", failures.joined(separator: ", ")) }
    return failures.isEmpty
}
if !passed {
    try FileManager.default.removeItem(at: home)
    exit(1)
}
print(cases.count, "isolated flows passed")
