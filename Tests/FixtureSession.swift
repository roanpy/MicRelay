import Cocoa

/// Test-only preflight. A locked console may still report AX trust while
/// hiding every child window. Unknown lock state falls through to real checks.
func requireFixtureSession(onLock: () -> Void = {}) {
    if let session = CGSessionCopyCurrentDictionary() as NSDictionary?,
       session["CGSSessionScreenIsLocked"] as? Bool == true {
        print("Screen locked. Unlock the Mac and rerun the entire AX suite. No pass recorded.")
        onLock()
        exit(2)
    }
}

// The nonactivating child is nearly invisible. Keep it responsive to AX
// requests while the test is running, including on battery power.
func runFixture(_ app: NSApplication) {
    let process = ProcessInfo.processInfo
    let activity = process.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
                                         reason: "MicRelay isolated accessibility test")
    defer { process.endActivity(activity) }
    app.run()
}
