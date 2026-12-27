import Foundation
import SQLite3

/// A small wrapper around the SQLite that comes with macOS and iOS.
final class Database {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { "The library couldn't be read or saved: \(message)" }
    }

    enum Value {
        case integer(Int64), real(Double), text(String), null
    }

    struct Row {
        fileprivate let statement: OpaquePointer

        func integer(_ column: Int32) -> Int64 { sqlite3_column_int64(statement, column) }
        func real(_ column: Int32) -> Double { sqlite3_column_double(statement, column) }
        func text(_ column: Int32) -> String { optionalText(column) ?? "" }

        func optionalInteger(_ column: Int32) -> Int64? {
            sqlite3_column_type(statement, column) == SQLITE_NULL ? nil : integer(column)
        }

        func optionalText(_ column: Int32) -> String? {
            sqlite3_column_text(statement, column).map { String(cString: $0) }
        }
    }

    private let handle: OpaquePointer

    init(at url: URL) throws {
        var opened: OpaquePointer?
        let status = sqlite3_open_v2(
            url.path(percentEncoded: false), &opened, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil)
        guard status == SQLITE_OK, let opened else {
            let message = opened.map { String(cString: sqlite3_errmsg($0)) } ?? "code \(status)"
            sqlite3_close(opened)
            throw Failure(message: message)
        }
        handle = opened
        // The app and the `farsi` tool can both have the library open.
        sqlite3_busy_timeout(handle, 5000)
        try run("PRAGMA journal_mode = WAL")
        try run("PRAGMA foreign_keys = ON")
    }

    deinit {
        sqlite3_close(handle)
    }

    var lastInsertedID: Int64 { sqlite3_last_insert_rowid(handle) }

    @discardableResult
    func run(_ sql: String, _ values: [Value] = []) throws -> Int {
        _ = try query(sql, values) { _ in }
        return Int(sqlite3_changes(handle))
    }

    /// Several statements at once, without values.
    func script(_ sql: String) throws {
        guard sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK else { throw failure }
    }

    func query<Result>(_ sql: String, _ values: [Value] = [], _ read: (Row) throws -> Result) throws -> [Result] {
        var prepared: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &prepared, nil) == SQLITE_OK, let prepared else { throw failure }
        defer { sqlite3_finalize(prepared) }
        // Tells SQLite to copy the text, since Swift's copy may be gone before it's read.
        let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (offset, value) in values.enumerated() {
            let position = Int32(offset + 1)
            switch value {
            case .integer(let number): sqlite3_bind_int64(prepared, position, number)
            case .real(let number): sqlite3_bind_double(prepared, position, number)
            case .text(let text): sqlite3_bind_text(prepared, position, text, -1, copy)
            case .null: sqlite3_bind_null(prepared, position)
            }
        }
        var results: [Result] = []
        while true {
            switch sqlite3_step(prepared) {
            case SQLITE_ROW: results.append(try read(Row(statement: prepared)))
            case SQLITE_DONE: return results
            default: throw failure
            }
        }
    }

    func transaction<Result>(_ work: () throws -> Result) throws -> Result {
        try run("BEGIN IMMEDIATE")
        do {
            let result = try work()
            try run("COMMIT")
            return result
        } catch {
            _ = try? run("ROLLBACK")
            throw error
        }
    }

    private var failure: Failure { Failure(message: String(cString: sqlite3_errmsg(handle))) }
}

extension Database.Value {
    static func optional(_ number: Int64?) -> Self { number.map(Self.integer) ?? .null }
    static func optional(_ text: String?) -> Self { text.map(Self.text) ?? .null }
}
