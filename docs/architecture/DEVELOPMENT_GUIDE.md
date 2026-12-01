# Dokumentasi Konsep — Smart Locker IoT

> **Panduan historis, bukan sumber spesifikasi aktif.** Isi utama terakhir
> diperbarui pada 30 September 2026 dan memuat keputusan yang kemudian berubah,
> termasuk kamera QR di dalam web dan skala prototipe 4 locker. Acuan saat ini:
> [peta dokumentasi](../README.md),
> [keputusan alur QR](../decisions/CR_SCAN_BARU.md),
> [progress backend/firmware](../status/DOKUMENTASI_PROGRESS_BACKEND.md),
> dan [kontrak API](../API.md). Riwayat di bawah dipertahankan agar konteks lama
> tidak hilang.

## 1. Ringkasan Proyek

Smart Locker adalah sistem penyewaan locker otomatis, **sepenuhnya berbasis web** — tanpa akun permanen dan tanpa install aplikasi apa pun. Tiap unit locker punya **layar kecil (TFT) yang menampilkan QR dinamis** — token-nya berganti **tiap 5 detik selama locker kosong**, lalu **dibekukan** (berhenti berganti) begitu ada yang menyewa, supaya QR tetap sama saat dipakai ambil barang nanti.

Alur inti:

1. User menggunakan kamera bawaan HP untuk membaca QR di layar locker; kamera membuka URL web dengan identitas locker dan token.
2. Web validasi token QR ke backend → isi **nama & nomor HP** saja, tanpa daftar akun
3. Sistem memberi **kode unik 1x lihat** (dengan tombol copy) → user simpan sendiri, locker langsung terbuka, sesi mulai
4. Model sesi seperti **parkir**: durasi dihitung dari waktu pakai, bukan ditentukan di awal
5. Locker otomatis terkunci lagi lewat **sensor magnet** yang mendeteksi pintu tertutup
6. Untuk ambil barang: kamera bawaan HP membuka tautan QR locker yang sama → masukkan kode unik → pilih **lanjut sewa** atau **akhiri sewa**

Dibangun sebagai project pembelajaran IoT. Panduan lama ini merencanakan 4 locker; lingkup prototipe yang lebih baru adalah **2 locker**, sementara konfigurasi firmware checkout saat ini mengaktifkan 1 (lihat [peta dokumentasi](../README.md)).

---

## 2. Analisis 5W1H

| Aspek     | Penjelasan                                                                                                                                                                                    |
| --------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **What**  | Sistem locker sewa otomatis berbasis QR dinamis & web, tanpa akun permanen dan tanpa app                                                                                                      |
| **Where** | Prototipe di lingkungan kampus; backend di-hosting di internet, firmware locker ada di jaringan lokal kampus                                                                                  |
| **Who**   | Mahasiswa & staf kampus sebagai pengguna utama; juga melibatkan pengelola aset, IT, dosen, keamanan/kebersihan                                                                                |
| **Why**   | Proyek belajar IoT (kontrol solenoid, sensor, sistem multi-komponen: backend + firmware + web)                                                                                                |
| **When**  | Dipakai kapan saja selama sistem online; tiap sesi 1x pakai, lama pakainya bebas (dihitung, bukan ditentukan di awal)                                                                         |
| **How**   | Kamera bawaan HP membuka URL QR → isi nama & no HP → dapat kode unik → locker terbuka, timer jalan → buka ulang tautan yang sama, masukkan kode unik, lalu pilih lanjut/akhiri sewa |

---

## 3. Konsep Interaksi Pengguna

### Sewa Baru (Locker Kosong)

1. Pelanggan mengarahkan kamera bawaan HP ke QR dinamis pada layar locker; kamera membuka URL web yang berisi identitas locker dan token.
2. Web membaca `locker_id` dari path dan `token` dari query string, lalu mengirimkannya ke backend untuk divalidasi.
3. Web mengecek status locker → kosong → tampilkan **form singkat**: nama & nomor HP
4. User submit → backend generate **kode unik** (alfanumerik 6-8 karakter) → ditampilkan **1 kali** di layar dengan tombol copy, disertai peringatan untuk disimpan sendiri
5. Locker terbuka (solenoid energized), waktu mulai (`started_at`) dicatat — titik ini seperti "ambil tiket parkir". QR di layar locker juga **berhenti berganti (dibekukan)** mulai titik ini, karena locker sudah `occupied`
6. User menyimpan barang, menutup pintu → sensor magnet mendeteksi tertutup → solenoid otomatis terkunci lagi, sesi tetap **aktif**
7. Selama locker dipakai, pelanggan dapat membuka kembali tautan QR yang sama untuk melihat durasi berjalan.

