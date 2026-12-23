# Software Requirements Specification (SRS)
## Aplikasi Database Mahasiswa & Dosen UPN Pribadi

**Versi Dokumen:** 1.0 (Final — Diselaraskan dengan Implementasi)  
**Tanggal:** 20 Desember 2026  
**Pemilik / Pengguna:** Pribadi  
**Status:** Final

---

## 1. Pendahuluan

### 1.1 Tujuan Dokumen
Dokumen ini mendefinisikan kebutuhan fungsional, non-fungsional, struktur data, serta batasan sistem untuk membangun aplikasi database mahasiswa pribadi sebagai pengganti spreadsheet (Excel). Dokumen ini menjadi acuan utama sebelum tahap desain teknis dan implementasi.

### 1.2 Ruang Lingkup Sistem
- **Masuk dalam Ruang Lingkup (In-Scope):**
  - `penyimpanan data lokal`
  - `menyimpan dan mengelola database identitas Mahasiswa dan Dosen UPN secara pribadi`
  - `pencarian cepat, filter, dan salin-tempel informasi mahasiswa & dosen untuk kebutuhan sehari-hari`
- **Di luar Ruang Lingkup (Out-of-Scope):**
  - `Data non-civitas UPN (di luar mahasiswa dan dosen UPN)`
  - `Multi-user / login sistem, sinkronisasi cloud real-time, dan integrasi API kampus`

### 1.3 Definisi & Singkatan
- **NPM:** Nomor Pokok Mahasiswa (identitas unik mahasiswa UPN).
- **DO:** Dosen UPN.
- **CRUD:** Create, Read, Update, Delete.
- **SRS:** Software Requirements Specification.
- **Email UPN:** Email resmi kampus UPN; format `<NPM>@student.upnjatim.ac.id` untuk mahasiswa, dan format `<Nama>@upnjatim.ac.id` (diisi manual) untuk dosen.

---

## 2. Deskripsi Umum Sistem

### 2.1 Perspektif Produk
- Masalah yang ingin diselesaikan dibanding memakai Excel: 
  - `harus menggunakan fitur find dan scrol ke data yang ingin dicopy, masih harus menyalin lalu menempelnya`
  - `pusing karena tampilan berupa data penuh, padahal pada satu waktu, tidak semuanya diperlukan`
- Alur kerja harian yang diinginkan:
  - `fitur utama adalah find, mencari berdasarkan baik nama, npm, alamat, prodi, kenal di mana, dan masih banyak lagi`
  - `bisa langsung klik salin dan tempel dengan mudah`
  - `berbentuk aplikasi`
  - `bisa mengimpor data dengan format csv`

### 2.2 Karakteristik Pengguna
- **Pengguna Tunggal (Personal):** Satu orang pengguna dengan hak akses penuh tanpa manajemen peran kompleks.

### 2.3 Lingkungan & Batasan Sistem
- **Sistem Operasi Target:** macOS (`arm64 apple silicon`)
- **Mode Operasi:** `offline`
- **Bentuk Aplikasi:** `berbentuk aplikasi yang bisa dibuka windownya, dan terdapat menu bar untuk quick akses fitur yang paling sering dipake`

### 2.4 Asumsi & Ketergantungan
- `fully offline`

### 2.5 Pilihan Teknologi (*Tech Stack*)
- **Bahasa Pemrograman:** Swift (native macOS `arm64`)
- **Framework UI:** SwiftUI (`WindowGroup` untuk jendela utama & `MenuBarExtra` untuk akses cepat di Menu Bar)
- **Database:** SQLite (1 file lokal, relasional, mendukung *backup/restore* langsung)
- **Format Distribusi:** Aplikasi native macOS (`.app`)

---

## 3. Kebutuhan Fungsional (*Functional Requirements*)

> Format penomoran: `FR-XX` beserta prioritas (`Must Have`, `Should Have`, `Could Have`).

### 3.1 Manajemen Data Mahasiswa & Dosen (CRUD)
- **FR-01 `[Must Have]`:** `Tambah data mahasiswa / dosen` (memilih peran `Mahasiswa` atau `Dosen`)
- **FR-02 `[Must Have]`:** `Lihat data mahasiswa / dosen`
- **FR-03 `[Must Have]`:** `Ubah data mahasiswa / dosen`
- **FR-03a `[Must Have]`:** `Edit massal (Edit in Bulk)` — memilih beberapa data sekaligus (atau hasil filter) untuk mengubah atau menambahkan atribut secara massal (misal `prodi`, `fakultas`, `angkatan`, `tags`, atau `Kolom Tambahan`).
- **FR-04 `[Must Have]`:** `Hapus data mahasiswa / dosen` (mendukung hapus satuan maupun **hapus massal / Delete in Bulk** melalui menu **Edit** atau tampilan multi-select)
- **FR-04a `[Must Have]`:** `Email UPN` — otomatis membentuk `<npm>@student.upnjatim.ac.id` untuk **Mahasiswa**; untuk **Dosen** dimasukkan manual
- **FR-04b `[Must Have]`:** `Multi-Email` (mendukung lebih dari satu alamat email tambahan per orang: `email1`, `email2`, dst.)

