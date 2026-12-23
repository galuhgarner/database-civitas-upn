import Foundation

public enum TextDelimiter: String, CaseIterable, Identifiable {
    case auto = "Otomatis"
    case tab = "Tab (Excel)"
    case comma = "Koma (,)"
    case semicolon = "Titik Koma (;)"

    public var id: String { rawValue }
}

public enum ImportFieldTarget: Hashable, Identifiable {
    case skip
    case createNew
    case standard(String)

    public var id: String {
        switch self {
        case .skip: return "__skip__"
        case .createNew: return "__create_new__"
        case .standard(let k): return "std:\(k)"
        }
    }

    public static func allTargets() -> [(target: ImportFieldTarget, label: String)] {
        [
            (.skip, "— Lewati Kolom —"),
            (.createNew, "➕ Buat Kolom Baru..."),
            (.standard("peran"), "Peran (Mahasiswa / Dosen)"),
            (.standard("npm"), "NPM / NIP"),
            (.standard("nama"), "Nama Lengkap"),
            (.standard("jenis_kelamin"), "Jenis Kelamin"),
            (.standard("tanggal_lahir"), "Tanggal Lahir"),
            (.standard("prodi"), "Program Studi"),
            (.standard("fakultas"), "Fakultas"),
            (.standard("angkatan"), "Angkatan"),
            (.standard("no_hp"), "WhatsApp"),
            (.standard("email_upn"), "Email UPN"),
            (.standard("emails"), "Email Tambahan"),
            (.standard("addresses"), "Alamat"),
            (.standard("sosial_ig"), "Instagram"),
            (.standard("sosial_tiktok"), "TikTok"),
            (.standard("sosial_linkedin"), "LinkedIn"),
            (.standard("tags"), "Tags"),
            (.standard("catatan"), "Catatan"),
        ]
    }
}

public struct ImportSummary {
    public var inserted: Int = 0
    public var updated: Int = 0
    public var skipped: Int = 0
    public var errors: [String] = []
}

public enum IOHandler {
    // MARK: - Text & CSV Parsing

