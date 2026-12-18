# Smart Locker Firmware (ESP32)

Firmware ESP32 untuk sistem Smart Locker IoT. Berkomunikasi dengan backend Express di Render via HTTPS, mengeksekusi perintah unlock, melaporkan state pintu, dan menampilkan QR dinamis di layar TFT.

> **Update terakhir: 22 Oktober 2026** — QR tampil di TFT (dummy dan token backend), bench test limit switch + debounce, revisi `main.cpp` / `door_sensor.cpp` / `tft_render.cpp`.
> Bagian bertanda 🔧 atau ⏳ **belum diuji di hardware**.

> **Pembaruan 1 Desember 2026:** konfigurasi firmware pada checkout saat ini
> mengaktifkan satu locker. Hasil uji yang tercatat hanya membuktikan satu QR
> TFT tampil; status operasi dua locker harus diverifikasi sebelum dinyatakan
> aktif. Catatan hasil uji 22 Oktober di bawah tetap merupakan snapshot lama.

## Status Saat Ini

| Komponen         | Status                         | Keterangan                                                                                                                                                |
| ---------------- | ------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `wifi_client`    | ✅ Tested                      | Connect + reconnect                                                                                                                                       |
| `backend_poller` | ✅ Tested                      | `POST /sync` tiap 1 detik, parse JSON                                                                                                                     |
| `event_reporter` | ⚪ Tidak dipakai di alur utama | State pintu dikirim lewat `/sync`. `report_door_event()` (`POST /report`) dipertahankan untuk kompatibilitas                                              |
| `lock_control`   | 🔧 Compile OK                  | Belum diuji dengan relay/solenoid fisik                                                                                                                   |
| `door_sensor`    | ✅ Bench test OK               | Debounce stabil. Bench test limit switch + debounce (`bench_door.cpp`) berhasil dengan TFT terpasang (22 Okt). Belum diuji lewat firmware penuh + backend |
| `tft_render`     | ✅ QR tampil                   | Teks dan QR tampil di hardware asli (SPI mode 3, RES GPIO 5). Token dari backend juga tampil di firmware penuh (`ACTIVE_LOCKERS 1`)                       |
| `main.cpp`       | 🔧 Sebagian terverifikasi      | Firmware penuh jalan: WiFi + `/sync` + QR dari backend di TFT (22 Okt). Jalur pintu, auto-lock, dan relay belum terverifikasi                             |

## Hasil Uji Hardware (15 Okt 2026)

| Tes                                                            | Env         | Hasil                                                                                                                                                                                   |
| -------------------------------------------------------------- | ----------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Build env `bench`                                              | `bench`     | ✅ Sukses setelah paket framework Arduino-ESP32 diunduh ulang (lihat Troubleshooting)                                                                                                   |
| Tes mentah TFT, tanpa library (`tft_raw_test.cpp`)             | `rawtft`    | ✅ Layar merespons di **SPI mode 3**, RES dipulsakan dari GPIO 5                                                                                                                        |
| Tulisan "TFT OK" lewat library Adafruit (`tft_render_message`) | `bench`     | ✅ Tampil (mode 3 + RES GPIO 5)                                                                                                                                                         |
| QR lewat `tft_render_qr` (token dummy)                         | `bench`     | ✅ Tampil setelah `startWrite()`/`endWrite()` di luar loop `fillRect` dihapus (22 Okt)                                                                                                  |
| Limit switch + debounce, TFT terpasang                         | `benchdoor` | ✅ Terbaca dan debounce berfungsi (22 Okt). Wiring: modul 3 pin (VCC→3V3, GND→GND, OUT→GPIO 34). Polaritas (tertekan = TERTUTUP) perlu dicek                                            |
| Firmware penuh + TFT, token dari backend                       | `esp32dev`  | ✅ WiFi terhubung, `[Sync] OK`, token backend tampil sebagai QR di layar (22 Okt). Dengan `ACTIVE_LOCKERS 2` dan satu layar terpasang layar kosong; dengan `ACTIVE_LOCKERS 1` QR tampil |
| Firmware penuh + limit switch → log backend                    | `esp32dev`  | ⏳ Log `[sync]` belum terlihat di Render (log backend hanya muncul saat `door_open` berubah). Sedang diverifikasi                                                                       |
| Relay + solenoid                                               | —           | ⏳ Belum                                                                                                                                                                                |
| Relay + solenoid (firmware penuh)                              | —           | ⏳ Belum                                                                                                                                                                                |

