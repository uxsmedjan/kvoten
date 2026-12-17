import Foundation

public enum Provider: String, CaseIterable, Identifiable, Sendable {
    case claude, codex, antigravity, opencode

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .claude: "Claude Code"
        case .codex: "Codex"
        case .antigravity: "Antigravity"
        case .opencode: "OpenCode"
        }
    }

    /// False for tools that only report local use.
    public var hasLimits: Bool { self != .opencode }

    public var signInCommand: String? {
        switch self {
        case .claude: "claude auth login"
        case .codex: "codex login"
        case .antigravity: "agy login"
        case .opencode: nil
        }
    }

    public var isInstalled: Bool {
        switch self {
        case .claude: CommandLineTool.find("claude") != nil
        case .codex: CommandLineTool.find("codex") != nil
        case .antigravity: CommandLineTool.find("agy") != nil
        case .opencode: FileManager.default.fileExists(atPath: OpenCode.databaseURL.path)
        }
    }

    /// Blocking reads run on a dispatch queue to keep Swift's cooperative threads free.
    public func read() async throws(ReadError) -> Reading {
        let result: Result<Reading, ReadError> = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: Result { () throws(ReadError) in try readBlocking() })
            }
        }
        return try result.get()
    }

    private func readBlocking() throws(ReadError) -> Reading {
        switch self {
        case .claude: .limits(try Claude.read())
        case .codex: .limits(try Codex.read())
        case .antigravity: .limits(try Antigravity.read())
        case .opencode: .usage(try OpenCode.read())
        }
    }
}
