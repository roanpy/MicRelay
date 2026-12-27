import Foundation

// A receiver preset describes an exact USB consumer profile. Imported app rules
// cannot add devices, broaden HID matching, or authorize keyboard interfaces.
struct ReceiverProfile: Equatable {
    let id: String
    let title: String
    let vendor: Int
    let product: Int
    let page: Int
    let collection: Int
    let usage: Int
    let timing: ButtonTiming
    private init(id: String, title: String, vendor: Int, product: Int, page: Int, collection: Int, usage: Int,
                 timing: ButtonTiming = .dji) {
        self.timing = timing
        self.id = id
        self.title = title
        self.vendor = vendor
        self.product = product
        self.page = page
        self.collection = collection
        self.usage = usage
    }
    static let mini = Self(id: "dji-4011", title: "DJI Mic Mini 2", vendor: 0x2ca3, product: 0x4011,
                           page: 0x0c, collection: 1, usage: 0xe9)
    static let experimental = Self(id: "dji-4008", title: tr("DJI 4008（实验）", "DJI 4008 (beta)"),
                                   vendor: 0x2ca3, product: 0x4008, page: 0x0c, collection: 1, usage: 0xe9)
    static let supported = [mini, experimental]
    static func configured(_ defaults: UserDefaults) -> Self? {
        guard let id = defaults.string(forKey: "receiverProfile") else {
            return defaults.bool(forKey: "legacy") ? experimental : mini
        }
        return supported.first { $0.id == id }
    }
}

struct ButtonTiming: Equatable {
    let maxHold, debounce: Double
    static let dji = Self(maxHold: 0.8, debounce: 0.35)
}

struct PressFilter {
    private let timing: ButtonTiming
    init(timing: ButtonTiming = .dji) { self.timing = timing }
    private var down: Double?
    private var last = -1.0
    mutating func accept(pressed: Bool, at now: Double) -> Bool {
        if pressed {
            if down == nil { down = now }
            return false
        }
        defer { down = nil }
        guard let start = down, (0..<timing.maxHold).contains(now - start), now - last >= timing.debounce else { return false }
        last = now
        return true
    }
}

/// A new topology invalidates partial presses. With two identical receivers the
/// original source cannot be guaranteed for stop/send, so neither can trigger.
enum ReceiverLink: Equatable {
    case waiting, ready, ambiguous

    init(count: Int) {
        self = count == 1 ? .ready : count > 1 ? .ambiguous : .waiting
    }
    var message: String {
        switch self {
        case .ready: return tr("USB 接收器已连接，正在监听配对键", "USB receiver connected · Ready")
        case .ambiguous: return tr("请只连接一个同型号接收器", "Connect only one matching receiver")
        case .waiting: return tr("等待 DJI USB 接收器", "Waiting for DJI USB receiver")
        }
    }
}

/// Pure report decoder. Use HID event time, not the main run loop's delivery
/// time, so a stalled UI cannot turn a long pairing hold into a short tap.
struct ReceiverButtons<Device: Hashable> {
    let profile: ReceiverProfile
    private var filters = [Device: PressFilter]()
    private var lastTime = 0.0

    init(profile: ReceiverProfile) { self.profile = profile }

    mutating func accept(_ device: Device, page: Int, usage: Int, value: Int,
                         event: Double, now: Double, link: ReceiverLink) -> Bool {
        guard link == .ready else { reset(); return false }
        guard page == profile.page, usage == profile.usage else { return false }
        guard (0...1).contains(value), event.isFinite, now.isFinite, event > 0,
              event >= lastTime, (0..<1).contains(now - event) else {
            filters.removeValue(forKey: device)
            return false
        }
        lastTime = event
        return filters[device, default: PressFilter(timing: profile.timing)].accept(pressed: value == 1, at: event)
    }

    mutating func reset() {
        filters.removeAll()
        lastTime = 0
    }
}
