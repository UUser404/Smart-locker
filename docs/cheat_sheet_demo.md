# Cheat Sheet Demo — Smart Locker IoT

> Baca [audit dan checklist gladi bersih](AUDIT_DEMO.md) sebelum menjalankan skenario. Gunakan loker uji kosong dan data fiktif.

---

## 1. URL & Akses

| Item | URL / Nilai |
|---|---|
| **Backend production** | `https://smart-locker-backend-a2ck.onrender.com` |
| **Health check** | `https://smart-locker-backend-a2ck.onrender.com/` |
| **GitHub repo** | `https://github.com/UUser404/Smart-locker` |
| **Branch aktif** | `main` |
| **Firebase Console** | `https://console.firebase.google.com/project/smart-locker-project-45bac` |
| **Render Dashboard** | `https://dashboard.render.com` |

### Akun Testing

| Username | Password | Role | Untuk |
|---|---|---|---|
| Buat/ambil dari pengelola demo | Jangan disimpan di repositori | admin | Akses reports, resolve locker |
| Buat/ambil dari pengelola demo | Jangan disimpan di repositori | petugas | Akses dashboard locker, resolve |

Jangan menaruh username/password aktif, token, atau kredensial deployment di
cheat sheet yang dibagikan atau di-commit. Kredensial yang pernah tercatat
di riwayat repositori perlu dirotasi oleh pengelola sistem.

### Device Token (Firmware)
Diambil dari konfigurasi rahasia controller yang dikelola oleh pengelola sistem.

Header: `X-Device-Token: <DEVICE_TOKEN>`

---

## 2. Persiapan 10 Menit Sebelum Demo

### a. Hangatkan backend (WAJIB)
Render free tier tidur setelah 15 menit idle. Bangunkan:
* Buka di browser: `https://smart-locker-backend-a2ck.onrender.com/`
* Tunggu sampai muncul:
```json
{
  "status": "ok",
  "message": "Smart Locker backend jalan"
}
```
> ⏱ Bisa 30-60 detik. Jangan panik.

### b. Cek firmware status
1. Colok ESP32 ke laptop (power, tidak perlu upload)
2. Buka VS Code, terminal di `firmware/smart-locker`
3. Jalankan: `pio device monitor`
4. Harus muncul:
   ```text
   [Sync] OK
   [QR] Locker 0: URL baru
   ```
5. Kalau `[Sync] HTTP 401` → device token salah.
6. Kalau tidak ada log → cabut-colok USB ESP32.

### c. Cek koneksi WiFi kampus
Firmware harus dapat IP. Lihat Serial Monitor:
```text
[WiFi] Terhubung. IP: 10.10.30.xxx
```
* Kalau IP `0.0.0.0` atau `[WiFi] Timeout` → ESP32 belum terdaftar di whitelist MAC kampus. Hubungi IT.

### d. Siapkan Thunder Client
Buka VS Code → Thunder Client. Pastikan request berikut sudah ada:
* `POST /api/auth/login` → body admin
* `GET /api/admin/lockers` → Bearer token
* `POST /api/admin/lockers/locker_01/resolve`

---

## 3. Alur Demo (15 menit)

### SKENARIO 1: Lihat Status Locker (1 menit)
* **Tujuan:** Periksa kesiapan loker yang akan digunakan.
* **Langkah**
  1. Thunder Client → `POST /api/auth/login`
     ```json
     {
       "username": "admin",
       "password": "<PASSWORD_DARI_PENGELOLA_DEMO>"
     }
     ```
  2. Copy token dari response.
  3. GET /api/admin/lockers dengan Bearer token dari login.
  4. Pastikan loker demo berstatus empty dan controller yang sesuai online.
* **Yang dijelaskan:** *"Backend jadi single source of truth, semua locker konsisten, real-time."*

---

### SKENARIO 2: Sewa Locker via Web (3 menit)
* **Tujuan:** Tunjukkan alur user sewa locker end-to-end.
* **Prasyarat:** Scan QR dengan kamera HP dan pastikan web pelanggan membuka loker yang sesuai.
* **Langkah:**
  1. Buka web di HP/laptop.
  2. Scan QR locker (tampil di TFT locker 0).
  3. Isi nama & no HP.
  4. Klik "Sewa".
  5. Simpan kode unik delapan karakter secara privat.
  6. Locker terbuka (relay klik, pintu bisa dibuka manual).
  7. Tunggu sync pintu terbuka, lalu tutup. Pastikan terkunci dan QR bisa dipindai. Durasi sewa sudah dimulai saat rent berhasil.
* **Yang dijelaskan:** *"Tanpa akun, tanpa install. Hanya scan QR dinamis, isi nama & no HP."*
* **Kalau web belum siap:** demo via Thunder Client:
  ```text
  POST /api/lockers/locker_01/rent
  Body: { "nama": "Demo", "no_hp": "08123456789", "token": "<dari TFT>" }
  ```

