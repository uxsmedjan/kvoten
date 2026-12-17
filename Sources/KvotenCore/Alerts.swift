import Foundation

/// Decides when to notify: once each time a limit that was in use resets.
public struct Alerts: Codable, Equatable, Sendable {
    private struct Seen: Codable, Equatable {
        var usedPercent: Double
        var resetsAt: Date?
    }
    private var seen: [String: Seen] = [:]

    public init() {}

    /// Returns the limits that have reset since the previous reading.
    public mutating func update(_ limits: [Limit], provider: Provider, now: Date) -> [Limit] {
        limits.filter { limit in
            let key = provider.rawValue + "/" + limit.key
            let previous = seen.updateValue(Seen(usedPercent: limit.usedPercent, resetsAt: limit.resetsAt), forKey: key)
            // Nothing to announce when the limit was unused.
            guard let previous, previous.usedPercent >= 1 else { return false }
            if let old = previous.resetsAt {
                let moved = limit.resetsAt.map { $0.timeIntervalSince(old) > 3600 }
                // A tool can report the old window for a while after it is due.
                if old <= now, moved ?? true { return true }
                if moved == true, limit.usedPercent < previous.usedPercent { return true }
            }
            // Catches a reset without a new date. A small dip isn't a reset.
            return limit.usedPercent < previous.usedPercent / 2 && previous.usedPercent - limit.usedPercent >= 10
        }
    }
}