### 3.2 Pencarian, Filter, & Pengurutan
- **FR-05 `[Must Have]`:** `Pencarian cepat berdasarkan kata kunci` (nama, NPM/NIP, prodi, alamat, tag, dll.)
- **FR-06 `[Should Have]`:** `Filter berdasarkan atribut tertentu` (peran di bagian atas sidebar; prodi dan angkatan di menu **Tampilan / View**)
- **FR-07 `[Should Have]`:** `Pengurutan data` (di menu **Tampilan / View**)

### 3.3 Akses Cepat & Integrasi Alur Kerja Lokal
- **FR-08 `[Should Have]`:** `Akses cepat melalui menu bar untuk action yang paling sering dipake.`
- **FR-09 `[Must Have]`:** `Salin cepat (klik langsung pada nilai/value)` — mengklik nilai atribut mana pun (NPM/NIP, nama, email UPN, email tambahan, WhatsApp, alamat, sosial media, dll.) memberikan efek kedipan singkat dan otomatis menyalinnya ke clipboard, ditambah tombol ikon salin ringkasan lengkap.

### 3.4 Catatan Pribadi
- **FR-10 `[Should Have]`:** `Tambah/ubah/hapus catatan pribadi per orang` (1 catatan per orang yang dapat diedit langsung)

### 3.5 Skalabilitas Skema Data
- **FR-11 `[Should Have]`:** `Kolom Tambahan` — menambahkan pasangan nama kolom & nilai secara fleksibel pada form data (disimpan di `extra_data`) tanpa memengaruhi data lain, dan dapat diisi ke banyak data sekaligus lewat **Edit in Bulk** (`FR-03a`).

### 3.6 Import, Export, & Backup
- **FR-12 `[Must Have]`:** `Import dari File` (`.csv` atau `.xlsx` melalui menu bar **File**)
- **FR-12a `[Should Have]`:** `Tambah / Import data dari teks tempel (Paste Text)` — memecah teks berpemisah **Tab** (misal hasil salin langsung dari Excel) atau **Koma**, lalu pengguna memetakan (*mapping*) masing-masing kolom ke atribut yang sesuai.
- **FR-13 `[Must Have]`:** `Export Data` (**Export ke Excel** / **Export ke CSV** melalui menu bar **File**)
- **FR-14 `[Must Have]`:** `Backup dan restore database lokal` (melalui menu bar **File**)

### 3.7 Statistik Ringkas
- **FR-15 `[Could Have]`:** `Lihat jumlah data`
- **FR-16 `[Could Have]`:** `Lihat prodi mana sejumlah berapa`

---

## 4. Kebutuhan Data (*Data Model & Schema*)

### 4.1 Daftar Entitas & Atribut
#### Entitas 1: `Civitas_UPN` (Mahasiswa & Dosen)
| No | Nama Kolom | Tipe Data | Wajib? | Keterangan / Aturan |
|----|------------|-----------|--------|---------------------|
| 1 | `peran` | Pilihan | Ya | `Mahasiswa` atau `Dosen` |
| 2 | `npm` / `nip` | Teks | Ya (jika Mahasiswa) | **NPM** wajib angka minimal 11 digit & unik jika Mahasiswa (angka nol di depan terjaga); **NIP** opsional angka untuk Dosen |
| 3 | `nama` | Teks | Ya | Nama lengkap (placeholder `Wajib`) |
| 4 | `jenis_kelamin` | Pilihan | Tidak (Opsional) | `Laki-laki` / `Perempuan` / kosong |
| 5 | `tanggal_lahir` | Tanggal | Tidak (Opsional) | Dipilih via pemilih kalender (*DatePicker*), format `YYYY-MM-DD` |
| 6 | `prodi` | Teks | Tidak (Opsional) | Khusus Mahasiswa (dropdown dari data sebelumnya + opsi ketik baru) |
| 7 | `fakultas` | Teks | Tidak (Opsional) | Khusus Mahasiswa (dropdown dari data sebelumnya + opsi ketik baru) |
| 8 | `angkatan` | Teks | Otomatis (jika Mahasiswa) | Otomatis `20` + 2 digit pertama NPM (Dosen tidak memiliki angkatan) |
| 9 | `whatsapp` (`no_hp`) | Teks | Tidak (Opsional) | Hanya angka `0-9` (tanpa spasi/strip/huruf); awalan `08` atau `8` otomatis dinormalisasi menjadi `628...` |
| 10 | `email_upn` | Teks | Otomatis / Manual | Mahasiswa: auto-generate `<npm>@student.upnjatim.ac.id`; Dosen: diisi manual |
| 11 | `sosial_ig` | Teks | Tidak (Opsional) | Akun Instagram |
| 12 | `sosial_tiktok` | Teks | Tidak (Opsional) | Akun TikTok |
| 13 | `sosial_linkedin` | Teks | Tidak (Opsional) | Akun / URL LinkedIn |
| 14 | `tags` | Teks | Tidak (Opsional) | Label bebas dipisah koma (termasuk info seperti kenal di mana, komunitas, dll.) |
| 15 | `catatan` | Teks | Tidak (Opsional) | 1 catatan pribadi per orang (dapat diubah/diganti langsung) |
| 16 | `photo_path` | Teks | Tidak (Opsional) | Foto profil unggahan pengguna; jika kosong warna inisial mengikuti gender (pink: Perempuan, biru: Laki-laki, abu-abu: kosong) |

