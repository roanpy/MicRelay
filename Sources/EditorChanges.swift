import Cocoa

/// Lives only from a possible Codex submission until cancellation or dispatch.
/// Observe the original editor on the main run loop. No value, selection,
/// transcript, URL or notification payload is read or persisted.
final class EditorChanges {
    private let observer: AXObserver
    private let source: CFRunLoopSource
    private(set) var revision: UInt64 = 0

    @MainActor init?(_ focus: Focus) {
        var created: AXObserver?
        guard AXObserverCreate(focus.pid, { _, _, _, context in
            guard let context else { return }
            let watch = Unmanaged<EditorChanges>.fromOpaque(context).takeUnretainedValue()
            watch.revision &+= 1
        }, &created) == .success, let created else { return nil }
        observer = created
        source = AXObserverGetRunLoopSource(created)
        guard AXObserverAddNotification(created, focus.editor, kAXValueChangedNotification as CFString,
                                        Unmanaged.passUnretained(self).toOpaque()) == .success else { return nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }

    deinit {
        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        CFRunLoopSourceInvalidate(source)
    }
}