    public static func detectDelimiter(in text: String) -> Character {
        let firstLine = text
            .components(separatedBy: .newlines)
            .first { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? ""
        if firstLine.contains("\t") { return "\t" }
        let commaCount = firstLine.filter { $0 == "," }.count
        let semiCount = firstLine.filter { $0 == ";" }.count
        return semiCount > commaCount ? ";" : ","
    }

    public static func parseDelimitedText(_ text: String, delimiter: TextDelimiter = .auto) -> [[String]] {
        let sep: Character
        switch delimiter {
        case .auto: sep = detectDelimiter(in: text)
        case .tab: sep = "\t"
        case .comma: sep = ","
        case .semicolon: sep = ";"
        }

        let clean = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var rows: [[String]] = []
        var currentRow: [String] = []
        var currentField = ""
        var inQuotes = false
        let chars = Array(clean)
        var i = 0

        while i < chars.count {
            let ch = chars[i]
            if inQuotes {
                if ch == "\"" {
                    if i + 1 < chars.count && chars[i + 1] == "\"" {
                        currentField.append("\"")
                        i += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    currentField.append(ch)
                }
            } else {
                if ch == "\"" && currentField.isEmpty {
                    inQuotes = true
                } else if ch == sep {
                    currentRow.append(currentField.trimmingCharacters(in: .whitespaces))
                    currentField = ""
                } else if ch == "\n" {
                    currentRow.append(currentField.trimmingCharacters(in: .whitespaces))
                    if currentRow.contains(where: { !$0.isEmpty }) {
                        rows.append(currentRow)
                    }
                    currentRow = []
                    currentField = ""
                } else {
                    currentField.append(ch)
                }
            }
            i += 1
        }

        if !currentField.isEmpty || !currentRow.isEmpty {
            currentRow.append(currentField.trimmingCharacters(in: .whitespaces))
            if currentRow.contains(where: { !$0.isEmpty }) {
                rows.append(currentRow)
            }
        }
        return rows
    }

    public static func guessMapping(headers: [String]) -> [Int: ImportFieldTarget] {
        let lookup: [String: ImportFieldTarget] = [
            "peran": .standard("peran"), "role": .standard("peran"),
            "npm": .standard("npm"), "nim": .standard("npm"), "nip": .standard("npm"), "npm / nip": .standard("npm"),
            "nama": .standard("nama"), "nama lengkap": .standard("nama"), "name": .standard("nama"),
            "jenis_kelamin": .standard("jenis_kelamin"), "jenis kelamin": .standard("jenis_kelamin"), "jk": .standard("jenis_kelamin"), "gender": .standard("jenis_kelamin"),
            "tanggal_lahir": .standard("tanggal_lahir"), "tanggal lahir": .standard("tanggal_lahir"), "tgl lahir": .standard("tanggal_lahir"),
            "prodi": .standard("prodi"), "program studi": .standard("prodi"), "jurusan": .standard("prodi"),
            "fakultas": .standard("fakultas"),
            "angkatan": .standard("angkatan"),
            "no_hp": .standard("no_hp"), "no hp": .standard("no_hp"), "hp": .standard("no_hp"), "whatsapp": .standard("no_hp"), "wa": .standard("no_hp"), "no. hp / whatsapp": .standard("no_hp"),
            "email_upn": .standard("email_upn"), "email upn": .standard("email_upn"),
            "email": .standard("emails"), "emails": .standard("emails"), "email tambahan": .standard("emails"),
            "alamat": .standard("addresses"), "addresses": .standard("addresses"), "domisili": .standard("addresses"),
            "sosial_ig": .standard("sosial_ig"), "ig": .standard("sosial_ig"), "instagram": .standard("sosial_ig"),
            "sosial_tiktok": .standard("sosial_tiktok"), "tiktok": .standard("sosial_tiktok"),
            "sosial_linkedin": .standard("sosial_linkedin"), "linkedin": .standard("sosial_linkedin"),
            "tags": .standard("tags"), "tag": .standard("tags"),
            "catatan": .standard("catatan"), "note": .standard("catatan"),
        ]

        var map: [Int: ImportFieldTarget] = [:]
        for (idx, h) in headers.enumerated() {
            let norm = h.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            map[idx] = lookup[norm] ?? .skip
        }
        return map
    }

    // MARK: - Import Execution

    public static func importRows(
        _ rows: [[String]],
        mapping: [Int: ImportFieldTarget],
        customColumnNames: [Int: String] = [:],
        hasHeaderRow: Bool,
        updateExisting: Bool,
        into db: DatabaseManager
    ) -> ImportSummary {
        var summary = ImportSummary()
        let startIndex = hasHeaderRow ? 1 : 0
        guard rows.count > startIndex else { return summary }

        for idx in startIndex..<rows.count {
            let row = rows[idx]
            if !row.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) {
                continue
            }

            var person = CivitasPerson()
            var newEmails: [EmailEntry] = []
            var newAddresses: [AddressEntry] = []

            for (colIdx, target) in mapping {
                guard colIdx < row.count else { continue }
                let val = row[colIdx].trimmingCharacters(in: .whitespacesAndNewlines)
                if val.isEmpty { continue }

                switch target {
                case .skip:
                    break
                case .createNew:
                    let fallbackHeader = (hasHeaderRow && colIdx < rows[0].count) ? rows[0][colIdx] : ""
                    let colName = (customColumnNames[colIdx] ?? fallbackHeader).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !colName.isEmpty {
                        person.extraData[colName] = val
                    }
                case .standard(let key):
                    switch key {
                    case "peran":
                        person.peran = val.lowercased().contains("dos") ? .dosen : .mahasiswa
                    case "npm":
                        person.npm = val
                    case "nama":
                        person.nama = val
                    case "jenis_kelamin":
                        let low = val.lowercased()
                        if low.hasPrefix("p") {
                            person.jenisKelamin = .perempuan
                        } else if low.hasPrefix("l") {
                            person.jenisKelamin = .lakiLaki
                        }
                    case "tanggal_lahir":
                        person.tanggalLahir = val
                    case "prodi":
                        person.prodi = val
                    case "fakultas":
                        person.fakultas = val
                    case "angkatan":
                        person.angkatan = val
                    case "no_hp":
                        person.noHp = val
                    case "email_upn":
                        person.emailUpn = val
                    case "emails":
                        let parts = val.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                        for p in parts {
                            newEmails.append(parseLabeledEntry(p).toEmail())
                        }
                    case "addresses":
                        let parts = val.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                        for p in parts {
                            newAddresses.append(parseLabeledEntry(p).toAddress())
                        }
                    case "sosial_ig":
                        person.sosialIg = val
                    case "sosial_tiktok":
                        person.sosialTiktok = val
                    case "sosial_linkedin":
                        person.sosialLinkedin = val
                    case "tags":
                        person.tags = val
                    case "catatan":
                        person.catatan = val
                    default:
                        break
                    }
                }
            }

            person.emails = newEmails
            person.addresses = newAddresses

            do {
                let existingMatch: CivitasPerson?
                if !person.npm.isEmpty {
                    existingMatch = try db.getPersonByNPM(person.npm)
                } else if person.peran == .dosen {
                    existingMatch = try db.listPeople(peran: .dosen).first {
                        $0.nama.caseInsensitiveCompare(person.nama) == .orderedSame
                    }
                } else {
                    existingMatch = nil
                }

                if let existing = existingMatch {
                    if updateExisting {
                        var merged = existing
                        merged.peran = person.peran
                        if !person.nama.isEmpty { merged.nama = person.nama }
                        if let jk = person.jenisKelamin { merged.jenisKelamin = jk }
                        if !person.tanggalLahir.isEmpty { merged.tanggalLahir = person.tanggalLahir }
                        if !person.prodi.isEmpty { merged.prodi = person.prodi }
                        if !person.fakultas.isEmpty { merged.fakultas = person.fakultas }
                        if !person.angkatan.isEmpty { merged.angkatan = person.angkatan }
                        if !person.noHp.isEmpty { merged.noHp = person.noHp }
                        if !person.emailUpn.isEmpty { merged.emailUpn = person.emailUpn }
                        if !person.sosialIg.isEmpty { merged.sosialIg = person.sosialIg }
                        if !person.sosialTiktok.isEmpty { merged.sosialTiktok = person.sosialTiktok }
                        if !person.sosialLinkedin.isEmpty { merged.sosialLinkedin = person.sosialLinkedin }
                        if !person.tags.isEmpty { merged.tags = person.tags }
                        if !person.catatan.isEmpty { merged.catatan = person.catatan }
                        if !person.emails.isEmpty { merged.emails = person.emails }
                        if !person.addresses.isEmpty { merged.addresses = person.addresses }
                        for (k, v) in person.extraData { merged.extraData[k] = v }

                        try db.savePerson(merged)
                        summary.updated += 1
                    } else {
                        summary.skipped += 1
                    }
                } else {
                    try db.savePerson(person)
                    summary.inserted += 1
                }
            } catch {
                summary.errors.append("Baris \(idx + 1): \(error.localizedDescription)")
            }
        }

        return summary
    }

    private struct LabeledRaw {
        let label: String
        let value: String
        func toEmail() -> EmailEntry { EmailEntry(label: label, address: value) }
        func toAddress() -> AddressEntry { AddressEntry(label: label, address: value) }
    }

    private static func parseLabeledEntry(_ raw: String) -> LabeledRaw {
        if let colonIdx = raw.firstIndex(of: ":"), raw.distance(from: raw.startIndex, to: colonIdx) < 20 {
            let lbl = String(raw[..<colonIdx]).trimmingCharacters(in: .whitespaces)
            let val = String(raw[raw.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
            if !val.isEmpty { return LabeledRaw(label: lbl, value: val) }
        }
        return LabeledRaw(label: "", value: raw)
    }

    // MARK: - Export Table Builder

    public static func buildExportTable(people: [CivitasPerson]) -> [[String]] {
        let extraKeys = Array(Set(people.flatMap { $0.extraData.keys })).sorted()
        var headers = [
            "Peran", "NPM / NIP", "Nama Lengkap", "Jenis Kelamin", "Tanggal Lahir",
            "Program Studi", "Fakultas", "Angkatan", "WhatsApp", "Email UPN",
            "Email Tambahan", "Alamat", "Instagram", "TikTok", "LinkedIn", "Tags", "Catatan"
        ]
        headers.append(contentsOf: extraKeys)

        var table: [[String]] = [headers]
        for p in people {
            let emailStr = p.emails.map { $0.label.isEmpty ? $0.address : "\($0.label): \($0.address)" }.joined(separator: " | ")
            let addrStr = p.addresses.map { $0.label.isEmpty ? $0.address : "\($0.label): \($0.address)" }.joined(separator: " | ")
            var row = [
                p.peran.rawValue, p.npm, p.nama, p.jenisKelamin?.rawValue ?? "", p.tanggalLahir,
                p.prodi, p.fakultas, p.angkatan, p.noHp, p.emailUpn,
                emailStr, addrStr, p.sosialIg, p.sosialTiktok, p.sosialLinkedin, p.tags, p.catatan
            ]
            for key in extraKeys {
                row.append(p.extraData[key] ?? "")
            }
            table.append(row)
        }
        return table
    }

    // MARK: - CSV Export & Import

    public static func exportCSV(people: [CivitasPerson], to url: URL) throws {
        let rows = buildExportTable(people: people)
        let lines = rows.map { row in
            row.map { cell -> String in
                let escaped = cell.replacingOccurrences(of: "\"", with: "\"\"")
                return "\"\(escaped)\""
            }.joined(separator: ",")
        }
        let content = "\u{FEFF}" + lines.joined(separator: "\n")
        try content.write(to: url, atomically: true, encoding: .utf8)
    }

    public static func readRowsFromFile(url: URL) throws -> [[String]] {
        let ext = url.pathExtension.lowercased()
        if ext == "csv" || ext == "txt" {
            let content = try String(contentsOf: url, encoding: .utf8)
            return parseDelimitedText(content, delimiter: .auto)
        } else if ext == "xlsx" {
            return try readXLSX(from: url)
        } else {
            throw DatabaseError.validationFailed("Format file tidak didukung. Gunakan .csv atau .xlsx.")
        }
    }

    // MARK: - Native Pure-Swift XLSX Writer & Reader

    public static func exportXLSX(people: [CivitasPerson], to url: URL) throws {
        let rows = buildExportTable(people: people)
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("xlsx_exp_\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        try FileManager.default.createDirectory(at: tempDir.appendingPathComponent("_rels"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: tempDir.appendingPathComponent("xl/_rels"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: tempDir.appendingPathComponent("xl/worksheets"), withIntermediateDirectories: true)

        let contentTypes = """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
              <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
              <Default Extension="xml" ContentType="application/xml"/>
              <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
              <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
            </Types>
            """
        try contentTypes.write(to: tempDir.appendingPathComponent("[Content_Types].xml"), atomically: true, encoding: .utf8)

        let rootRels = """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
              <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
            </Relationships>
            """
        try rootRels.write(to: tempDir.appendingPathComponent("_rels/.rels"), atomically: true, encoding: .utf8)

        let workbook = """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
              <sheets>
                <sheet name="Civitas UPN" sheetId="1" r:id="rId1"/>
              </sheets>
            </workbook>
            """
        try workbook.write(to: tempDir.appendingPathComponent("xl/workbook.xml"), atomically: true, encoding: .utf8)

        let wbRels = """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
              <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
            </Relationships>
            """
        try wbRels.write(to: tempDir.appendingPathComponent("xl/_rels/workbook.xml.rels"), atomically: true, encoding: .utf8)

        var sheetXML = """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
              <sheetData>
            """
        for (rIdx, row) in rows.enumerated() {
            let rNum = rIdx + 1
            sheetXML += "<row r=\"\(rNum)\">"
            for (cIdx, val) in row.enumerated() {
                let colRef = "\(excelColumnName(cIdx))\(rNum)"
                let escaped = xmlEscape(val)
                sheetXML += "<c r=\"\(colRef)\" t=\"inlineStr\"><is><t>\(escaped)</t></is></c>"
            }
            sheetXML += "</row>"
        }
        sheetXML += "</sheetData></worksheet>"
        try sheetXML.write(to: tempDir.appendingPathComponent("xl/worksheets/sheet1.xml"), atomically: true, encoding: .utf8)

        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        proc.currentDirectoryURL = tempDir
        proc.arguments = ["-rq", url.path, "."]
        try proc.run()
        proc.waitUntilExit()
        if proc.terminationStatus != 0 {
            throw DatabaseError.validationFailed("Gagal membuat file Excel (.xlsx).")
        }
    }

    public static func readXLSX(from url: URL) throws -> [[String]] {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("xlsx_imp_\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        proc.arguments = ["-qq", url.path, "-d", tempDir.path]
        try proc.run()
        proc.waitUntilExit()
        if proc.terminationStatus != 0 {
            throw DatabaseError.validationFailed("Gagal membaca file Excel (.xlsx).")
        }

        var sharedStrings: [String] = []
        let ssURL = tempDir.appendingPathComponent("xl/sharedStrings.xml")
        if FileManager.default.fileExists(atPath: ssURL.path) {
            let ssData = try Data(contentsOf: ssURL)
            let ssParser = SharedStringsParser()
            sharedStrings = ssParser.parse(data: ssData)
        }

        let sheetURL = tempDir.appendingPathComponent("xl/worksheets/sheet1.xml")
        guard FileManager.default.fileExists(atPath: sheetURL.path) else {
            throw DatabaseError.validationFailed("Worksheet utama tidak ditemukan di file .xlsx.")
        }
        let sheetData = try Data(contentsOf: sheetURL)
        let sheetParser = WorksheetParser(sharedStrings: sharedStrings)
        return sheetParser.parse(data: sheetData)
    }

    private static func excelColumnName(_ index: Int) -> String {
        var idx = index
        var name = ""
        while idx >= 0 {
            let rem = idx % 26
            name = String(UnicodeScalar(65 + rem)!) + name
            idx = (idx / 26) - 1
        }
        return name
    }

    private static func xmlEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }
}

private final class SharedStringsParser: NSObject, XMLParserDelegate {
    private var strings: [String] = []
    private var current = ""
    private var inSI = false
    private var inT = false

    func parse(data: Data) -> [String] {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
        return strings
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes: [String: String]) {
        if elementName == "si" {
            inSI = true
            current = ""
        } else if elementName == "t" && inSI {
            inT = true
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inT { current += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "t" {
            inT = false
        } else if elementName == "si" {
            inSI = false
            strings.append(current)
        }
    }
}

private final class WorksheetParser: NSObject, XMLParserDelegate {
    private let sharedStrings: [String]
    private var rows: [[String]] = []
    private var currentRow: [Int: String] = [:]
    private var currentColIdx = 0
    private var currentType = ""
    private var currentVal = ""
    private var inV = false
    private var inT = false

    init(sharedStrings: [String]) {
        self.sharedStrings = sharedStrings
    }

    func parse(data: Data) -> [[String]] {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
        return rows
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes: [String: String]) {
        if elementName == "row" {
            currentRow = [:]
        } else if elementName == "c" {
            currentType = attributes["t"] ?? ""
            currentVal = ""
            if let ref = attributes["r"] {
                currentColIdx = colIndex(from: ref)
            }
        } else if elementName == "v" {
            inV = true
        } else if elementName == "t" {
            inT = true
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inV || inT { currentVal += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "v" {
            inV = false
        } else if elementName == "t" {
            inT = false
        } else if elementName == "c" {
            let finalVal: String
            if currentType == "s", let idx = Int(currentVal), idx >= 0 && idx < sharedStrings.count {
                finalVal = sharedStrings[idx]
            } else {
                finalVal = currentVal
            }
            currentRow[currentColIdx] = finalVal
            currentColIdx += 1
        } else if elementName == "row" {
            if let maxCol = currentRow.keys.max() {
                var arr = Array(repeating: "", count: maxCol + 1)
                for (k, v) in currentRow { arr[k] = v }
                if arr.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) {
                    rows.append(arr)
                }
            }
        }
    }

    private func colIndex(from ref: String) -> Int {
        var col = 0
        for ch in ref.uppercased() {
            if ch >= "A" && ch <= "Z" {
                col = col * 26 + Int(ch.asciiValue! - 64)
            } else {
                break
            }
        }
        return max(0, col - 1)
    }
}
