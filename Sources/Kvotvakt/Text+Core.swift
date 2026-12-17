import Foundation
import KvotvaktCore

extension Limit {
    var periodName: String {
        switch period {
        case .session: String(localized: "Session")
        case .daily: String(localized: "Daily")
        case .weekly: String(localized: "Weekly")
        case .monthly: String(localized: "Monthly")
        case .minutes(let n): Duration.seconds(n * 60).formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow))
        case .unknown: String(localized: "Plan")
        }
    }

    var title: String { [group, periodName].compactMap { $0 }.joined(separator: " · ") }
    var percentText: String { (usedPercent / 100).formatted(.percent.precision(.fractionLength(0))) }

    func countdown(from now: Date) -> String {
        guard let resetsAt else { return "–" }
        let seconds = resetsAt.timeIntervalSince(now)
        if seconds <= 0 { return String(localized: "Now") }
        let minutes = (seconds / 60).rounded(.up)
        let units: Set<Duration.UnitsFormatStyle.Unit> = minutes >= 1440 ? [.days, .hours] : [.hours, .minutes]
        return Duration.seconds(minutes * 60).formatted(.units(allowed: units, width: .narrow))
    }
}

extension Usage {
    var title: String { days == 1 ? String(localized: "Today") : String(localized: "\(days) days") }
    var tokenText: String { tokens.formatted(.number.notation(.compactName).precision(.significantDigits(1...3))) }
    var costText: String { cost.formatted(.currency(code: "USD").presentation(.narrow)) }
}

extension Provider {
    var symbol: String {
        switch self {
        case .claude: "asterisk"
        case .codex: "terminal"
        case .antigravity: "paperplane"
        case .opencode: "chevron.left.forwardslash.chevron.right"
        }
    }

    func explanation(_ error: ReadError) -> String {
        switch error {
        case .notInstalled: String(localized: "Not installed.")
        case .signedOut: String(localized: "Signed out. Run this in Terminal:")
        case .apiKey: String(localized: "API keys have no plan limits. Sign in with ChatGPT:")
        case .noLimits: String(localized: "No plan limits reported. If you're signed out, run:")
        case .outdated: String(localized: "Update Antigravity CLI to 1.5.22 or later.")
        case .failed: String(localized: "Couldn't read usage.")
        }
    }
}

extension ReadError {
    var isSignIn: Bool { [.signedOut, .apiKey, .noLimits].contains(self) }
}
