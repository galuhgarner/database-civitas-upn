import Foundation
import SQLite3

public enum DatabaseError: LocalizedError {
    case openFailed(String)
    case queryFailed(String)
    case validationFailed(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let msg): return "Gagal membuka database: \(msg)"
        case .queryFailed(let msg): return "Kesalahan query database: \(msg)"
        case .validationFailed(let msg): return msg
        }
    }
}

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public final class DatabaseManager {
    public let dbURL: URL
    private var db: OpaquePointer?

    public static var defaultDBURL: URL {
        let appSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!
        return appSupport
            .appendingPathComponent("DatabaseUPN", isDirectory: true)
            .appendingPathComponent("civitas.db")
    }

    public init(dbURL: URL = DatabaseManager.defaultDBURL) throws {
        self.dbURL = dbURL
        try FileManager.default.createDirectory(
            at: dbURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try openConnection()
        try initSchema()
    }

    deinit {
        closeConnection()
    }

    private func openConnection() throws {
        if sqlite3_open(dbURL.path, &db) != SQLITE_OK {
            let msg = db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unknown error"
            throw DatabaseError.openFailed(msg)
        }
        try execute("PRAGMA foreign_keys = ON;")
    }

    private func closeConnection() {
        if let db {
            sqlite3_close(db)
            self.db = nil
        }
    }

    private func lastErrorMessage() -> String {
        db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unknown SQLite error"
    }

    private func execute(_ sql: String) throws {
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            let msg = errMsg.map { String(cString: $0) } ?? lastErrorMessage()
            sqlite3_free(errMsg)
            throw DatabaseError.queryFailed(msg)
        }
    }

    private func nowString() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return fmt.string(from: Date())
    }

    private func initSchema() throws {
        try execute(
            """
            CREATE TABLE IF NOT EXISTS civitas (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                peran TEXT NOT NULL,
                npm TEXT NOT NULL DEFAULT '',
                nama TEXT NOT NULL,
                jenis_kelamin TEXT NOT NULL,
                tanggal_lahir TEXT NOT NULL DEFAULT '',
                prodi TEXT NOT NULL DEFAULT '',
                fakultas TEXT NOT NULL DEFAULT '',
                angkatan TEXT NOT NULL DEFAULT '',
                no_hp TEXT NOT NULL DEFAULT '',
                email_upn TEXT NOT NULL DEFAULT '',
                sosial_ig TEXT NOT NULL DEFAULT '',
                sosial_tiktok TEXT NOT NULL DEFAULT '',
                sosial_linkedin TEXT NOT NULL DEFAULT '',
                tags TEXT NOT NULL DEFAULT '',
                catatan TEXT NOT NULL DEFAULT '',
                photo_path TEXT NOT NULL DEFAULT '',
                extra_data TEXT NOT NULL DEFAULT '{}',
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
            );
            """
        )

        try execute(
            """
            CREATE UNIQUE INDEX IF NOT EXISTS idx_civitas_npm_unique
            ON civitas(npm)
            WHERE TRIM(npm) != '';
            """
        )

        try execute("CREATE INDEX IF NOT EXISTS idx_civitas_nama ON civitas(nama);")

        // Auto-migrate photo_path for existing databases
        if try !columnExists("photo_path", in: "civitas") {
            try execute("ALTER TABLE civitas ADD COLUMN photo_path TEXT NOT NULL DEFAULT '';")
        }

        try execute(
            """
            CREATE TABLE IF NOT EXISTS emails (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                person_id INTEGER NOT NULL,
                label TEXT NOT NULL DEFAULT '',
                address TEXT NOT NULL,
                FOREIGN KEY (person_id) REFERENCES civitas(id) ON DELETE CASCADE
            );
            """
        )

        try execute(
            """
            CREATE TABLE IF NOT EXISTS addresses (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                person_id INTEGER NOT NULL,
                label TEXT NOT NULL DEFAULT '',
                address TEXT NOT NULL,
                FOREIGN KEY (person_id) REFERENCES civitas(id) ON DELETE CASCADE
            );
            """
        )
    }

    private func columnExists(_ column: String, in table: String) throws -> Bool {
        let sql = "PRAGMA table_info(\(table));"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let namePtr = sqlite3_column_text(stmt, 1),
               String(cString: namePtr) == column {
                return true
            }
        }
        return false
    }

    // MARK: - Profile Photos

    public var photosDirectoryURL: URL {
        dbURL.deletingLastPathComponent().appendingPathComponent("photos", isDirectory: true)
    }

    public func photoURL(for photoPath: String) -> URL? {
        let clean = photoPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let url = photosDirectoryURL.appendingPathComponent(clean)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public func savePhoto(from sourceURL: URL) throws -> String {
        try FileManager.default.createDirectory(at: photosDirectoryURL, withIntermediateDirectories: true)
        let ext = sourceURL.pathExtension.isEmpty ? "jpg" : sourceURL.pathExtension.lowercased()
        let fileName = "\(UUID().uuidString).\(ext)"
        let destURL = photosDirectoryURL.appendingPathComponent(fileName)
        try FileManager.default.copyItem(at: sourceURL, to: destURL)
        return fileName
    }

    // MARK: - Validation & Normalization

    public func validateAndNormalize(_ input: CivitasPerson) throws -> CivitasPerson {
        var person = input
        person.nama = person.nama.trimmingCharacters(in: .whitespacesAndNewlines)
        person.npm = person.npm.trimmingCharacters(in: .whitespacesAndNewlines)
        person.noHp = CivitasPerson.normalizeWhatsApp(person.noHp)

        if person.nama.isEmpty {
            throw DatabaseError.validationFailed("Nama lengkap wajib diisi.")
        }

        if person.peran == .mahasiswa {
            if person.npm.isEmpty {
                throw DatabaseError.validationFailed("NPM wajib diisi untuk Mahasiswa.")
            }
            guard person.npm.allSatisfy({ $0.isASCII && $0.isNumber }), person.npm.count >= 11 else {
                throw DatabaseError.validationFailed("NPM wajib berupa angka minimal 11 digit.")
            }
            person.emailUpn = CivitasPerson.generateStudentEmailUPN(from: person.npm)
            person.angkatan = CivitasPerson.deriveAngkatan(from: person.npm)
        } else {
            if !person.npm.isEmpty && !person.npm.allSatisfy({ $0.isASCII && $0.isNumber }) {
                throw DatabaseError.validationFailed("NIP hanya boleh berisi angka.")
            }
            person.emailUpn = person.emailUpn.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        if !person.npm.isEmpty {
            if let existing = try getPersonByNPM(person.npm), existing.id != person.id {
                throw DatabaseError.validationFailed("NPM '\(person.npm)' sudah terdaftar atas nama \(existing.nama).")
            }
        }

        person.emails = person.emails
            .map { EmailEntry(id: $0.id, label: $0.label.trimmingCharacters(in: .whitespacesAndNewlines), address: $0.address.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.address.isEmpty }

        person.addresses = person.addresses
            .map { AddressEntry(id: $0.id, label: $0.label.trimmingCharacters(in: .whitespacesAndNewlines), address: $0.address.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.address.isEmpty }

        return person
    }

    // MARK: - Civitas CRUD

    @discardableResult
    public func savePerson(_ input: CivitasPerson) throws -> Int64 {
        let person = try validateAndNormalize(input)
        let now = nowString()

        let extraJsonData = try JSONEncoder().encode(person.extraData)
        let extraJson = String(data: extraJsonData, encoding: .utf8) ?? "{}"

        try execute("BEGIN TRANSACTION;")
        do {
            let personId: Int64
            if person.id == 0 {
                let sql = """
                    INSERT INTO civitas (
                        peran, npm, nama, jenis_kelamin, tanggal_lahir,
                        prodi, fakultas, angkatan, no_hp, email_upn,
                        sosial_ig, sosial_tiktok, sosial_linkedin, tags, catatan,
                        photo_path, extra_data, created_at, updated_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                    """
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                    throw DatabaseError.queryFailed(lastErrorMessage())
                }
                defer { sqlite3_finalize(stmt) }

                let fields = [
                    person.peran.rawValue, person.npm, person.nama, person.jenisKelamin?.rawValue ?? "",
                    person.tanggalLahir, person.prodi, person.fakultas, person.angkatan,
                    person.noHp, person.emailUpn, person.sosialIg, person.sosialTiktok,
                    person.sosialLinkedin, person.tags, person.catatan, person.photoPath,
                    extraJson, now, now
                ]
                for (idx, val) in fields.enumerated() {
                    sqlite3_bind_text(stmt, Int32(idx + 1), val, -1, SQLITE_TRANSIENT)
                }
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.queryFailed(lastErrorMessage())
                }
                personId = sqlite3_last_insert_rowid(db)
            } else {
                let sql = """
                    UPDATE civitas SET
                        peran = ?, npm = ?, nama = ?, jenis_kelamin = ?, tanggal_lahir = ?,
                        prodi = ?, fakultas = ?, angkatan = ?, no_hp = ?, email_upn = ?,
                        sosial_ig = ?, sosial_tiktok = ?, sosial_linkedin = ?, tags = ?, catatan = ?,
                        photo_path = ?, extra_data = ?, updated_at = ?
                    WHERE id = ?;
                    """
                var stmt: OpaquePointer?
                guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                    throw DatabaseError.queryFailed(lastErrorMessage())
                }
                defer { sqlite3_finalize(stmt) }

                let fields = [
                    person.peran.rawValue, person.npm, person.nama, person.jenisKelamin?.rawValue ?? "",
                    person.tanggalLahir, person.prodi, person.fakultas, person.angkatan,
                    person.noHp, person.emailUpn, person.sosialIg, person.sosialTiktok,
                    person.sosialLinkedin, person.tags, person.catatan, person.photoPath,
                    extraJson, now
                ]
                for (idx, val) in fields.enumerated() {
                    sqlite3_bind_text(stmt, Int32(idx + 1), val, -1, SQLITE_TRANSIENT)
                }
                sqlite3_bind_int64(stmt, 19, person.id)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw DatabaseError.queryFailed(lastErrorMessage())
                }
                personId = person.id
            }

            try replaceEmails(person.emails, for: personId)
            try replaceAddresses(person.addresses, for: personId)
            try execute("COMMIT;")
            return personId
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    private func replaceEmails(_ emails: [EmailEntry], for personId: Int64) throws {
        let delSQL = "DELETE FROM emails WHERE person_id = ?;"
        var delStmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, delSQL, -1, &delStmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(delStmt) }
        sqlite3_bind_int64(delStmt, 1, personId)
        guard sqlite3_step(delStmt) == SQLITE_DONE else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }

        let insSQL = "INSERT INTO emails (person_id, label, address) VALUES (?, ?, ?);"
        for e in emails {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, insSQL, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.queryFailed(lastErrorMessage())
            }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, personId)
            sqlite3_bind_text(stmt, 2, e.label, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, e.address, -1, SQLITE_TRANSIENT)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw DatabaseError.queryFailed(lastErrorMessage())
            }
        }
    }

    private func replaceAddresses(_ addresses: [AddressEntry], for personId: Int64) throws {
        let delSQL = "DELETE FROM addresses WHERE person_id = ?;"
        var delStmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, delSQL, -1, &delStmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(delStmt) }
        sqlite3_bind_int64(delStmt, 1, personId)
        guard sqlite3_step(delStmt) == SQLITE_DONE else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }

        let insSQL = "INSERT INTO addresses (person_id, label, address) VALUES (?, ?, ?);"
        for a in addresses {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, insSQL, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.queryFailed(lastErrorMessage())
            }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, personId)
            sqlite3_bind_text(stmt, 2, a.label, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, a.address, -1, SQLITE_TRANSIENT)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw DatabaseError.queryFailed(lastErrorMessage())
            }
        }
    }

    public func deletePerson(id: Int64) throws {
        let sql = "DELETE FROM civitas WHERE id = ?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, id)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }
    }

    public func getPersonByNPM(_ npm: String) throws -> CivitasPerson? {
        let clean = npm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let sql = "SELECT * FROM civitas WHERE npm = ? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, clean, -1, SQLITE_TRANSIENT)
        if sqlite3_step(stmt) == SQLITE_ROW {
            return try hydratePerson(from: stmt)
        }
        return nil
    }

    public func getPersonByID(_ id: Int64) throws -> CivitasPerson? {
        let sql = "SELECT * FROM civitas WHERE id = ? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, id)
        if sqlite3_step(stmt) == SQLITE_ROW {
            return try hydratePerson(from: stmt)
        }
        return nil
    }

    public func listPeople(
        search: String = "",
        peran: Peran? = nil,
        prodi: String = "",
        angkatan: String = "",
        tag: String = "",
        sortBy: SortField = .nama,
        ascending: Bool = true
    ) throws -> [CivitasPerson] {
        var clauses: [String] = []
        var bindings: [String] = []

        let q = search.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            let like = "%\(q)%"
            clauses.append(
                """
                (
                    LOWER(c.nama) LIKE LOWER(?) OR
                    LOWER(c.npm) LIKE LOWER(?) OR
                    LOWER(c.prodi) LIKE LOWER(?) OR
                    LOWER(c.fakultas) LIKE LOWER(?) OR
                    LOWER(c.angkatan) LIKE LOWER(?) OR
                    LOWER(c.no_hp) LIKE LOWER(?) OR
                    LOWER(c.email_upn) LIKE LOWER(?) OR
                    LOWER(c.sosial_ig) LIKE LOWER(?) OR
                    LOWER(c.sosial_tiktok) LIKE LOWER(?) OR
                    LOWER(c.sosial_linkedin) LIKE LOWER(?) OR
                    LOWER(c.tags) LIKE LOWER(?) OR
                    LOWER(c.catatan) LIKE LOWER(?) OR
                    LOWER(c.extra_data) LIKE LOWER(?) OR
                    EXISTS (SELECT 1 FROM emails e WHERE e.person_id = c.id AND LOWER(e.address) LIKE LOWER(?)) OR
                    EXISTS (SELECT 1 FROM addresses a WHERE a.person_id = c.id AND LOWER(a.address) LIKE LOWER(?))
                )
                """
            )
            bindings.append(contentsOf: Array(repeating: like, count: 15))
        }

        if let peran {
            clauses.append("c.peran = ?")
            bindings.append(peran.rawValue)
        }
        if !prodi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            clauses.append("LOWER(c.prodi) = LOWER(?)")
            bindings.append(prodi.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if !angkatan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            clauses.append("c.angkatan = ?")
            bindings.append(angkatan.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if !tag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            clauses.append("LOWER(c.tags) LIKE LOWER(?)")
            bindings.append("%\(tag.trimmingCharacters(in: .whitespacesAndNewlines))%")
        }

        let whereSQL = clauses.isEmpty ? "" : "WHERE " + clauses.joined(separator: " AND ")
        let sortCol: String
        switch sortBy {
        case .nama: sortCol = "c.nama COLLATE NOCASE"
        case .npm: sortCol = "c.npm COLLATE NOCASE"
        case .angkatan: sortCol = "c.angkatan"
        case .prodi: sortCol = "c.prodi COLLATE NOCASE"
        case .updatedAt: sortCol = "c.updated_at"
        }
        let dir = ascending ? "ASC" : "DESC"
        let sql = "SELECT c.* FROM civitas c \(whereSQL) ORDER BY \(sortCol) \(dir);"

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        for (idx, val) in bindings.enumerated() {
            sqlite3_bind_text(stmt, Int32(idx + 1), val, -1, SQLITE_TRANSIENT)
        }

        var people: [CivitasPerson] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            people.append(try hydratePerson(from: stmt))
        }
        return people
    }

    private func hydratePerson(from stmt: OpaquePointer?) throws -> CivitasPerson {
        func colStr(_ idx: Int32) -> String {
            sqlite3_column_text(stmt, idx).map { String(cString: $0) } ?? ""
        }

        let id = sqlite3_column_int64(stmt, 0)
        let peran = Peran(rawValue: colStr(1)) ?? .mahasiswa
        let npm = colStr(2)
        let nama = colStr(3)
        let jk = JenisKelamin(rawValue: colStr(4))
        let tgl = colStr(5)
        let prodi = colStr(6)
        let fakultas = colStr(7)
        let angkatan = colStr(8)
        let noHp = colStr(9)
        let emailUpn = colStr(10)
        let ig = colStr(11)
        let tiktok = colStr(12)
        let linkedin = colStr(13)
        let tags = colStr(14)
        let catatan = colStr(15)
        let photoPath = colStr(16)
        let extraJson = colStr(17)
        let createdAt = colStr(18)
        let updatedAt = colStr(19)

        var extra: [String: String] = [:]
        if let data = extraJson.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([String: String].self, from: data) {
            extra = decoded
        }

        let emails = try fetchEmails(for: id)
        let addresses = try fetchAddresses(for: id)

        return CivitasPerson(
            id: id,
            peran: peran,
            npm: npm,
            nama: nama,
            jenisKelamin: jk,
            tanggalLahir: tgl,
            prodi: prodi,
            fakultas: fakultas,
            angkatan: angkatan,
            noHp: noHp,
            emailUpn: emailUpn,
            sosialIg: ig,
            sosialTiktok: tiktok,
            sosialLinkedin: linkedin,
            tags: tags,
            catatan: catatan,
            photoPath: photoPath,
            emails: emails,
            addresses: addresses,
            extraData: extra,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    private func fetchEmails(for personId: Int64) throws -> [EmailEntry] {
        let sql = "SELECT id, label, address FROM emails WHERE person_id = ? ORDER BY id ASC;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, personId)

        var list: [EmailEntry] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let id = sqlite3_column_int64(stmt, 0)
            let label = sqlite3_column_text(stmt, 1).map { String(cString: $0) } ?? ""
            let addr = sqlite3_column_text(stmt, 2).map { String(cString: $0) } ?? ""
            list.append(EmailEntry(id: id, label: label, address: addr))
        }
        return list
    }

    private func fetchAddresses(for personId: Int64) throws -> [AddressEntry] {
        let sql = "SELECT id, label, address FROM addresses WHERE person_id = ? ORDER BY id ASC;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, personId)

        var list: [AddressEntry] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let id = sqlite3_column_int64(stmt, 0)
            let label = sqlite3_column_text(stmt, 1).map { String(cString: $0) } ?? ""
            let addr = sqlite3_column_text(stmt, 2).map { String(cString: $0) } ?? ""
            list.append(AddressEntry(id: id, label: label, address: addr))
        }
        return list
    }

    // MARK: - Distinct Values & Stats

    public func distinctValues(for column: String) throws -> [String] {
        let allowed: Set<String> = ["prodi", "fakultas", "angkatan"]
        guard allowed.contains(column) else { return [] }
        let sql = "SELECT DISTINCT \(column) FROM civitas WHERE TRIM(\(column)) != '' ORDER BY \(column) COLLATE NOCASE ASC;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        var vals: [String] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let txt = sqlite3_column_text(stmt, 0) {
                vals.append(String(cString: txt))
            }
        }
        return vals
    }

    public func getStats() throws -> DatabaseStats {
        let all = try listPeople()
        let mhsCount = all.filter { $0.peran == .mahasiswa }.count
        let dosenCount = all.filter { $0.peran == .dosen }.count

        func group(_ extract: (CivitasPerson) -> String) -> [(label: String, count: Int)] {
            var counts: [String: Int] = [:]
            for p in all {
                let raw = extract(p).trimmingCharacters(in: .whitespacesAndNewlines)
                let key = raw.isEmpty ? "(Belum diisi)" : raw
                counts[key, default: 0] += 1
            }
            return counts
                .map { (label: $0.key, count: $0.value) }
                .sorted { $0.count != $1.count ? $0.count > $1.count : $0.label < $1.label }
        }

        return DatabaseStats(
            totalOrang: all.count,
            totalMahasiswa: mhsCount,
            totalDosen: dosenCount,
            byProdi: group(\.prodi),
            byAngkatan: group(\.angkatan)
        )
    }

    // MARK: - Backup & Restore

    public func backup(to destinationURL: URL) throws {
        try FileManager.default.createDirectory(
            at: destinationURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        try FileManager.default.copyItem(at: dbURL, to: destinationURL)
    }

    public func restore(from sourceURL: URL) throws {
        guard FileManager.default.fileExists(atPath: sourceURL.path) else {
            throw DatabaseError.validationFailed("File backup tidak ditemukan.")
        }
        closeConnection()
        if FileManager.default.fileExists(atPath: dbURL.path) {
            try FileManager.default.removeItem(at: dbURL)
        }
        try FileManager.default.copyItem(at: sourceURL, to: dbURL)
        try openConnection()
        try initSchema()
    }
}
