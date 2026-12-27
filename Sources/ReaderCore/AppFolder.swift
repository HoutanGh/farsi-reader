import Foundation

/// Where everything the app saves lives. Nothing is kept inside the repository.
public enum AppFolder {
    /// `FARSI_READER_HOME` points the app and the `farsi` tool at another folder, for tests and demos.
    public static let url: URL = {
        if let path = ProcessInfo.processInfo.environment["FARSI_READER_HOME"], !path.isEmpty {
            return URL(filePath: path, directoryHint: .isDirectory)
        }
        return .applicationSupportDirectory.appending(path: "Farsi Reader", directoryHint: .isDirectory)
    }()

    /// The messages, translations and corrections. The `farsi` tool opens this file and no other.
    public static var library: URL { url.appending(path: "library.sqlite") }

    /// Telegram's own files, including the sign-in. Only the app opens these.
    public static var telegram: URL { url.appending(path: "Telegram", directoryHint: .isDirectory) }

    /// Creates a folder that only this Mac user can open.
    public static func create(_ folder: URL) throws {
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }
}
