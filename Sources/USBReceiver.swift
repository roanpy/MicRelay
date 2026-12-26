// Adapted from MicFlow 75ca29a, see ThirdParty/MicFlow-LICENSE.
import Foundation
import IOKit
import IOKit.hid

@MainActor
final class USBReceiver {
    nonisolated static let vendorID = 0x2ca3
    var productID = 0x4011

    private var manager: IOHIDManager?
    var connected: Bool {
        guard let manager, let devices = IOHIDManagerCopyDevices(manager) else { return false }
        return CFSetGetCount(devices) > 0
    }

    private var filters = [ObjectIdentifier: PressFilter]()
    private let update: (String) -> Void
    private let press: () -> Void

    init(update: @escaping (String) -> Void, press: @escaping () -> Void) {
        self.update = update
        self.press = press
    }

    static var hasPermission: Bool {
        IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    }

    static func requestPermission() {
        _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
    }

    func start() -> Bool {
        guard Self.hasPermission else {
            update(tr("监听接收器需要「输入监控」权限", "Allow Input Monitoring"))
            return false
        }
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
        IOHIDManagerSetDeviceMatching(manager, [
            kIOHIDVendorIDKey: Self.vendorID, kIOHIDProductIDKey: productID,
            kIOHIDTransportKey: "USB",
            kIOHIDPrimaryUsagePageKey: 0x0c, kIOHIDPrimaryUsageKey: 1
        ] as CFDictionary)
        IOHIDManagerSetInputValueMatchingMultiple(manager, [
            [kIOHIDElementUsagePageKey: 0x0c, kIOHIDElementUsageKey: 0xe9],
        ] as CFArray)
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterInputValueCallback(manager, { context, result, _, value in
            guard let context, result == kIOReturnSuccess else { return }
            let monitor = Unmanaged<USBReceiver>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.handle(value) }
        }, context)
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, result, _, _ in
            guard let context, result == kIOReturnSuccess else { return }
            let monitor = Unmanaged<USBReceiver>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.update(tr("USB 接收器已连接，正在监听配对键", "USB receiver connected · Ready")) }
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { context, _, _, _ in
            guard let context else { return }
            let monitor = Unmanaged<USBReceiver>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated {
                monitor.filters.removeAll()
                monitor.update(tr("等待 DJI USB 接收器", "Waiting for DJI USB receiver"))
            }
        }, context)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let result = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeSeizeDevice))
        guard result == kIOReturnSuccess else {
            IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            update(tr("打开接收器失败（\(String(UInt32(bitPattern: result), radix: 16))）", "Receiver unavailable (\(String(UInt32(bitPattern: result), radix: 16)))"))
            return false
        }
        self.manager = manager
        update(tr("等待 DJI USB 接收器", "Waiting for DJI USB receiver"))
        return true
    }

    func stop() {
        guard let manager else { return }
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerClose(manager, 0)
        self.manager = nil
        filters.removeAll()
    }

    private func handle(_ value: IOHIDValue) {
        let element = IOHIDValueGetElement(value)
        guard manager != nil, IOHIDElementGetUsagePage(element) == 0x0c,
              IOHIDElementGetUsage(element) == 0xe9 else { return }
        let device = IOHIDElementGetDevice(element)
        let id = ObjectIdentifier(device)
        if filters[id, default: PressFilter()].accept(pressed: IOHIDValueGetIntegerValue(value) != 0,
                                                     at: ProcessInfo.processInfo.systemUptime) { press() }
    }
}
