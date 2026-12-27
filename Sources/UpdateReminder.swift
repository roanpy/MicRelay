import AppKit

/// No timer, background service, cached URLs or automatic downloads.
/// A saved build number is only a hint. Manual checks always use a fresh feed.
struct UpdateReminder {
    let defaults: UserDefaults
    static let week: TimeInterval = 7 * 86400

    static let failureDelay: TimeInterval = 3600

    var enabled: Bool {
        get { defaults.bool(forKey: "weeklyCheck") }
        nonmutating set {
            defaults.set(newValue, forKey: "weeklyCheck")
            if !newValue {
                for key in ["checkedAt", "attemptedAt", "availableBuild", "skippedBuild"] {
                    defaults.removeObject(forKey: key)
                }
            }
        }
    }

    func due(at now: Date) -> Bool {
        guard enabled else { return false }
        if let attempt = defaults.object(forKey: "attemptedAt") as? Date,
           (0..<Self.failureDelay).contains(now.timeIntervalSince(attempt)) { return false }
        guard let last = defaults.object(forKey: "checkedAt") as? Date else { return true }
        let delta = now.timeIntervalSince(last)
        return delta < 0 || delta >= Self.week
    }

    func attempted(at now: Date) {
        if enabled { defaults.set(now, forKey: "attemptedAt") }
    }

    func checked(at now: Date, available: Int?) {
        guard enabled else { return }
        defaults.removeObject(forKey: "attemptedAt")
        defaults.set(now, forKey: "checkedAt")
        defaults.set(available, forKey: "availableBuild")
    }

    var skipped: Int {
        get { defaults.integer(forKey: "skippedBuild") }
        nonmutating set { if enabled { defaults.set(newValue, forKey: "skippedBuild") } }
    }

    func notice(current: Int) -> Int? {
        let build = defaults.integer(forKey: "availableBuild")
        return enabled && current > 0 && build > current && build <= 999999999 && build != skipped ? build : nil
    }
}

@MainActor
final class ReminderOptions: NSView {
    let weekly = NSButton(checkboxWithTitle: tr("打开设置时每周检查 GitHub 更新", "Check GitHub weekly when Settings opens"), target: nil, action: nil)
    let skip = NSButton(checkboxWithTitle: tr("跳过此版本的提醒", "Skip reminders for this version"), target: nil, action: nil)
    private let reminder: UpdateReminder
    private let available: Int?

    init(reminder: UpdateReminder, available: Int?) {
        self.reminder = reminder
        self.available = available
        super.init(frame: NSRect(x: 0, y: 0, width: 310, height: available == nil ? 24 : 50))
        weekly.state = reminder.enabled ? .on : .off
        skip.state = available == reminder.skipped ? .on : .off
        skip.isEnabled = reminder.enabled
        for (i, button) in [weekly, skip].enumerated() where i == 0 || available != nil {
            button.frame = NSRect(x: 6, y: bounds.height - 24 - CGFloat(i * 26), width: bounds.width - 12, height: 24)
            button.font = .systemFont(ofSize: 12)
            button.target = self
            button.action = #selector(change)
            addSubview(button)
        }
    }
    required init?(coder: NSCoder) { nil }

    @objc private func change() {
        reminder.enabled = weekly.state == .on
        skip.isEnabled = reminder.enabled
        if !reminder.enabled { skip.state = .off; return }
        if let available { reminder.skipped = skip.state == .on ? available : 0 }
    }
}

extension Preferences {
    private var reminder: UpdateReminder { UpdateReminder(defaults: owner.defaults) }

    func displayUpdateNotice(current: Int) {
        let build = reminder.notice(current: current)
        let button = sidebar.updates
        let label = build.map { tr("新版 Beta ", "New Beta ") + String($0) } ?? tr("检查更新", "Check for updates")
        button.title = "  " + label
        if button.intrinsicContentSize.width > button.frame.width {
            button.title = "  " + tr("有新版本", "Update available")
        }
        button.setAccessibilityLabel(label)
        button.toolTip = tr("检查 GitHub 更新与提醒设置", "Check GitHub and manage reminders")
        button.contentTintColor = build == nil ? .secondaryLabelColor : SettingsGrid.accent
    }

    func checkWhenOpened() {
        guard let release = BetaUpdate.installed else { return }
        displayUpdateNotice(current: release.build)
        guard reminder.due(at: Date()), isKeyWindow, attachedSheet == nil,
              !capturingShortcut, reminderTask == nil else { return }
        reminderTask = Task { [weak self] in
            defer { if !Task.isCancelled { self?.reminderTask = nil } }
            guard !Task.isCancelled, let schedule = self?.reminder, schedule.enabled else { return }
            schedule.attempted(at: Date())
            do {
                let next = try await BetaUpdate.check(version: release.version, build: release.build)
                guard !Task.isCancelled, let self, self.isKeyWindow else { return }
                self.reminder.checked(at: Date(), available: next?.build)
                self.displayUpdateNotice(current: release.build)
            } catch {
                // Keep the last notice on transient failures. Bound automatic attempts.
                return
            }
        }
    }

    func cancelReminder() {
        reminderTask?.cancel()
        reminderTask = nil
    }
}
