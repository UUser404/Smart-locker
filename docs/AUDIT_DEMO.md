# Audit demo Smart Locker | 18 Desember 2026

**Hasil terbaru esp32_01, 19 Desember 2026.** Dari 10 siklus, 7 berhasil tanpa kendala dan 3 memerlukan restart ESP32. Target 10 siklus tanpa restart belum tercapai. Rincian ada di bagian akhir.

**Keputusan sementara — tunda demo dengan barang berharga atau pengguna umum.** Latihan terawasi dapat dilakukan dengan loker kosong, akses pemulihan fisik yang sudah diuji, dan petugas di lokasi. Gunakan satu loker per ESP32. Ulangi pemeriksaan untuk setiap controller yang ikut demo.

## Bukti yang tersedia

- GET / pada Render mengembalikan HTTP dengan JSON status ok. Handler ini mengirim jawaban statis. Akses Firestore, autentikasi perangkat, URL web yang dihasilkan WEB_BASE_URL, dan versi yang terpasang belum terbukti.
- Firmware, web pelanggan di mprojectapp/web/public dan aplikasi petugas memakai alamat API Render yang sama. node --check lulus untuk script.js. Web memakai rute status, rent, access dan status sewa yang tersedia di backend-express.
- Kedua build PlatformIO lulus dengan token dummy. Tes C++ lokal untuk logika waktu relay dan urutan sensor lulus. 15 tes widget Flutter lulus. 19 tes Node lulus dengan data simulasi, termasuk pengujian handler web dan rute sync. Hasil uji fisik berikutnya tercatat di bagian akhir dokumen.
- Branch lokal main. Build development mengaktifkan TFT dan sensor. Build production juga mengaktifkan TFT di firmware/smart-locker/src/config.h. Setiap ESP32 memakai indeks lokal 0. Periksa pasangan controllerId dan lockerIndex di dashboard atau konfigurasi sebelum latihan.

## Perbaikan lokal setelah audit

- Deploy backend dan web bersama berkas HTML serta JavaScript yang sesuai. Kemudian build dan flash setiap ESP32 dengan token controller asli. Jangan upload hasil build uji.
- Task relay berjalan terpisah dari HTTP dan TFT. Periksa log durasi relay ON hingga OFF dan latensi sync. Target polling 1 detik. Heartbeat ditulis paling sering tiap 5 detik.
- Perintah memakai ACK dan ID persisten. Backend memulihkan QR sesi aktif setelah restart dan menerbitkan QR baru saat sewa selesai. Backend menyimpan doorOpen di Firestore saat transisi. Uji restart setelah sync terbuka lalu tutup dan periksa bahwa sesi selesai tepat sekali.
- Web mengirim satu aksi per pilihan. Uji minimal 10 siklus per unit, termasuk klik ganda, koneksi terputus dan penutupan setelah timeout. Catat waktu klik sampai relay ON serta tutup sampai QR bisa dipindai. Target awal masing-masing maksimal 3 detik pada koneksi normal.

## Temuan sebelum perbaikan dan kriteria uji ulang

