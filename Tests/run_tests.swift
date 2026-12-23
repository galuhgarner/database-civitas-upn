import Foundation

func assertTrue(_ cond: Bool, _ msg: String) {
    if !cond {
        fputs("ASSERTION FAILED: \(msg)\n", stderr)
        exit(1)
    }
}

func runTests() throws {
    let tempDir = FileManager.default.temporaryDirectory
        .appendingPathComponent("db_upn_tests_\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let db = try DatabaseManager(dbURL: tempDir.appendingPathComponent("test.db"))

    // 1. Mahasiswa requires NPM and auto-generates email_upn
    var mhs = CivitasPerson(
        peran: .mahasiswa,
        npm: "02308101001",
        nama: "Budi Santoso",
        jenisKelamin: .lakiLaki,
        prodi: "Informatika",
        angkatan: "2023",
        noHp: "0812-abc 3456 7890",
        sosialIg: "@budis",
        tags: "himpunan, satu-kelas",
        catatan: "Satu kelompok basis data",
        emails: [EmailEntry(label: "Pribadi", address: "budi@gmail.com")],
        addresses: [
            AddressEntry(label: "Kos", address: "Jl. Rungkut Madya 10"),
            AddressEntry(label: "Asal", address: "Sidoarjo")
        ]
    )
    let mhsID = try db.savePerson(mhs)
    guard let fetchedMhs = try db.getPersonByID(mhsID) else {
        assertTrue(false, "Mahasiswa not found")
        return
    }
    assertTrue(fetchedMhs.npm == "02308101001", "NPM leading zero preserved")
    assertTrue(fetchedMhs.noHp == "6281234567890", "WhatsApp normalized from 08-prefixed without spaces/dashes")
    assertTrue(CivitasPerson.normalizeWhatsApp("812-3456 7890") == "6281234567890", "WhatsApp normalized from 8-prefixed without 0")
    assertTrue(fetchedMhs.emailUpn == "02308101001@student.upnjatim.ac.id", "Email UPN auto-generated")
    assertTrue(fetchedMhs.emails.count == 1, "Multi-email saved")
    assertTrue(fetchedMhs.addresses.count == 2, "Multi-address saved")

    // Duplicate NPM rejected
    mhs.id = 0
    var threwDup = false
    do { _ = try db.savePerson(mhs) } catch { threwDup = true }
    assertTrue(threwDup, "Duplicate NPM rejected")

    // Mahasiswa without NPM or < 11 digits rejected
    var threwNoNPM = false
    do { _ = try db.savePerson(CivitasPerson(peran: .mahasiswa, npm: "", nama: "Tanpa NPM", jenisKelamin: .perempuan)) } catch { threwNoNPM = true }
    assertTrue(threwNoNPM, "Mahasiswa without NPM rejected")

    var threwShortNPM = false
    do { _ = try db.savePerson(CivitasPerson(peran: .mahasiswa, npm: "1234567890", nama: "NPM Pendek", jenisKelamin: .perempuan)) } catch { threwShortNPM = true }
    assertTrue(threwShortNPM, "Mahasiswa with < 11 digit NPM rejected")

    // Multiple Dosen with empty NPM and manual email_upn allowed
    _ = try db.savePerson(CivitasPerson(peran: .dosen, npm: "", nama: "Dr. Andi Wijaya", jenisKelamin: .lakiLaki, prodi: "Informatika", emailUpn: "andi.wijaya@upnjatim.ac.id"))
    _ = try db.savePerson(CivitasPerson(peran: .dosen, npm: "", nama: "Ratna Sari, M.Kom", jenisKelamin: .perempuan, prodi: "Sistem Informasi", emailUpn: "ratna.sari@upnjatim.ac.id"))

    assertTrue(try db.listPeople(search: "Rungkut").count == 1, "Search multi-address")
    assertTrue(try db.listPeople(search: "budi@gmail.com").count == 1, "Search multi-email")
    assertTrue(try db.listPeople(peran: .dosen).count == 2, "Filter Dosen")

    let stats = try db.getStats()
    assertTrue(stats.totalOrang == 3 && stats.totalMahasiswa == 1 && stats.totalDosen == 2, "Stats match")

    // 2. Kolom Tambahan via Paste Tab/Comma text + Create New Column, XLSX & CSV round-trip
    let pasted = "Nama Lengkap\tNPM\tProgram Studi\tAsal SMA\nSiti Aminah\t24081010099\tSistem Informasi\tSMAN 5 Surabaya"
    let rows = IOHandler.parseDelimitedText(pasted, delimiter: .auto)
    assertTrue(rows.count == 2, "Paste text parsed into 2 rows")
    var mapping = IOHandler.guessMapping(headers: rows[0])
    mapping[3] = .createNew
    let summary = IOHandler.importRows(rows, mapping: mapping, customColumnNames: [3: "Asal SMA"], hasHeaderRow: true, updateExisting: false, into: db)
    assertTrue(summary.inserted == 1 && summary.errors.isEmpty, "Paste import succeeded")

    let siti = try db.getPersonByNPM("24081010099")
    assertTrue(siti?.jenisKelamin == nil, "Optional jenis_kelamin stays nil when omitted")
    assertTrue(siti?.extraData["Asal SMA"] == "SMAN 5 Surabaya", "Kolom Tambahan imported via createNew")
    assertTrue(siti?.emailUpn == "24081010099@student.upnjatim.ac.id", "Email UPN generated on import")
    assertTrue(siti?.angkatan == "2024", "Angkatan derived from first 2 digits of NPM")

    let xlsxURL = tempDir.appendingPathComponent("export.xlsx")
    let csvURL = tempDir.appendingPathComponent("export.csv")
    let all = try db.listPeople()
    try IOHandler.exportXLSX(people: all, to: xlsxURL)
    try IOHandler.exportCSV(people: all, to: csvURL)
    assertTrue(FileManager.default.fileExists(atPath: xlsxURL.path), "XLSX exported")
    assertTrue(FileManager.default.fileExists(atPath: csvURL.path), "CSV exported")

    try db.deletePerson(id: siti!.id)
    assertTrue(try db.getPersonByNPM("24081010099") == nil, "Deleted person")

    let readRows = try IOHandler.readRowsFromFile(url: xlsxURL)
    var xlsxMap = IOHandler.guessMapping(headers: readRows[0])
    if let asalIdx = readRows[0].firstIndex(of: "Asal SMA") {
        xlsxMap[asalIdx] = .createNew
    }
    let reimport = IOHandler.importRows(readRows, mapping: xlsxMap, hasHeaderRow: true, updateExisting: false, into: db)
    assertTrue(reimport.inserted == 1, "Re-imported from XLSX")

    let restored = try db.getPersonByNPM("24081010099")
    assertTrue(restored?.extraData["Asal SMA"] == "SMAN 5 Surabaya", "Kolom Tambahan preserved in XLSX round-trip")

    // 3. Profile photo save & persistence
    let sampleImg = tempDir.appendingPathComponent("avatar.png")
    try Data([0x89, 0x50, 0x4E, 0x47]).write(to: sampleImg)
    let savedPhotoName = try db.savePhoto(from: sampleImg)
    var withPhoto = restored!
    withPhoto.photoPath = savedPhotoName
    _ = try db.savePerson(withPhoto)
    let reloadedPhoto = try db.getPersonByNPM("24081010099")
    assertTrue(reloadedPhoto?.photoPath == savedPhotoName, "Photo path saved")
    assertTrue(db.photoURL(for: savedPhotoName) != nil, "Photo file exists in photos dir")

    print("ALL SWIFT CORE & IO TESTS PASSED (16/16 assertions)")
}

@main
struct TestRunner {
    static func main() throws {
        try runTests()
    }
}
