// Adapted from MicFlow 75ca29a, see ThirdParty/MicFlow-LICENSE.
import Foundation
import IOKit
import IOKit.hid

@MainActor
final class USBReceiver {
    private var buttons = ReceiverButtons<ObjectIdentifier>(profile: .mini)
    private var openedAt: UInt64 = 0
    private static let secondsPerTick: Double = {
        var info = mach_timebase_info_data_t()
        guard mach_timebase_info(&info) == KERN_SUCCESS, info.denom != 0 else { return .nan }
        return Double(info.numer) / Double(info.denom) / 1_000_000_000
    }()

    private(set) var retryableFailure = false
    var connectionChanged: ((ReceiverLink) -> Void)?
    private var manager: IOHIDManager?
    // Retain only the in-memory device that delivered the accepted press.
    // Never persist a USB identifier or substitute another matching receiver.
    private var pressedDevice: IOHIDDevice?
    var originalDeviceConnected: Bool {
        guard let pressedDevice, let manager, let devices = IOHIDManagerCopyDevices(manager),
              CFSetGetCount(devices) == 1 else { return false }
        return CFSetContainsValue(devices, Unmanaged.passUnretained(pressedDevice).toOpaque())
    }
    var link: ReceiverLink {
        guard let manager, let devices = IOHIDManagerCopyDevices(manager) else { return .waiting }
        return ReceiverLink(count: CFSetGetCount(devices))
    }
    var connected: Bool { link == .ready }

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

    func start(profile: ReceiverProfile) -> Bool {
        retryableFailure = false
        guard manager == nil, ReceiverProfile.supported.contains(profile) else { return false }
        buttons = ReceiverButtons(profile: profile)
        guard Self.hasPermission else {
            update(tr("监听接收器需要「输入监控」权限", "Allow Input Monitoring"))
            return false
        }
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
        IOHIDManagerSetDeviceMatching(manager, [
            kIOHIDVendorIDKey: profile.vendor, kIOHIDProductIDKey: profile.product,
            kIOHIDTransportKey: "USB",
            kIOHIDPrimaryUsagePageKey: profile.page, kIOHIDPrimaryUsageKey: profile.collection
        ] as CFDictionary)
        IOHIDManagerSetInputValueMatchingMultiple(manager, [
            [kIOHIDElementUsagePageKey: profile.page, kIOHIDElementUsageKey: profile.usage],
        ] as CFArray)
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterInputValueCallback(manager, { context, result, _, value in
            guard let context, result == kIOReturnSuccess else { return }
            let monitor = Unmanaged<USBReceiver>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.handle(value) }
        }, context)
        let changed: IOHIDDeviceCallback = { context, _, _, _ in
            guard let context else { return }
            let monitor = Unmanaged<USBReceiver>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated {
                guard monitor.manager != nil else { return }
                monitor.pressedDevice = nil
                monitor.buttons.reset()
                let link = monitor.link
                monitor.connectionChanged?(link)
                monitor.update(link.message)
            }
        }
        IOHIDManagerRegisterDeviceMatchingCallback(manager, changed, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, changed, context)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let result = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeSeizeDevice))
        guard result == kIOReturnSuccess else {
            retryableFailure = Self.hasPermission && result != kIOReturnNotPermitted && result != kIOReturnNotPrivileged
            IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            IOHIDManagerClose(manager, 0)
            update(tr("打开接收器失败（\(String(UInt32(bitPattern: result), radix: 16))）", "Receiver unavailable (\(String(UInt32(bitPattern: result), radix: 16)))"))
            return false
        }
        openedAt = mach_absolute_time()
        self.manager = manager
        update(link.message)
        return true
    }

    func stop() {
        guard let manager else { return }
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerClose(manager, 0)
        self.manager = nil
        pressedDevice = nil
        buttons.reset()
    }

    private func handle(_ value: IOHIDValue) {
        let element = IOHIDValueGetElement(value)
        let device = IOHIDElementGetDevice(element)
        let stamp = IOHIDValueGetTimeStamp(value)
        guard let manager, stamp >= openedAt, let devices = IOHIDManagerCopyDevices(manager),
              CFSetContainsValue(devices, Unmanaged.passUnretained(device).toOpaque()) else { return }
        let accepted = buttons.accept(ObjectIdentifier(device),
            page: Int(IOHIDElementGetUsagePage(element)), usage: Int(IOHIDElementGetUsage(element)),
            value: IOHIDValueGetIntegerValue(value), event: Double(stamp) * Self.secondsPerTick,
            now: Double(mach_absolute_time()) * Self.secondsPerTick, link: ReceiverLink(count: CFSetGetCount(devices)))
        guard accepted else { return }
        if let previous = pressedDevice, previous !== device {
            pressedDevice = nil
            buttons.reset()
            update(tr("接收器已更换，请重新开始", "Receiver changed · Start again"))
            return
        }
        pressedDevice = device
        press()
    }
}
