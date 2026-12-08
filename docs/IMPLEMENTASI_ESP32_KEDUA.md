# Dokumentasi Implementasi Multi-Controller (ESP32 Kedua)

**Tanggal Persiapan:** 3 Desember 2026
**PIC:** Galuh (Backend & Firmware)
**Status:** Persiapan Selesai (Menunggu Eksekusi Hardware)

## 1. Latar Belakang

Sebelumnya, sistem menggunakan 1 unit ESP32 (`esp32_01`) untuk mengendalikan 2 locker (`locker_01` dan `locker_02`). Hal ini menyebabkan bug pada aplikasi Flutter di mana status online/offline kedua locker selalu sama (karena membaca heartbeat dari controller yang sama).
Untuk menyelesaikannya, arsitektur diubah menjadi **Multi-Controller**, di mana setiap locker dikendalikan oleh ESP32 yang berbeda.

## 2. Perubahan di Sisi Backend & Database

### A. Update `seedController.js`

File `backend-express/seedController.js` telah diperbarui untuk meng-generate token otomatis untuk dua controller sekaligus (`esp32_01` dan `esp32_02`).

- **Token ESP32-01:** `70cd4fbd2fd930b1844d7dcff3bb9270`
- **Token ESP32-02:** `1234567890abcdef1234567890abcdef` (Token baru untuk ESP kedua)

### B. Konfigurasi Firestore (Database)

Untuk memisahkan jalur antara Locker 1 dan Locker 2, data di collection `lockers` harus disesuaikan:

- **locker_01:** `controllerId: "esp32_01"`, `lockerIndex: 1`
- **locker_02:** `controllerId: "esp32_02"`, `lockerIndex: 0` _(Diubah oleh Reza)_

## 3. Perubahan di Sisi Firmware (ESP32 Kedua)

File `firmware/smart-locker/src/config.h` telah disiapkan khusus untuk di-flash ke perangkat ESP32 yang baru. Perubahan utamanya:

- `CONTROLLER_ID` diubah menjadi `"esp32_02"`.
- `DEVICE_TOKEN` diganti dengan token `esp32_02` yang baru.
- `ACTIVE_LOCKERS` tetap di-set `1` (karena ESP32 kedua hanya menangani 1 locker fisik).

_(Catatan: File `main.cpp` dan library lainnya tidak perlu diubah karena sudah mendukung logika multi-controller secara dinamis)._

## 4. Rencana Pengujian (TBD)

Menunggu perangkat ESP32 kedua di-flash dan dirakit oleh tim hardware. Langkah pengujian yang akan dilakukan:

1.  Flash firmware `config.h` baru ke ESP32 kedua.
2.  Nyalakan kedua ESP32 secara bersamaan.
3.  Pastikan di App Flutter, `locker_01` dan `locker_02` berstatus **Online**.
4.  Matikan ESP32 kedua.
5.  Pastikan `locker_02` berubah menjadi **Offline**, sementara `locker_01` tetap **Online**.

## 5. Log Update (Reza)

Reza telah melakukan perbaikan pada sisi database (Locker 2 fix) pada 3 Des 2026. Dokumentasi ini dibuat agar sinkron dengan perubahan tersebut.
