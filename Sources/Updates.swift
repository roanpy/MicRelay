import AppKit

/// Only the 0.x beta line uses build-number tags. Earlier 1.x releases are
/// deliberately not upgrade candidates. Never open arbitrary URLs in a feed.
struct BetaUpdate {
    static let releases = URL(string: "https://github.com/roanpy/MicRelay/releases")!
    static let feed = URL(string: "https://api.github.com/repos/roanpy/MicRelay/releases?per_page=30")!
    static var installed: (version: String, build: Int)? {
        guard let info = Bundle.main.infoDictionary,
              let version = info["CFBundleShortVersionString"] as? String,
              let raw = info["CFBundleVersion"] as? String, let build = Int(raw) else { return nil }
        return (version, build)
    }
    let version: String
    let build: Int
    let download: URL
    let page: URL
    let checksum: URL
    let digest: String

    private struct Release: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: String
            let state: String
            let digest: String?
        }
        let draft: Bool
        let prerelease: Bool
        let tag_name: String
        let assets: [Asset]
    }

    enum Failure: Error { case unavailable, incomplete }
    static func available(in data: Data, version: String, build: Int) throws -> Self? {
        guard version.hasPrefix("0."), build > 0 else { throw Failure.unavailable }
        let list = try JSONDecoder().decode([Release].self, from: data)
        let candidates = list.compactMap { release -> (Release, String, Int)? in
            guard !release.draft, release.prerelease,
                  let tag = release.tag_name.wholeMatch(of: #/v(0\.[0-9]{1,5}\.[0-9]{1,5})-beta\.([1-9][0-9]{0,8})/#),
                  let number = Int(tag.2) else { return nil }
            return (release, String(tag.1), number)
        }
        guard !candidates.isEmpty else { throw Failure.unavailable }
        let eligible = candidates.filter { $0.2 > build && $0.1.compare(version, options: .numeric) != .orderedAscending }
        guard let (release, next, number) = eligible.max(by: { $0.2 < $1.2 }) else { return nil }
        // Two tags claiming the same current build number cannot be ordered safely.
        guard eligible.filter({ $0.2 == number }).count == 1 else { throw Failure.incomplete }
        let root = releases.appendingPathComponent("download").appendingPathComponent(release.tag_name)
        let dmg = root.appendingPathComponent("MicRelay-\(next)-beta-build\(number)-universal.dmg")
        let sum = dmg.appendingPathExtension("sha256")
        func asset(_ url: URL) -> Release.Asset? {
            let matches = release.assets.filter { $0.name == url.lastPathComponent }
            guard matches.count == 1, let item = matches.first, item.state == "uploaded",
                  item.browser_download_url == url.absoluteString else { return nil }
            return item
        }
        guard asset(sum) != nil, let hash = asset(dmg)?.digest,
              hash.wholeMatch(of: #/sha256:[a-f0-9]{64}/#) != nil else { throw Failure.incomplete }
        return Self(version: next, build: number, download: dmg,
                    page: releases.appendingPathComponent("tag").appendingPathComponent(release.tag_name),
                    checksum: sum, digest: String(hash.dropFirst(7)))
    }

    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
    }

    static func check(version: String, build: Int) async throws -> Self? {
        try await UpdateThrottle.shared.allow()
        try Task.checkCancellation()
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 15
        let session = URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: feed)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("MicRelay-UpdateCheck", forHTTPHeaderField: "User-Agent")
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else { throw Failure.unavailable }
        try await UpdateThrottle.shared.validate(http)
        var data = Data()
        for try await byte in bytes {
            guard data.count < 2_000_000 else { throw Failure.unavailable }
            data.append(byte)
        }
        return try available(in: data, version: version, build: build)
    }
}

/// Short labels are kept separate from download policy and version checks.
@MainActor
enum UpdatePrompt {
    static let github = tr("GitHub 发布页", "GitHub Releases")
    static func result(_ result: Result<BetaUpdate?, Error>, build: Int) -> NSAlert {
        let alert = NSAlert()
        alert.icon = MicMark.appIcon
        switch result {
        case .success(let update?):
            alert.messageText = tr("可更新到 Beta \(update.build)", "Beta \(update.build) available")
            alert.informativeText = tr(
                "当前为 Beta \(build)。从 GitHub 下载后，自动校验并在访达中显示。\n\n安装包未经 Apple 公证，需手动安装。",
                "You have Beta \(build). MicRelay will verify the GitHub download and show it in Finder.\n\nNot notarized by Apple. Install manually.")
            alert.addButton(withTitle: tr("下载并校验", "Download & verify"))
            alert.addButton(withTitle: github)
            alert.addButton(withTitle: tr("稍后", "Later")).keyEquivalent = "\u{1b}"
            return alert
        case .success(nil):
            alert.messageText = tr("没有更新的测试版", "No newer beta found")
            alert.informativeText = "MicRelay Beta \(build)  ·  roanpy/MicRelay"
        case .failure(let limit as UpdateThrottle.Limited):
            let time = DateFormatter.localizedString(from: limit.retryAt, dateStyle: .short, timeStyle: .medium)
            alert.messageText = tr("GitHub 暂时限制了更新检查", "GitHub update checks are rate limited")
            alert.informativeText = tr(
                "请在本地时间 \(time) 后再试，也可以直接打开 GitHub 发布页。",
                "Try again after \(time) local time, or open GitHub Releases now.")
        case .failure(BetaUpdate.Failure.incomplete):
            alert.messageText = tr("发布文件不完整", "Release files incomplete")
            alert.informativeText = tr("安装包或校验信息缺失，请稍后再试。", "Package or checksum missing. Try again later.")
        case .failure:
            alert.messageText = tr("暂时无法检查更新", "Couldn’t check for updates")
            alert.informativeText = tr("检查网络，或到 GitHub 查看发布记录。", "Check your connection or visit GitHub Releases.")
        }
        alert.addButton(withTitle: tr("关闭", "Close"))
        alert.addButton(withTitle: github)
        return alert
    }

