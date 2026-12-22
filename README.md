# MonevKu

Aplikasi Android untuk memantau akun magang MagangHub Kemnaker: status logbook harian,
kehadiran lintas periode (Periode 1–6), jatah izin, pengumuman, dan estimasi uang saku.

MonevKu **hanya membaca**. Semua pengisian logbook, pengajuan izin, dan pengajuan uang
saku tetap dilakukan di situs resmi. Aplikasi ini bukan produk resmi Kemnaker maupun
MagangHub.

## Fitur

- **Beranda**: status logbook hari ini beserta hitung mundur batas 23:59 WIB, **Denyut
  Periode** (strip kepatuhan setiap hari kerja periode berjalan), realisasi uang saku
  yang memisahkan **Disetujui** vs **Menunggu review**, jatah izin, dan ringkasan
  pengumuman.
- **Riwayat (Periode 1–6)**: pemilih periode lintas bulan (21 sampai 20), kalender
  kehadiran sesuai 8 status resmi MagangHub, penyaringan hari libur nasional/daerah
  sesuai provinsi & kabupaten/kota penempatan, jadwal libur posisi (`off_days`), serta
  rincian laporan harian dan alasan izin tiap tanggal.
- **Uang saku (Periode 1–6)**: realisasi disetujui vs menunggu review, proyeksi maksimal
  setelah potongan hari tidak dibayar, pembulatan resmi ke bawah (`FLOOR_TO_RUPIAH`),
  status klaim yang sudah diajukan (`/payment/claims`), acuan UMK, dan jendela pengajuan.
- **Pengumuman**: daftar pengumuman MagangHub dengan penanda belum dibaca dan tombol
  tandai semua dibaca.
- **Widget layar utama**: status logbook, sisa izin, dan estimasi uang saku dengan
  dukungan Material You di Android 12+ (termasuk dukungan aman untuk Android 12–13 dan 14+).
- **Notifikasi & Alarm Layar Penuh**: pengingat tepat waktu sebelum 23:59 WIB, opsi
  **Alarm layar penuh** (seperti aplikasi jam beker yang menyalakan layar kunci dengan
  tombol tunda 15 menit dan otomatis melewati akhir pekan, hari libur, serta hari yang
  sudah diisi), kabar perubahan status review, dan pengumuman baru.
- **Pembaruan dalam aplikasi**: memeriksa rilis terbaru GitHub Actions secara otomatis
  (maksimal 1x per 24 jam atau manual di halaman Akun), memilih APK sesuai arsitektur
  ponsel (`arm64-v8a` / `universal`), lalu mengunduh dan memasangnya langsung.
- **Sinkronisasi latar**: data diperbarui setiap 30 menit lewat WorkManager.
- **Masuk tanpa browser**: login langsung lewat API SIAPkerja dengan jalur browser resmi
  sebagai cadangan. Kredensial disimpan terenkripsi di Android Keystore.

## Acuan uang saku

Estimasi uang saku memakai rumus resmi MagangHub (pembulatan ke bawah ke Rupiah):
`UMK × hari dibayar ÷ hari kerja periode`. Endpoint `regency-minimum-wages` di API
MagangHub khusus admin, sehingga aplikasi membawa tabel bawaan UMK/UMP tahun 2026:

- **UMK kota/kabupaten** untuk sepuluh daerah industri utama.
- **UMP seluruh provinsi** sebagai cadangan agar hitungan tersedia di seluruh Indonesia.
- Isian manual tersedia di **Uang saku** maupun **Akun → Perhitungan uang saku** dan
  hanya tersimpan di perangkat.

## Memasang

1. Unduh APK dari halaman GitHub Releases: pilih `arm64-v8a` untuk hampir semua ponsel
   Android keluaran 2017 ke atas, atau `universal` kalau ragu.
2. Setelah terpasang, pembaruan berikutnya bisa langsung diunduh dan dipasang dari dalam
   aplikasi (atau lewat [Obtainium](https://github.com/ImranR98/Obtainium)).
3. Pada ponsel yang membatasi proses latar secara agresif (Tecno, Oppo, Xiaomi, Vivo),
   izinkan autostart dan baterai tanpa batasan supaya widget dan pengingat tetap tepat
   waktu.

## Sifat hanya membaca & privasi

Seluruh permintaan ke server MagangHub hanya memakai `GET`, kecuali tiga endpoint
autentikasi:

| Metode | Endpoint | Keterangan |
| --- | --- | --- |
| POST | `account.kemnaker.go.id/auth/login` | mengirim kredensial saat masuk |
| POST | `auth/refresh` | memperbarui token akses |
| POST | `auth/logout` | mengakhiri sesi saat keluar |

Pembaruan dalam aplikasi memakai klien HTTP terpisah (`GET` saja ke `api.github.com` /
`github.com`) tanpa cookie atau token Kemnaker. Seluruh batasan ini dijaga otomatis oleh
`test/readonly_guard_test.dart`. Backup otomatis Android dinonaktifkan
(`android:allowBackup="false"`) agar cookie sesi dan cache akun tetap lokal di perangkat.

## Menjalankan & menguji

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Susunan berkas

```
lib/
  core/        perhitungan periode 1–6, hari kerja, uang saku, format angka & status
  data/        klien API, penyimpanan lokal, repositori dengan filter libur wilayah
  sync/        notifikasi, alarm layar penuh native, penjadwal, worker latar
  ui/          tema Harbor Metric Slate, komponen Material 3, halaman modular
  update/      pemeriksa & pengunduh rilis GitHub dalam aplikasi
  widget/      jembatan data widget layar utama
android/       proyek Android, widget layar utama, alarm layar penuh, FileProvider APK
test/          pengujian perhitungan, kalender, kontras WCAG AA, updater, penjaga hanya-baca
```
