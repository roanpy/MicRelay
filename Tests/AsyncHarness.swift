import Foundation

/// Keep the synchronous AppKit fixture on the main thread while allowing
/// cooperative focus waits to resume. Never linked into the shipping app.
@MainActor
func runIsolated<T>(_ operation: @escaping @MainActor () async -> T) -> T {
    var result: T?
    let task = Task { @MainActor in result = await operation() }
    let deadline = ProcessInfo.processInfo.systemUptime + 5
    while result == nil && ProcessInfo.processInfo.systemUptime < deadline {
        RunLoop.current.run(until: Date().addingTimeInterval(0.005))
    }
    guard let result else {
        task.cancel()
        fatalError("Timed out waiting for an isolated operation")
    }
    return result
}
