import Foundation
import CryptoKit
import CoreServices

/// The API URL is never redirected. Only the two prevalidated asset URLs
/// may redirect to the GitHub Releases CDN. Never keep or log signed URLs.
private final class AssetRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(request.url.map(BetaUpdate.isAssetHost) == true ? request : nil)
    }
}

extension BetaUpdate {
    enum DownloadError: Error { case integrity, tooLarge, write }
    static let maximumBytes = 32 * 1024 * 1024
    static func isAssetHost(_ url: URL) -> Bool {
        url.scheme == "https" && url.host == "release-assets.githubusercontent.com" &&
            url.user == nil && url.password == nil && url.port == nil
    }

    private func fetch(_ url: URL, limit: Int, session: URLSession,
                       progress: @Sendable (Double) -> Void) async throws -> Data {
        var request = URLRequest(url: url)
        request.setValue("MicRelay-Download", forHTTPHeaderField: "User-Agent")
        let (bytes, response) = try await session.bytes(for: request)
        guard let final = response.url, final == url || Self.isAssetHost(final),
              (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.unavailable }
        let expected = response.expectedContentLength
        guard expected <= limit else { throw DownloadError.tooLarge }
        var data = Data()
        if expected > 0 { data.reserveCapacity(Int(expected)) }
        for try await byte in bytes {
            guard data.count < limit else { throw DownloadError.tooLarge }
            data.append(byte)
            if data.count.isMultiple(of: 65536) {
                try Task.checkCancellation()
                if expected > 0 { progress(min(0.99, Double(data.count) / Double(expected))) }
            }
        }
        return data
    }

    func verifyChecksum(_ bytes: Data) throws {
        let expected = digest + "  " + download.lastPathComponent
        guard let text = String(data: bytes, encoding: .utf8),
              [expected, expected + "\n", expected + "\r\n"].contains(text) else { throw DownloadError.integrity }
    }

    /// No unverified package on disk. Publish with an exclusive rename so
    /// an existing download (including a symlink) can never be replaced.
    func saveVerified(_ data: Data, to directory: URL) throws -> URL {
        guard !data.isEmpty, data.count <= Self.maximumBytes,
              SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == digest
        else { throw DownloadError.integrity }
        try Task.checkCancellation()
        let staging = directory.appendingPathComponent(".micrelay-" + UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: false,
                                                    attributes: [.posixPermissions: 0o700])
            defer { try? FileManager.default.removeItem(at: staging) }
            let temp = staging.appendingPathComponent(download.lastPathComponent)
            try data.write(to: temp, options: .withoutOverwriting)
            let quarantine: [String: Any] = [
                kLSQuarantineTypeKey as String: kLSQuarantineTypeWebDownload,
                kLSQuarantineOriginURLKey as String: page,
                kLSQuarantineDataURLKey as String: download
            ]
            try (temp as NSURL).setResourceValue(quarantine, forKey: .quarantinePropertiesKey)
            guard try temp.resourceValues(forKeys: [.quarantinePropertiesKey]).quarantineProperties != nil
            else { throw DownloadError.write }
            for copy in 1...99 {
                try Task.checkCancellation()
                let suffix = copy == 1 ? "" : " (\(copy))"
                let name = download.deletingPathExtension().lastPathComponent + suffix + ".dmg"
                let target = directory.appendingPathComponent(name)
                if renamex_np(temp.path, target.path, UInt32(RENAME_EXCL)) == 0 { return target }
                guard errno == EEXIST else { throw DownloadError.write }
            }
            throw DownloadError.write
        } catch is CancellationError { throw CancellationError() }
        catch { throw DownloadError.write }
    }

    func downloadVerified(to directory: URL, progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 120
        let session = URLSession(configuration: config, delegate: AssetRedirect(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        try Task.checkCancellation()
        try verifyChecksum(await fetch(checksum, limit: 1024, session: session, progress: { _ in }))
        try Task.checkCancellation()
        let bytes = try await fetch(download, limit: Self.maximumBytes, session: session, progress: progress)
        return try saveVerified(bytes, to: directory)
    }
}
