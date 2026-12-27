import AppKit
import CoreAudio

/// Events are deliberately not arbitrary status strings, application IDs,
/// keyboard values or audio device names. Nothing here is serialized.
enum RelayEvent: Equatable {
    case started, stopping, handoff, stopped, sent, queued, steered, uncertain
    case rejected, interrupted, timedOut, permission, counting, retrying, exhausted
    case system(SystemDictationCommand?)
    case receiverReady, disconnected, multipleReceivers, otherInput, noInput
    case manual(ManualReason), preserved(ManualReason), requested(ComposerAction), textRemaining

    var title: String {
        switch self {
        case .system(let command): return TriggerResult.system(command).message
        case .started: return tr("已确认听写", "Dictation detected")
        case .stopping: return tr("正在确认停止", "Checking stop")
        case .handoff: return tr("换键仅停止 · 禁止发送", "Trigger changed · Stop only")
        case .stopped: return tr("已停止 · 手动发送", "Stopped · Manual send")
        case .sent: return StopPhase.returned.message
        case .queued: return StopPhase.queued.message
        case .steered: return StopPhase.steered.message
        case .requested(let intent): return StopPhase.dispatched(intent).message
        case .textRemaining: return StopPhase.textRemaining.message
        case .preserved(let reason): return TriggerResult.preserved(reason).message
        case .uncertain: return tr("请核对对话 · 不重试", "Check chat · No retry")
        case .rejected: return tr("未执行 · 请检查目标", "Blocked · Check target")
        case .interrupted: return tr("焦点或会话已变化", "Focus or session changed")
        case .timedOut: return tr("未确认或已超时", "Unconfirmed or timed out")
        case .permission: return tr("请检查权限", "Check permissions")
        case .counting: return tr("测试短按 · 仅计数", "Button test only")
        case .retrying: return tr("正在重新打开接收器", "Retrying receiver")
        case .exhausted: return tr("请重新连接接收器", "Reconnect receiver")
        case .receiverReady: return tr("接收器已连接", "Receiver detected")
        case .multipleReceivers: return ReceiverLink.ambiguous.message
        case .disconnected: return tr("接收器已断开", "Receiver disconnected")
        case .otherInput: return tr("默认输入可能不是 DJI", "Default input may differ")
        case .noInput: return tr("无默认输入", "No default input")
        case .manual(let reason): return reason.message
        }
    }

    static func completion(_ outcome: TriggerResult) -> Self {
        if case .preserved(let reason) = outcome { return .preserved(reason) }
        return result(outcome.phase)
    }

    static func result(_ phase: StopPhase?) -> Self {
        switch phase {
        case .returned: return .sent
        case .steered: return .steered
        case .queued: return .queued
        case .manual: return .stopped
        case .checking, .stopping: return .stopping
        case .uncertain: return .uncertain
        case .sendRequested: return .requested(.send)
        case .queueRequested: return .requested(.queue)
        case .steerRequested: return .requested(.steer)
        case .textRemaining: return .textRemaining
        case nil: return .rejected
        }
    }

    func cue(source: Trigger?, enabled: Bool) -> String? {
        guard enabled, source == .receiver else { return nil }
        switch self {
        case .started: return "Tink"
        case .stopped, .sent, .queued, .steered: return "Pop"
        case .rejected, .uncertain, .textRemaining, .timedOut: return "Basso"
        default: return nil
        }
    }
}

struct RecentActivity {
    struct Entry {
        let date: Date
        let source: Trigger?
        let event: RelayEvent
        var sourceTitle: String {
            let name: String
            switch source {
            case .fn: name = "Fn"
            case .panel: name = tr("浮窗", "Panel")
            case .shortcut: name = tr("快捷键", "Hotkey")
            case .receiver: name = "DJI"
            case nil: name = "—"
            }
            return name
        }
    }
    private(set) var entries = [Entry]()
    mutating func clear() { entries.removeAll() }
    mutating func append(_ event: RelayEvent, source: Trigger?, now: Date = Date()) {
        if entries.count >= 15 { entries.removeFirst() }
        entries.append(Entry(date: now, source: source, event: event))
    }
}

