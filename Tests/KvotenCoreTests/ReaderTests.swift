import Foundation
import SQLite3
import Testing
@testable import KvotenCore

private func date(_ text: String) -> Date { try! Date(text, strategy: .iso8601) }

@Test func claudeReport() {
    let report = """
        You are using your subscription

        Current session: 6% used · 1h 12m of 5h · resets Dec 17 at 5:50pm (Europe/Stockholm)
        Current week (all models): 40% used · day 5 of 7 · resets Dec 20 at 6am (Europe/Stockholm)
        Current week (Fable): <1% used
        """
    #expect(Claude.parse(report, now: date("2026-12-17T13:00:00Z")) == [
        Limit(period: .session, usedPercent: 6, resetsAt: date("2026-12-17T16:50:00Z")),
        Limit(period: .weekly, usedPercent: 40, resetsAt: date("2026-12-20T05:00:00Z")),
        Limit(period: .weekly, group: "Fable", usedPercent: 1, resetsAt: nil),
    ])
}

@Test func claudeResetCrossesNewYear() {
    let limits = Claude.parse("Current week (all models): 9% used · resets Jan 2 at 6am (UTC)", now: date("2026-12-30T00:00:00Z"))
    #expect(limits.first?.resetsAt == date("2027-01-02T06:00:00Z"))
}

@Test func codexReply() throws {
    let reply = #"{"id":2,"result":{"rateLimits":{"limitId":"codex","primary":{"usedPercent":100,"windowDurationMins":10080,"resetsAt":1797965331},"secondary":null},"rateLimitsByLimitId":{"codex":{},"mini":{"limitName":"Mini","primary":{"usedPercent":5,"windowDurationMins":300}}}}}"#
    #expect(try Codex.parse(Data(reply.utf8)) == [
        Limit(period: .weekly, usedPercent: 100, resetsAt: Date(timeIntervalSince1970: 1_797_965_331)),
        Limit(period: .session, group: "Mini", usedPercent: 5, resetsAt: nil),
    ])
    #expect(try Codex.parse(Data(#"{"id":1,"result":{}}"#.utf8)) == nil)
    #expect(throws: ReadError.apiKey) {
        try Codex.parse(Data(#"{"id":2,"error":{"message":"chatgpt authentication required to read rate limits"}}"#.utf8))
    }
}

@Test func antigravityReport() throws {
    let report = #"{"status":"SUCCESS","command":{"name":"usage","data":{"groups":[{"name":"Gemini Models","buckets":[{"window":"weekly","remaining_fraction":0.25,"reset_time":"2026-12-18T10:29:24Z"},{"window":"5h","remaining_fraction":1},{"window":"5h"}]}]}}}"#
    #expect(try Antigravity.parse(Data(report.utf8)) == [
        Limit(period: .session, group: "Gemini Models", usedPercent: 0, resetsAt: nil),
        Limit(period: .weekly, group: "Gemini Models", usedPercent: 75, resetsAt: date("2026-12-18T10:29:24Z")),
    ])
    #expect(throws: ReadError.failed) { try Antigravity.parse(Data("signed out".utf8)) }
    #expect(Antigravity.isSupported("1.5.31\n") && Antigravity.isSupported("1.10.0") && !Antigravity.isSupported("1.5.9"))
}

@Test func openCodeUsage() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".db")
    defer { try? FileManager.default.removeItem(at: url) }
    let now = date("2026-12-17T12:00:00Z")
    func ms(_ days: Double) -> Int { Int((now.timeIntervalSince1970 - days * 86400) * 1000) }
    let message = #"{"tokens":{"input":10,"output":-2,"reasoning":5,"cache":{"read":100,"write":1}},"cost":0.5}"#
    var database: OpaquePointer?
    #expect(sqlite3_open(url.path, &database) == SQLITE_OK)
    let sql = """
        CREATE TABLE message(id TEXT, time_created INTEGER, data TEXT);
        CREATE TABLE session_message(id TEXT, time_created INTEGER, data TEXT);
        INSERT INTO message VALUES('a',\(ms(0)),'\(message)'),('old',\(ms(40)),'\(message)');
        INSERT INTO session_message VALUES('a',\(ms(0)),'\(message)'),('b',\(ms(3)),'\(message)'),('user',\(ms(0)),'{}');
        """
    #expect(sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK)
    sqlite3_close(database)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    #expect(try OpenCode.read(url, now: now, calendar: calendar) == [
        Usage(days: 1, tokens: 114, cost: 0.5), Usage(days: 7, tokens: 228, cost: 1), Usage(days: 30, tokens: 228, cost: 1),
    ])
}

@Test func alertsFireOncePerReset() {
    let now = date("2026-12-17T12:00:00Z"), reset = now.addingTimeInterval(3600)
    let later = reset.addingTimeInterval(60), next = reset.addingTimeInterval(18000)
    func limit(_ used: Double, _ reset: Date?) -> Limit { Limit(period: .session, usedPercent: used, resetsAt: reset) }
    var alerts = Alerts()
    func update(_ limit: Limit, _ now: Date) -> [Limit] { alerts.update([limit], provider: .claude, now: now) }
    #expect(update(limit(30, reset), now) == [])
    #expect(update(limit(100, reset), now) == [])
    #expect(update(limit(98, reset), now) == [])
    // The tool still reports the old window.
    #expect(update(limit(98, reset), later) == [])
    #expect(update(limit(2, next), later) == [limit(2, next)])
    #expect(update(limit(2, next), later) == [])
    // The window ended and no new one has started.
    #expect(update(limit(0, nil), next) == [limit(0, nil)])
    // An unused limit stays quiet.
    #expect(update(limit(0, next.addingTimeInterval(18000)), next) == [])
}

@Test func alertsCatchEarlyResets() {
    let now = date("2026-12-17T12:00:00Z"), reset = now.addingTimeInterval(86400)
    func limit(_ used: Double, _ reset: Date?) -> Limit { Limit(period: .weekly, usedPercent: used, resetsAt: reset) }
    for new in [limit(0, reset), limit(0, nil), limit(30, reset.addingTimeInterval(86400))] {
        var alerts = Alerts()
        #expect(alerts.update([limit(50, reset)], provider: .codex, now: now) == [])
        #expect(alerts.update([new], provider: .codex, now: now) == [new])
    }
}
