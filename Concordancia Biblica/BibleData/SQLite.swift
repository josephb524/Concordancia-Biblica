//
//  SQLite.swift
//  Concordancia Biblica
//
//  A thin wrapper over the system SQLite C API — just enough to read the
//  bundled Bible database. No third-party dependency: iOS ships SQLite with
//  FTS5 compiled in.
//

import Foundation
import SQLite3

/// `sqlite3_bind_text` needs to know whether it may keep the pointer we hand
/// it. Swift's bridged `String` buffers don't outlive the call, so every bind
/// is TRANSIENT and SQLite copies.
private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

enum SQLiteError: LocalizedError {
    case open(path: String, message: String)
    case prepare(sql: String, message: String)
    case step(message: String)

    var errorDescription: String? {
        switch self {
        case let .open(path, message):
            return "No se pudo abrir la base de datos en \(path): \(message)"
        case let .prepare(sql, message):
            return "Consulta inválida (\(message)): \(sql)"
        case let .step(message):
            return "Error al leer la base de datos: \(message)"
        }
    }
}

/// A read-only connection to a SQLite file.
///
/// Opened with `NOMUTEX`, so it must be used from a single execution context
/// at a time — `BibleDatabase` is an actor, which provides exactly that.
final class SQLiteConnection {
    fileprivate var handle: OpaquePointer?

    init(readOnlyPath path: String) throws {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        guard sqlite3_open_v2(path, &handle, flags, nil) == SQLITE_OK, handle != nil else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown"
            sqlite3_close_v2(handle)
            throw SQLiteError.open(path: path, message: message)
        }
        self.handle = handle

        // Memory-map the database so pages fault in on demand and stay
        // evictable, instead of being copied into the heap.
        sqlite3_exec(handle, "PRAGMA mmap_size = 268435456;", nil, nil, nil)
        sqlite3_exec(handle, "PRAGMA cache_size = -2000;", nil, nil, nil)
    }

    deinit {
        sqlite3_close_v2(handle)
    }

    fileprivate var errorMessage: String {
        handle.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown"
    }

    func prepare(_ sql: String) throws -> SQLiteStatement {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            throw SQLiteError.prepare(sql: sql, message: errorMessage)
        }
        return SQLiteStatement(stmt, connection: self)
    }
}

/// A prepared statement. Reused across queries; `reset()` returns it to a
/// runnable state without re-compiling the SQL.
final class SQLiteStatement {
    private let stmt: OpaquePointer
    private unowned let connection: SQLiteConnection

    fileprivate init(_ stmt: OpaquePointer, connection: SQLiteConnection) {
        self.stmt = stmt
        self.connection = connection
    }

    deinit {
        sqlite3_finalize(stmt)
    }

    // MARK: Binding — parameter indices are 1-based, matching SQLite.

    @discardableResult
    func bind(_ value: Int, at index: Int32) -> Self {
        sqlite3_bind_int64(stmt, index, Int64(value))
        return self
    }

    @discardableResult
    func bind(_ value: Int64, at index: Int32) -> Self {
        sqlite3_bind_int64(stmt, index, value)
        return self
    }

    @discardableResult
    func bind(_ value: String, at index: Int32) -> Self {
        sqlite3_bind_text(stmt, index, value, -1, SQLITE_TRANSIENT)
        return self
    }

    // MARK: Reading

    func int(_ column: Int32) -> Int { Int(sqlite3_column_int64(stmt, column)) }
    func int64(_ column: Int32) -> Int64 { sqlite3_column_int64(stmt, column) }

    func string(_ column: Int32) -> String {
        guard let cString = sqlite3_column_text(stmt, column) else { return "" }
        return String(cString: cString)
    }

    /// Advances one row. Returns false when the result set is exhausted.
    func step() throws -> Bool {
        switch sqlite3_step(stmt) {
        case SQLITE_ROW: return true
        case SQLITE_DONE: return false
        default: throw SQLiteError.step(message: connection.errorMessage)
        }
    }

    func reset() {
        sqlite3_reset(stmt)
        sqlite3_clear_bindings(stmt)
    }

    /// Runs the statement to completion, mapping each row, then resets it.
    func rows<T>(_ transform: (SQLiteStatement) -> T) throws -> [T] {
        defer { reset() }
        var result: [T] = []
        while try step() {
            result.append(transform(self))
        }
        return result
    }

    /// Runs the statement expecting at most one row.
    func firstRow<T>(_ transform: (SQLiteStatement) -> T) throws -> T? {
        defer { reset() }
        return try step() ? transform(self) : nil
    }
}
