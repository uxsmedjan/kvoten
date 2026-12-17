import Foundation

/// Decides when to notify: once when a limit reaches the warning threshold, and once when it resets.
public struct Alerts: Codable, Equatable, Sendable {
    public enum Event: Equatable, Sendable {
        case warning(Limit)
        case reset(key: String)
    }

    private struct Announced: Codable, Equatable { var resetsAt: Date? }
    private var announced: [String: Announced] = [:]

    public init() {}

    public mutating func update(_ limits: [Limit], provider: Provider, now: Date) -> [Event] {
        var events = [Event]()
        let prefix = provider.rawValue + "/"
        for limit in limits {
            let key = prefix + limit.key
            if let previous = announced[key] {
                let due = previous.resetsAt.map { $0 <= now } ?? false
                let moved = previous.resetsAt.flatMap { old in limit.resetsAt.map { $0.timeIntervalSince(old) > 3600 } } ?? false
                // A small dip below the threshold isn't a reset.
                let dropped = limit.usedPercent < Limit.warningThreshold / 2
                if limit.isWarning {
                    if moved { announced[key] = nil }
                } else if due || moved || dropped {
                    announced[key] = nil
                    events.append(.reset(key: limit.key))
                }
            }
            if limit.isWarning && announced[key] == nil {
                announced[key] = Announced(resetsAt: limit.resetsAt)
                events.append(.warning(limit))
            }
        }
        return events
    }
}
