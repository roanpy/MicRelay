import AppKit
import ServiceManagement

/// One render pass shares each permission lookup. Never use for authorization.
@MainActor
final class DisplayAccess {
    private let readAX: () -> Bool
    private let readInput: () -> Bool
    lazy var accessibility = readAX()
    lazy var input = readInput()
    lazy var loginStatus = SMAppService.mainApp.status
    init(ax: @escaping () -> Bool = { AXIsProcessTrusted() },
         hid: @escaping @MainActor () -> Bool = { USBReceiver.hasPermission }) {
        readAX = ax
        readInput = hid
    }
}

/// Settings can be laid out repeatedly for one interaction. Only display
/// labels reuse a result. A new visit or return from System Settings expires it.
@MainActor
struct DeviceLabels {
    private var last: (time: TimeInterval, value: DisplayAccess)?
    mutating func read(now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> DisplayAccess {
        if let last, now >= last.time, now - last.time < 1 { return last.value }
        let value = DisplayAccess()
        last = (now, value)
        return value
    }
    mutating func invalidate() { last = nil }
}