#### Entitas 2: `Email` (Multi-Email — Opsional)
- Relasi **1-to-many** ke `Civitas_UPN` sehingga satu orang dapat memiliki banyak email tambahan (`email1`, `email2`, `email3`, dst.) beserta label opsional (misal: `Pribadi`, `Kerja`, `Organisasi`).

#### Entitas 3: `Alamat` (Multi-Alamat — Opsional)
- Relasi **1-to-many** ke `Civitas_UPN` sehingga satu orang dapat memiliki lebih dari satu alamat (`alamat1`, `alamat2`, dst.) beserta label opsional (misal: `Rumah`, `Kos`, `Asal`).

#### Entitas 4: `Kolom Tambahan` (`extra_data` — Opsional)
- Menyimpan pasangan nama kolom & nilai secara fleksibel per orang dalam JSON `extra_data` tanpa memengaruhi struktur data lain, serta dapat ditambahkan atau diubah secara massal melalui fitur **Edit in Bulk**.

---

## 5. Kebutuhan Non-Fungsional (*Non-Functional Requirements*)

- **NFR-01 (Kinerja):** Hasil pencarian instan & aksi 1-click copy merespons dalam **< 100 ms**; startup aplikasi **< 2 detik** dan kemunculan *quick search* dari Menu Bar **< 300 ms** pada macOS Apple Silicon (`arm64`).
- **NFR-02 (Usability & UX):** Ringan, tidak memakan banyak ruang layar, memiliki jendela utama untuk pengelolaan penuh serta akses Menu Bar untuk pencarian & salin cepat tanpa mengganggu aplikasi lain (Google Docs, Apple Notes, WhatsApp).
- **NFR-03 (Privasi & Keamanan):** Beroperasi 100% *offline*; seluruh data mahasiswa tersimpan lokal di perangkat pengguna tanpa dikirim ke server eksternal.
- **NFR-04 (Keandalan & Backup):** Database tersimpan dalam satu file lokal (SQLite) yang mudah di-backup dan di-restore kapan saja, serta menjaga integritas data (seperti keunikan NPM dan angka nol di depan).
- **NFR-05 (Maintainability & Skalabilitas):** Skema database mendukung penambahan kolom dinamis (*Custom Fields*) tanpa merusak atau menghapus data yang sudah ada.

---

## 6. Alur Pengguna (*User Flows*) Utama
1. **Alur 1 — Mengambil Data untuk Ditempel ke Aplikasi Lain (Docs / Notes / WA):**
   1. Pengguna membuka *Quick Search* dari ikon **Menu Bar** (atau lewat jendela utama aplikasi).
   2. Pengguna mengetik kata kunci (nama, NPM, prodi, alamat, atau tag).
   3. Daftar hasil muncul instan (< 100 ms); pengguna memilih orang lalu **mengklik langsung nilai/value** yang ingin diambil (misal NPM/NIP, nama, `email_upn`, email tambahan, WhatsApp, atau alamat) — nilai berkedip singkat dan otomatis tersalin ke clipboard (atau klik tombol ikon salin ringkasan lengkap). Tekan `Escape` untuk menutup panel detail di kanan.
   4. Teks tersalin ke clipboard macOS dan siap langsung ditempel (`Cmd+V`) ke Google Docs, Apple Notes, atau WhatsApp.
