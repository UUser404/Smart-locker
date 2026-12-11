# Peta Dokumentasi Smart Locker

Dokumentasi dikelompokkan menurut bidang kerja. Dokumen lintas komponen tetap
di tingkat bersama; detail backend, firmware, perangkat keras, dan aplikasi
berada pada folder masing-masing.

## Acuan lintas komponen

| Topik | Acuan | Catatan |
|---|---|---|
| Kebutuhan formal | [SKPL](SKPL%20Smart%20Locker%20IoT-final.docx) | Addendum di bagian akhir mengesampingkan pernyataan lama yang bertentangan. |
| Kontrak integrasi | [API](API.md) | Acuan route, autentikasi, request/response, dan alur QR. |
| Konteks dan arsitektur historis | [Development guide](architecture/DEVELOPMENT_GUIDE.md) | Bukan spesifikasi aktif; periksa terhadap kontrak API dan implementasi. |
| Keputusan tim | [Log keputusan](decisions/) | Catatan keputusan desain dan alur QR. |
| Status implementasi | [Rekap backend/firmware](status/DOKUMENTASI_PROGRESS_BACKEND.md) | Snapshot status; verifikasi tanggal dan hasil uji. |
| Kebutuhan pengguna | [Elisitasi stakeholder](elisitasi/) | Sumber wawancara, bukan keputusan implementasi. |

### Konflik dan batas yang diketahui

- Kamera bawaan HP membuka URL QR; pemindaian melalui kamera di dalam web
  bukan alur yang dipilih. Lihat [keputusan QR](decisions/CR_SCAN_BARU.md).
- Target prototipe adalah dua locker, tetapi konfigurasi firmware checkout
  mengaktifkan satu. Verifikasi rakitan sebelum menyatakan kapasitas operasional.
- `/sync` adalah jalur firmware utama; `/poll` dan `/report` tetap kompatibilitas.
- Endpoint `register-device` wajib JWT dengan role `petugas`.
- Bedakan status “direncanakan”, “diimplementasikan”, “teruji”, dan “dideploy”.

## Dokumentasi per bidang

### Backend — [folder backend](backend/)

- [Desain notifikasi](backend/DESAIN_NOTIFIKASI.md)
- [Integrasi Flutter–Firestore–Express](backend/DOKUMEN_FLUTTER_FIRESTORE-EXPRESS.md)
- [Proposal penambahan API](backend/PROPOSAL_API_ADDITION.md) — proposal bukan bukti endpoint sudah diterapkan.

### Firmware — [folder firmware](firmware/)

- [Dokumentasi firmware](firmware/smart_locker_firmware_documentation.md)
- [Kode firmware](../firmware/smart-locker/) — implementasi aktual dan konfigurasi build.

### Hardware — [folder hardware](hardware/)

- [Panduan wiring terkini](hardware/HARDWARE_WIRING_GUIDE.md)
- [Dokumentasi hardware lama](hardware/documentation.md) — rujuk wiring terkini sebelum merakit.
- [RAB](../hardware/RAB%20PROJECT%20SMART%20LOCKER.xlsx)

### Aplikasi — [folder app](app/)

- [Progress dan hasil uji Flutter](app/DOKUMENTASI_PROGRESS.md)
- [Panduan Flutter](app/README.md)
- [Rancangan UI Flutter](app/REDESAIN_UI_FLUTTER.md)
- [Design system Flutter](app/ChangeRequest_flutter/DESIGN_SYSTEM.md)
- [Panduan Flutter Web historis](app/README_WEB.md); web pelanggan aktif berada di `mprojectapp/web/public`.
- [Web pelanggan](../mprojectapp/web/public/)

## Arsitektur, keputusan, dan materi pendukung

- [Diagram alur](architecture/Diagram%20Alur%20Smart%20Locker.docx)
- [Alur data dan komponen](architecture/Alur%20Data%20dan%20Komponen%20Smart%20Locker.docx)
- [Rekap backend dan rencana firmware lama](../firmware/Rekap-Status-Backend-dan-Rencana-Firmware.docx)
- [Format SKPL](Format_SKPL.docx) — template, bukan sumber kebutuhan.
- [Catatan demo](cheat_sheet_demo.md) — periksa status dan keamanan sebelum dibagikan.
- [Keterbatasan platform](keterbatasan-platform.md)
- [Riwayat perbaikan QR](bug-then-solved/laporan_perbaikan_bug_bugfix_report_dynamic_qr_state_desync.md)

## Aturan pembaruan

1. Untuk konflik antar dokumen yang membahas fakta sejenis, gunakan dokumen
   dengan tanggal perubahan substantif paling baru.
2. Kebutuhan, keputusan, implementasi, dan hasil uji adalah jenis informasi
   berbeda; jangan menjadikan salah satunya bukti otomatis bagi yang lain.
3. Jika sumber tidak cukup untuk menyelesaikan konflik, catat sebagai belum
   diputuskan dan minta persetujuan tim.
4. Perubahan kontrak atau perilaku lintas komponen harus memperbarui [API](API.md),
   dokumentasi komponen yang terdampak, serta indeks ini.
5. Jangan menaruh kredensial, token, atau data pribadi di dokumentasi.
   [Konfigurasi firmware](../firmware/smart-locker/src/config.h) masih memuat
   token perangkat di source; rotasi dan pindahkan ke konfigurasi deployment
   yang tidak di-commit sebelum penggunaan production.
