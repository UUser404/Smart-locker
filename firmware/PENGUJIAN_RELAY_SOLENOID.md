# Catatan Pengujian Relay dan Solenoid Smart Locker

Dokumen ini mencatat pengujian jalur firmware, relay, dan solenoid, serta
langkah retest untuk tim hardware. Status “relay menerima perintah” tidak
otomatis berarti baut solenoid sudah bergerak atau locker sudah terkunci.

## Konfigurasi yang diuji

- ESP32 menjalankan satu locker lokal, indeks `0`.
- GPIO 25 menuju `IN1` modul relay; GPIO tidak boleh dihubungkan langsung ke
  kumparan solenoid.
- Relay aktif-LOW: GPIO LOW mengaktifkan relay, GPIO HIGH mematikannya.
- Jalur daya kontak yang dilaporkan tim: `12V+ → NO`, `COM → solenoid`,
  terminal solenoid lainnya `→ 12V−`. Kontak COM/NO adalah saklar mekanis
  tanpa polaritas, sehingga menukar posisi NO dan COM pada jalur seri ini
  tetap berfungsi.
- Relay mendapat suplai logika sesuai spesifikasi modul. Satukan GND ESP32,
  modul relay, dan catu daya sesuai konfigurasi modul.
- Pasang diode flyback paralel pada kumparan sesuai polaritas produsen;
  untuk diode biasa, sisi bergaris/cathode ke positif solenoid.

Periksa [panduan wiring](HARDWARE_WIRING_GUIDE.md) sebelum merakit ulang.
Matikan daya sebelum mengubah kabel. Gunakan catu 12 V dengan batas arus yang
sesuai spesifikasi solenoid. Jangan biarkan solenoid bertegangan lebih lama
dari batas produsen; firmware membatasi sinyal unlock menjadi 10 detik.

## Perilaku firmware yang diharapkan

1. Penyewaan menghasilkan perintah `unlock` untuk locker 0.
2. Firmware menjalankan `lock_open()` dengan GPIO LOW; relay aktif dan
   solenoid mendapat daya.
3. Firmware menjalankan `lock_lock()` dengan GPIO HIGH setelah pintu ditutup
   setelah pernah terbuka, atau setelah timeout default 10 detik.
4. Asumsi firmware adalah daya aktif membuka kunci dan daya mati mengunci
   kembali. Pastikan perilaku mekanis solenoid yang dipakai sesuai asumsi ini.

Serial Monitor menggunakan 115200 baud. Log penting:

```text
[Cmd] Locker 0: UNLOCK
[Lock] Buka locker 0
[Lock] Locker 0: ... -> kunci
[Lock] Kunci locker 0
```

Log tersebut membuktikan jalur perintah dan logika firmware dijalankan; log
itu sendiri bukan bukti bahwa baut solenoid bergerak.

## Hasil yang tercatat — 8 Desember 2026

| Pemeriksaan | Hasil | Catatan |
|---|---|---|
| ESP32 boot dan Wi-Fi | Lulus | Terhubung ke Wi-Fi. |
| Sinkronisasi backend | Lulus pada sesi pemantauan | Log `[Sync] OK` terlihat selama capture langsung. |
| Perintah sewa diterima firmware | Lulus | Log unlock untuk locker 0 terlihat. |
| Logika penguncian ulang | Lulus pada log | Terlihat relock karena timeout 10 detik dan karena pintu ditutup. |
| Relay | Sebagian terverifikasi | Tim melaporkan relay klik saat diuji. |
| Tegangan di solenoid | Sebagian terverifikasi | Tim melaporkan sekitar 12 V di terminal solenoid saat relay aktif. |
| Gerakan fisik solenoid/baut | Belum terkonfirmasi | Tim melaporkan penguncian tidak berfungsi; gerakan baut perlu diuji dan diamati langsung. |

Pemantauan serial dilakukan read-only di COM9; firmware tidak diunggah ulang.
Tidak ada token QR atau kredensial yang dicatat di dokumen ini.

## Checklist retest tim

### A. Pemeriksaan jalur daya dan aktuator

- [ ] Catat model solenoid, tegangan, arus nominal, dan jenis kunci menurut label/datasheet.
- [ ] Matikan daya dan periksa jalur `12V+ → NO`, `COM → solenoid`, dan terminal solenoid lain ke `12V−`.
- [ ] Periksa orientasi diode flyback dan pastikan bukan terpasang terbalik.
- [ ] Dengan solenoid terhubung, ukur tegangan langsung di kedua terminal kumparan saat relay aktif; catat nilai.
- [ ] Catat arus yang ditunjukkan catu daya saat solenoid diberi daya dan cocokkan dengan spesifikasi solenoid.
- [ ] Jika masih tidak bergerak, lepaskan dari mekanisme pintu dan uji solenoid secara singkat dengan catu 12 V yang sesuai spesifikasi. Jangan melewati relay saat pengujian terintegrasi.
- [ ] Jika kumparan bekerja di meja tetapi tidak saat terpasang, periksa arah pemasangan, kelurusan, gesekan, dan beban pada baut.
- [ ] Catat apakah daya aktif membuat kunci membuka atau mengunci; cocokkan dengan asumsi fail-secure/fail-safe firmware.

### B. Pengujian terintegrasi

- [ ] Buka Serial Monitor pada 115200 baud dan pastikan ESP32 tersambung serta menghasilkan `[Sync] OK`.
- [ ] Jalankan satu simulasi sewa untuk locker yang dipetakan ke controller ini.
- [ ] Pastikan `[Cmd] Locker 0: UNLOCK` dan `[Lock] Buka locker 0` muncul.
- [ ] Amati klik relay, tegangan kumparan, dan gerakan fisik solenoid secara bersamaan.
- [ ] Tutup pintu setelah membukanya; pastikan log relock muncul dan baut benar-benar kembali mengunci.
- [ ] Ulangi tanpa menutup pintu; pastikan timeout 10 detik mematikan relay dan catat hasil mekanis.
- [ ] Uji satu siklus setiap kali agar beberapa perintah sewa tidak tercampur.

### Catatan hasil retest

| Tanggal / penguji | Tegangan kumparan saat aktif | Arus catu saat aktif | Respons solenoid | Respons relock | Catatan |
|---|---:|---:|---|---|---|
|  |  |  |  |  |  |

## Arah diagnosis berdasarkan hasil

| Hasil | Pemeriksaan berikutnya |
|---|---|
| Tidak ada log unlock | Periksa koneksi Wi-Fi/backend, controller, dan pemetaan locker. |
| Log unlock ada, relay tidak klik | Periksa GPIO 25 ke IN1, suplai logika relay, GND, dan polaritas input relay. |
| Relay klik, tetapi tegangan di kumparan tidak sekitar 12 V | Periksa terminal NO/COM, jalur +12 V, kabel balik ke 12V−, dan kontak relay. |
| Tegangan kumparan sekitar 12 V tetapi tidak bergerak | Periksa batas arus catu, arus kumparan, diode, kondisi solenoid, dan hambatan mekanis. |
| Solenoid bergerak tetapi arah kunci terbalik | Pastikan jenis/perilaku fail-secure atau fail-safe; evaluasi asumsi polaritas firmware sebelum mengubah kode. |
| Solenoid bergerak saat unlock tetapi tidak mengunci kembali | Periksa gerakan pintu/sensor, pemasangan baut, dan apakah solenoid memang kembali mengunci saat daya diputus. |
