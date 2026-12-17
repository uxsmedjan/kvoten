import Foundation

/// Reads Claude Code's own `/usage` report. It sends no prompt to a model.
enum Claude {
    static func read() throws(ReadError) -> [Limit] {
        guard let path = CommandLineTool.find("claude") else { throw .notInstalled }
        let arguments = ["-p", "/usage", "--output-format", "json", "--safe-mode", "--no-session-persistence"]
        guard let data = CommandLineTool.run(path, arguments),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let report = json["result"] as? String else { throw .failed }
        let limits = parse(report, now: Date())
        if limits.isEmpty { throw .noLimits }
        return limits
    }

    static func parse(_ report: String, now: Date) -> [Limit] {
        let line = /^Current (session|week)(?: \(([^)]+)\))?: <?([0-9.]+)% used(?:.*resets (.+?) \(([^)]+)\))?/
        return report.split(separator: "\n").compactMap { text in
            guard let match = text.firstMatch(of: line), let percent = Double(match.3) else { return nil }
            let scope = match.2.map(String.init)
            let reset = match.4.flatMap { resetDate(String($0), zone: match.5.map(String.init) ?? "", now: now) }
            return Limit(period: match.1 == "session" ? .session : .weekly,
                         group: scope == "all models" ? nil : scope,
                         usedPercent: percent, resetsAt: reset)
        }
    }

    /// Accepts "Dec 17 at 5:50pm", "Dec 20 at 6am" and "5:50pm". The year is implied.
    private static func resetDate(_ text: String, zone: String, now: Date) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone) ?? .current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        for format in ["MMM d 'at' h:mma", "MMM d 'at' ha", "h:mma", "ha"] {
            formatter.dateFormat = format
            guard let date = formatter.date(from: text) else { continue }
            let fields: Set<Calendar.Component> = format.hasPrefix("MMM") ? [.month, .day, .hour, .minute] : [.hour, .minute]
            // Search from an hour ago so a reset that is just due doesn't land a year ahead.
            return calendar.nextDate(after: now.addingTimeInterval(-3600),
                                     matching: calendar.dateComponents(fields, from: date), matchingPolicy: .nextTime)
        }
        return nil
    }
}