    static func failure(_ error: Error) -> NSAlert {
        let alert = NSAlert()
        alert.alertStyle = .warning
        switch error {
        case BetaUpdate.DownloadError.integrity:
            alert.messageText = tr("校验失败", "Verification failed")
            alert.informativeText = tr("安装包或校验文件与发布记录不符，未保存。请勿安装此版本。", "The package or checksum did not match the release. Nothing was saved. Do not install this build.")
        case BetaUpdate.DownloadError.write:
            alert.messageText = tr("无法保存安装包", "Can’t save the DMG")
            alert.informativeText = tr("检查下载文件夹权限和可用空间，或通过 GitHub 下载。", "Check Downloads access and free space, or use GitHub.")
        case BetaUpdate.DownloadError.tooLarge:
            alert.messageText = tr("文件超出大小限制", "File too large")
            alert.informativeText = tr("下载已停止，请到 GitHub 核对发布文件。", "Download stopped. Check the release on GitHub.")
        default:
            alert.messageText = tr("下载未完成", "Download interrupted")
            alert.informativeText = tr("检查网络后重试，或通过 GitHub 下载。", "Check your connection and retry, or use GitHub.")
        }
        alert.addButton(withTitle: tr("关闭", "Close"))
        alert.addButton(withTitle: github)
        return alert
    }
}

extension Preferences {
    @objc func checkUpdates() {
        guard attachedSheet == nil, !capturingShortcut, let (version, build) = BetaUpdate.installed else { return }
        cancelReminder()
        let alert = NSAlert()
        alert.icon = MicMark.appIcon
        alert.messageText = tr("正在检查更新…", "Checking for updates…")
        alert.informativeText = "MicRelay \(version) Beta \(build)\nGitHub · roanpy/MicRelay"
        alert.addButton(withTitle: tr("取消", "Cancel")).keyEquivalent = "\u{1b}"
        let lookup = Task { [weak self] in
            let result: Result<BetaUpdate?, Error>
            do { result = .success(try await BetaUpdate.check(version: version, build: build)) }
            catch { result = .failure(error) }
            guard let self, !Task.isCancelled, self.attachedSheet === alert.window else { return }
            self.endSheet(alert.window, returnCode: .OK)
            let prompt = UpdatePrompt.result(result, build: build)
            let update = try? result.get()
            let reminders = UpdateReminder(defaults: self.owner.defaults)
            prompt.accessoryView = ReminderOptions(reminder: reminders, available: update?.build)
            prompt.beginSheetModal(for: self) { [weak self] response in
                if case .success = result { reminders.checked(at: Date(), available: update?.build) }
                self?.displayUpdateNotice(current: build)
                if response == .alertSecondButtonReturn { NSWorkspace.shared.open(update?.page ?? BetaUpdate.releases) }
                if response == .alertFirstButtonReturn, let update { self?.downloadUpdate(update) }
            }
        }
        alert.beginSheetModal(for: self) { response in
            if response != .OK { lookup.cancel() }
        }
    }

    private func downloadUpdate(_ update: BetaUpdate) {
        guard let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first else {
            presentDownloadError(BetaUpdate.DownloadError.write, page: update.page)
            return
        }
        let alert = NSAlert()
        alert.icon = MicMark.appIcon
        alert.messageText = tr("正在下载 Beta \(update.build)…", "Downloading Beta \(update.build)…")
        alert.informativeText = tr("校验通过后，将在访达中显示安装包。", "Finder will show the DMG after verification.")
        let progress = NSProgressIndicator(frame: NSRect(x: 0, y: 0, width: 280, height: 16))
        progress.maxValue = 1
        progress.startAnimation(nil)
        alert.accessoryView = progress
        alert.addButton(withTitle: tr("取消", "Cancel")).keyEquivalent = "\u{1b}"
        let transfer = Task { [weak self] in
            let result: Result<URL, Error>
            do {
                result = .success(try await update.downloadVerified(to: folder) { fraction in
                    Task { @MainActor in
                        progress.isIndeterminate = false
                        progress.doubleValue = fraction
                    }
                })
            } catch { result = .failure(error) }
            guard let self, !Task.isCancelled, self.attachedSheet === alert.window else { return }
            self.endSheet(alert.window, returnCode: .OK)
            switch result {
            case .success(let file): NSWorkspace.shared.activateFileViewerSelecting([file])
            case .failure(let error): self.presentDownloadError(error, page: update.page)
            }
        }
        alert.beginSheetModal(for: self) { response in
            if response != .OK { transfer.cancel() }
        }
    }

    private func presentDownloadError(_ error: Error, page: URL) {
        UpdatePrompt.failure(error).beginSheetModal(for: self) { response in
            if response == .alertSecondButtonReturn { NSWorkspace.shared.open(page) }
        }
    }
}
