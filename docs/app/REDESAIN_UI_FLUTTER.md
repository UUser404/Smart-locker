# Redesain UI Flutter

Dokumen ini mencatat implementasi app Petugas/Admin terhadap mockup SVG pada
[`rancangan_sistem/`](../../rancangan_sistem/) dan membedakan pekerjaan UI
dari kebutuhan data atau operasi backend.

## Status implementasi

| Mockup | Implementasi Flutter | Batasan saat ini |
|---|---|---|
| Beranda Petugas | Ringkasan status, daftar locker, panel tindakan, durasi pintu terbuka, navigasi bawah | Nama unit, koneksi ESP32, dan aktivitas terbaru tidak tersedia dari API |
| Penanganan locker | Checklist pemeriksaan fisik dan tombol penyelesaian yang terkunci sampai checklist lengkap | Status sensor pintu tidak tersedia dari API |
| Konfirmasi kosongkan | Konfirmasi sebelum memanggil endpoint resolve | Tindakan resolve dicatat di audit; konfirmasi sensor fisik tetap bergantung pada petugas/perangkat |
| Detail locker | Status, durasi, dan tindakan berdasarkan status locker | Detail penyewa dan konektivitas perangkat tidak tersedia di endpoint Petugas |
| Buka darurat | Meminta alasan, pilihan status sesi, tahan 2 detik, antrekan unlock terautentikasi dan catat permintaan | Hasil buka fisik tetap bergantung pada firmware; audit mencatat permintaan/perintah, bukan konfirmasi solenoid |
| Perangkat offline | UI belum bisa mengidentifikasi keadaan offline secara dinamis | Model/API locker belum menyediakan status offline atau waktu `last_seen`; belum ada state perangkat offline yang nyata |
| Admin mobile | Ringkasan, riwayat sewa, log audit, dan menu melalui navigasi bawah | Hitungan buka darurat berasal dari log terbaru; API audit dibatasi 100 entri dan belum mengonfirmasi hasil fisik solenoid |
| Admin web | Sidebar dan header status, KPI, kartu locker dengan koneksi ESP32, panel detail locker dari sisi kanan pada desktop dan bottom sheet pada ponsel, panel aktivitas audit, grafik sewa 7 hari, tabel riwayat dengan filter/paginasi/ekspor CSV, serta tabel audit dengan filter, ekspor, dan detail | Grafik dihitung dari laporan sewa yang dimuat; riwayat belum memakai paginasi server, audit API hanya mengembalikan 100 log terbaru, dan Manajemen Petugas/Pengaturan belum didukung API |

Warna dan struktur komponen mengikuti mockup di Flutter. Admin web memakai
status locker, koneksi controller, laporan sewa, dan log audit dari API yang
tersedia. Panel aktivitas hanya menampilkan tindakan audit yang benar-benar
dicatat backend; aktivitas sensor/ESP32 yang tidak dicatat sebagai audit tidak
ditampilkan sebagai kejadian. Detail audit juga membedakan perintah yang baru
diantrekan dari hasil fisik solenoid yang belum dikonfirmasi perangkat.
Tombol ekspor pada toolbar audit memakai batas lebar minimum finite karena
`OutlinedButtonTheme` global menggunakan `Size.fromHeight`, yang menetapkan
lebar minimum tak hingga dan menyebabkan layout gagal ketika tombol berada di
dalam `Row`. Kasus ini dicakup oleh tes widget audit dengan tema aplikasi.

## Sumber visual

- Token desain: [`rancangan_sistem/DESIGN_SYSTEM.md`](../../rancangan_sistem/DESIGN_SYSTEM.md)
- Mockup Petugas: `01-beranda-petugas-v2.svg` sampai `06-perangkat-offline.svg`
- Mockup Admin mobile: `admin-mobile-01-ringkasan.svg` sampai `admin-mobile-03-log-audit.svg`
- Mockup Admin web: `admin-web-01-ringkasan.svg` sampai `admin-web-03-log-audit.svg`
- Implementasi token Flutter: [`app_tokens.dart`](../../mprojectapp/lib/theme/app_tokens.dart) dan [`app_theme.dart`](../../mprojectapp/lib/theme/app_theme.dart)

## Batas integrasi yang diperlukan

Untuk melengkapi seluruh data dan aksi di mockup, API/backend masih perlu:

1. Endpoint paginasi dan filter server-side untuk laporan riwayat sewa.
2. Pagination/filter server-side untuk audit (saat ini endpoint mengembalikan paling banyak 100 log terbaru).
3. Log kejadian perangkat/sensor yang terpisah dari tindakan admin, bila dibutuhkan pada panel aktivitas.
4. Status hasil fisik buka darurat dari firmware; log backend saat ini mencatat permintaan/perintah, bukan konfirmasi solenoid.
5. API manajemen petugas dan pengaturan sistem.

Grafik pemakaian saat ini dihitung di client dari sesi yang dikirim endpoint
laporan, sehingga cakupan historisnya mengikuti data yang dimuat. Mockup tetap
merupakan target visual, bukan bukti uji hardware atau data operasional.
Perubahan firmware, termasuk proposal QR scan, berada di luar cakupan redesain
UI Flutter ini.

## Verifikasi lokal

Dari folder `mprojectapp`:

```powershell
flutter test --no-pub
flutter build web --no-pub
flutter build apk --debug --no-pub
```

Jika hanya layout Flutter yang berubah, APK harus dibangun ulang dan dipasang
kembali agar perangkat tidak masih menjalankan artefak lama. Build Android
memerlukan Android SDK yang dikonfigurasi pada mesin pengembang.