## Konfigurasi TFT (hasil bench test)

- **Modul:** ST7789 1.3" 240×240, **7 pin tanpa CS**: GND, VCC, SCL, SDA, RES, DC, BLK.
- **SPI mode 3** — di library: `init(240, 240, SPI_MODE3)`.
- **RES lewat GPIO 5** (`TFT_RST_PIN`, default 5 di `tft_render.cpp`), bukan ke 3V3. Percobaan dengan RES ke 3V3 (mode 0 dan mode 3) dan RES GPIO + mode 2 tidak menghasilkan tampilan; kombinasi **mode 3 + RES GPIO 5** berhasil.
- Pin CS di `config.h` (4, 13, 14, 33) tetap diteruskan ke library, tetapi tidak berpengaruh pada modul tanpa pin CS.

Wiring bench (1 layar):

| Pin TFT | ESP32              |
| ------- | ------------------ |
| GND     | GND                |
| VCC     | 3V3                |
| SCL     | GPIO 18            |
| SDA     | GPIO 23            |
| DC      | GPIO 16            |
| RES     | GPIO 5             |
| BLK     | 3V3 (atau GPIO 19) |

> **Catatan 2 layar (analisis, belum diuji):** tanpa pin CS, layar tidak bisa dipilih lewat chip select. Dua layar yang berbagi SCL/SDA akan menerima data yang sama. Perlu diputuskan: modul yang punya pin CS, atau bus SPI terpisah per layar.

## Perubahan Firmware Terbaru (belum diuji di hardware)

**`main.cpp`**

- **Auto-lock:** setelah `lock_open()`, locker dikunci lagi saat pintu **tertutup setelah pernah terbuka** (transisi debounced), atau saat `HOLD_MS` (default 10 detik) habis. Batas waktu melindungi solenoid dari dialiri arus terus-menerus.
  _Asumsi yang perlu dikonfirmasi dengan solenoid fisik:_ baut kunci bisa masuk kembali saat pintu didorong menutup (jenis baut miring/latch).
- Task relay memeriksa sensor setiap sekitar 10 ms dengan debounce 50 ms. Penghitung transisi menyimpan perubahan selama HTTP berlangsung. Jika satu siklus penuh terjadi di antara dua sync, firmware mengirim kondisi perantara dahulu lalu segera mengirim kondisi terakhir. Beberapa siklus cepat dapat tergabung.
- Perubahan sensor membangunkan task jaringan. Interval normal satu detik dihitung dari awal permintaan. Task TFT menerima salinan respons terbaru dan tidak menahan kontrol relay.
- `lock_init()` dipanggil paling awal di `setup()` (relay OFF sebelum urusan WiFi).
- Dalam operasi normal, firmware menggambar QR saat URL berubah atau layanan kembali buka. Maksimal satu QR digambar per siklus sinkronisasi.
- Saat pintu berubah dari terbuka ke tertutup setelah debounce 50 ms, firmware menjadwalkan pemulihan layar sekali, termasuk jika relay sudah mati karena timeout. Menahan switch tetap tertutup tidak memicu pemulihan berulang.
- Pemulihan menunggu respons sukses dari POST /firmware/{controllerId}/sync. Saat layanan buka, firmware menunggu URL di `qr_tokens` untuk indeks lokal dan menggambar ulang meski URL sama. Saat `operating_hours` menyatakan layanan tutup, layar menampilkan jadwal buka. Kegagalan membuat QR membatalkan cache agar firmware mencoba lagi.
- Penutupan biasa memicu gambar ulang tanpa pulsa RES. Untuk satu layar setelah sync sukses, kirim `TFT_RESET` di Serial Monitor 115200 dengan akhir baris LF atau CR. Task TFT menginisialisasi ulang ST7789 dan menampilkan konten terakhir. Perintah ini tidak mengubah relay atau status sewa. Hindari membuka ulang port bila adaptor memicu auto-reset ESP32.
- Konflik merge git yang sempat tersisa di file ini sudah dibersihkan.
- Log Serial baru: `[Door] Locker N: TERBUKA/TERTUTUP` saat transisi lolos debounce, dan `[Sync] OK ([Sync] OK=...)` agar bisa dicocokkan dengan log backend.