### Ambil Barang / Buka Ulang (Locker Terisi)

8. Kamera bawaan HP membuka kembali tautan QR di layar locker yang sama — URL-nya **tidak berubah** selama sesi aktif.
9. Web mengecek status locker → terisi → tampilkan pesan **"Locker sudah terisi. Jika Anda penyewa locker ini, masukkan kode unik untuk membukanya"**
10. User masukkan kode unik → kalau valid, tampil 2 pilihan:
    - **"Buka & Lanjut Sewa"** — locker terbuka, sesi tetap aktif setelah pintu ditutup lagi (misal user cuma mau ambil sesuatu tapi masih perlu locker)
    - **"Ambil Barang & Akhiri Sewa"** — locker terbuka, begitu pintu ditutup lagi sesi dianggap selesai, **total durasi dihitung** dari `started_at` sampai saat itu
11. Kalau kode salah → pesan generik **"Kode tidak valid"** (sengaja tidak dibedakan dari kasus "locker ini bukan milik Anda", supaya tidak memberi petunjuk ke orang yang coba menebak)

### QR Kedaluwarsa

12. Kalau token QR yang dibuka sudah tidak berlaku, web menampilkan pesan **"QR sudah kedaluwarsa, silakan scan ulang dengan kamera HP"** — lihat [API.md](../API.md), bagian 12.

### Race Condition (2 Device Scan Bersamaan)

13. Kalau locker masih kosong tapi 2 device submit form sewa nyaris bersamaan, permintaan pertama berhasil; permintaan berikutnya ditolak dengan HTTP 409 dan pesan **"Locker sudah terisi"**.

---

## 4. Konsep Alur Sistem (End-to-End)

```
[Kamera HP membaca QR di depan locker] --> [Membuka URL web]
        |
        v
[Backend validasi token] --(valid)--> [Web cek status locker] --(kosong)--> [Form nama & no HP] --> [Backend: generate kode unik, catat started_at]
        |                                     |                                                              |
   (token basi)                               v                                                              v
        |                                (terisi)                                                  [Perintah unlock diantrikan]
        v                                     |                                                              |
[Scan ulang QR dengan kamera HP,              v                                                              v
 buka URL lagi]                       [Input kode unik] <---------------------------------------- [Firmware sync ambil perintah + URL qr_tokens]
                                              |                                                              |
                                              v                                                              v
                                    [Pilih: Lanjut Sewa / Akhiri Sewa]                                                              [Solenoid terbuka, layar TFT render URL QR,
                                              |                                                   sensor magnet mulai dipantau]
                                              v                                                              |
                                                                                    [Pintu ditutup] --> [Firmware laporkan event "closed"]
                                                                                              |
                                              +-------------------------------+-------------------------------+
                                              |                                                               |
                                     (pilihan = akhiri sewa)                                     (pilihan = lanjut sewa / sewa baru)
                                              |                                                               |
                                              v                                                               v
                                [Backend hitung total durasi,                                    [Locker kembali status
                                 sesi selesai, locker jadi kosong]                                 occupied, sesi tetap aktif]
```

**Penanganan pintu tidak tertutup:** kalau setelah perintah unlock dieksekusi, firmware tidak pernah mengirim event `"closed"` dalam **2 menit**, backend otomatis menandai locker **`needs_attention`**, mengirim **push notification** ke app Flutter Petugas Keamanan & Kebersihan, dan locker ini diblokir dari penyewaan baru sampai petugas mengecek & menutupnya secara manual lalu menekan tombol resolve di app.

---

## 5. Arsitektur Sistem

