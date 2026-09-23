# MonevKu

Aplikasi Android untuk memantau akun magang MagangHub Kemnaker: status logbook harian,
kehadiran, jatah izin, pengumuman, dan estimasi uang saku per periode.

MonevKu **hanya membaca**. Semua pengisian logbook, pengajuan izin, dan pengajuan uang
saku tetap dilakukan di situs resmi. Aplikasi ini bukan produk resmi Kemnaker maupun
MagangHub.

## Fitur

- **Beranda**: status logbook hari ini beserta hitung mundur batas 23:59 WIB, ringkasan
  kehadiran, izin terpakai, realisasi uang saku, dan pengumuman terbaru.
- **Riwayat**: kalender kehadiran berwarna per status, ringkasan bulan, dan rincian
  laporan harian tiap tanggal.
- **Uang saku**: realisasi dan proyeksi per periode (21 sampai 20), rincian hari kerja,
  acuan UMK, serta jendela waktu pengajuan.
- **Pengumuman**: daftar pengumuman MagangHub beserta penanda belum dibaca.
- **Widget layar utama**: status logbook, sisa izin, dan estimasi uang saku, dengan
  warna yang mengikuti tema sistem (Material You di Android 12 ke atas).
- **Notifikasi**: pengingat logbook sebelum batas waktu, kabar perubahan status review,
  dan pengumuman baru.
- **Sinkronisasi latar**: data diperbarui setiap 30 menit lewat WorkManager, termasuk
  saat aplikasi tidak dibuka.
- **Masuk tanpa browser**: login langsung lewat API SIAPkerja, dengan jalur browser
  sebagai cadangan. Kredensial disimpan terenkripsi di penyimpanan aman Android dan
  tidak dikirim ke mana pun selain halaman login resmi.

## Sifat hanya membaca

Seluruh permintaan ke server hanya memakai GET, kecuali tiga endpoint autentikasi:

| Metode | Endpoint | Keterangan |
| --- | --- | --- |
| POST | `account.kemnaker.go.id/auth/login` | mengirim kredensial saat masuk |
| POST | `auth/refresh` | memperbarui token akses |
| POST | `auth/logout` | mengakhiri sesi saat keluar |

Batasan ini dijaga otomatis oleh `test/readonly_guard_test.dart`, yang gagal bila ada
permintaan tulis baru atau alamat di luar domain resmi Kemnaker.

## Menjalankan

```bash
flutter pub get
flutter run
```

Pengujian dan analisis statis:

```bash
flutter analyze
flutter test
```

## Membangun APK rilis

Build lokal memakai kunci rilis bila `android/key.properties` tersedia:

```properties
storeFile=/jalur/ke/monevku-release.jks
storePassword=...
keyAlias=...
keyPassword=...
```

Berkas itu tidak pernah ikut ke repositori. Tanpa berkas tersebut, build release tetap
berjalan memakai kunci debug supaya hasilnya masih bisa dipasang untuk uji coba.

```bash
flutter build apk --release
```

Hasilnya ada di `build/app/outputs/flutter-apk/app-release.apk`.

## Rilis otomatis

Workflow `.github/workflows/release.yml` membangun APK dan menerbitkannya sebagai GitHub
Release setiap kali tag versi didorong. Release dibuat oleh GitHub Actions, bukan oleh
akun pemilik repositori.

```bash
git tag v0.1.0
git push origin v0.1.0
```

Menjalankan workflow secara manual hanya menyimpan APK sebagai artifact, tanpa membuat
release. Workflow memakai secret berikut, yang nilainya tidak pernah ditulis di kode:

| Secret | Isi |
| --- | --- |
| `MONEVKU_KEYSTORE_BASE64` | berkas keystore rilis dalam bentuk base64 |
| `MONEVKU_KEYSTORE_PASSWORD` | kata sandi keystore |
| `MONEVKU_KEY_ALIAS` | alias kunci |
| `MONEVKU_KEY_PASSWORD` | kata sandi kunci |

Membuat isi `MONEVKU_KEYSTORE_BASE64` di komputer sendiri:

```bash
base64 -w0 monevku-release.jks
```

## Susunan berkas

```
lib/
  core/        perhitungan periode, hari kerja, uang saku, format angka
  data/        klien API, penyimpanan lokal, repositori
  sync/        notifikasi, penjadwal, worker latar
  ui/          tema, komponen, halaman
  widget/      jembatan data widget layar utama
android/       proyek Android, widget layar utama, kanal notifikasi
test/          pengujian perhitungan, kontras warna, dan penjaga hanya-baca
tool/          pembuat ikon aplikasi dan pratinjau widget
```

## Privasi

- Kredensial disimpan terenkripsi di Android Keystore dan hanya dipakai untuk mengisi
  formulir login resmi.
- Aplikasi tidak mengirim data ke server lain selain domain Kemnaker yang tercantum di
  atas.
- Keluar dari aplikasi menyediakan dua pilihan: menyimpan kredensial atau menghapusnya
  sekaligus dari perangkat.