---

### SKENARIO 3: Ambil Barang & Akhiri Sewa (2 menit)
* **Tujuan:** Tunjukkan flow user ambil barang.
* **Langkah:**
  1. Scan QR lagi di locker yang sama.
  2. Input kode unik tadi.
  3. Pilih **Buka dan akhiri sewa** sekali dan tunggu permintaan diterima.
  4. Buka pintu dan pastikan sensor mendeteksi kondisi terbuka.
  5. Ambil barang, tutup pintu.
  6. Pastikan sesi completed dan loker empty sebelum melanjutkan.
* **Cek di Thunder Client:**
  ```text
  GET /api/rentals/<rental_id>/status
  ```
  Periksa rental_status bernilai completed dan total_duration_seconds.
* **Yang dijelaskan:** *"Durasi dihitung otomatis. Sesi selesai saat pintu ditutup, bukan saat user klik tombol."*

---

### SKENARIO 4: QR Dinamis (1 menit)
* **Tujuan:** Tunjukkan rotasi QR saat loker empty. Backend mencoba rotasi tiap 5 detik dan TFT mengikuti sync.
* **Langkah:**
  1. Arahkan kamera HP ke TFT locker.
  2. Amati dua pembaruan QR tanpa memperlihatkan URL token kepada audiens.
  3. Bandingkan — token beda.
* **Yang dijelaskan:** Token berlaku 60 detik saat empty. Saat disewa, rotasi berhenti dan masa berlaku diabaikan selama token masih tersimpan.

---

### SKENARIO 5: Timeout Detection (2 menit)
* **Tujuan:** Tunjukkan auto-deteksi pintu tidak tertutup.
* **Langkah:**
  1. Sewa locker (scan + rent).
  2. Buka pintu, JANGAN tutup.
  3. Tunggu lebih dari dua menit dan beri waktu hingga siklus pemeriksaan berikutnya (30 detik).
  4. Backend auto-flag `needs_attention`.
  5. Cek Thunder Client:
     ```text
     GET /api/admin/lockers
     ```
     Status locker = `needs_attention` ✅
  6. Push notification terkirim ke app petugas (kalau FCM aktif).
* **Yang dijelaskan:** *"Sistem deteksi sendiri locker bermasalah. Petugas dapat notifikasi tanpa harus cek manual."*

---

### SKENARIO 6: Petugas Resolve (2 menit)
* **Tujuan:** Tunjukkan flow petugas.
* **Langkah:**
  1. Login sebagai `petugas1`.
  2. Cek locker yang `needs_attention`.
  3. Klik "Resolve" → locker kembali `empty`, siap disewa ulang.
* **Via Thunder Client:**
  ```text
  POST /api/admin/lockers/locker_01/resolve
  Auth: Bearer <token petugas1>
  ```
  Response: `{ "status": "ok", "new_status": "empty" }`

---

### SKENARIO 7: Laporan Admin (2 menit)
* **Tujuan:** Tunjukkan data tersimpan & bisa dilaporkan.
* **Langkah:**
  1. Login admin.
  2. `GET /api/admin/reports/rentals`
  3. Response:
     ```json
     {
       "stats": {
         "total_rentals": N,
         "avg_duration_seconds": ...,
         "busiest_locker_id": "locker_01"
       },
       "rentals": [...]
     }
     ```
  4. Perhatikan: no_hp di-mask (`0812****89`).
* **Yang dijelaskan:** *"Semua sesi tercatat. Untuk audit/pengelola aset. No HP di-mask sebagian untuk privasi."*

---

### SKENARIO 8: Rate Limiter (1 menit)
* **Tujuan:** Tunjukkan proteksi kode unik.
* **Langkah:**
  1. Coba akses locker dengan kode salah 5x berturut-turut.
  2. Percobaan ke-5: `429 Too Many Requests`.
  3. Locker terkunci 5 menit.
* **Yang dijelaskan:** *"Kode unik disimpan dalam bentuk hash. Rate limiter cegah brute-force."*

---

## 4. Troubleshooting Cepat

* **Backend 500 / timeout**
  * *Gejala:* Semua endpoint balas 500.
  * *Cek:* Firestore quota exceeded.
  * *Solusi:* Buka Firebase Console → Usage. Kalau harian over → tunggu reset (07:00 UTC / 14:00 WIB). Kalau sering → hubungi Galuh (masalah rotator token).

* **Firmware tidak muncul di Serial Monitor**
  * *Gejala:* `pio device monitor` jalan tapi tidak ada log.
  * *Solusi:* Cabut-colok USB ESP32. Cek COM port (`dir` di Device Manager). Tekan tombol EN di board ESP32. Update `platformio.ini` kalau port berubah: `upload_port = COM10`.

