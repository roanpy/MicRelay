import AppKit

/// Only the 0.x beta line uses build-number tags. Earlier 1.x releases are
/// deliberately not upgrade candidates. Never open arbitrary URLs in a feed.
struct BetaUpdate {
    static let releases = URL(string: "https://github.com/roanpy/MicRelay/releases")!
    static let feed = URL(string: "https://api.github.com/repos/roanpy/MicRelay/releases?per_page=30")!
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
        guard let (release, next, number) = candidates.max(by: { $0.2 < $1.2 }) else { throw Failure.unavailable }
        guard number > build, next.compare(version, options: .numeric) != .orderedAscending else { return nil }
        let root = releases.appendingPathComponent("download").appendingPathComponent(release.tag_name)
        let dmg = root.appendingPathComponent("MicRelay-\(next)-beta-build\(number)-universal.dmg")
        let sum = dmg.appendingPathExtension("sha256")
        func asset(_ url: URL) -> Release.Asset? {
            release.assets.first { $0.name == url.lastPathComponent && $0.state == "uploaded" &&
                $0.browser_download_url == url.absoluteString }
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
        guard response.url == feed, (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.unavailable }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 2_000_000 else { throw Failure.unavailable }
            data.append(byte)
        }
        return try available(in: data, version: version, build: build)
    }
}

extension Preferences {
    @objc func checkUpdates() {
        guard attachedSheet == nil, !capturingShortcut,
              let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
              let raw = Bundle.main.infoDictionary?["CFBundleVersion"] as? String, let build = Int(raw) else { return }
        let alert = NSAlert()
        alert.messageText = tr("正在检查更新…", "Checking for updates…")
        alert.informativeText = "MicRelay \(version) Beta · Build \(build)\nGitHub · roanpy/MicRelay"
        alert.addButton(withTitle: tr("取消", "Cancel"))
        let lookup = Task { [weak self] in
            let result: Result<BetaUpdate?, Error>
            do { result = .success(try await BetaUpdate.check(version: version, build: build)) }
            catch { result = .failure(error) }
            guard let self, !Task.isCancelled, self.attachedSheet === alert.window else { return }
            self.endSheet(alert.window, returnCode: .OK)
            self.presentUpdate(result, build: build)
        }
        alert.beginSheetModal(for: self) { response in
            if response != .OK { lookup.cancel() }
        }
    }

    private func presentUpdate(_ result: Result<BetaUpdate?, Error>, build: Int) {
        let alert = NSAlert()
        var release = BetaUpdate.releases
        var download: URL?
        alert.addButton(withTitle: tr("关闭", "Close"))
        switch result {
        case .success(let update?):
            download = update.download
            release = update.page
            alert.messageText = "MicRelay \(update.version) Beta · Build \(update.build)"
            alert.informativeText = tr("当前 Build \(build)。用浏览器下载未公证的通用安装包。请按发布页校验 SHA-256，退出旧版并保留备份后再安装。",
                "Current build \(build). Download the unnotarized DMG in your browser. Verify SHA-256, quit the old copy and keep a backup before installing.")
            let fingerprint = NSTextField(wrappingLabelWithString: "SHA-256\n" + update.digest)
            fingerprint.font = .monospacedSystemFont(ofSize: 10, weight: .regular)
            fingerprint.textColor = .secondaryLabelColor
            fingerprint.frame = NSRect(x: 0, y: 0, width: 410, height: 32)
            fingerprint.isSelectable = true
            fingerprint.toolTip = update.checksum.lastPathComponent
            alert.accessoryView = fingerprint
            alert.addButton(withTitle: tr("下载安装包", "Download DMG"))
        case .success(nil):
            alert.messageText = tr("没有更新的测试版", "No newer beta found")
            alert.informativeText = "Build \(build)  ·  roanpy/MicRelay"
        case .failure(BetaUpdate.Failure.incomplete):
            alert.messageText = tr("发布文件不完整", "Release files incomplete")
            alert.informativeText = tr("安装包或校验信息不匹配。请稍后再试。", "Package or checksum information missing. Try again later.")
        case .failure:
            alert.messageText = tr("暂时无法检查更新", "Couldn’t check for updates")
            alert.informativeText = tr("检查网络，或到 GitHub 查看发布记录。", "Check your connection or visit GitHub Releases.")
        }
        alert.addButton(withTitle: tr("查看发布记录", "View releases"))
        alert.beginSheetModal(for: self) { response in
            if response == .alertSecondButtonReturn { NSWorkspace.shared.open(download ?? release) }
            if response == .alertThirdButtonReturn { NSWorkspace.shared.open(release) }
        }
    }
}
