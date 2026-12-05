import Foundation

/// A copy about to become a clip (`ClipStore.add`).
nonisolated struct NewClip: Sendable {
    let kind: ClipKind
    /// `ClipHash` of the content: a copy with a known hash moves its clip to the top instead of adding one.
    let hash: String
    /// The text or the file names, one per line; empty for a picture.
    let text: String
    let length: Int
    let isTruncated: Bool
    let source: ClipboardSource
    /// The prepared picture, for `.picture`.
    let picture: ClipPicture?
}

/// What `ClipStore.add` did.
nonisolated enum ClipAddOutcome: Equatable, Sendable {
    /// A new clip.
    case added(ClipID)
    /// The same content was kept already: that clip moved to the top (and came back if it was just deleted).
    case movedToTop(ClipID)

    var id: ClipID {
        switch self {
        case .added(let id), .movedToTop(let id): id
        }
    }
}

/// Lookout's Clipboard on disk: `clips.sqlite` (the clips, their vectors, and an FTS5 table for words) and `Pictures/`
/// (each copied picture as PNG plus a thumbnail), all in one folder inside Lookout's data folder
/// (`LookoutPaths.clipboard`). The index service never sees it; turning Clipboard off deletes the folder (`wipe`).
///
/// An actor: SQLite and the picture files are touched from one place at a time, off the main actor. Nothing opens
/// the database implicitly: `open()` does, and every other call throws `Failure.closed` until it has, and again after
/// `close()` or `wipe()`, so a late call from cancelled work can't create the folder again after Clipboard was turned
/// off.
///
/// Deleting is two steps, so the panel can offer Undo: `markDeleted` hides a clip from every read and search, and
/// `purgeDeleted` removes it with its files once the undo window has passed (or at the next launch, if DOKK quit
/// first).
actor ClipStore {
    /// Why a call did nothing.
    enum Failure: Error, Equatable {
        /// The store isn't open (Clipboard is off, or was just turned off).
        case closed
    }

    static let databaseName = "clips.sqlite"
    static let schemaVersion: Int64 = 1

    /// The folder everything is in.
    nonisolated let folder: URL
    nonisolated var databaseURL: URL { folder.appending(path: Self.databaseName, directoryHint: .notDirectory) }
    nonisolated var picturesFolder: URL { folder.appending(path: "Pictures", directoryHint: .isDirectory) }

    var db: Database?
    /// The live clips' vectors, loaded for the first meaning search and dropped on any change to them
    /// (`invalidateVectors`) or by `releaseVectors`.
    var vectorPool: ClipVectorPool?

    init(folder: URL) {
        self.folder = folder
    }

    // MARK: Lifecycle

    var isOpen: Bool { db != nil }

    /// Opens the store, creating the folder, the database and its tables when they aren't there.
    ///
    /// - Throws: The folder can't be created, or SQLite errors.
    func open() throws {
        guard db == nil else { return }
        try LookoutPaths.create(picturesFolder)
        let database = try Database(path: databaseURL.path)
        try database.execute("""
            CREATE TABLE IF NOT EXISTS clips(
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                kind TEXT NOT NULL,
                hash TEXT NOT NULL UNIQUE,
                text TEXT NOT NULL DEFAULT '',
                length INTEGER NOT NULL DEFAULT 0,
                truncated INTEGER NOT NULL DEFAULT 0,
                ocr TEXT,
                ocr_done INTEGER NOT NULL DEFAULT 1,
                source_bundle TEXT,
                source_name TEXT,
                width INTEGER,
                height INTEGER,
                picture TEXT,
                copied_at REAL NOT NULL,
                first_copied_at REAL NOT NULL,
                pinned INTEGER NOT NULL DEFAULT 0,
                deleted_at REAL,
                vec BLOB,
                vec_state INTEGER NOT NULL DEFAULT 0
            );
            CREATE INDEX IF NOT EXISTS clips_copied ON clips(copied_at);
            CREATE VIRTUAL TABLE IF NOT EXISTS clip_words USING fts5(body, tokenize = "\(IndexStore.tokenizer)");
            PRAGMA user_version = \(Self.schemaVersion);
            """)
        db = database
    }

    /// Closes the database and drops the vectors. Nothing on disk changes.
    func close() {
        db = nil
        vectorPool = nil
    }

    /// Closes the store and deletes its folder with every clip and picture: Clipboard was turned off. The store stays
    /// closed afterwards.
    ///
    /// - Throws: The folder couldn't be deleted.
    func wipe() throws {
        close()
        guard FileManager.default.fileExists(atPath: folder.path) else { return }
        try FileManager.default.removeItem(at: folder)
    }

    func liveDatabase() throws -> Database {
        guard let db else { throw Failure.closed }
        return db
    }

    // MARK: Adding

    /// Keeps a copy: a new clip, or the clip that already holds the same content moved to the top with its new
    /// source. A picture's files are written before its row, and removed again if the row can't be written.
    ///
    /// - Throws: `Failure.closed`, SQLite errors, or the picture files can't be written.
    func add(_ clip: NewClip, now: Date) throws -> ClipAddOutcome {
        let db = try liveDatabase()
        if let id = try moveToTop(hash: clip.hash, source: clip.source, now: now) { return .movedToTop(id) }

        var pictureName: String?
        if let picture = clip.picture {
            let name = UUID().uuidString
            try picture.png.write(to: pictureURL(name), options: .atomic)
            try picture.thumbnail.write(to: thumbnailURL(name), options: .atomic)
            pictureName = name
        }
        do {
            let id = try db.transaction { () throws -> ClipID in
                let isPicture = clip.kind == .picture
                // Text without words (a table of numbers, a hash) gets no vector: it means nothing to the model, and
                // words find it (`SearchText.hasWords`).
                let vectorState: ClipVectorState = isPicture || SearchText.hasWords(clip.text) ? .waiting : .none
                try db.run("""
                    INSERT INTO clips(kind, hash, text, length, truncated, ocr_done, source_bundle, source_name,
                                      width, height, picture, copied_at, first_copied_at, vec_state)
                    VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """, [.text(clip.kind.rawValue), .text(clip.hash), .text(clip.text), .int(Int64(clip.length)),
                          .int(clip.isTruncated ? 1 : 0), .int(isPicture ? 0 : 1), .optional(clip.source.bundleID),
                          .optional(clip.source.name), clip.picture.map { .int(Int64($0.width)) } ?? .null,
                          clip.picture.map { .int(Int64($0.height)) } ?? .null, .optional(pictureName),
                          .double(now.timeIntervalSince1970), .double(now.timeIntervalSince1970),
                          .int(vectorState.rawValue)])
                let id = db.lastInsertID
                try db.run("INSERT INTO clip_words(rowid, body) VALUES(?, ?)",
                           [.int(id), .text(Self.words(text: clip.text, ocr: nil, sourceName: clip.source.name))])
                return id
            }
            return .added(id)
        } catch {
            if let pictureName { removePictureFiles(pictureName) }
            throw error
        }
    }

    /// Moves the clip holding content with `hash` to the top with its new source, bringing it back if it was just
    /// deleted: the same thing was copied again.
    ///
    /// - Returns: The clip, or nil when no clip holds that content.
    func moveToTop(hash: String, source: ClipboardSource, now: Date) throws -> ClipID? {
        let db = try liveDatabase()
        var existing: (id: ClipID, deleted: Bool)?
        try db.query("SELECT id, deleted_at IS NOT NULL FROM clips WHERE hash = ?", [.text(hash)]) {
            existing = ($0.int(0), $0.int(1) != 0)
        }
        guard let existing else { return nil }
        try db.run("""
            UPDATE clips SET copied_at = ?, source_bundle = ?, source_name = ?, deleted_at = NULL WHERE id = ?
            """, [.double(now.timeIntervalSince1970), .optional(source.bundleID), .optional(source.name),
                  .int(existing.id)])
        // The source app's name is searchable: write the words again with the new one.
        try rewriteWords(of: existing.id)
        if existing.deleted { invalidateVectors() }
        return existing.id
    }

    // MARK: Changing

    /// Pins or unpins a clip. A pinned clip never expires.
    func setPinned(_ id: ClipID, _ pinned: Bool) throws {
        try liveDatabase().run("UPDATE clips SET pinned = ? WHERE id = ?", [.int(pinned ? 1 : 0), .int(id)])
    }

    /// Moves a clip to the top, as copying it again would (DOKK wrote it back to the pasteboard).
    func moveToTop(_ id: ClipID, now: Date) throws {
        try liveDatabase().run("UPDATE clips SET copied_at = ? WHERE id = ?",
                               [.double(now.timeIntervalSince1970), .int(id)])
    }

    /// Hides a clip from every read and search until `restore` or `purgeDeleted`.
    func markDeleted(_ id: ClipID, now: Date) throws {
        try liveDatabase().run("UPDATE clips SET deleted_at = ? WHERE id = ? AND deleted_at IS NULL",
                               [.double(now.timeIntervalSince1970), .int(id)])
        invalidateVectors()
    }

    /// Brings back a clip `markDeleted` hid (Undo).
    func restore(_ id: ClipID) throws {
        try liveDatabase().run("UPDATE clips SET deleted_at = NULL WHERE id = ?", [.int(id)])
        invalidateVectors()
    }

    /// Removes deleted clips with their files: those deleted before `before`, or all of them when it's nil.
    ///
    /// - Returns: How many were removed.
    @discardableResult
    func purgeDeleted(before: Date?) throws -> Int {
        let db = try liveDatabase()
        var victims: [(ClipID, String?)] = []
        try db.query("SELECT id, picture FROM clips WHERE deleted_at IS NOT NULL AND deleted_at < ?",
                     [.double((before ?? .distantFuture).timeIntervalSince1970)]) {
            victims.append(($0.int(0), $0.text(1)))
        }
        try remove(victims)
        return victims.count
    }

    /// Removes one deleted clip with its files (its undo window passed). A clip brought back meanwhile stays.
    func purgeDeleted(_ id: ClipID) throws {
        let db = try liveDatabase()
        var victims: [(ClipID, String?)] = []
        try db.query("SELECT id, picture FROM clips WHERE id = ? AND deleted_at IS NOT NULL", [.int(id)]) {
            victims.append(($0.int(0), $0.text(1)))
        }
        try remove(victims)
    }

    /// Removes the clips that aren't pinned and were last copied before `cutoff`, with their files (retention).
    ///
    /// - Returns: How many were removed.
    @discardableResult
    func removeExpired(before cutoff: Date) throws -> Int {
        let db = try liveDatabase()
        var victims: [(ClipID, String?)] = []
        try db.query("SELECT id, picture FROM clips WHERE pinned = 0 AND copied_at < ?",
                     [.double(cutoff.timeIntervalSince1970)]) { victims.append(($0.int(0), $0.text(1))) }
        try remove(victims)
        if !victims.isEmpty { invalidateVectors() }
        return victims.count
    }

    /// Deletes the rows and words of `victims` (ID, picture file name) in one transaction, then their files.
    private func remove(_ victims: [(ClipID, String?)]) throws {
        guard !victims.isEmpty else { return }
        let db = try liveDatabase()
        let list = victims.map { String($0.0) }.joined(separator: ",")
        try db.transaction {
            try db.run("DELETE FROM clip_words WHERE rowid IN (\(list))")
            try db.run("DELETE FROM clips WHERE id IN (\(list))")
        }
        for case let (_, name?) in victims { removePictureFiles(name) }
    }

    // MARK: Processing

    /// Stores the text read in a picture (nil when it had none) and makes it searchable.
    func setOCR(_ id: ClipID, text: String?) throws {
        let db = try liveDatabase()
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines)
        try db.run("UPDATE clips SET ocr = ?, ocr_done = 1 WHERE id = ?",
                   [.optional(trimmed?.isEmpty == false ? trimmed : nil), .int(id)])
        try rewriteWords(of: id)
    }

    /// Stores a clip's meaning vector (768 L2-normalized floats).
    func setVector(_ id: ClipID, _ vector: [Float]) throws {
        guard vector.count == Vectors.dimension else { return try setNoVector(id) }
        try liveDatabase().run("UPDATE clips SET vec = ?, vec_state = ? WHERE id = ?",
                               [.blob(Vectors.half(vector)), .int(ClipVectorState.done.rawValue), .int(id)])
        invalidateVectors()
    }

    /// Marks a clip as one that gets no vector (the encoder can't read it): words still find it.
    func setNoVector(_ id: ClipID) throws {
        try liveDatabase().run("UPDATE clips SET vec_state = ? WHERE id = ?",
                               [.int(ClipVectorState.none.rawValue), .int(id)])
    }

    // MARK: Words

    /// What keyword search matches for a clip: its text, the text read in it, and the app it came from, normalized
    /// as Lookout's index keeps text (`SearchText`).
    static func words(text: String, ocr: String?, sourceName: String?) -> String {
        SearchText.normalized([text, ocr ?? "", sourceName ?? ""].filter { !$0.isEmpty }.joined(separator: "\n"))
    }

    private func rewriteWords(of id: ClipID) throws {
        let db = try liveDatabase()
        var body: String?
        try db.query("SELECT text, ocr, source_name FROM clips WHERE id = ?", [.int(id)]) {
            body = Self.words(text: $0.text(0) ?? "", ocr: $0.text(1), sourceName: $0.text(2))
        }
        guard let body else { return }
        try db.transaction {
            try db.run("DELETE FROM clip_words WHERE rowid = ?", [.int(id)])
            try db.run("INSERT INTO clip_words(rowid, body) VALUES(?, ?)", [.int(id), .text(body)])
        }
    }

    // MARK: Files

    nonisolated func pictureURL(_ name: String) -> URL {
        picturesFolder.appending(path: name + ".png", directoryHint: .notDirectory)
    }

    nonisolated func thumbnailURL(_ name: String) -> URL {
        picturesFolder.appending(path: name + "-thumb.png", directoryHint: .notDirectory)
    }

    private func removePictureFiles(_ name: String) {
        try? FileManager.default.removeItem(at: pictureURL(name))
        try? FileManager.default.removeItem(at: thumbnailURL(name))
    }

    // MARK: Vectors

    /// Drops the loaded vectors; the next meaning search loads them again.
    func invalidateVectors() {
        vectorPool = nil
    }

    /// Frees the loaded vectors (the panel closed). Word search needs none.
    func releaseVectors() {
        vectorPool = nil
    }
}

/// Where a clip stands with its meaning vector (`clips.vec_state`).
nonisolated enum ClipVectorState: Int64, Sendable {
    /// Waits for the query encoder (the model may not be there yet).
    case waiting = 0
    case done = 1
    /// Gets none: text without words, or a picture the encoder can't read.
    case none = 2
}
