# Smart Locker IoT

Prototipe locker otomatis berbasis IoT dengan web pelanggan, console admin
responsif, dan aplikasi Android untuk petugas. Mulai membaca dokumentasi dari
[indeks dokumentasi](docs/README.md).

## Gambaran sistem

- **Pelanggan:** memindai QR pada layar locker menggunakan kamera bawaan HP.
  Kamera membuka tautan web; web memvalidasi status dan token ke backend.
- **Petugas:** menggunakan aplikasi Flutter Android untuk memantau locker dan
  menangani status yang memerlukan perhatian.
- **Admin:** menggunakan console Flutter responsif yang dapat dibangun untuk
  Flutter Web atau Android. Manajemen petugas dan pengaturan sistem belum
  tersedia.
- **Backend:** Express.js dan Firestore mengelola sewa, perintah perangkat,
  autentikasi, dan notifikasi.
- **Firmware:** ESP32 mengambil perintah dan melaporkan kondisi locker ke
  backend. `POST /sync` adalah jalur integrasi utamanya.
- **Perangkat keras:** ESP32, solenoid, sensor pintu, dan layar QR.

## Batasan dan status yang perlu dibaca

- Dokumen progres dan wiring terbaru yang tersedia mengacu pada prototipe
  **2 locker**. Kapasitas prototipe jangan disamakan dengan jumlah index yang
  dapat diterima kontrak API.
- Konfigurasi firmware pada checkout ini mengaktifkan **1 locker**. Verifikasi
  konfigurasi build dan rakitan fisik sebelum menyatakan jumlah perangkat yang
  benar-benar beroperasi.
- Status implementasi, hasil uji, dan bagian yang belum diuji dicatat pada
  [rekap progress backend/firmware](docs/status/DOKUMENTASI_PROGRESS_BACKEND.md),
  [progress aplikasi](docs/app/DOKUMENTASI_PROGRESS.md), dan
  [panduan wiring](docs/hardware/HARDWARE_WIRING_GUIDE.md). Jangan menganggap
  rencana atau fitur yang tertulis di desain sebagai bukti sudah diuji.

## Mulai membaca

1. [Indeks dan peta dokumen](docs/README.md)
2. [SKPL](docs/SKPL%20Smart%20Locker%20IoT-final.docx) — spesifikasi formal,
   perlu dibaca bersama catatan status pada indeks.
3. [Kontrak API](docs/API.md) — integrasi backend, firmware, web, dan app.
4. [Panduan konsep dan arsitektur](docs/architecture/DEVELOPMENT_GUIDE.md) —
   konteks historis; verifikasi terhadap API dan implementasi aktif.
5. [Elisitasi stakeholder](docs/elisitasi/) — latar belakang kebutuhan.

Informasi setup dan konfigurasi komponen berada pada dokumentasi di folder
masing-masing. Gunakan file contoh konfigurasi bila tersedia; jangan
menyimpan kredensial atau token deployment di dokumentasi.
