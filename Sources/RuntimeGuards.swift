import AppKit

/// Only one process per user may acquire the receiver and install monitors.
/// The kernel releases the advisory lock on exit, including abnormal exits.
/// Never unlink a live lock file or rely on a persisted PID.
final class InstanceLease {
    private let descriptor: Int32
    init?(in directory: URL) {
        let path = directory.appendingPathComponent("instance.lock").path
        let fd = open(path, O_CREAT | O_RDWR | O_EXLOCK | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { return nil }
        descriptor = fd
    }
    deinit { close(descriptor) }

    @MainActor static func acquire() -> InstanceLease? {
        // Earlier builds have no lease. Do not compete with an older running copy.
        let started = NSRunningApplication.current.launchDate ?? .distantFuture
        guard let id = Bundle.main.bundleIdentifier,
              !NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: {
                  !$0.isTerminated && $0.processIdentifier != getpid() && ($0.launchDate ?? .distantPast) < started
              }), let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { return nil }
        let directory = root.appendingPathComponent(id, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
        } catch { return nil }
        return InstanceLease(in: directory)
    }
}

/// Sleeping the computer and switching login sessions can overlap.
struct Suspension {
    enum Reason { case system, session }
    private var reasons = Set<Reason>()
    @discardableResult
    mutating func pause(_ reason: Reason) -> Bool { reasons.insert(reason).inserted }
    mutating func resume(_ reason: Reason) -> Bool {
        // A duplicate wake must not postpone a recovery already scheduled.
        reasons.remove(reason) != nil && reasons.isEmpty
    }
}
