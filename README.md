<div align="center">
  <img src="android/res/drawable-xxxhdpi/logo.png" alt="Logo Database Civitas UPN" width="120" />
  <h1>Database Civitas UPN</h1>
  <p>
    Aplikasi offline untuk menyimpan, mencari, menyaring, dan menyalin data <strong>Mahasiswa &amp; Dosen UPN</strong> secara cepat sebagai pengganti spreadsheet/Excel.
  </p>
  <p>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14.0+" />
    <img src="https://img.shields.io/badge/Android-8.0%2B-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Android 8.0+" />
    <img src="https://img.shields.io/badge/Offline-100%25-2563EB?style=flat-square" alt="100% Offline" />
    <img src="https://img.shields.io/badge/Database-SQLite-003B57?style=flat-square&logo=sqlite&logoColor=white" alt="SQLite" />
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-yellow?style=flat-square" alt="MIT License" /></a>
  </p>
  <p>
    Tersedia untuk <strong>macOS</strong> (SwiftUI) dan <strong>Android</strong> (Native Java) dengan skema database yang kompatibel.
  </p>
  <p>
    <a href="#platform--unduhan">Platform &amp; Unduhan</a> •
    <a href="#perbandingan-fitur">Perbandingan Fitur</a> •
    <a href="#cara-instalasi">Cara Instalasi</a> •
    <a href="#kompatibilitas-data--contoh-import">Kompatibilitas Data</a> •
    <a href="#struktur-repositori">Struktur Repo</a> •
    <a href="#build-dari-source-code">Build</a> •
    <a href="#changelog--lisensi">Lisensi</a>
  </p>
</div>

---

## Platform & Unduhan

| | macOS | Android |
| :--- | :--- | :--- |
| **Teknologi** | Native SwiftUI + SQLite | Native Java + SQLite (tanpa pustaka pihak ketiga) |
| **Kebutuhan Sistem** | macOS 14.0 (Sonoma) atau lebih baru | Android 8.0 atau lebih baru |
| **File Rilis** | `Database Civitas UPN.dmg` | `CivitasUPN.apk` |
| **Tag Rilis** | `v...` (mis. `v1.3.0`) | `android-v...` (mis. `android-v1.1.0`) |
| **Unduh** | [Releases](../../releases) | [Releases Android](https://github.com/lumenisvara/database-civitas-upn/releases) |
| **Panduan Lengkap** | README ini | [android/README.md](android/README.md) |
| **Changelog** | [CHANGELOG.md](CHANGELOG.md) | [android/CHANGELOG.md](android/CHANGELOG.md) |

---

## Perbandingan Fitur

| Fitur | macOS | Android |
| :--- | :---: | :---: |
| 100% offline untuk data civitas | ✅ | ✅ |
| CRUD data Mahasiswa & Dosen | ✅ | ✅ |
| Edit massal & hapus massal | ✅ | ✅ |
| Foto profil & warna avatar berbasis gender | ✅ | ✅ |
| Auto-generate email UPN (`<NPM>@student.upnjatim.ac.id`) & angkatan | ✅ | ✅ |
| Normalisasi nomor WhatsApp (`08...` → `628...`) | ✅ | ✅ |
| Multi-email, alamat, catatan, & kolom tambahan | ✅ | ✅ |
| Pencarian, filter (peran, prodi, angkatan), & pengurutan | ✅ | ✅ |
| Salin cepat 1-klik | ✅ | ✅ |
| Import CSV, Excel (`.xlsx`), & teks tempel | ✅ | ✅ |
| Export CSV & Excel (`.xlsx`) | ✅ | ✅ |
| Backup & restore database SQLite (`.db`) | ✅ | ✅ |
| Pembaruan dari dalam aplikasi (*in-app update*) | ✅ | ✅ |
| Akses cepat dari luar aplikasi | Menu Bar macOS | Widget layar utama |
| Cadangan otomatis (7 hari terakhir) & pengingat | — | ✅ |
| Tema terang & gelap | Ikuti sistem | ✅ (pilih manual) |
| Statistik data | — | ✅ |

---

## Cara Instalasi

### macOS

1. Buka halaman [**Releases**](../../releases) di repository ini.
2. Unduh file `Database Civitas UPN.dmg` dari rilis terbaru.
3. Buka file `.dmg` dan seret **Database Civitas UPN.app** ke folder **Applications**.

### Android

1. Buka halaman [**Releases Android**](https://github.com/lumenisvara/database-civitas-upn/releases) (dikelola oleh kontributor di fork `lumenisvara/database-civitas-upn`).
2. Unduh `CivitasUPN.apk` dari rilis bertag `android-v...` terbaru.
3. Buka file tersebut, lalu izinkan pemasangan dari sumber itu jika diminta.
4. Untuk penjelasan peringatan Play Protect / developer tidak dikenal, cara pembaruan, widget, dan privasi, lihat [android/README.md](android/README.md).

---

## Kompatibilitas Data & Contoh Import

- **Skema database kompatibel:** File cadangan `.db` dapat dipulihkan di kedua aplikasi (skema Android mengikuti versi macOS 1.3.1).
  - *Catatan:* Foto profil tidak berpindah antarperangkat karena Android menyimpannya di dalam database, sedangkan macOS menyimpannya sebagai file terpisah.
- **Contoh data import:** Repository ini menyertakan file [dosen_bisnis_digital.csv](dosen_bisnis_digital.csv) yang dapat langsung dicoba lewat menu **Import** di macOS maupun Android.

---

## Struktur Repositori

```text
.
├── Sources/                    # Kode sumber aplikasi macOS (SwiftUI + SQLite)
├── Tests/                      # Tes aplikasi macOS
├── Package.swift               # Konfigurasi SwiftPM (macOS)
├── build_app.sh                # Script build .app macOS
├── build_dmg.sh                # Script build installer .dmg macOS
├── android/                    # Aplikasi Android (dokumentasi, kode, tes, & build)
│   ├── README.md               # Panduan lengkap versi Android
│   ├── CHANGELOG.md            # Riwayat perubahan versi Android
│   ├── build.sh                # Script build APK
│   ├── src/                    # Kode sumber Java
│   ├── res/                    # Resource UI & aset Android
│   └── test/                   # Tes aplikasi Android
├── dosen_bisnis_digital.csv    # Contoh data untuk uji coba import
├── SRS.md                      # Spesifikasi kebutuhan perangkat lunak
├── CHANGELOG.md                # Riwayat perubahan versi macOS
└── LICENSE                     # Lisensi MIT
```

---

## Build dari Source Code

### macOS

Pastikan **Swift 5.10+** (atau Xcode) sudah terpasang di macOS, lalu jalankan:

```bash
# Menjalankan aplikasi langsung lewat SwiftPM
swift run DatabaseUPN

# Membuat bundle .app
./build_app.sh

# Membuat installer .dmg di folder dist/
./build_dmg.sh
```

### Android (Ubuntu)

```sh
sudo apt install default-jdk aapt apksigner zipalign dalvik-exchange android-sdk-platform-23 zip
cd android
KEYSTORE_PASS=sandi-anda sh build.sh
```

Hasil build berada di `android/build/CivitasUPN.apk`. Detail pengujian dan penandatanganan APK ada di [android/README.md](android/README.md#build-ubuntu).

---

## Changelog & Lisensi

- Changelog macOS: [CHANGELOG.md](CHANGELOG.md)
- Changelog Android: [android/CHANGELOG.md](android/CHANGELOG.md)
- Lisensi: [MIT License](LICENSE)
