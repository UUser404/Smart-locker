# Redesain UI Flutter

Dokumen ini mencatat implementasi app Petugas/Admin terhadap mockup SVG pada
[`ChangeRequest_flutter/`](./ChangeRequest_flutter/) dan membedakan pekerjaan UI
dari kebutuhan data atau operasi backend.

## Status implementasi

| Mockup | Implementasi Flutter | Batasan saat ini |
|---|---|---|
| Beranda Petugas | Ringkasan status, daftar locker, panel tindakan, durasi pintu terbuka, navigasi bawah | Koneksi mengikuti data controller. Aktivitas sensor memerlukan sumber kejadian tersendiri |
| Penanganan locker | Checklist pemeriksaan fisik dan tombol penyelesaian yang terkunci sampai checklist lengkap | Status sensor pintu tidak tersedia dari API |
| Konfirmasi kosongkan | Konfirmasi sebelum memanggil endpoint resolve | Tindakan resolve dicatat di audit; konfirmasi sensor fisik tetap bergantung pada petugas/perangkat |
| Detail locker | Status, durasi, dan tindakan berdasarkan status locker | Data koneksi diambil terpisah dari status locker |
| Buka darurat | Meminta alasan, pilihan status sesi, tahan 2 detik, antrekan unlock terautentikasi dan catat permintaan | Hasil buka fisik tetap bergantung pada firmware; audit mencatat permintaan/perintah, bukan konfirmasi solenoid |
| Perangkat offline | Kartu koneksi membuka panel pemeriksaan daya, Wi-Fi dan bantuan manual saat API melaporkan perangkat offline | Cek status lagi memuat data server. Aplikasi tidak dapat memaksa ESP32 tersambung kembali. Status fisik pintu tetap tidak diketahui. |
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

- Token desain: [`ChangeRequest_flutter/DESIGN_SYSTEM.md`](./ChangeRequest_flutter/DESIGN_SYSTEM.md)
- Mockup Petugas: `01-beranda-petugas-v2.svg` sampai `06-perangkat-offline.svg`
- Mockup Admin mobile: `admin-mobile-01-ringkasan.svg` sampai `admin-mobile-03-log-audit.svg`
- Mockup Admin web: `admin-web-01-ringkasan.svg` sampai `admin-web-03-log-audit.svg`
- Implementasi token Flutter: [`app_tokens.dart`](../../mprojectapp/lib/theme/app_tokens.dart) dan [`app_theme.dart`](../../mprojectapp/lib/theme/app_theme.dart)

## Evaluasi heuristik Nielsen

Cakupan pemeriksaan berupa kode dan tes widget. Kesesuaian visual setiap SVG pada perangkat fisik masih perlu ditinjau.

| Heuristik | Penerapan dan batasan |
|---|---|
| 1. Visibilitas status | Badge Buka/Tutup berasal dari API. Draf diberi label Belum disimpan. |
| 2. Bahasa pengguna | Jam memakai format 24 jam dan zona WIB. Hari ditulis lengkap. |
| 3. Kendali pengguna | Batal menghapus draf locker terpilih. Berpindah locker tetap menyimpan draf selama halaman aktif. |
| 4. Konsistensi | Riwayat dan audit memakai lebar layar 1024 px sebagai batas desktop, termasuk sidebar. |
| 5. Pencegahan kesalahan | Simpan nonaktif sebelum ada edit dan selama pengiriman. Checklist petugas dan tahan dua detik untuk darurat tetap berlaku. |
| 6. Pengenalan | Pilihan locker disorot di desktop. Mode dan jumlah hari aktif terlihat saat mengedit jam khusus. |
| 7. Efisiensi | Editor berdampingan di desktop. Pencarian riwayat dan ekspor data web tetap dapat digunakan. |
| 8. Kesederhanaan | Mode 24 jam menyembunyikan kontrol per hari. HP membuka satu editor dalam panel bawah. |
| 9. Pemulihan kesalahan | Pesan gagal simpan berada di dekat tombol. Draf tetap tersedia untuk diperbaiki. |
| 10. Bantuan kontekstual | Editor menjelaskan dampak jadwal pada sewa baru, sewa aktif dan sinkronisasi perangkat. |

### Jam operasional

Mengikuti [kontrak API bagian 14](../API.md#14-jam-operasional). Backend menentukan status layanan dan memvalidasi rentang termasuk lintas tengah malam. Jadwal membatasi sewa baru. Pengakhiran sewa dan buka darurat tetap tersedia sesuai hak akses.

Saat beralih dari jadwal 24 jam dengan waktu tutup 24.00, editor menawarkan draf 08.00–17.00 WIB setiap hari. Admin dapat mengubahnya sebelum menyimpan. Angka 1440 pada jadwal 24 jam tidak valid untuk jam khusus. Draf hanya berada di memori halaman dan hilang saat halaman ditutup.

Editor memeriksa urutan jam dan benturan dengan hari berikutnya, termasuk Sabtu ke Minggu. Tombol salin menampilkan daftar hari aktif yang akan diubah. Hari nonaktif tidak ikut berubah. Pengguna tetap perlu menekan Simpan. Berpindah menu pada sidebar atau keluar dari halaman lewat navigasi aplikasi meminta konfirmasi saat masih ada draf. Memuat ulang tab browser dapat menghapus draf.

### Web pelanggan

Halaman aktif ada di [web/public](../../mprojectapp/web/public). Halaman ini memakai HTML, CSS dan JavaScript. Pelanggan melihat proses pemeriksaan QR, alasan jika sewa tidak dapat dilanjutkan dan petunjuk untuk menyalin kode secara manual ketika akses clipboard gagal. Setelah pelanggan mengonfirmasi bahwa kode sudah disimpan, aplikasi menghapus kode dari tampilan dan memori sesi. Kode tidak disimpan di localStorage.

Tes Chrome memakai respons simulasi pada lebar 360 dan 1280 px. Tes memeriksa pergantian layar, lebar konten, pengiriman ganda, kegagalan salin, penghapusan kode, penutupan layanan, percobaan ulang, penyelesaian sewa dan QR kedaluwarsa. Tes ini tidak menghubungi backend produksi atau menguji pintu fisik.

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
flutter analyze --no-pub
node test/customer_web.cjs
flutter build web --no-pub
flutter build apk --debug --no-pub
```

Jika hanya layout Flutter yang berubah, APK harus dibangun ulang dan dipasang
kembali agar perangkat tidak masih menjalankan artefak lama. Build Android
memerlukan Android SDK yang dikonfigurasi pada mesin pengembang.