* **Firmware HTTP 401**
  * *Gejala:* `[Sync] HTTP 401` di Serial Monitor.
  * *Solusi:* Cek `DEVICE_TOKEN` di `config.h`. Bandingkan dengan Firestore → `controllers/esp32_01.authToken`. Kalau beda, copy yang benar dari Firestore.

* **Firmware HTTP 404**
  * *Gejala:* `[Sync] HTTP 404 Cannot POST /api/firmware/esp32_01/sync`.
  * *Solusi:* Endpoint `/sync` belum deploy. Hubungi Galuh untuk deploy ulang.

* **QR tidak muncul di TFT**
  * *Gejala:* TFT blank atau putih.
  * *Cek:* Wiring SPI (`SCLK=18, MOSI=23, CS=4, DC=16, BLK=19`). `VCC=3.3V`, GND common. `RES` harus HIGH (colok 3.3V). Upload firmware dengan `ENABLE_TFT true`.

* **Locker tidak terbuka saat sewa**
  * *Gejala:* Sewa sukses, tapi solenoid tidak trigger.
  * *Cek:* Serial Monitor harus muncul `[Cmd] Locker X: UNLOCK`. Kalau muncul tapi relay tidak klik → wiring relay (`VCC`, `GND`, `IN`). Kalau tidak muncul → cek Firestore `pendingCommand: "unlock"`. Cek wiring solenoid + flyback diode.

* **Race condition (2 device scan sama)**
  * *Gejala:* Dua user scan locker yang sama, yang kedua dapat `409`. Ini normal.
  * *Response:*
    ```json
    { "status": "error", "message": "Locker sudah terisi" }
    ```
    User harus cari locker lain.

---

## 5. FAQ (Sering Ditanya Dosen)

* **Q: Kenapa ESP32 polling, bukan push?**  
  **A:** Backend di internet publik, ESP32 di jaringan lokal (di balik NAT). Backend tidak bisa connect ke ESP32. Jadi ESP32 yang inisiatif polling dengan interval target 1 detik.

* **Q: Bagaimana kalau koneksi putus?**  
  **A:** Firmware retry otomatis dengan exponential backoff. State di backend tetap aman. Saat koneksi pulih, sync lanjut normal.

* **Q: Kenapa QR dinamis?**  
  **A:** Rotasi membatasi waktu pemakaian ulang tautan saat loker kosong. Saat disewa, QR dibekukan dan akses memerlukan kode.

* **Q: Kenapa pakai Firestore, bukan MySQL?**  
  **A:** Free tier cukup, realtime, tidak perlu setup server DB. Untuk prototipe kampus, cocok. Kalau production, pertimbangkan PostgreSQL.

* **Q: Bagaimana race condition dicegah?**  
  **A:** Firestore transaction di endpoint `/rent`. Request pertama commit occupied, request kedua baca state terbaru → ditolak `409`.

* **Q: Bagaimana keamanan kode unik?**  
  **A:** Hash SHA-256, tampil 1x saja. Rate limiter 5x gagal → lock 5 menit. Pesan error generik supaya tidak bisa ditebak.

* **Q: Bagaimana scaling ke lebih banyak locker?**  
  **A:** Endpoint status mengambil controller secara dinamis. Daftarkan ID dan
  token unik dengan `npm run register:controller`, petakan controller ke
  locker (`controllerId` + `lockerIndex`) dengan `npm run configure:locker`,
  lalu flash firmware dengan identitas itu. Backend tidak perlu diubah untuk
  controller baru, tetapi perangkat tidak auto-enroll tanpa provisioning
  karena endpoint firmware mewajibkan token.

* **Q: Kenapa pakai endpoint `/sync`?**  
  **A:** Hemat request — gabung poll + report jadi 1 request. ESP32 lebih ringan. State pintu dideteksi backend dari perbandingan.

---

## 6. Tim & Kontak

| Nama | Scope | Kontak |
|---|---|---|
| Galuh | Backend & Firmware | (WA kamu) |
| Alfian | Hardware & Wiring | (WA Alfian) |
| Reza | Web & App Petugas | (WA Reza) |

---

## 7. Doa & Mentalitas

Yang harus diingat:
1. **Prep > improvisasi.** 10 menit persiapan hemat 30 menit panik.
2. Kalau error, **jelasin**. *"Ini karena X, solusinya Y"* lebih baik dari *"hmm kok error ya"*.
3. Dosen penguji tahu hardware IoT itu ribet. Mereka **tidak expect demo sempurna** — mereka expect pemahaman kamu.
4. Kalau benar-benar gagal demo, kamu masih punya:
   * Serial Monitor log (bukti firmware kerja)
   * Postman/Thunder Client history (bukti endpoint kerja)
   * Firestore data (bukti data tersimpan)
   * Dokumentasi lengkap