- **Backend server (hosting internet):** single source of truth untuk status locker (`empty` / `occupied` / `needs_attention`), sesi sewa, kode unik (disimpan dalam bentuk hash), dan **token QR** per locker yang dirotasi berkala
- **Firmware (ESP32 per unit controller, menangani hingga 4 locker):** karena backend ada di internet sementara ESP32 ada di jaringan lokal kampus, **ESP32 yang polling ke backend** (interval 2 detik) untuk ambil perintah unlock **dan token QR terbaru tiap locker** (dirender ke layar TFT), dan melaporkan perubahan status sensor magnet — arah komunikasi ini terbalik dari desain awal project (backend memanggil ESP32 langsung), karena sekarang backend perlu bisa diakses dari internet oleh siapa saja yang scan QR
- **Web pelanggan:** semua interaksi publik lewat browser HP. Kamera bawaan HP membuka URL QR; halaman web menangani form sewa, kode unik, dan akses ulang. Halaman web tidak memindai QR melalui kameranya sendiri dan tidak memiliki fitur admin.
- **App Flutter (internal, Petugas Keamanan & Kebersihan):** dashboard status semua locker, tombol resolve untuk locker `needs_attention`, dan push notification (via FCM) saat ada locker bermasalah — dipilih Flutter khusus di sisi ini karena kebutuhan notifikasi push, bukan sekadar preferensi
- **Solenoid door lock:** dikontrol relay dari ESP32, skema fail-secure (default terkunci, terbuka hanya saat menerima sinyal), tetap energized sampai sensor magnet mendeteksi pintu tertutup (bukan pulsa waktu tetap)
- **Sensor magnet (reed switch):** mendeteksi pintu terbuka/tertutup, jadi pemicu auto-lock sekaligus sinyal ke backend untuk menyelesaikan atau melanjutkan sesi

---

## 6. Kebutuhan Komponen (Draft Awal)

| Komponen                    | Spesifikasi                                            | Fungsi                                                                               |
| --------------------------- | ------------------------------------------------------ | ------------------------------------------------------------------------------------ |
| Microcontroller (ESP32)     | 1 unit (kontrol 4 relay + 4 sensor magnet)             | Polling backend, kontrol solenoid, baca sensor                                       |
| Relay module                | 4 channel, aktif LOW                                   | Switch tiap solenoid                                                                 |
| Solenoid door lock          | 12V, fail-secure, 4 unit                               | Mekanisme kunci elektronik tiap locker                                               |
| Sensor magnet (reed switch) | 4 unit                                                 | Deteksi pintu terbuka/tertutup                                                       |
| Adaptor 12V                 | Switching, arus cukup untuk 4 solenoid                 | Suplai daya solenoid                                                                 |
| Step-down buck converter    | 12V → 5V                                               | Suplai daya ESP32 dari sumber sama                                                   |
| Diode 1N4007                | 4-8 unit                                               | Proteksi flyback dari beban induktif solenoid                                        |
| Terminal block              | Screw terminal 2 jalur                                 | Titik pembagi daya dari adaptor ke 2 jalur                                           |
| Barcode/QR stiker           | ~~Cetak, 1 per locker~~ **Diganti layar TFT di bawah** | ~~Berisi link web unik ke halaman kontrol locker~~                                   |
| Layar TFT IPS 1.3" 240×240  | 4 unit pada rancangan awal                            | Menampilkan QR dinamis; lihat [RAB aktual](../../hardware/RAB%20PROJECT%20SMART%20LOCKER.xlsx) |
| Casing/rangka locker        | Lemari 4 pintu 2 susun                                 | Struktur fisik locker                                                                |
| Server backend              | Hosting internet (VPS/cloud kecil)                     | Menjalankan API, database sesi sewa & locker                                         |

Detail harga ada di [RAB hardware](../../hardware/RAB%20PROJECT%20SMART%20LOCKER.xlsx).

---

## 7. Software / Tools (status kode saat ini)

Tabel ini menggantikan status "belum diputuskan" pada catatan konsep awal.
Status implementasi tidak menyatakan fitur telah diuji atau deployment telah
diverifikasi.

