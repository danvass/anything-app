import CSQLite
import Foundation

private final class Database {
  let db: OpaquePointer
  init(path: String) throws {
    var handle: OpaquePointer?
    guard sqlite3_open(path, &handle) == SQLITE_OK, let handle else {
      sqlite3_close(handle)
      throw Issue.storage
    }
    db = handle
  }
  deinit { sqlite3_close(db) }

  func execute(_ sql: String) throws {
    guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw Issue.storage }
  }

  func read<T: Decodable>(_ type: T.Type, _ sql: String) throws -> [T] {
    var pointer: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &pointer, nil) == SQLITE_OK else { throw Issue.storage }
    defer { sqlite3_finalize(pointer) }
    var rows = [T]()
    while true {
      let code = sqlite3_step(pointer)
      if code == SQLITE_DONE { return rows }
      guard code == SQLITE_ROW, let bytes = sqlite3_column_blob(pointer, 0) else {
        throw Issue.storage
      }
      let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(pointer, 0)))
      rows.append(try JSONDecoder().decode(type, from: data))
    }
  }

  func put<T: Encodable>(_ value: T, _ sql: String, _ id: UUID) throws {
    var pointer: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &pointer, nil) == SQLITE_OK else { throw Issue.storage }
    defer { sqlite3_finalize(pointer) }
    let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    let data = try JSONEncoder().encode(value)
    try data.withUnsafeBytes { buffer in
      guard sqlite3_bind_text(pointer, 1, id.uuidString, -1, copy) == SQLITE_OK,
        sqlite3_bind_blob(pointer, 2, buffer.baseAddress, Int32(buffer.count), copy) == SQLITE_OK,
        sqlite3_step(pointer) == SQLITE_DONE
      else { throw Issue.storage }
    }
  }
}

public actor Store {
  private let sql: Database
  public init(path: String) throws {
    sql = try Database(path: path)
    try sql.execute(
      """
      CREATE TABLE IF NOT EXISTS stamp(id INTEGER PRIMARY KEY, token TEXT NOT NULL);
      INSERT OR IGNORE INTO stamp VALUES(1,json_quote(hex(randomblob(16))));
      CREATE TABLE IF NOT EXISTS collections(id TEXT PRIMARY KEY, payload BLOB NOT NULL);
      CREATE TABLE IF NOT EXISTS screens(id TEXT PRIMARY KEY, payload BLOB NOT NULL);
      CREATE TABLE IF NOT EXISTS entries(id TEXT PRIMARY KEY, payload BLOB NOT NULL);
      """)
  }
  private func load() throws -> Snapshot {
    guard let version = try sql.read(String.self, "SELECT token FROM stamp WHERE id=1").first else {
      throw Issue.storage
    }
    return try Snapshot(
      version: version,
      collections: sql.read(CollectionSpec.self, "SELECT payload FROM collections ORDER BY rowid"),
      history: sql.read(Screen.self, "SELECT payload FROM screens ORDER BY rowid"),
      entries: sql.read(Entry.self, "SELECT payload FROM entries ORDER BY rowid"))
  }
  private func transaction(_ version: String?, _ body: (Snapshot) throws -> Void) throws -> Snapshot
  {
    try sql.execute("BEGIN IMMEDIATE")
    do {
      let state = try load()
      if let version {
        guard state.version == version else { throw Issue.stale }
        try body(state)
        try sql.execute("UPDATE stamp SET token=json_quote(hex(randomblob(16))) WHERE id=1")
      }
      let result = version == nil ? state : try load()
      try sql.execute("COMMIT")
      return result
    } catch {
      try? sql.execute("ROLLBACK")
      throw error
    }
  }
  public func snapshot() throws -> Snapshot { try transaction(nil) { _ in } }

  public func apply(_ draft: Draft) throws -> Snapshot {
    try transaction(draft.version) { _ in
      for change in draft.changes {
        try sql.put(
          change,
          "INSERT INTO collections VALUES(?,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload",
          change.id)
      }
      try sql.put(draft.screen, "INSERT INTO screens VALUES(?,?)", draft.screen.id)
    }
  }

  public func restore(_ id: UUID, version: String) throws -> Snapshot {
    try transaction(version) { state in
      guard let old = state.history.first(where: { $0.id == id }) else { throw Issue.invalid }
      let revision = Screen(id: UUID(), title: old.title, panels: old.panels)
      try sql.put(revision, "INSERT INTO screens VALUES(?,?)", revision.id)
    }
  }

  public func save(_ entry: Entry, version: String) throws -> Snapshot {
    try transaction(version) { state in
      guard let spec = state.schema(entry.collection),
        !state.entries.contains(where: { $0.id == entry.id && $0.collection != entry.collection })
      else { throw Issue.invalid }
      try spec.validate(entry)
      try sql.put(
        entry,
        "INSERT INTO entries VALUES(?,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload",
        entry.id)
    }
  }
}