**`door_sensor.cpp`**

- State awal dibaca dari pin (bukan diasumsikan "tertutup") — tidak ada transisi palsu saat boot.
- Debounce "stabil selama `SENSOR_DEBOUNCE_MS`" menggantikan pembatas laju.
- Hanya memproses `ACTIVE_LOCKERS`. Pin input-only (34/35/36/39) memakai `INPUT` biasa karena tidak punya pull-up internal; **resistor pull-up 10 kΩ eksternal tetap wajib**.

**`tft_render.cpp`**

- SPI mode 3 + RES via `TFT_RST_PIN` (lihat Konfigurasi TFT).
- Warna QR dibalik menjadi **modul hitam di latar putih** (QR standar, lebih mudah dibaca scanner).
- Renderer v3.2 mengirim piksel hitam dan putih per baris dengan `setAddrWindow` dan `writePixels` dalam satu transaksi SPI. Tidak ada pengosongan layar putih sebelum QR. Hindari memanggil `fillRect` di dalam transaksi tersebut. Verifikasi fisik panel masih diperlukan.
- Flag `TFT_DIAG` (default 1): log detail, dump ASCII QR, dan 4 kotak penanda sudut. Set ke **0** untuk mode normal.

**`platformio.ini`**

- Tiga env: `esp32dev` (firmware penuh), `bench` (tes TFT dengan library), `rawtft` (tes TFT mentah). Flag `-D CONFIG_...` dihapus karena tidak berpengaruh pada core Arduino yang sudah terkompilasi.
- Ditambah `monitor_filters = default, esp32_exception_decoder` agar backtrace crash terbaca.

## Skala & Konfigurasi

- Skala prototype = **2 locker** (lihat [rekap progress](../status/DOKUMENTASI_PROGRESS_BACKEND.md) dan [panduan wiring](../hardware/HARDWARE_WIRING_GUIDE.md)).
- Konfigurasi `config.h` pada checkout (1 Des): `BUILD_MODE` memilih `BUILD_MODE_DEVELOPMENT`; development mengaktifkan 1 locker, TFT, dan sensor pintu. Production juga mengaktifkan 1 locker, menonaktifkan TFT, dan mengaktifkan sensor pintu. Ini belum membuktikan konfigurasi production sesuai rakitan; verifikasi sebelum deploy. **`ACTIVE_LOCKERS` harus sama dengan jumlah locker dan layar yang benar-benar terpasang.**
- Untuk menguji TFT lewat firmware penuh: `ENABLE_TFT true`, `ENABLE_DOOR_SENSOR false`, `ACTIVE_LOCKERS 1`. Untuk menambah limit switch: `ENABLE_DOOR_SENSOR true`.

## Hardware Target

- **Board:** ESP32 38-pin NodeMCU (ESP32-D0WDQ6-V3)
- **Display:** TFT IPS ST7789 1.3" 240×240 (1 per locker)
- **Relay:** 4-channel (aktif LOW)
- **Sensor:** limit switch / reed magnet (1 per locker). Limit switch: gunakan terminal **C + NO** (tertekan = pintu tertutup = LOW)
- **Solenoid:** 12V fail-secure

