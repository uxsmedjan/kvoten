import Foundation

/// Asks the local `codex app-server` for plan limits. Codex handles the login itself.
enum Codex {
    static func read() throws(ReadError) -> [Limit] {
        guard let path = CommandLineTool.find("codex") else { throw .notInstalled }
        guard let session = CommandLineTool.Session(path, ["app-server"]) else { throw .failed }
        defer { session.stop() }
        let requests = """
            {"id":1,"method":"initialize","params":{"clientInfo":{"name":"kvotvakt","title":"Kvotvakt","version":"0.1.0"}}}
            {"method":"initialized"}
            {"id":2,"method":"account/rateLimits/read"}

            """
        guard session.write(requests) else { throw .failed }
        var buffer = Data()
        while true {
            let chunk = session.output.availableData
            if chunk.isEmpty { throw .failed }
            buffer.append(chunk)
            while let end = buffer.firstIndex(of: UInt8(ascii: "\n")) {
                let line = Data(buffer[..<end])
                buffer = Data(buffer[(end + 1)...])
                if let limits = try parse(line) { return limits }
            }
        }
    }

    /// Returns nil for messages other than the rate limit reply.
    static func parse(_ line: Data) throws(ReadError) -> [Limit]? {
        guard let json = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              json["id"] as? Int == 2 else { return nil }
        if let error = json["error"] as? [String: Any] {
            let message = (error["message"] as? String ?? "").lowercased()
            if message.contains("chatgpt authentication required") { throw .apiKey }
            throw message.contains("auth") || message.contains("login") ? .signedOut : .failed
        }
        guard let result = json["result"] as? [String: Any],
              let main = result["rateLimits"] as? [String: Any] else { throw .noLimits }
        let mainID = main["limitId"] as? String ?? "codex"
        var limits = windows(main, group: nil)
        let others = result["rateLimitsByLimitId"] as? [String: Any] ?? [:]
        for (id, value) in others.sorted(by: { $0.key < $1.key }) where id != mainID {
            guard let limit = value as? [String: Any] else { continue }
            limits += windows(limit, group: limit["limitName"] as? String ?? id)
        }
        if limits.isEmpty { throw .noLimits }
        return limits
    }

    private static func windows(_ limit: [String: Any], group: String?) -> [Limit] {
        ["primary", "secondary"].compactMap { name in
            guard let window = limit[name] as? [String: Any],
                  let percent = window["usedPercent"] as? Double else { return nil }
            return Limit(period: .init(minutes: window["windowDurationMins"] as? Int), group: group, usedPercent: percent,
                         resetsAt: (window["resetsAt"] as? Double).map(Date.init(timeIntervalSince1970:)))
        }
    }
}