| Prioritas | Temuan dan bukti | Tindakan dan kriteria lulus |
|---|---|---|
| Kritis | Versi awal main.cpp mengecek batas relay 10 detik di loop yang juga menunggu backend_sync dan wifi_check_and_reconnect. Koneksi ulang dapat menunggu 15 detik. Selama loop tertahan, sensor juga bisa melewatkan seluruh siklus buka dan tutup. openLatch hanya menyimpan transisi yang sempat terbaca. | Pisahkan pemutusan relay dari jaringan. Ukur lama relay aktif saat jaringan putus menggunakan indikator tanpa beban. Jangan lanjut ke demo berbeban jika batas tidak terjamin. Uji buka dan tutup cepat saat sync berlangsung. |
| Tinggi | services/tokenStoreInit.js memulihkan occupied dan frozen tanpa riwayat QR setelah restart. tokenStoreService.js menolak rotasi untuk occupied. Simulasi lokal initLocker dengan occupied dan frozen, lalu rotateAll menghasilkan 0 dan getLatestToken menghasilkan null. QR lama bisa tetap terlihat tetapi ditolak. | Sediakan token pemulihan untuk sesi aktif yang kehilangan token. Uji restart di lingkungan uji, scan ulang, akhiri sewa dan pastikan loker kembali empty. Hindari redeploy selama latihan. |
| Tinggi | web/public/script.js mengirim continue saat kode dimasukkan lalu end saat pilihan akhir diklik. routes/lockers.js menjadwalkan unlock untuk keduanya. routes/firmware.js menunggu transisi pintu tertutup setelah pendingEnd. Menutup sebelum memilih akhir dapat membuat sesi menunggu siklus berikutnya. | Idealnya pilih aksi sebelum satu permintaan akses. Saat latihan, tunggu respons akhir sebelum menutup. Verifikasi completed dan empty. Jika layanan sudah tutup, continue ditolak dan TFT menampilkan jadwal. Jadwalkan demo sepenuhnya dalam jam buka. |
| Tinggi | Pemulihan TFT setelah pintu tertutup menunggu sync sukses beserta QR atau status layanan tutup. Log selesai menggambar tidak mengukur hasil di panel. | Pastikan QR bisa dipindai kembali setelah kedua penutupan. Jika layar kosong, ikuti HARDWARE_WIRING_GUIDE.md bagian uji pemulihan. Jangan menitipkan barang sebelum akses ulang teruji. |
| Sedang | backend_poller.cpp memakai setInsecure dan Serial mencetak URL bertoken. Saat frozen, isTokenValid menerima token di riwayat tanpa batas 60 detik. | Gunakan jaringan terkendali, data fiktif dan layar presentasi tanpa token atau kode. Aktifkan verifikasi sertifikat dan samarkan log sebelum penggunaan publik. |

## Gladi bersih

1. Siapkan petugas, akses pemulihan manual, jaringan cadangan, ponsel dan akun uji. Pastikan tidak ada barang atau sesi milik orang lain. Jangan menjalankan seed atau resolve sebagai persiapan rutin.
2. Periksa jam buka, loker empty, pintu tertutup, relay mati, controller online dan beberapa sync sukses berurutan. Scan QR dari kamera ponsel dan pastikan halaman menunjukkan loker fisik yang benar. Jika dua unit aktif, pastikan hanya unit yang dipilih bereaksi.
3. Sewa memakai data uji. Simpan kode delapan karakter secara privat. Backend menandai occupied dan memulai durasi saat transaksi rent berhasil. Buka, tahan sampai log terbuka dan sync sukses, lalu tutup. Periksa kunci, QR dan status occupied.
4. Gunakan browser yang sama agar rental_id tersedia. Scan ulang setelah lebih dari 60 detik. Masukkan kode, pilih Buka dan akhiri sewa, tunggu permintaan diterima, buka pintu lalu tutup. Periksa completed, empty, kunci fisik, QR yang kembali berputar dan halaman sewa baru.
5. Ulangi sepuluh siklus per unit termasuk satu penutupan setelah relay mati otomatis. Catat hasil di tabel. Hentikan jika unit salah terbuka, relay terlambat mati, layar kosong, status macet atau perangkat restart. Jangan mengulang perintah buka berturut-turut. Petugas perlu memeriksa kondisi fisik dan sesi sebelum tindakan pemulihan.
6. Pisahkan simulasi timeout dan lima kode salah dari alur utama. Pemeriksaan timeout berjalan tiap 30 detik setelah ambang dua menit. Penguncian akibat percobaan gagal berlangsung lima menit. Jika latihan gagal, gunakan rekaman yang sudah disiapkan dan jelaskan sebagai simulasi.

| Unit dan siklus | Durasi relay | QR setelah sewa | Scan ulang | QR setelah akhir | completed dan empty | Hasil |
|---|---|---|---|---|---|---|
| 01 / 1–10 | Belum diukur | 2 kali QR hilang saat pintu ditutup | Belum dirinci | 1 kali rotasi tidak kembali | Belum dirinci | 7 berhasil, 3 perlu restart ESP32 |
| 02 / 1–10 | | | | | | Belum diuji |

