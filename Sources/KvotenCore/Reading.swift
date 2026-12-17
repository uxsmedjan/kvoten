import Foundation

/// One plan limit, such as a five-hour session or a weekly quota.
public struct Limit: Equatable, Sendable {
    public enum Period: Equatable, Sendable {
        case session, daily, weekly, monthly
        case minutes(Int)
        case unknown

        public init(minutes: Int?) {
            switch minutes {
            case 300: self = .session
            case 1440: self = .daily
            case 10080: self = .weekly
            case let n? where (40320...44640).contains(n): self = .monthly
            case let n? where n > 0: self = .minutes(n)
            default: self = .unknown
            }
        }

        var key: String {
            switch self {
            case .session: "session"
            case .daily: "daily"
            case .weekly: "weekly"
            case .monthly: "monthly"
            case .minutes(let n): "\(n)m"
            case .unknown: "plan"
            }
        }
    }

    public static let warningThreshold = 80.0

    public let period: Period
    /// Set when the limit covers only some models.
    public let group: String?
    public let usedPercent: Double
    public let resetsAt: Date?

    public init(period: Period, group: String? = nil, usedPercent: Double, resetsAt: Date?) {
        self.period = period
        self.group = group
        self.usedPercent = min(max(usedPercent, 0), 100)
        self.resetsAt = resetsAt
    }

    public var isWarning: Bool { usedPercent >= Self.warningThreshold }
    public var isExhausted: Bool { usedPercent >= 100 }
    /// Stable identity within one provider.
    public var key: String { [group, period.key].compactMap { $0 }.joined(separator: "/") }
}

/// Local token use over a period, for tools that expose no plan limit.
public struct Usage: Equatable, Sendable {
    /// Number of calendar days, counting today.
    public let days: Int
    public let tokens: Int
    /// Cost recorded by the tool itself, in US dollars.
    public let cost: Double

    public init(days: Int, tokens: Int, cost: Double) {
        self.days = days
        self.tokens = tokens
        self.cost = cost
    }
}

public enum Reading: Equatable, Sendable {
    case limits([Limit])
    case usage([Usage])

    public var limits: [Limit] {
        if case .limits(let limits) = self { limits } else { [] }
    }
}

public enum ReadError: Error, Equatable, Sendable {
    case notInstalled, signedOut, apiKey, noLimits, outdated, failed
}
