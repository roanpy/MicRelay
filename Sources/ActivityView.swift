import AppKit

/// Snapshot of typed, in-memory events. No live application names, key values
/// or transcribed text enter this view. Newest first, including for VoiceOver.
@MainActor
final class ActivityView: NSScrollView {
    private final class Rows: NSView { override var isFlipped: Bool { true } }
    init(_ history: RecentActivity) {
        let count = max(1, history.entries.count)
        let height: CGFloat = 42
        let width: CGFloat = 408
        let rows = Rows(frame: NSRect(x: 0, y: 0, width: width, height: height * CGFloat(count)))
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: height * CGFloat(min(6, count))))
        drawsBackground = false
        hasVerticalScroller = count > 6
        autohidesScrollers = true
        verticalLineScroll = height
        documentView = rows
        setAccessibilityLabel(tr("最近操作，最新在前", "Recent activity, newest first"))
        let clock = DateFormatter()
        clock.dateFormat = "HH:mm:ss"
        func field(_ title: String, _ rect: NSRect, _ font: NSFont, _ color: NSColor) {
            let text = NSTextField(labelWithString: title)
            text.frame = rect
            text.font = font
            text.textColor = color
            text.toolTip = title
            text.lineBreakMode = .byTruncatingTail
            rows.addSubview(text)
        }
        if history.entries.isEmpty {
            field(tr("暂无操作", "No activity yet"), NSRect(x: 8, y: 12, width: 360, height: 20),
                  .systemFont(ofSize: 13), .secondaryLabelColor)
        }
        for (index, entry) in history.entries.reversed().enumerated() {
            let y = CGFloat(index) * height
            let time = clock.string(from: entry.date)
            field(time, NSRect(x: 6, y: y + 13, width: 69, height: 18),
                  .monospacedDigitSystemFont(ofSize: 12, weight: .regular), .secondaryLabelColor)
            field(entry.sourceTitle, NSRect(x: 79, y: y + 13, width: 55, height: 18),
                  .systemFont(ofSize: 12, weight: .semibold), .labelColor)
            let status = NSTextField(wrappingLabelWithString: entry.event.title)
            status.font = .systemFont(ofSize: 12)
            status.maximumNumberOfLines = 2
            status.toolTip = entry.event.title
            let size = status.cell!.cellSize(forBounds: NSRect(x: 0, y: 0, width: 248, height: height))
            let h = min(height - 2, ceil(size.height))
            status.frame = NSRect(x: 138, y: y + floor((height-h)/2), width: 248, height: h)
            rows.addSubview(status)
            if index > 0 {
                let line = NSBox(frame: NSRect(x: 6, y: y, width: width - 28, height: 1))
                line.boxType = .separator
                rows.addSubview(line)
            }
        }
    }
    required init?(coder: NSCoder) { nil }
}
