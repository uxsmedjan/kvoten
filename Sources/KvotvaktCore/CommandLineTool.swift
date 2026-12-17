import Foundation

/// Runs the vendors' own command-line tools. Menu bar apps don't inherit the shell's PATH.
enum CommandLineTool {
    static let directories = [
        "/opt/homebrew/bin", "/usr/local/bin",
        NSHomeDirectory() + "/.local/bin", NSHomeDirectory() + "/.claude/local",
        "/usr/bin", "/bin",
    ]

    static func find(_ name: String) -> String? {
        directories.map { $0 + "/" + name }.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// Returns standard output, or nil if the tool failed or timed out.
    static func run(_ path: String, _ arguments: [String]) -> Data? {
        guard let session = Session(path, arguments) else { return nil }
        session.closeInput()
        let data = session.output.readDataToEndOfFile()
        return session.finish() ? data : nil
    }

    /// A running tool that is stopped after a timeout.
    final class Session {
        private let process = Process()
        private let input = Pipe()
        private let outputPipe = Pipe()
        var output: FileHandle { outputPipe.fileHandleForReading }

        init?(_ path: String, _ arguments: [String], timeout: TimeInterval = 30) {
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = arguments
            process.currentDirectoryURL = FileManager.default.temporaryDirectory
            var environment = ProcessInfo.processInfo.environment
            environment["PATH"] = CommandLineTool.directories.joined(separator: ":")
            environment["CLAUDECODE"] = nil
            process.environment = environment
            process.standardInput = input
            process.standardOutput = outputPipe
            process.standardError = FileHandle.nullDevice
            // A tool that exits early must not kill the app with SIGPIPE.
            _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
            do { try process.run() } catch { return nil }
            let process = process
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                guard process.isRunning else { return }
                process.terminate()
                DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                    if process.isRunning { kill(process.processIdentifier, SIGKILL) }
                }
            }
        }

        func write(_ text: String) -> Bool {
            (try? input.fileHandleForWriting.write(contentsOf: Data(text.utf8))) != nil
        }

        func closeInput() { try? input.fileHandleForWriting.close() }

        /// Waits for a normal exit.
        func finish() -> Bool {
            process.waitUntilExit()
            return process.terminationStatus == 0
        }

        func stop() { if process.isRunning { process.terminate() } }
    }
}