### Wajib untuk Sensor (pin 34-39)

GPIO 34, 35, 36, 39 adalah **input-only** dan tidak punya internal pull-up.
Setiap sensor magnet / limit switch harus dipasang **resistor pull-up 10kΩ**
dari pin sensor ke 3.3V. Tanpa resistor ini, pin floating dan pembacaan
random (flapping).

> Resistor ini berlaku untuk sensor tanpa rangkaian sendiri (limit switch C/NO, reed). **Modul limit switch 3 pin (VCC, GND, OUT)** — yang dipakai di bench test — sudah punya rangkaian sendiri dan tidak memakai resistor ini: VCC → 3V3, GND → GND, OUT → GPIO 34 (jangan beri VCC 5V, agar OUT tidak melebihi 3,3 V di pin ESP32).

Diagram:

```text
3.3V ──[ 10kΩ ]──┬──── GPIO 34
                 │
              Sensor / limit switch (ke GND saat pintu tertutup)
```

## Pin Mapping

| Fungsi            | Pin                                |
| ----------------- | ---------------------------------- |
| Relay 0-3         | 25, 26, 27, 32                     |
| Sensor 0-3        | 34, 35, 36, 39                     |
| Status LED        | 2                                  |
| TFT SCLK (shared) | 18                                 |
| TFT MOSI (shared) | 23                                 |
| TFT BLK (shared)  | 19 (atau langsung 3V3)             |
| TFT RES           | 5 (`TFT_RST_PIN`, modul tanpa CS)  |
| TFT CS 0-3        | 4, 13, 14, 33 (hanya modul ber-CS) |
| TFT DC 0-3        | 16, 17, 21, 22                     |

## Struktur Kode

```text
src/
├── main.cpp              # setup + loop (sync, auto-lock, render QR)
├── config.h              # WiFi, URL, pin mapping
├── wifi_client.h/.cpp    # koneksi WiFi + reconnect
├── backend_poller.h/.cpp # POST /sync + parse JSON
├── lock_control.h/.cpp   # relay control
├── door_sensor.h/.cpp    # baca sensor pintu (debounce)
├── event_reporter.h/.cpp # POST /report (tidak dipakai di alur /sync)
├── tft_render.h/.cpp     # render QR ke TFT ST7789
├── bench_test.cpp        # tes TFT dengan library, token dummy (env bench)
├── tft_raw_test.cpp      # tes TFT mentah tanpa library (env rawtft)
└── bench_door.cpp        # tes limit switch + debounce + TFT (env benchdoor)
```

## Cara Build

```bash
cd firmware/smart-locker
pio run -e esp32dev -t upload   # firmware penuh
pio run -e bench -t upload      # tes TFT dengan library (teks + QR)
pio run -e rawtft -t upload     # tes TFT mentah (SPI mode 3)
pio run -e benchdoor -t upload  # tes limit switch + debounce (TFT terpasang)
pio device monitor -b 115200    # Serial Monitor
```

## Cara Test

**Tes TFT mentah (`rawtft`)** — paling dasar, tanpa library:

1. Wiring sesuai tabel "Wiring bench".
2. Upload. Layar berganti merah → hijau → biru → putih tiap 1,5 detik.
3. Serial: `[RAW] init selesai (RES pin: 5)`, lalu nama warna.

**Tes TFT dengan library (`bench`):**

1. Serial: `[TFT] Init locker 0 (CS=4, DC=16, RST=5)`.
2. Layar menampilkan "TFT OK", lalu QR berganti tiap 5 detik (token uji `tok0001`, dst.).
3. Status saat ini: tulisan tampil, QR belum.

**Tes limit switch + debounce (`benchdoor`)** — TFT tetap terpasang, `ACTIVE_LOCKERS` harus 1:

