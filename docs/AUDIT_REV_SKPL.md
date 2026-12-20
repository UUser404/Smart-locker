# Audit Rev-SKPL SMART LOCKER IOT

20 Desember 2026 · SKPL-SL-001 · [Dokumen sumber](<Rev-SKPL SMART LOCKER IOT.docx>)

Alur utama tersedia, tetapi SKPL perlu direvisi sebelum dipakai sebagai acuan penerimaan. Risiko utama ada pada konsistensi sesi saat Resolve, definisi gangguan pintu, dan data pelanggan. Audit membandingkan teks dan tabel DOCX dengan kode lokal termasuk perubahan yang belum di-commit. Kesesuaian layar dinilai dari fungsi dan navigasi, tanpa pembandingan visual setiap gambar Word. Bukti Firestore berasal dari operasi Firebase Admin SDK di Express. Isi database aktif, rules terpasang, indeks, deployment, perangkat fisik dan pengiriman push belum diperiksa.

## Temuan yang memengaruhi penerimaan

1. **Resolve dapat meninggalkan rental aktif tanpa loker.** [admin.js baris 81–143](../backend-express/src/routes/admin.js#L81) hanya menyelesaikan rental jika pendingEnd benar, tetapi selalu mengosongkan loker dan menghapus currentRentalId. Gangguan setelah sewa atau continue dapat terjadi dengan pendingEnd salah. Tetapkan apakah sesi dipertahankan atau diakhiri setelah inspeksi. Uji kedua nilai pendingEnd dan pastikan tidak ada rental aktif yang kehilangan relasi. Perjelas pengecualian Resolve terhadap syarat penutupan sensor di FR-07.
2. **Ambang sudah berubah, titik awal pengukuran berbeda.** [Monitor](../backend-express/src/services/timeoutMonitorService.js#L8) memeriksa occupied dengan unlockedSince lebih dari 120 detik setiap 30 detik melalui [scheduler](../backend-express/src/scheduler.js#L14). Waktu dimulai saat perintah buka dibuat di [rent dan access](../backend-express/src/routes/lockers.js#L164). [Sync](../backend-express/src/routes/firmware.js#L222) mencatat transisi doorOpen dan menghapus unlockedSince saat penutupan diproses. Perintah yang tidak pernah membuka pintu pun dapat memicu alarm. Uji pintu tidak pernah terbuka, terlambat terbuka, ditutup sebelum batas, dan terbuka terus. Ukur dari sensor dan dari perintah secara terpisah.
3. **Jam operasional belum masuk matriks.** Usulan FR-23 untuk Admin mengatur jadwal per loker dan FR-24 untuk pembatasan pelanggan. [GET dan PUT Admin](../backend-express/src/routes/operatingHours.js#L20) memakai /api/admin/operating-hours dan /api/admin/operating-hours/:lockerId. [Layanan jadwal](../backend-express/src/services/operatingHoursService.js) mendukung 24/7 dan aturan mingguan WIB termasuk lintas tengah malam. Saat tutup, rent dan continue ditolak 403, end tetap tersedia bagi sesi aktif dengan kode valid. Uji batas buka/tutup, pergantian hari, hak akses Petugas, audit perubahan dan next_open_at. Pisahkan jadwal per loker dari target uptime NFR-07.
4. **Validasi dan penyamaran terkait.** [Form](../mprojectapp/web/public/index.html#L98) menggunakan input tel wajib. [Rent](../backend-express/src/routes/lockers.js#L100) memeriksa keberadaan nilai. [Laporan](../backend-express/src/services/reportService.js#L6) mengembalikan nilai di bawah enam karakter apa adanya dan mempertahankan semua digit untuk panjang enam. Tetapkan format nama/nomor, validasi di server, dan samarkan juga data lama yang tidak valid. Nama masih tampil di laporan.
5. **TTL tetap berbeda.** [FCM](../backend-express/src/services/fcmService.js#L108) menetapkan 3.600.000 ms pada dua konfigurasi Android (baris 108 dan 247). Target NFR-11 sebesar 1.800.000 ms. Uji perangkat offline melewati batas lalu sambungkan kembali.

## Matriks Bab 3 dan 9

“Ada” berarti jalur implementasi ditemukan. “Sebagian” menandai perbedaan perilaku atau batasan bukti. Rujukan JS di bawah relatif terhadap [src Express](../backend-express/src), Dart terhadap [lib Flutter](../mprojectapp/lib), dan script.js terhadap [web pelanggan](../mprojectapp/web/public/script.js).

| ID FR | Hasil | Bukti dan catatan untuk kasus uji |
|---|---|---|
| 01–02 | Ada | script.js 111–278 dan routes/lockers.js 23–83 membaca path/token, memeriksa status dan menampilkan kedaluwarsa. Tambahkan kondisi tutup. |
| 03 | Sebagian | Transaksi rent menyimpan nama, noHp, startedAt. Validasi format belum ditetapkan, lihat temuan 4. |
| 04 | Ada | services/uniqueCodeService.js menghasilkan delapan karakter tanpa 0/O/1/I. Rental menyimpan uniqueCodeHash SHA-256. Tes Chrome memeriksa pembersihan kode saat beralih ke sesi. |
| 05 | Ada | script.js 506–545 memeriksa status rental tiap 3 detik dan berhenti saat completed. |
| 06–07 | Sebagian | routes/lockers.js 218–361 memverifikasi kode dan memilih continue/end dalam satu POST. End menandai pendingEnd hingga transisi tutup pada sync. Saat needs_attention UI menonaktifkan continue, API masih menerimanya pada jam buka. Selaraskan aturan dan uji Resolve. |
| 08 | Ada | screens/dashboard_screen.dart dan admin_home_screen.dart memperbarui status setiap 10 detik. services/controllerStatusService.js menangani heartbeat. |
| 09 | Sebagian | Status disimpan sebelum pengiriman FCM. Ada pengingat berkala. Penerimaan Android dan web perlu bukti terpisah. |
| 10 | Ada | Dashboard dan petugas_locker_screens.dart menampilkan detail sesuai data API. Riwayat tindakan berbeda dari riwayat sensor. |
| 11 | Sebagian | Checklist, konfirmasi, alasan dan tahan 2 detik tersedia. routes/admin.js 81–288 mencatat tindakan. Lihat temuan 1. |
| 12 | Ada | routes/admin.js 308–328 dan middleware/authMiddleware.js memeriksa JWT 401 dan role petugas 403 bila salah. |
| 13 | Ada | scheduler.js dan services/tokenStoreService.js memakai 5 detik dan 60 detik. Saat beku, validasi menerima token dalam riwayat tanpa cek kedaluwarsa. Token QR dikelola di memori proses. |
| 14–15 | Ada di kode | routes/firmware.js 187 dst. dan services/commandQueueService.js memetakan URL dan perintah per controller/index. Masa perintah 15 detik. Uji pemetaan TFT dan solenoid dua unit. |
| 16 | Ada di kode | firmware/smart-locker/src/door_cycle.h mengunci kembali saat transisi tutup atau setelah 10 detik. Konfirmasi fisik diperlukan. |
| 17 | Sebagian | routes/firmware.js 263 dst. menghitung durasi saat penyelesaian normal. Ada pengecualian Resolve pada temuan 1. |
| 18 | Perjelas | services/rateLimiterService.js dan routes/lockers.js 331 mengembalikan 429 sejak kegagalan ke-5 dalam 10 menit dan mengunci 5 menit. SKPL menyebut percobaan berikutnya. Uji ke-4, 5, 6 dan setelah blokir. |
| 19 | Ada di kode | routes/lockers.js 123–197 memakai transaksi dan 409. Uji dua klien bersamaan pada loker sama. Tes klik ganda satu browser hanya menguji UI. |
| 20 | Sebagian | Ambang nominal 120 detik ditambah siklus pemeriksaan 30 detik. Lihat temuan 2. |
| 21 | Sebagian | JWT 7 hari. routes/admin.js memakai requireAuth saja untuk daftar loker, Resolve dan unregister-device. Emergency untuk kedua role, laporan dan jadwal khusus Admin. Nyatakan matriks izin eksplisit. |
| 22 | Sebagian | services/reportService.js menghitung total, rerata dan loker tersibuk. routes/admin.js 409–462 menggabungkan dua sumber audit, mengurutkan lalu mengambil 100 hasil. Batas respons tidak membatasi pembacaan Firestore. Lihat temuan 4. |

## Firestore dan kontrak data Bab 4–7

| Koleksi | Pemakaian oleh backend |
|---|---|
| lockers, controllers | Status, controllerId, lockerIndex, currentRentalId, doorOpen, unlockedSince, pendingEnd dan pendingCommand pada loker. Identitas perangkat dan heartbeat pada controller. |
| rentals | startedAt, endedAt, totalDurationSeconds, uniqueCodeHash dan status. Bedakan dari started_at, ended_at dan total_duration_seconds di JSON API. |
| petugas, petugas_devices | Akun internal termasuk role dan registrasi perangkat penerima FCM. |
| rate_limits, operating_hours | Percobaan gagal, lockedUntil dan jadwal per loker. |
| audit_logs, emergency_actions | Tindakan baru masuk audit_logs. Pembacaan audit juga mencakup emergency_actions. Petugas difilter berdasarkan requestedBy, Admin dapat melihat seluruh aktor. |

Tidak ditemukan berkas firestore.rules di checkout. [firebase.json](../backend/firebase.json) berisi konfigurasi Functions dan emulator. Status akses database produksi tidak dapat disimpulkan dari berkas ini. Untuk NFR-09, perubahan doorOpen menimpa keadaan terakhir. Belum ditemukan log permanen per transisi pada jalur sync.

## Revisi tampilan Bab 8

| Kanal | Penyesuaian pada rancangan |
|---|---|
| Pelanggan | [HTML](../mprojectapp/web/public/index.html) memiliki home, checking dan outside-hours. SC-06 dan SC-07 berada pada satu form dengan dua tombol. SC-11 berupa pesan inline pada konflik. Elemen queue di HTML tidak membuktikan layanan antrean. Tambahkan pembatasan continue saat gangguan dan jadwal tutup. |
| Petugas web | [Login](../mprojectapp/lib/screens/login_screen.dart#L50) mengarahkan role Petugas ke [dashboard responsif](../mprojectapp/lib/screens/dashboard_screen.dart). Tambahkan navigasi layar lebar, riwayat sendiri dan identitas Petugas. Bab 2 masih menyebut Android untuk Petugas. Belum ditemukan service worker FCM khusus di mprojectapp/web. |
| Petugas Android | Dokumentasikan navigasi bawah, detail, checklist fisik, Resolve, pilihan alasan serta opsi mengakhiri sesi saat buka darurat. Pisahkan izin notifikasi dan registrasi perangkat dari pemantauan API. |
| Admin web | [AdminHomeScreen](../mprojectapp/lib/screens/admin_home_screen.dart#L301) memuat ringkasan, halaman loker, riwayat, audit dan jam operasional. Tambahkan layar loker dan editor jadwal ke SC-18–20. Riwayat dan audit memakai 8 item per halaman lokal serta ekspor CSV web. |
| TFT | [platformio.ini](../firmware/smart-locker/platformio.ini#L17) menyediakan build esp32_02. ACTIVE_LOCKERS=1 berlaku per controller. Dua controller masing-masing satu loker lokal indeks 0 konsisten dengan target, jumlah unit online perlu dibuktikan. |

## NFR dan prioritas verifikasi

| ID NFR | Kesimpulan |
|---|---|
| 01–02 | Belum terukur. Catat 10 sampel respons fisik ≤5 detik dan 20 per endpoint ≤2 detik pada server aktif. |
| 03–04 | Hash dan JWT tersedia. Perjelas batas 429 dan masking. Verifikasi HTTPS deployment dan respons 401/403 per role. |
| 05 | Pesan pengecualian tersedia. Empat responden elisitasi Lampiran A tidak memenuhi bukti uji tugas lima pengguna Bab 8.4. |
| 06 | Uji kehilangan daya dan deteksi dari sensor ≤150 detik masih diperlukan. |
| 07–08 | Perlu log uptime bulanan serta uji Chrome Android, Safari iOS dan Wi-Fi ESP32. |
| 09 | Sebagian. Audit tindakan ada, histori sensor dan konsistensi Resolve perlu ditindaklanjuti. |
| 10 | Model controller dan indeks lokal tersedia. Uji simultan belum dibuktikan. |
| 11 | Belum sesuai. TTL Android 60 menit, target 30 menit. |

Perbarui penyebutan timeout pada tabel 3.1, skenario UC gangguan, NFR-06, catatan kesenjangan, tabel validasi FR-20, SEQ-03 dan verifikasi terbuka Bab 9. Pertahankan angka 10 menit pada jendela percobaan kode FR-18. Tambahkan kebutuhan jadwal ke UC, model, diagram, layar dan TC dengan ID baru agar referensi yang ada tetap stabil.

## Bukti pengujian lokal

- Flutter, `flutter test --no-pub --reporter expanded` di mprojectapp. Semua 18 tes lulus.
- Chrome headless, `node mprojectapp/test/customer_web.cjs`. Lulus pada lebar 360 dan 1280 piksel dengan fetch simulasi. Mencakup klik ganda sewa, pembersihan kode, pembatasan saat tutup, percobaan ulang dan penyelesaian.
- Node, `node --test` di backend-express. 17 dari 19 lulus. Dua tes klik ganda end dan continue di [demo.test.js](../backend-express/test/demo.test.js#L60) gagal dengan `ReferenceError: setBusy is not defined` pada konteks simulasi. Muat helper tersebut atau uji handler lengkap di browser. Hasil ini belum membuktikan permintaan ganda terjadi di aplikasi.
