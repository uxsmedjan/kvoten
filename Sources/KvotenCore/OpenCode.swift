import Foundation
import SQLite3

/// Sums local token use from OpenCode's database, opened read-only.
enum OpenCode {
    static let databaseURL = URL(fileURLWithPath: NSHomeDirectory() + "/.local/share/opencode/opencode.db")
    static let periods = [1, 7, 30]

    static func read() throws(ReadError) -> [Usage] {
        guard FileManager.default.fileExists(atPath: databaseURL.path) else { throw .notInstalled }
        return try read(databaseURL, now: Date(), calendar: .current)
    }

    static func read(_ url: URL, now: Date, calendar: Calendar) throws(ReadError) -> [Usage] {
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        guard sqlite3_open_v2(url.path, &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { throw .failed }
        sqlite3_busy_timeout(database, 2000)

        // Version 2 copied older messages to a new table under the same id.
        let tables = try rows(database, "SELECT name FROM sqlite_master WHERE type='table' AND name IN ('session_message','message')")
            { String(cString: sqlite3_column_text($0, 0)) }
        if tables.isEmpty { throw .failed }

        let today = calendar.startOfDay(for: now)
        let starts = periods.map { calendar.date(byAdding: .day, value: 1 - $0, to: today)! }
        let oldest = Int64(starts.min()!.timeIntervalSince1970 * 1000)
        let source = tables.map {
            "SELECT id, time_created, data FROM \($0) WHERE time_created >= \(oldest) AND json_type(data,'$.tokens')='object'"
        }.joined(separator: " UNION ALL ")
        // Some adapters store a negative output that reasoning offsets, so the plain sum is right.
        let total = ["input", "output", "reasoning", "cache.read", "cache.write"]
            .map { "COALESCE(json_extract(data,'$.tokens.\($0)'),0)" }.joined(separator: "+")
        let messages = try rows(database, """
            SELECT MAX(time_created), MAX(\(total)), MAX(COALESCE(json_extract(data,'$.cost'),0)) FROM (\(source)) GROUP BY id
            """) { (Date(timeIntervalSince1970: sqlite3_column_double($0, 0) / 1000),
                    Int(sqlite3_column_int64($0, 1)), sqlite3_column_double($0, 2)) }

        return zip(periods, starts).map { days, start in
            let included = messages.filter { $0.0 >= start }
            return Usage(days: days, tokens: included.reduce(0) { $0 + $1.1 }, cost: included.reduce(0) { $0 + $1.2 })
        }
    }

    private static func rows<T>(_ database: OpaquePointer?, _ sql: String, _ row: (OpaquePointer) -> T) throws(ReadError) -> [T] {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK, let statement else { throw .failed }
        var result = [T]()
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: result.append(row(statement))
            case SQLITE_DONE: return result
            default: throw .failed
            }
        }
    }
}