1. Limit switch ke GPIO 34 (lihat wiring guide). Upload `-e benchdoor`.
2. Serial: `raw=1 (terbuka)` saat diam, layar "TERBUKA".
3. Tekan sekali → tepat satu baris `[DOOR] #N TERTUTUP | tepi mentah=... | bounce=... ms | latensi=... ms`.
4. Lepas → satu baris `TERBUKA`. Tekan-lepas cepat 10× → harus 20 event.
5. Jika bounce mendekati atau melebihi `SENSOR_DEBOUNCE_MS` (50), naikkan jadi 80–100.
   _Status 22 Okt 2026: ✅ terbaca dan debounce berfungsi._

**Tanpa hardware lengkap:**

1. **Koneksi WiFi + sync:** upload, lihat log `[Sync] OK` + `[QR] Locker 0: URL baru`.
2. **Sensor pintu:** colok kabel jumper dari GPIO 34 ke GND (dengan pull-up terpasang).
3. **Command unlock:** rent locker via Thunder Client, lihat `[Cmd] Locker 0: UNLOCK`, lalu `[Lock] Kunci` (pintu tertutup atau batas waktu).

## Troubleshooting

| Gejala                                                               | Kemungkinan                                                       | Solusi                                                                                                                                       |
| -------------------------------------------------------------------- | ----------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| `pins_arduino.h: No such file or directory` saat build               | Paket framework Arduino-ESP32 di PlatformIO tidak lengkap         | Hapus folder `framework-arduinoespressif32` di `.platformio\packages` (folder `.platformio` tersembunyi), lalu build ulang agar diunduh lagi |
| `undefined reference to setup()/loop()` di env `rawtft` atau `bench` | File tes tidak ikut terkompilasi oleh `build_src_filter`          | Pastikan nama file persis dan berada di `src/`; `pio run -e <env> -t clean` lalu build ulang                                                 |
| Penanda `<<<<<<<` / `>>>>>>>` di `main.cpp`                          | Konflik merge git belum diselesaikan                              | Hapus penanda, gabungkan kedua sisi                                                                                                          |
| TFT: backlight menyala, layar gelap                                  | Modul tanpa CS butuh SPI mode 3 + RES dari GPIO                   | `init(240, 240, SPI_MODE3)` dan sambungkan RES ke GPIO 5                                                                                     |
| ESP32 reboot saat backend tidur                                      | Cold start Render (30–60 dtk) melebihi `WDT_TIMEOUT_SEC` (30 dtk) | Naikkan WDT atau pasang cron anti-sleep                                                                                                      |
| QR tidak tampil padahal Serial menyatakan "digambar"                 | `startWrite()`/`endWrite()` di luar loop `fillRect`               | Hapus pembungkus; biarkan `fillRect` mengatur transaksinya sendiri                                                                           |
| Layar kosong di firmware penuh, log Serial normal                    | `ACTIVE_LOCKERS` lebih besar dari jumlah layar terpasang          | Samakan `ACTIVE_LOCKERS` dengan jumlah layar (1 untuk bench)                                                                                 |
| Tidak ada log `[sync]` di Render                                     | Backend hanya mencatat `[sync]` saat `door_open` berubah          | Cek Serial `[Door]` dan `[Sync] OK`; pastikan `ENABLE_DOOR_SENSOR true`                                                                 |

## Dependencies

- `bblanchon/ArduinoJson` — parse JSON
- `adafruit/Adafruit ST7735 and ST7789 Library` — driver TFT
- `adafruit/Adafruit GFX Library` — primitive drawing
- `ricmoo/QRCode` — generate QR matrix

## Catatan

