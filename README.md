# Database Civitas UPN

Tersedia untuk **macOS** dan **[Android](android/)**.

Aplikasi native macOS (SwiftUI + SQLite) yang berjalan **100% offline** untuk menyimpan, mencari, menyaring, dan menyalin data **Mahasiswa & Dosen UPN** secara cepat sebagai pengganti spreadsheet/Excel.

## Fitur Utama

- **Menu Bar:** Cari dan langsung salin **Nama** atau **NPM** langsung dari menu bar macOS tanpa perlu membuka, menutup, atau berpindah dari jendela aplikasi yang sedang aktif.
- **Manajemen Data (CRUD & Bulk):** Tambah, lihat, ubah, dan hapus data Mahasiswa maupun Dosen, termasuk **Edit Massal** dan **Hapus Massal**.
- **Otomatisasi Data UPN:**
  - Generate otomatis email mahasiswa (`<NPM>@student.upnjatim.ac.id`) dan angkatan dari NPM.
  - Normalisasi nomor WhatsApp (`08...` → `628...`).
  - Mendukung multi-email, catatan pribadi, serta **Kolom Tambahan** yang fleksibel.
- **Pencarian, Filter, & Pengurutan:** Cari cepat berdasarkan nama, NPM/NIP, prodi, alamat, atau tag; filter berdasarkan peran, prodi, dan angkatan.
- **Salin Cepat (1-Klik):** Klik langsung nilai atribut (NPM/NIP, email, WhatsApp, dll.) untuk menyalinnya ke clipboard, plus salin ringkasan lengkap.
- **Import, Export, & Backup:**
  - Import dari file `.csv` atau `.xlsx` dengan pemetaan kolom.
  - Import dari teks tempel (*Paste Text* dari Excel/CSV).
  - Export ke `.xlsx` / `.csv`.
  - Backup & restore database SQLite lokal.

## Kebutuhan Sistem

- **macOS 14.0 (Sonoma)** atau lebih baru.

## Cara Instalasi (Pengguna)

1. Buka halaman [**Releases**](../../releases) di repository ini.
2. Unduh file `Database Civitas UPN.dmg` dari rilis terbaru.
3. Buka file `.dmg` dan seret **Database Civitas UPN.app** ke folder **Applications**.

## Contoh Data Import

Repository ini menyertakan file contoh [dosen_bisnis_digital.csv](dosen_bisnis_digital.csv) yang bisa langsung kamu coba melalui menu **File → Import** di dalam aplikasi.

## Build dari Source Code

Pastikan **Swift 5.10+** (atau Xcode) sudah terpasang di macOS, lalu jalankan:

```bash
# Menjalankan aplikasi langsung lewat SwiftPM
swift run DatabaseUPN

# Membuat bundle .app
./build_app.sh

# Membuat installer .dmg di folder dist/
./build_dmg.sh
```

## Versi Android

Fitur, cara pemasangan, dan cara build ada di folder [android](android/). APK tersedia di halaman [Releases](../../releases) pada rilis bertag `android-v...`, misalnya `android-v1.1.0`.

## Lisensi

Dirilis di bawah [MIT License](LICENSE).