Keputusan lanjut memerlukan hasil fisik yang konsisten, batas relay terverifikasi dan jalur pemulihan yang bisa digunakan petugas. Simpan bukti tanpa kode akses atau data pribadi.

## Pemantauan langsung COM4 pada 18 Desember 2026

Controller esp32_01 sesuai konfirmasi operator. Firmware terpasang, tanpa flash ulang. Selama 180 detik monitor mencatat 170 sync berhasil, median 180 ms, persentil ke-95 320 ms, maksimum 509 ms. Tidak terlihat error sync atau restart. Firmware melaporkan 34 kali selesai menggambar QR. Durasi penggambaran 78 sampai 81 ms.

Tidak ada log Relay ON, Relay OFF atau perubahan Door pada jendela tersebut. Hasil ini hanya mencakup kondisi siaga. Belum ada bukti mengenai waktu klik ke solenoid, penguncian, atau keterbacaan QR fisik setelah kedua penutupan. Token baru tidak disuntikkan atau diuji secara terpisah.

## Verifikasi v3.3 pada COM4

Upload esp32_01 berhasil dan hash terverifikasi. Dalam 90 detik pemantauan setelah flash, Serial mencatat 88 sync sukses dan 18 render QR selesai. Tidak ada log relay, perubahan pintu, atau reset TFT otomatis selama periode tersebut. Tes C++ lokal door_cycle dan rental_display lulus. Pada pemantauan siaga ini, akhir sewa belum diuji. Pastikan satu reset ST7789 setelah konfirmasi empty, kemudian verifikasi dua rotasi QR dengan kamera tanpa reset tambahan.

## Uji fisik esp32_01 setelah penggantian relay, 19 Desember 2026

Operator mengonfirmasi bahwa solenoid berfungsi dengan relay baru. Setelah sewa berakhir, TFT pulih otomatis dan QR kembali berotasi. Hasil ini berlaku untuk konfigurasi yang diuji dengan firmware v3.3. Penyebab gangguan TFT sebelumnya belum dapat dipastikan.

Durasi pemulihan dan jumlah reset TFT tidak diukur dalam uji ini. Hasil pengujian berulang menyusul di bawah.

## Hasil 10 siklus esp32_01, 19 Desember 2026

| Hasil yang dilaporkan operator | Siklus | Persentase dari 10 percobaan |
|---|---:|---:|
| Berhasil tanpa kendala | 7 | 70% |
| QR hilang ketika pintu ditutup saat sewa masih aktif | 2 | 20% |
| QR tidak kembali berotasi setelah akhir sewa | 1 | 10% |

Ketiga kegagalan memerlukan restart ESP32. Urutan kejadian dan log tiap kegagalan belum tersedia. Persentase ini hanya menggambarkan sepuluh percobaan tersebut.

Pada v3.3, QR yang tetap sama selama sewa adalah perilaku normal. QR yang menghilang adalah kegagalan. Penutupan biasa memicu gambar ulang tanpa reset ST7789. Reset otomatis memerlukan URL baru dan konfirmasi empty. Belum diketahui apakah reset otomatis berjalan pada percobaan akhir sewa yang gagal.

### Uji pembeda berikutnya

1. Rekam Serial Monitor sejak sebelum unlock. Catat urutan Relay OFF, TERTUTUP, Sync, URL baru, Backend: empty, Reset ST7789 dan QR selesai digambar. Catat juga hal yang terlihat pada layar.
2. Bandingkan penutupan ketika relay masih aktif dengan penutupan setelah log Relay OFF otomatis. Catat apakah layar terganggu saat relay mati atau baru saat switch berubah.
3. Saat gagal, simpan log sebelum restart. Jika sync masih berjalan, kirim TFT_RESET sekali dengan akhir baris LF melalui monitor yang sudah terbuka. Catat apakah gambar pulih dan dapat dipindai. Jangan sertakan token atau kode sewa dalam laporan.