- **Endpoint firmware:** `POST /api/firmware/esp32_01/sync` (gabungan poll + report)
- **Request body:** `{ "lockers": [{ "index": 0, "door_open": false, "solenoid_on": false, "ack": "" }] }`
- **Response:** `{ "commands": [...], "qr_tokens": {...}, "operating_hours": {...} }`
- **Transition detection:** Backend mendeteksi transisi pintu dari perubahan state antar-sync (lihat `penghitung transisi` untuk kasus buka-tutup cepat)
- **Watchdog:** `WDT_TIMEOUT_SEC 30`. Request HTTPS saat backend cold start bisa memblokir lebih lama dari itu.
- **Auto-lock** berjalan di task relay terpisah. Periksa durasi aktual dari log Relay OFF saat koneksi lambat atau terputus.
- **Sumber QR:** firmware menerima URL web lengkap pada `qr_tokens` dari `/sync`; backend membangkitkan dan merotasi token di memori. Token dummy hanya digunakan pada environment `bench`. Untuk verifikasi, pindai QR dengan kamera bawaan HP dan pastikan tautan memuat path locker serta query `token`; status dapat dicek lewat `GET /api/lockers/{locker_id}/status?token={token}`.

### Pemulihan TFT setelah akhir sewa (v3.3)

Untuk konfigurasi satu TFT, firmware mencatat QR saat menerima unlock. Setelah siklus buka-tutup dilaporkan ke backend dan relay OFF, firmware menunggu URL berbeda. Selama maksimal 15 detik sejak sync penutupan, firmware memeriksa GET /api/lockers/{id}/status dengan token QR terbaru. Permintaan memakai alamat backend di konfigurasi. Kegagalan sementara dicoba kembali pada sync berikutnya.

Jika ID sesuai dan status empty, task layar menunggu sampai minimal 500 ms sejak respons sync penutupan, memeriksa kembali pintu dan relay, lalu menjalankan reset ST7789 sekali dan menggambar QR. Waktu tunggu ini tidak menahan task relay. Status occupied, jam layanan tutup, switch tanpa unlock, dan rotasi biasa tidak memicu reset. Jika status gagal terkonfirmasi, gunakan TFT_RESET bila diperlukan.

Log yang diharapkan pada akhir sewa adalah [TFT] Backend: empty, [TFT] Reset ST7789 setelah sewa selesai, lalu [TFT] QR selesai digambar. Pastikan pulsa reset tidak berulang pada rotasi berikutnya.

### Pengujian lokal logika pintu

Dari firmware/smart-locker, jalankan di PowerShell dengan MinGW.

~~~powershell
$out = Join-Path $env:TEMP 'locker-door-unit.exe'
g++ -std=c++11 -Wall -Wextra test/host/door_cycle.cpp -o $out
if ($LASTEXITCODE -eq 0) { & $out }
g++ -std=c++11 -Wall -Wextra test/host/rental_display.cpp -o $out
if ($LASTEXITCODE -eq 0) { & $out }
~~~

Tes memakai fungsi yang sama dengan firmware untuk memeriksa batas waktu, perputaran penghitung milidetik, percobaan ulang setelah permintaan gagal, serta urutan buka-tutup cepat. Waktu respons listrik dan penjadwalan FreeRTOS tetap perlu diukur pada ESP32.

## Endpoint Firmware: /sync

Firmware menggunakan **`POST /api/firmware/esp32_01/sync`** yang menggabungkan
polling perintah dan pelaporan state pintu dalam 1 request per 1 detik.

**Keuntungan:**

- Hemat ~50% request (sebelumnya 2 endpoint: /poll + /report)
- ESP32 tidak perlu track "kapan harus report" — cukup kirim state
- Backend yang urus deteksi transisi (state centered di backend)

**Endpoint lama** (`/poll` dan `/report`) tetap ada untuk backward compatibility.

## Autentikasi Device

Firmware mengirim header `X-Device-Token` di setiap request ke endpoint
`/api/firmware/*`. Token harus cocok dengan field `authToken` di
Firestore collection `controllers/{controller_id}`.

Firmware mengambil token dari environment variable saat build; token tidak
disimpan di `config.h` atau di-commit. Backend memvalidasi token terhadap field
`authToken` pada `controllers/{controller_id}` di Firestore. Provision controller
melalui Firebase Console atau mekanisme internal yang aman. Checkout ini tidak
memuat `backend-express/seedController.js`.

## Konfigurasi Beberapa Controller

