import Foundation

/// Shared by manual and weekly feed checks for this process only.
/// No timer, persisted account state, automatic retry or restriction on browser links.
actor UpdateThrottle {
    static let shared = UpdateThrottle()
    struct Limited: Error {
        let retryAt: Date
    }
    private var deadline: Date?

    func allow(at now: Date = Date()) throws {
        if let deadline, deadline > now { throw Limited(retryAt: deadline) }
        deadline = nil
    }

    func validate(_ response: HTTPURLResponse, at now: Date = Date()) throws {
        guard response.url == BetaUpdate.feed else { throw BetaUpdate.Failure.unavailable }
        if response.statusCode == 200 { return }
        guard [403, 429].contains(response.statusCode) else { throw BetaUpdate.Failure.unavailable }

        // GitHub reports primary quota resets in epoch seconds and secondary
        // limits in seconds from now. A generic 403 is not evidence of throttling.
        func number(_ header: String) -> Int? {
            guard let raw = response.value(forHTTPHeaderField: header),
                  let value = Int(raw), value >= 0 else { return nil }
            return value
        }
        let exhausted = number("X-RateLimit-Remaining") == 0
        let delay = number("Retry-After")
        guard response.statusCode == 429 || exhausted || delay != nil else {
            throw BetaUpdate.Failure.unavailable
        }
        var candidates: [Date] = []
        if let delay, (1...86400).contains(delay) {
            candidates.append(now.addingTimeInterval(Double(delay)))
        }
        if exhausted, let epoch = number("X-RateLimit-Reset") {
            let reset = Date(timeIntervalSince1970: Double(epoch))
            if reset > now && reset.timeIntervalSince(now) <= 86400 { candidates.append(reset) }
        }
        let next = candidates.max() ?? now.addingTimeInterval(60)
        let until = max(deadline ?? next, next)
        deadline = until
        throw Limited(retryAt: until)
    }
}
