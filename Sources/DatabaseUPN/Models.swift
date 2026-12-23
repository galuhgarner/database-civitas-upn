import Foundation

public enum Peran: String, CaseIterable, Codable, Identifiable {
    case mahasiswa = "Mahasiswa"
    case dosen = "Dosen"

    public var id: String { rawValue }
}

public enum JenisKelamin: String, CaseIterable, Codable, Identifiable {
    case lakiLaki = "Laki-laki"
    case perempuan = "Perempuan"

    public var id: String { rawValue }
}

public struct EmailEntry: Identifiable, Hashable, Codable {
    public var id: Int64?
    public var label: String
    public var address: String

    public init(id: Int64? = nil, label: String = "", address: String = "") {
        self.id = id
        self.label = label
        self.address = address
    }
}

public struct AddressEntry: Identifiable, Hashable, Codable {
    public var id: Int64?
    public var label: String
    public var address: String

    public init(id: Int64? = nil, label: String = "", address: String = "") {
        self.id = id
        self.label = label
        self.address = address
    }
}

public struct CivitasPerson: Identifiable, Hashable, Codable {
    public var id: Int64
    public var peran: Peran
    public var npm: String
    public var nama: String
    public var jenisKelamin: JenisKelamin?
    public var tanggalLahir: String
    public var prodi: String
    public var fakultas: String
    public var angkatan: String
    public var noHp: String
    public var emailUpn: String
    public var sosialIg: String
    public var sosialTiktok: String
    public var sosialLinkedin: String
    public var tags: String
    public var catatan: String
    public var photoPath: String
    public var emails: [EmailEntry]
    public var addresses: [AddressEntry]
    public var extraData: [String: String]
    public var createdAt: String
    public var updatedAt: String

    public init(
        id: Int64 = 0,
        peran: Peran = .mahasiswa,
        npm: String = "",
        nama: String = "",
        jenisKelamin: JenisKelamin? = nil,
        tanggalLahir: String = "",
        prodi: String = "",
        fakultas: String = "",
        angkatan: String = "",
        noHp: String = "",
        emailUpn: String = "",
        sosialIg: String = "",
        sosialTiktok: String = "",
        sosialLinkedin: String = "",
        tags: String = "",
        catatan: String = "",
        photoPath: String = "",
        emails: [EmailEntry] = [],
        addresses: [AddressEntry] = [],
        extraData: [String: String] = [:],
        createdAt: String = "",
        updatedAt: String = ""
    ) {
        self.id = id
        self.peran = peran
        self.npm = npm
        self.nama = nama
        self.jenisKelamin = jenisKelamin
        self.tanggalLahir = tanggalLahir
        self.prodi = prodi
        self.fakultas = fakultas
        self.angkatan = angkatan
        self.noHp = noHp
        self.emailUpn = emailUpn
        self.sosialIg = sosialIg
        self.sosialTiktok = sosialTiktok
        self.sosialLinkedin = sosialLinkedin
        self.tags = tags
        self.catatan = catatan
        self.photoPath = photoPath
        self.emails = emails
        self.addresses = addresses
        self.extraData = extraData
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public static func generateStudentEmailUPN(from npm: String) -> String {
        let trimmed = npm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        return "\(trimmed)@student.upnjatim.ac.id"
    }

    public static func deriveAngkatan(from npm: String) -> String {
        let digits = String(npm.filter { $0.isASCII && $0.isNumber })
        guard digits.count >= 2 else { return "" }
        return "20" + digits.prefix(2)
    }

    public static func normalizeWhatsApp(_ raw: String) -> String {
        var cleaned = String(raw.filter { $0.isASCII && $0.isNumber })
        guard !cleaned.isEmpty else { return "" }
        if cleaned.hasPrefix("08") {
            cleaned = "62" + cleaned.dropFirst()
        } else if cleaned.hasPrefix("8") {
            cleaned = "62" + cleaned
        }
        return cleaned
    }

    public var tagList: [String] {
        tags.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

public enum SortField: String, CaseIterable, Identifiable {
    case nama = "Nama"
    case npm = "NPM"
    case angkatan = "Angkatan"
    case prodi = "Prodi"
    case updatedAt = "Terbaru"

    public var id: String { rawValue }
}

public enum SidebarDensity: String, CaseIterable, Identifiable {
    case nyaman = "Nyaman"
    case padat = "Padat"

    public var id: String { rawValue }
}

public struct DatabaseStats {
    public var totalOrang: Int
    public var totalMahasiswa: Int
    public var totalDosen: Int
    public var byProdi: [(label: String, count: Int)]
    public var byAngkatan: [(label: String, count: Int)]
}