Setiap ESP32 harus memakai `CONTROLLER_ID` dan `DEVICE_TOKEN` yang unik.
`CONTROLLER_ID` harus sama dengan ID dokumen di Firestore
`controllers/{controller_id}` serta field `controllerId` pada dokumen locker
yang dikendalikan perangkat tersebut. Jangan menggunakan satu `controllerId`
untuk locker yang dikendalikan ESP berbeda karena status online locker akan
mengikuti heartbeat controller yang sama.

`lockerIndex` adalah indeks lokal pada controller. Firmware mengirim indeks
dari `0` sampai `ACTIVE_LOCKERS - 1`; jika setiap ESP mengendalikan satu locker
(`ACTIVE_LOCKERS=1`), indeks locker yang ditugaskan ke masing-masing controller
harus `0`. Contoh:

| Locker | `controllerId` | `lockerIndex` |
| --- | --- | ---: |
| Pintu 1 | `esp32_01` | `0` |
| Pintu 2 | `esp32_02` | `0` |

Profil PlatformIO `esp32dev` memakai `esp32_01` dan environment variable
`ESP32_01_DEVICE_TOKEN`. Profil `esp32_02` memakai `esp32_02` dan
`ESP32_02_DEVICE_TOKEN`. Contoh PowerShell untuk build ESP kedua:

```powershell
$env:ESP32_02_DEVICE_TOKEN = "<token unik dari controllers/esp32_02.authToken>"
pio run -e esp32_02
pio run -e esp32_02 -t upload
```

Bangun ESP pertama dengan `pio run -e esp32dev` setelah mengatur
`ESP32_01_DEVICE_TOKEN`. Kedua locker harus memakai `lockerIndex: 0`, karena
indeks bersifat lokal per ESP. Atur Firestore `lockers/locker_02` ke
`controllerId: "esp32_02"` dan `lockerIndex: 0`; jangan mengubah mapping
`locker_01` dari controller pertamanya.

Untuk menampilkan ESP yang belum dipasang sebagai offline, daftarkan dokumen
`controllers/{controller_id}` tanpa field `lastSeenAt`. Sebelum ESP tersebut
mulai mengirim request, buat `authToken` unik di dokumen dan isi environment
variable lokal untuk profil PlatformIO yang sesuai. Jangan menggunakan atau
menyalin token controller lain.

## Progress & TODO

- [x] WiFi client (connect + reconnect)
- [x] Backend poller (`POST /sync`)
- [x] Lock control (relay)
- [x] Door sensor (debounce) — direvisi 15 Okt
- [x] Event reporter (`POST /report`) — tidak dipakai di alur `/sync`
- [x] TFT render + QR generation (kode ada)
- [x] Device auth token (`X-Device-Token`)
- [x] Watchdog (30 dtk) — brownout protection belum
- [x] TFT merespons di hardware (SPI mode 3 + RES GPIO 5)
- [x] QR tampil di TFT (22 Okt) — token dummy dan token backend
- [x] Uji limit switch + debounce di hardware (bench, 22 Okt)
- [ ] Uji jalur pintu lewat firmware penuh (`ENABLE_DOOR_SENSOR true`): cocokkan Serial `[Door]` dengan log backend
- [ ] Cek polaritas modul limit switch di layar `benchdoor` (tertekan harus menampilkan TERTUTUP, raw=0). Jika terbalik, tambahkan flag inversi di firmware
- [x] Build firmware penuh (`esp32dev`): WiFi + sync + QR di TFT (22 Okt)
- [ ] Uji relay + solenoid, konfirmasi baut kunci bisa re-latch saat pintu ditutup
- [x] `ACTIVE_LOCKERS` di `config.h`: development 1, production 2 (22 Okt)
- [ ] Putuskan solusi 2 TFT tanpa pin CS
- [ ] Atasi cold start Render vs watchdog (naikkan WDT atau anti-sleep)
- [ ] Multi-locker scaling test
- [ ] Brownout protection
