# Database Civitas UPN untuk Android

Aplikasi Android yang berjalan offline untuk menyimpan, mencari, dan menyalin data mahasiswa dan dosen UPN. Dibuat berdasarkan versi macOS di repositori ini.

## Fitur

- Tambah, lihat, ubah, dan hapus data, termasuk edit massal dan hapus massal
- Foto profil, warna avatar sesuai jenis kelamin, email tambahan, alamat, dan kolom tambahan
- Email UPN dan angkatan otomatis dari NPM, serta nomor WhatsApp `08...` menjadi `628...`
- Pencarian, filter peran, prodi, dan angkatan, pengurutan, serta daftar ringkas
- Salin data sekali ketuk, buka WhatsApp atau email, dan statistik
- Impor CSV, Excel, atau teks tempel; ekspor CSV dan Excel
- Cadangan otomatis (7 hari terakhir), pengingat cadangan, dan pulihkan database
- Widget pencarian di layar utama
- Tema terang dan gelap
- Pembaruan dari dalam aplikasi

## Pemasangan

Membutuhkan Android 8.0 atau lebih baru.

1. Buka halaman [Releases Android](https://github.com/lumenisvara/database-civitas-upn/releases).
2. Unduh `CivitasUPN.apk` dari rilis Android terbaru.
3. Buka file tersebut, lalu izinkan pemasangan dari sumber itu jika diminta.

### Peringatan saat memasang

**APK resmi di halaman Releases aman dipasang.** Peringatan muncul karena aplikasi dipasang dari luar Play Store dan developernya belum terdaftar di Google, bukan karena ditemukan virus.

- Internet hanya dipakai untuk memeriksa dan mengunduh pembaruan dari GitHub. Data civitas tidak dikirim.
- Izin pemasangan aplikasi hanya dipakai untuk memasang pembaruan, dan Android tetap meminta persetujuan Anda.
- Tidak memakai pustaka pihak ketiga, iklan, atau pelacak.
- Seluruh kode sumbernya bisa diperiksa di folder ini.

Lanjutkan hanya jika APK diunduh dari halaman Releases repositori ini. SHA-256 tiap rilis tercantum di catatan rilisnya.

[Hasil pemindaian VirusTotal untuk versi 1.1.0](https://www.virustotal.com/gui/file/4a6ff3412f4ee8eaa3a1da9ca20306e4ead3c92e5fcedf5af73158d1ce8224b4)

- **Pemindaian aplikasi disarankan** (Play Protect): ketuk **Pindai aplikasi**, tunggu hasilnya, lalu lanjutkan jika dinyatakan aman.
- **Tidak dapat memverifikasi developer aplikasi**: ketuk **Tetap instal**, bukan **Tutup**, lalu konfirmasi jika diminta.

Jika tidak ada pilihan untuk melanjutkan, lihat [panduan verifikasi developer Android](https://developer.android.com/developer-verification). Play Protect tidak perlu dimatikan.

Cadangkan data sebelum memperbarui aplikasi.

## Pembaruan

Aplikasi memeriksa rilis baru paling banyak sekali sehari saat dibuka, atau lewat **⋮ → Periksa pembaruan**. Pembaruan bersifat pilihan: tanpa internet atau tanpa memperbarui, aplikasi tetap bisa dipakai penuh. Saat memperbarui pertama kali, Android dapat meminta izin **Instal aplikasi tidak dikenal** untuk Civitas UPN.

## Cara Pakai

- **Menambah data:** tombol **+**, atau menu **⋮** untuk impor dan tempel teks.
- **Memilih banyak data:** tekan lama salah satu data.
- **Cadangan otomatis:** **⋮ → Cadangan**, lalu pilih folder. Cadangan disimpan saat keluar aplikasi setelah data berubah.
- **Tema:** **⋮ → Tema**. Pilihan berlaku sampai aplikasi ditutup dari daftar aplikasi terbaru, setelah itu kembali mengikuti tema HP.
- **Widget:** tekan lama layar utama, pilih Widget, lalu Civitas UPN.

Contoh data impor: [dosen_bisnis_digital.csv](../dosen_bisnis_digital.csv).

## Kompatibilitas dengan macOS

Skema database mengikuti versi macOS 1.3.1, sehingga file cadangan `.db` dapat dipulihkan di kedua aplikasi.

Keterbatasan:

- Foto profil tidak berpindah antarperangkat. Android menyimpannya di dalam database, sedangkan macOS menyimpannya sebagai file terpisah.
- Perpindahan cadangan baru diuji dengan simulasi SQLite, belum di perangkat asli. Simpan salinan cadangan sebelum mencobanya.

## Privasi

Data civitas tersimpan di perangkat. Internet hanya dipakai untuk pembaruan. File cadangan dan ekspor berisi data pribadi dan tidak dienkripsi, jadi simpan di tempat aman.

## Build (Ubuntu)

```sh
sudo apt install default-jdk aapt apksigner zipalign dalvik-exchange android-sdk-platform-23 zip
cd android
KEYSTORE_PASS=sandi-anda sh build.sh
```

Hasilnya `build/CivitasUPN.apk`. Lokasi `android.jar` bisa diganti lewat variabel `ANDROID_JAR`.

Jika `release.keystore` belum ada, file itu dibuat otomatis. Simpan baik-baik dan jangan diunggah: pembaruan hanya bisa dipasang jika ditandatangani dengan kunci yang sama.

Kode tidak boleh memakai lambda, karena `dalvik-exchange` tidak mendukungnya.

## Tes

```sh
mkdir -p build/test
javac -d build/test src/id/pribadi/civitas/Core.java test/CoreTest.java
java -cp build/test id.pribadi.civitas.CoreTest ../dosen_bisnis_digital.csv
```

## Versi

Untuk merilis: naikkan `versionCode` dan `versionName`, buat rilis bertag `android-v<versi>`, lalu lampirkan APK yang ditandatangani dengan kunci yang sama.

Riwayat perubahan ada di [CHANGELOG.md](CHANGELOG.md). Rilis Android memakai tag `android-v<versi>`.

## Lisensi

[MIT License](../LICENSE).
