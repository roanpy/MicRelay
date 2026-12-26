"""Read-only Windows x64 HID inventory for MicRelay. No hooks or input events."""
import ctypes as c
import sys
from collections import Counter

UINT = c.c_uint32
HID = 2
RIDI_DEVICEINFO = 0x2000000B
ERROR = 0xFFFFFFFF
SUPPORTED = {0x4011: "DJI Mic Mini 2", 0x4008: "DJI 4008 (experimental)"}


class Device(c.Structure):
    _fields_ = [("handle", c.c_void_p), ("kind", UINT)]


class DeviceInfo(c.Structure):
    # RID_DEVICE_INFO's union occupies 24 bytes. Read only its HID member.
    _fields_ = [("size", UINT), ("kind", UINT), ("vendor", UINT),
                ("product", UINT), ("version", UINT), ("page", c.c_uint16),
                ("usage", c.c_uint16), ("padding", UINT * 2)]


def inventory(list_devices, get_info):
    count = UINT()
    stride = c.sizeof(Device)
    if list_devices(None, c.pointer(count), stride) == ERROR:
        raise OSError("Cannot count devices.")
    matched = Counter()
    if not count.value:
        return matched
    entries = (Device * count.value)()
    n = list_devices(entries, c.pointer(count), stride)
    if n > len(entries):
        raise OSError("Device list changed or unavailable. Run again.")
    for device in entries[:n]:
        if device.kind != HID:
            continue
        info = DeviceInfo(c.sizeof(DeviceInfo))
        size = UINT(info.size)
        read = get_info(device.handle, RIDI_DEVICEINFO, c.pointer(info), c.pointer(size))
        if read != c.sizeof(DeviceInfo) or info.kind != HID:
            raise OSError("Incomplete HID inventory. Reconnect and run again.")
        if (info.vendor, info.page, info.usage) == (0x2CA3, 0x0C, 1) and info.product in SUPPORTED:
            matched[info.product] += 1
    return matched


def windows_inventory():
    api = c.WinDLL("user32")
    devices = api.GetRawInputDeviceList
    devices.argtypes = (c.POINTER(Device), c.POINTER(UINT), UINT)
    devices.restype = UINT
    info = api.GetRawInputDeviceInfoW
    info.argtypes = (c.c_void_p, UINT, c.POINTER(DeviceInfo), c.POINTER(UINT))
    info.restype = UINT
    return inventory(devices, info)


def self_test():
    # Exercise the boundary with synthetic records on either host.
    records = [(0x2CA3, 0x4011, 12, 1), (0x2CA3, 0x4008, 12, 1),
               (0x2CA3, 0x4011, 12, 1), (0x2CA3, 0x4011, 1, 1),
               (0x2CA3, 0x4011, 12, 2), (1, 0x4011, 12, 1), (0x2CA3, 0, 12, 1)]

    def devices(entries, count, stride):
        if not entries:
            count[0] = len(records) + 1
            return 0
        for i in range(len(records)):
            entries[i] = Device(i + 1, HID)
        entries[-1] = Device(999, 1)  # keyboard, must be skipped
        return len(entries)

    def info(handle, command, ptr, size):
        if command != RIDI_DEVICEINFO or size[0] != 32 or ptr[0].size != 32:
            raise AssertionError("Wrong HID query")
        raw = ptr.contents
        raw.kind = HID
        raw.vendor, raw.product, raw.page, raw.usage = records[handle - 1]
        return 32

    if c.sizeof(Device) != 16 or DeviceInfo.page.offset != 20:
        raise AssertionError("Expected the 64-bit Windows layout")
    if inventory(devices, info) != {0x4011: 2, 0x4008: 1}:
        raise AssertionError("Unexpected matches")
    if inventory(lambda *_: 0, info):
        raise AssertionError("Expected no matches")
    for listing, lookup in [(devices, lambda *_: ERROR), (devices, lambda *_: 8),
                            (lambda *_: ERROR, info), (lambda *a: ERROR if a[0] else devices(*a), info)]:
        try:
            inventory(listing, lookup)
        except OSError:
            continue
        raise AssertionError("Incomplete inventories must fail")
    print("Synthetic HID checks passed. Windows hardware was not accessed.")


def main():
    if sys.argv[1:] == ["--self-test"]:
        self_test()
        return 0
    if sys.argv[1:] or sys.platform != "win32" or c.sizeof(c.c_void_p) != 8:
        print("Use 64-bit Python on Windows or pass --self-test for simulated checks.", file=sys.stderr)
        return 2
    try:
        counts = windows_inventory()
    except OSError as error:
        print(error, file=sys.stderr)
        return 1
    for product, title in SUPPORTED.items():
        print(f"{title}: {counts[product]} matching HID collection(s)")
    print("Inventory only. Button events and volume suppression have not been verified.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
