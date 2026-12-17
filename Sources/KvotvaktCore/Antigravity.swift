import Foundation

/// Reads `agy usage --json`, documented for Antigravity CLI 1.5.22 and later.
enum Antigravity {
    static func read() throws(ReadError) -> [Limit] {
        guard let path = CommandLineTool.find("agy") else { throw .notInstalled }
        guard let version = CommandLineTool.run(path, ["--version"]) else { throw .failed }
        guard isSupported(String(decoding: version, as: UTF8.self)) else { throw .outdated }
        guard let data = CommandLineTool.run(path, ["usage", "--json"]) else { throw .failed }
        return try parse(data)
    }

    static func isSupported(_ version: String) -> Bool {
        version.trimmingCharacters(in: .whitespacesAndNewlines).compare("1.5.22", options: .numeric) != .orderedAscending
    }

    private struct Report: Decodable {
        struct Command: Decodable { let data: Content }
        struct Content: Decodable { let groups: [Group] }
        struct Group: Decodable { let name: String; let buckets: [Bucket] }
        struct Bucket: Decodable {
            let window: String
            let remaining_fraction: Double?
            let reset_time: String?
        }
        let command: Command
    }

    static func parse(_ data: Data) throws(ReadError) -> [Limit] {
        guard let report = try? JSONDecoder().decode(Report.self, from: data) else { throw .failed }
        let limits = report.command.data.groups.flatMap { group in
            group.buckets.compactMap { bucket -> Limit? in
                guard let remaining = bucket.remaining_fraction else { return nil }
                let period: Limit.Period = switch bucket.window {
                case "5h": .session
                case "weekly": .weekly
                default: .unknown
                }
                return Limit(period: period, group: group.name, usedPercent: (1 - remaining) * 100,
                             resetsAt: bucket.reset_time.flatMap { try? Date($0, strategy: .iso8601) })
            }
            .sorted { $0.period == .session && $1.period != .session }
        }
        if limits.isEmpty { throw .noLimits }
        return limits
    }
}
