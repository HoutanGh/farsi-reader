#if os(macOS)
import Foundation
import Synchronization

/// Asks Claude through the Claude Code installed and signed in on this Mac, so no API key is needed.
enum ClaudeCode {
    enum Problem: LocalizedError {
        case notInstalled
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .notInstalled: "Claude Code isn't installed on this Mac. Translations need it."
            case .failed(let message): message
            }
        }
    }

    private struct Event: Decodable {
        struct Inner: Decodable {
            struct Delta: Decodable {
                var type: String?
                var text: String?
            }

            var delta: Delta?
        }

        var type: String
        var event: Inner?
        var is_error: Bool?
        var result: String?
    }

    /// Sends one request and calls `onLine` with each line of the answer as it's finished.
    static func ask(
        model: String, instructions: String, material: Data, onLine: @escaping @Sendable (String) -> Void
    ) async throws {
        guard let executable else { throw Problem.notInstalled }
        let process = Process()
        process.executableURL = executable
        // No tools, settings or project files, so nothing written in a message can make it do anything.
        process.arguments = [
            "-p", "--model", model, "--effort", "low", "--tools", "", "--setting-sources", "", "--strict-mcp-config",
            "--no-session-persistence", "--system-prompt", instructions,
            "--output-format", "stream-json", "--include-partial-messages", "--verbose",
        ]
        process.environment = environment
        process.currentDirectoryURL = try emptyFolder()
        let input = Pipe()
        let output = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()

        let running = Running(process)
        let result = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                Thread.detachNewThread {
                    try? input.fileHandleForWriting.write(contentsOf: material)
                    try? input.fileHandleForWriting.close()
                    let result = read(output.fileHandleForReading, onLine: onLine)
                    running.process.waitUntilExit()
                    continuation.resume(returning: result)
                }
            }
        } onCancel: {
            running.process.terminate()
        }
        try Task.checkCancellation()
        guard let result else { throw Problem.failed("Claude Code stopped before answering.") }
        if result.is_error == true { throw Problem.failed(explain(result.result ?? "")) }
    }

    /// Reads events until the end and returns the last one, which says how it went.
    private static func read(_ handle: FileHandle, onLine: (String) -> Void) -> Event? {
        var pending = Data()
        var answer = ""
        var result: Event?
        func handleEvent(_ line: Data) {
            guard let event = try? JSONDecoder().decode(Event.self, from: line) else { return }
            if event.type == "result" { result = event }
            guard event.event?.delta?.type == "text_delta", let text = event.event?.delta?.text else { return }
            answer += text
            while let newline = answer.firstIndex(of: "\n") {
                onLine(String(answer[..<newline]))
                answer = String(answer[answer.index(after: newline)...])
            }
        }
        while case let data = handle.availableData, !data.isEmpty {
            pending.append(data)
            while let newline = pending.firstIndex(of: UInt8(ascii: "\n")) {
                handleEvent(Data(pending[pending.startIndex..<newline]))
                pending = Data(pending[(newline + 1)...])
            }
        }
        if !answer.isEmpty { onLine(answer) }
        return result
    }

    private static func explain(_ message: String) -> String {
        if message.localizedStandardContains("/login") || message.localizedStandardContains("API key") {
            return "Claude Code isn't signed in. Open Terminal, run claude, and sign in."
        }
        return message.isEmpty ? "Claude Code couldn't answer." : "Claude Code said: \(message)"
    }

    /// `Process` may be stopped from any thread.
    private final class Running: @unchecked Sendable {
        let process: Process

        init(_ process: Process) {
            self.process = process
        }
    }

    // MARK: - Finding it

    /// Apps opened from the Dock don't get the terminal's search path, so the usual places are tried.
    private static var executable: URL? {
        let home = URL.homeDirectory
        let candidates = [
            home.appending(path: ".local/bin/claude"), home.appending(path: ".claude/local/claude"),
            URL(filePath: "/opt/homebrew/bin/claude"), URL(filePath: "/usr/local/bin/claude"),
        ]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) }
    }

    /// Only what Claude Code needs. Anything else could change which account or service it uses.
    private static var environment: [String: String] {
        let ours = ProcessInfo.processInfo.environment
        var result = ours.filter { ["HOME", "USER", "LOGNAME", "TMPDIR", "LANG", "CLAUDE_CONFIG_DIR"].contains($0.key) }
        result["PATH"] = "\(URL.homeDirectory.path(percentEncoded: false)).local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        return result
    }

    private static func emptyFolder() throws -> URL {
        let folder = URL.temporaryDirectory.appending(path: "Farsi Reader", directoryHint: .isDirectory)
        try AppFolder.create(folder)
        return folder
    }
}
#endif