| Tools                                                     | Fungsi                                                         | Status                                             |
| --------------------------------------------------------- | -------------------------------------------------------------- | -------------------------------------------------- |
| PlatformIO                                                | Build firmware ESP32                                          | ✅ Terlihat pada `firmware/smart-locker/platformio.ini` |
| Node.js + Express                                         | REST API                                                       | ✅ Source ada di `backend-express/`                 |
| Cloud Firestore                                           | Penyimpanan data                                               | ✅ Dipakai backend                                  |
| Render                                                    | Hosting backend                                                | ✅ Dikonfigurasi; deployment harus diverifikasi    |
| HTML/CSS/JavaScript statis                                | Web pelanggan                                                  | ✅ Source ada di `mprojectapp/web/public/`          |
| Flutter SDK + Android Studio                              | App dashboard untuk Petugas Keamanan & Kebersihan              | ✅ Sudah diputuskan (reuse dari project dispenser) |
| Firebase Cloud Messaging (FCM)                            | Push notification ke app petugas saat locker `needs_attention` | ✅ Diintegrasikan; lihat catatan uji                |
| Git                                                       | Version control                                                | ✅ Repositori memakai Git                           |

---

## 8. Alur Pengerjaan Proyek

1. **Riset & finalisasi konsep** — alur scan langsung, kode unik, sensor magnet _(sudah selesai)_
2. **Elisitasi kebutuhan** — wawancara 4 stakeholder (pengguna akhir, pengelola aset, IT, keamanan/kebersihan) + JAD dengan dosen pengampu _(materi wawancara sudah dibuat, lihat `docs/elisitasi/`)_
3. **Pengadaan komponen & alat** — beli ESP32, relay, solenoid, sensor magnet, adaptor, bahan casing
4. **Setup backend & hosting** — rancang skema database (rental, locker, kode unik ter-hash), bangun endpoint sesuai [API.md](../API.md), siapkan hosting yang bisa diakses internet
5. **Bench test firmware** — uji 1 relay + 1 solenoid + 1 sensor magnet dulu, pastikan polling ke backend & pelaporan event pintu berjalan benar
6. **Bangun halaman web pelanggan** — form sewa, tampilan kode unik, input kode unik
7. **Bangun app Flutter Petugas Keamanan & Kebersihan** — dashboard status locker, tombol resolve, setup push notification (FCM)
8. **Integrasi ujung-ke-ujung** — dari scan barcode sampai locker terbuka, tertutup otomatis, sesi tercatat benar, dan notifikasi sampai ke app petugas
9. **Scale-up test (di luar prototipe 2 locker):** uji 4 index sekaligus sebelum menyatakan konfigurasi empat locker siap
10. **Rakit casing/mekanik fisik** — pasang solenoid, relay, sensor magnet dalam struktur locker yang aman
11. **Uji skenario tepi** — pintu tidak ditutup (timeout + push notification), kode salah berkali-kali (rate limit), 2 device scan bersamaan
12. **Simulasi penggunaan oleh orang awam** — minta orang lain coba alur lengkap tanpa instruksi
13. **Deploy prototipe** untuk demo/pengujian nyata di kampus

---

## 9. Kebutuhan Alat/Perkakas (Tools Fisik)

| Alat                                  | Fungsi                                                       |
| ------------------------------------- | ------------------------------------------------------------ |
| Solder + timah                        | Menyambung kabel relay, solenoid, sensor magnet, dan ESP32   |
| Multimeter                            | Cek tegangan, kontinuitas kabel, troubleshooting rangkaian   |
| Obeng set (plus/minus, kecil)         | Merakit casing locker dan mengencangkan terminal             |
| Bor kecil / cutter                    | Membuat lubang pemasangan solenoid, sensor magnet, dan kabel |
| Kabel jumper (male-female, male-male) | Wiring sementara saat bench test                             |
| Breadboard                            | Uji coba rangkaian sebelum dirakit permanen                  |
| Laptop + kabel USB                    | Upload firmware, development backend & web                   |
| Isolasi/heat shrink tube              | Mengamankan sambungan kabel                                  |

---

## 10. Pertimbangan Tambahan

