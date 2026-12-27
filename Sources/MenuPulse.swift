import AppKit

/// Fixed-width template frames. The animation reflects confirmed dictation,
/// not audio levels. No work is scheduled while idle or with Reduce Motion.
@MainActor
final class MenuPulse {
    static let frames: [NSImage] = (0..<12).map { index in
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
            MicMark.drawMenuMic(in: NSRect(x: 0, y: 1, width: 12, height: 16))
            NSColor.black.setFill()
            for i in 0..<3 {
                let phase = CGFloat(index) * .pi / 6 + CGFloat(i) * 1.6
                let h = (i == 1 ? CGFloat(9) : 5.5) + 2.5 * sin(phase)
                NSBezierPath(roundedRect: NSRect(x: 13 + CGFloat(i) * 3, y: 9 - h/2,
                             width: 2, height: h), xRadius: 1, yRadius: 1).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = tr("正在听写", "Dictating")
        return image
    }

    private var timer: Timer?
    private(set) var recording = false
    private(set) var index = 0
    var animating: Bool { timer != nil }

    func render(_ button: NSButton, recording active: Bool,
                reduced: Bool = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion) {
        if !active || reduced {
            timer?.invalidate()
            timer = nil
            index = 0
        }
        if !active {
            if recording { button.image = MicMark.menuIcon }
            recording = false
            return
        }
        recording = true
        button.image = Self.frames[index]
        guard !reduced, timer == nil else { return }
        let clock = Timer(timeInterval: 0.125, repeats: true) { [weak self, weak button] timer in
            MainActor.assumeIsolated {
                guard let self, let button, self.recording, self.timer === timer else {
                    timer.invalidate()
                    return
                }
                self.index = (self.index + 1) % Self.frames.count
                button.image = Self.frames[self.index]
            }
        }
        clock.tolerance = 0.025
        timer = clock
        RunLoop.main.add(clock, forMode: .common)
    }
}