enum InputHint: Equatable {
    case other, missing
    static func classify(_ name: String?) -> Self? {
        guard let name, !name.isEmpty else { return .missing }
        let lower = name.lowercased()
        return lower.contains("wireless mic rx") || lower.contains("dji") ? nil : .other
    }
    var event: RelayEvent { self == .missing ? .noInput : .otherInput }
    var label: String { self == .missing ? tr("无默认输入", "No input") : tr("请核对默认麦克风", "Check default mic") }
}

@MainActor
final class InputChanges {
    private var listener: AudioObjectPropertyListenerBlock?

    // A matching snapshot alone cannot rule out an intervening route change.
    func matches(_ original: UInt32?, current: UInt32?) -> Bool {
        listener != nil && original != nil && original == current
    }

    private var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    func start(_ onChange: @escaping @MainActor () -> Void) {
        guard listener == nil else { return }
        let block: AudioObjectPropertyListenerBlock = { _, _ in
            // Registered on .main below. Avoid a second dispatch that lets
            // a rapid switch back hide a change already delivered to us.
            MainActor.assumeIsolated { onChange() }
        }
        if AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, block) == noErr {
            listener = block
        }
    }
    func stop() {
        guard let listener else { return }
        AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, listener)
        self.listener = nil
    }
}

/// Only failed HID opens are retried. A live manager already watches hot-plug.
struct ReceiverRecovery {
    private(set) var attempts = 0
    mutating func next() -> TimeInterval? {
        let delays: [TimeInterval] = [0.8, 2, 5]
        guard attempts < delays.count else { return nil }
        defer { attempts += 1 }
        return delays[attempts]
    }
}

extension Controller {
    var soundEnabled: Bool { defaults.bool(forKey: "receiverSounds") }
    func record(_ event: RelayEvent, source: Trigger?) {
        history.append(event, source: source)
        if let cue = event.cue(source: source, enabled: soundEnabled) {
            #if !SMOKE_TEST
            if let sound = NSSound(named: NSSound.Name(cue)) {
                sound.volume = 0.20
                sound.play()
            }
            #endif
        }
    }

    func updateInputHint() {
        guard voice.sessionApp != nil, !voice.stopping else { return }
        let id = InputDevice.currentID
        let label: String
        switch id.map(InputDevice.kind) {
        case .builtIn: label = tr("系统 · 内置麦克风", "Mac input · Built-in")
        case .dji: label = tr("系统 · DJI 接收器", "Mac input · DJI")
        case .other: label = tr("系统 · 其他输入", "Mac input · Other")
        case nil: label = InputHint.missing.label
        }
        guard label != currentInputHint else { return }
        currentInputHint = label
        inputHintUntil = ProcessInfo.processInfo.systemUptime + 2
        if sessionTrigger == .receiver, microphoneMode != .builtIn, let hint = InputHint.classify(InputDevice.currentName) {
            record(hint.event, source: .receiver)
        }
    }

    func cancelRecovery() {
        receiverRetry?.cancel()
        receiverRetry = nil
        receiverGeneration &+= 1
        recovery = ReceiverRecovery()
    }

    func openReceiver(_ profile: ReceiverProfile) {
        listening = receiver.start(profile: profile)
        guard !listening, receiver.retryableFailure else { cancelRecovery(); return }
        guard let delay = recovery.next() else {
            record(.exhausted, source: .receiver)
            if !voice.observing { show(RelayEvent.exhausted.title) }
            return
        }
        record(.retrying, source: .receiver)
        let generation = receiverGeneration
        let task = DispatchWorkItem { [weak self] in
            guard let self, self.receiverGeneration == generation, self.active, !self.suspended,
                  !self.listening, self.enabled || self.testing, self.testing || self.inScope,
                  USBReceiver.hasPermission, self.testing || AXIsProcessTrusted(),
                  ReceiverProfile.configured(self.defaults) == profile else { return }
            self.openReceiver(profile)
        }
        receiverRetry = task
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: task)
    }
}