- **Akuntabilitas tanpa akun permanen** — karena identitas cuma nama + no HP per sesi, penting memastikan data ini tersimpan cukup untuk investigasi kalau ada masalah (barang hilang, dsb), meski tidak ada login jangka panjang
- **Keamanan kode unik** — disimpan ter-hash, ditampilkan hanya 1 kali, dan dibatasi percobaan salah (rate limit) supaya tidak mudah ditebak
- **Rencana pembayaran masa depan** — saat ini prototipe kampus belum ada pembayaran; kalau nanti ditambahkan, alurnya direncanakan tetap dibayar di akhir sesi (saat mengakhiri sewa), bukan di muka
- **Koneksi firmware-backend terputus** — karena firmware bergantung pada polling ke internet, perlu dipikirkan bagaimana perilaku locker kalau koneksi internet di titik locker terputus sementara (retry otomatis, indikator status ke user)
- **Keamanan fisik solenoid fail-secure** — pastikan solenoid benar-benar default terkunci saat listrik mati
- **Beban dan penyalahgunaan backend** — backend publik memerlukan proteksi dasar (rate limiting per IP, dsb). QR dinamis membatasi pemakaian ulang token setelah kedaluwarsa, tetapi tidak membuktikan bahwa pemindai berada secara fisik di depan locker. Lihat [kontrak API](../API.md), bagian 12.
- **Rotasi QR vs masa berlaku token** — dua hal ini sengaja dipisah: layar locker tampilkan QR baru **tiap 5 detik** (locker `empty`) supaya sulit "dicuri lihat" dari jarak jauh, tapi token yang sama tetap **valid di backend selama 60 detik** sejak digenerate, supaya user yang baru scan masih sempat isi form nama & no HP tanpa keburu `TOKEN_EXPIRED`. Backend perlu simpan histori token singkat per locker (bukan cuma token yang sedang tampil) untuk validasi ini. Begitu locker `occupied`, token dibekukan (berhenti rotasi) sampai sesi selesai, supaya QR yang sama bisa dipakai scan ulang saat ambil barang
- **Distribusi app petugas** — karena app Flutter ini cuma dipakai internal (Petugas Keamanan & Kebersihan), perlu dipikirkan cara instalasinya (APK dibagikan langsung, bukan lewat Play Store, mengingat skala masih prototipe kampus)

---

## 11. Status Proyek

- [x] Konsep alur sewa tanpa akun (scan QR dinamis → form nama/no HP → kode unik → locker terbuka)
- [x] Model sesi seperti parkir: durasi dihitung dari waktu pakai
- [x] Mekanisme kunci: solenoid + sensor magnet (auto-lock saat pintu tertutup)
- [x] Alur ambil barang dengan pilihan lanjut/akhiri sewa
- [x] Mitigasi pintu tidak tertutup: timeout 2 menit + push notification + resolve lewat app petugas
- [x] Keputusan arsitektur firmware: ESP32 polling ke backend (karena backend hosting internet)
- [x] Keputusan hybrid: sisi pelanggan web (tanpa app, tanpa akun), sisi Petugas Keamanan & Kebersihan pakai app Flutter (dashboard + resolve + push notification)
- [x] QR dinamis pada TFT dibuka melalui kamera bawaan HP; bukan pemindai di dalam web
- [x] Lingkup prototipe mengikuti dokumen terbaru: 2 locker; skala 4 locker adalah rencana awal
- [x] Stakeholder & teknik elisitasi teridentifikasi, materi wawancara sudah dibuat
- [ ] Setup hosting backend & database
- [ ] Setup Firebase Cloud Messaging untuk push notification
- [x] Kontrak API tersedia di [API.md](../API.md); beberapa perilaku perlu dibaca bersama status implementasi dan hasil uji
- [ ] Pengembangan firmware (polling + kontrol relay + sensor magnet)
- [ ] Pengembangan halaman web pelanggan (form sewa, kode unik)
- [ ] Pengembangan app Flutter petugas (dashboard, resolve, push notification)
- [ ] Desain casing/mekanik fisik locker
- [ ] Pengujian skenario tepi (timeout, race condition, rate limit kode)
- [ ] Pengujian end-to-end dua locker fisik; scale-up hingga empat locker belum terverifikasi
- [ ] Pelaksanaan wawancara & JAD dengan stakeholder