2. **Alur 2 — Menambah / Mengedit Data Mahasiswa & Dosen:**
   1. Pengguna membuka form **Tambah/Edit** dari jendela utama (kolom wajib ditandai placeholder `Wajib`, tanpa tanda `*`) dan memilih `peran` (`Mahasiswa` atau `Dosen`).
   2. Jika **`Mahasiswa`**: pengguna wajib mengisi `npm` dan `nama`; sistem memvalidasi keunikan NPM, otomatis membentuk `email_upn` (`<npm>@student.upnjatim.ac.id`), dan menyediakan dropdown `prodi`/`fakultas` dari data yang sudah ada.
   3. Jika **`Dosen`**: pengguna wajib mengisi `nama` (`NIP` opsional, `email_upn` diisi manual; tanpa `prodi`, `fakultas`, dan `angkatan`).
   4. Pengguna dapat mengisi tanggal lahir lewat kalender, nomor WhatsApp (otomatis angka saja & awalan `08`/`8` → `628`), multi-email, multi-alamat, sosial media, tag, 1 catatan pribadi, serta kolom tambahan, lalu menyimpan data ke SQLite lokal.
3. **Alur 3 — Kolom Tambahan & Edit in Bulk:**
   1. Pengguna menambahkan **Kolom Tambahan** (`Nama Kolom` + `Nilai`) langsung di dalam form Tambah/Edit data tertentu.
   2. Jika ingin menerapkan kolom tambahan atau mengubah atribut (misal `prodi`, `angkatan`, `tags`) ke banyak data sekaligus, pengguna memakai fitur **Edit in Bulk**.
4. **Alur 4 — Import / Export & Backup (Menu Bar `File`):**
   1. **Import dari File:** Melalui **File → Import dari File**, pengguna memilih `.csv` atau `.xlsx`, lalu muncul jendela **Pemetaan Kolom Import** yang menampilkan kolom-kolom dalam file agar pengguna dapat mencocokkan tiap kolom ke field aplikasi sebelum mengimpor.
   2. **Import dari Teks (Paste):** Melalui tombol **Tempel Teks**, pengguna menempel teks (pemisah Tab/Koma), sistem memecahnya menjadi kolom-kolom, lalu pengguna memetakan tiap kolom sebelum disimpan.
   3. **Export Data:** Melalui **File → Export Data → Export ke Excel / Export ke CSV**, pengguna mengekspor data dengan format NPM tetap sebagai teks.
   4. **Backup & Restore:** Melalui **File → Backup Database / Restore Database**, pengguna mencadangkan atau memulihkan file `.db` lokal.

---

## 7. Kriteria Penerimaan (*Acceptance Criteria*)
- [ ] Aplikasi berjalan 100% *offline* di macOS (`arm64` Apple Silicon) sebagai aplikasi desktop dengan jendela utama dan akses cepat di Menu Bar.
- [ ] Pengguna dapat menambah, melihat, mengubah, dan menghapus data Mahasiswa & Dosen UPN; `peran` dan `nama` tervalidasi wajib, serta `npm` wajib & unik untuk `Mahasiswa` (opsional untuk `Dosen`) dengan angka nol di depan tetap terjaga.
- [ ] `email_upn` otomatis ter-generate `<npm>@student.upnjatim.ac.id` untuk `Mahasiswa` dan diisi manual untuk `Dosen`; setiap orang dapat menyimpan banyak email tambahan (`Email`) serta banyak alamat (`Alamat`).
- [ ] Setiap mahasiswa dapat memiliki 1 catatan pribadi (`catatan`) yang dapat diubah/diganti langsung.
- [ ] Pencarian kata kunci bekerja instan (< 100 ms), dan mengklik langsung nilai/value mana pun otomatis menyalinnya ke clipboard untuk ditempel ke aplikasi lain.
- [ ] Pengguna dapat menambah **Kolom Tambahan** per data tanpa merusak data lain, serta melakukan **Edit in Bulk** pada banyak data sekaligus.
- [ ] Import & export `.csv`/`.xlsx`, tambah data dari teks tempel (pemisah Tab/Koma + *column mapping*), serta backup & restore database lokal berfungsi tanpa kehilangan data.

---

## 8. Catatan Revisi
| Versi | Tanggal | Perubahan |
|-------|---------|-----------|
| 0.1 | 2026-12-20 | Pembuatan kerangka awal SRS |
| 0.2 | 2026-12-20 | Penyesuaian fokus mahasiswa UPN, prioritas FR, skema multi-email & multi-alamat, serta pengisian NFR, User Flows, dan Acceptance Criteria |
| 0.3 | 2026-12-20 | Penambahan civitas dosen UPN, klik-untuk-copy, fitur paste teks dengan column mapping, dan penetapan tech stack (Swift + SwiftUI + SQLite) |
| 1.0 | 2026-12-20 | Finalisasi SRS sesuai penyempurnaan UX: NIP & aturan Dosen, normalisasi WhatsApp, DatePicker, dropdown Prodi/Fakultas, kolom khusus per orang, menu File & Tampilan, dan shortcut Escape |
