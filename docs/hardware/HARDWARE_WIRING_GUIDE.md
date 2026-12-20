# Hardware Wiring Guide — Smart Locker

Panduan lengkap wiring & assembly **2-unit** Smart Locker untuk tim
hardware. Ikuti urutan dari bench test sampai full assembly.

- **PIC:** Alfian (hardware & elektronika)
- **Konsumen:** ESP32 firmware (Galuh)
- **Target:** **2 locker** (locker_01, locker_02), masing-masing dengan ESP32 controller

> **Catatan lingkup:** target integrasi adalah **2 locker** dengan satu
> controller per locker: `esp32_01` → `locker_01` dan `esp32_02` →
> `locker_02`. Setiap controller memakai indeks lokal `lockerIndex: 0` dan
> `ACTIVE_LOCKERS 1`. Konfigurasi hardware sebelumnya memakai satu ESP32
> untuk beberapa locker; jangan mencampur kedua topologi tersebut.

> **Update 15 Okt 2026 (hasil bench test TFT):** modul TFT yang dipakai bench
> test adalah ST7789 **7 pin tanpa pin CS**. Layar baru merespons dengan
> **SPI mode 3** dan **RES dihubungkan ke GPIO 5** (bukan ke 3V3). Lihat
> bagian 3d dan Test TFT.

> **Update 22 Okt 2026:** QR tampil di TFT (dummy dan token dari backend,
> dengan `ACTIVE_LOCKERS 1`). Limit switch lolos bench test + debounce
> dengan TFT terpasang. Relay/solenoid **belum diuji**.

---

## 1. Daftar Komponen

### Wajib

| Komponen                     | Jumlah | Spesifikasi                         | Keterangan                                          |
| ---------------------------- | ------ | ----------------------------------- | --------------------------------------------------- |
| ESP32 DevKit                 | 2      | 38-pin, ESP32-D0WDQ6                | 1 per locker                                        |
| Relay module                 | 2      | 4-channel, aktif LOW, 5V            | 1 channel dipakai per controller                    |
| Solenoid door lock           | 2      | 12V, fail-secure                    | 1 per locker                                        |
| Sensor pintu                 | 2      | Switch 2-kabel atau modul digital 3-pin | 1 per locker                                    |
| Resistor                     | 2      | 10 kΩ, 1/4 W                        | Pull-up untuk switch pasif 2-kabel                  |
| TFT IPS ST7789               | 2      | 1.3", 240×240, SPI                  | 1 per locker. Modul bench test: 7 pin, **tanpa CS** |
| Adaptor 12V                  | 1      | ≥ 2 A (2 solenoid × 0.6 A + margin) | Suplai utama                                        |
| Buck converter               | 1-2    | 12V → 5V, sesuai beban               | Satu per controller, atau satu dengan kapasitas gabungan |
| Diode 1N4007                 | 2-4    | 1 A, 1000 V                         | Flyback protection solenoid                         |
| Terminal block               | 2-3    | 2 atau 4 jalur                      | Pembagi daya                                        |
| Kabel jumper                 | 20+    | Male-male, male-female              |                                                     |

### Opsional / Cadangan

- Breadboard (untuk bench test)
- Kabel dupont female-female
- Heat shrink tube
- Kabel AWG 20 untuk jalur solenoid (12V, arus lumayan)

**Catatan:** Bila beberapa controller memakai satu adaptor 12V, kapasitasnya
harus memenuhi arus total kedua solenoid beserta margin. Gunakan buck 5V per
controller kecuali satu buck bersama memang memiliki kapasitas yang cukup untuk
kedua ESP32 dan relay.

---

## 2. Pin Mapping ESP32

Dari `firmware/smart-locker/src/config.h` — **jangan ubah tanpa kabari Galuh**.

### Pin lokal per controller (topologi 1 ESP32 per locker)

Setiap ESP32 menjalankan satu locker sebagai indeks lokal `0`. Karena itu kedua
board memakai pin yang sama untuk perangkat locker masing-masing.

| Fungsi                  | GPIO | Mode       | Keterangan                                                    |
| ----------------------- | ---- | ---------- | ------------------------------------------------------------- |
| **Relay IN1**           | 25   | Output     | Aktif LOW; satu solenoid pada tiap controller                 |
| **Sensor 0**            | 34   | Input-only | Switch pasif perlu pull-up eksternal; modul 3-pin cek output    |
| **TFT SCLK**            | 18   | Output SPI | Bus lokal controller                                          |
| **TFT MOSI/SDA**        | 23   | Output SPI | Bus lokal controller                                          |
| **TFT BLK**             | 19   | Output     | Bisa juga langsung 3.3V                                        |
| **TFT RES**             | 5    | Output     | Pulsa reset firmware; modul tanpa CS: jangan hubungkan ke 3.3V |
| **TFT CS0**             | 4    | Output     | Hanya untuk modul yang memiliki pin CS                        |
| **TFT DC0**             | 16   | Output     | Data/Command TFT lokal                                        |
| Status LED              | 2    | Output     | Built-in di board                                             |

### Pin lain (tidak dipakai pada satu locker per controller)

| Fungsi    | GPIO | Keterangan                   |
| --------- | ---- | ---------------------------- |
| Relay IN2-4 | 26, 27, 32 | Biarkan kosong          |
| Sensor 1-3 | 35, 36, 39 | Biarkan kosong; input-only |
| TFT CS/DC lain | 13, 14, 33 / 17, 21, 22 | Tidak dipakai |

Pemetaan GPIO 26/35 untuk locker kedua hanya berlaku jika satu controller
mengendalikan beberapa locker. Untuk topologi dua controller, locker_02 memakai
GPIO lokal yang sama seperti locker_01 pada board ESP32 kedua.

⚠️ **GPIO 34, 35 adalah input-only.** Tidak bisa jadi output. Tidak punya
pull-up internal. Switch pasif 2-kabel wajib memakai resistor 10 kΩ ke 3.3V;
modul sensor 3-pin dapat dipakai bila level OUT aman (maksimal 3.3V) dan
outputnya tidak mengambang.

---

## 3. Wiring Diagram

### 3a. Power Distribution

```text
Adaptor 12V (+) ──┬──► Relay COM (kontak daya; satu kanal per solenoid)
                  └──► Buck IN+

Adaptor 12V (−) ──┬──► Solenoid (−)
                  └──► Buck IN− ──┬──► ESP32 GND
                                  └──► Relay GND*

Buck OUT +5V ─────┬──► ESP32 pin 5V/VIN
                  └──► Relay VCC

Relay NO ─────────────► Solenoid (+)

* Untuk modul relay non-isolated. Jika ada JD-VCC/jumper isolasi, ikuti
  diagram pabrikan modul.
```

**Catatan penting:**

- Untuk setiap set, **GND ESP32, GND sisi input relay, buck, dan adaptor 12V
  harus common**. Ini menjadi referensi sinyal GPIO dan return jalur 12V.
- Bila adaptor 12V dipakai bersama, pastikan rating arusnya cukup untuk kedua
  solenoid. Jangan gabungkan output 5V dari dua buck converter.
- Setiap buck menerima input dari jalur 12V yang sama; output 5V-nya menuju pin
  **5V/VIN** board ESP32 (ikuti label board) dan VCC modul relay. Jangan
  memasukkan 12V ke pin 5V/VIN atau 3V3 ESP32.
- Jalur 12V untuk solenoid melewati **kontak relay COM/NO**, bukan pin GPIO,
  VCC, atau GND modul relay.
- Jika satu modul relay menyediakan terminal `JD-VCC`/jumper isolasi, ikuti
  skema pabrikan modul tersebut; jangan menebak posisi jumper.

### 3b. Relay → Solenoid (per locker)

```text
SISI KONTROL (tegangan logika)             SISI KONTAK (jalur solenoid 12V)

ESP32 DevKit             Modul relay         Adaptor 12V       Solenoid
┌──────────────┐         ┌─────────────┐     +12V ──────── COM
│ GPIO 25      ├────────►│ IN1         │                     NO ────── (+)
│ 5V/VIN       ├────────►│ VCC         │                               │
│ GND          ├────────►│ GND         │     GND ────────────────────── (−)
└──────────────┘         └─────────────┘

Buck 5V ─────────────────► ESP32 5V/VIN dan relay VCC
GND adaptor/buck/ESP32/relay ───────────── common ground
```

Wiring per controller:

1. `GPIO 25` ESP32 → `IN1` relay. Gunakan hanya satu kanal relay untuk locker
   pada controller tersebut. Pastikan input modul relay kompatibel dengan
   sinyal logika 3.3V dari ESP32; gunakan driver/level shifter yang sesuai jika
   datasheet modul mensyaratkannya.
2. Buck 5V → pin `5V`/`VIN` ESP32 dan `VCC` modul relay. Ikuti label board dan
   batas tegangan modul yang benar-benar digunakan.
3. GND ESP32 → GND input modul relay → GND adaptor 12V/buck (common ground).
4. Adaptor `+12V` → terminal `COM` kanal relay; terminal `NO` → kabel positif
   solenoid; kabel negatif solenoid → GND/`−12V` adaptor. Terminal `NC` tidak
   dipakai.
5. Jangan pernah menghubungkan kabel solenoid ke GPIO, 3V3, atau output buck 5V.

**Untuk locker_02:** ulangi rangkaian dengan ESP32 kedua. Pin lokalnya juga
`GPIO 25` → `IN1` dan `GPIO 34` untuk sensor; bukan `IN2`/GPIO 26 pada board
pertama.

#### Dioda flyback pada solenoid 12 V DC

> **Rancangan per 20 Desember 2026.** Dioda belum terpasang pada unit uji.
> Pertahankan relay dan firmware v3.3 selama pengujian pembanding.
> Lakukan uji tanpa beban dahulu. Tunda uji berbeban sampai proteksi terpasang.

Saat kontak relay membuka, arus kumparan solenoid dapat menimbulkan lonjakan
tegangan (*back-EMF*). Dioda menyediakan jalur bagi arus tersebut untuk mereda.
Gangguan ini mungkin berkaitan dengan TFT yang macet saat pintu ditutup.
Penyebabnya masih perlu diuji.

Gunakan **satu 1N4007 per solenoid** untuk rancangan 12 V DC dengan asumsi arus
0,6 A per unit. Periksa arus aktual dan proteksi bawaan pada spesifikasi solenoid
sebelum memasang. IRF520 yang tersedia tetap disisihkan. Komponen ini adalah
MOSFET dan tidak menggantikan dioda paralel pada rangkaian relay ini.

```text
Adaptor +12 V DC ---- COM relay
                      NO relay ----+---- (+) solenoid (-) ----+---- GND adaptor
                                   |                          |
                                   +---- K [ 1N4007 ] A ------+
                                         ^
                                    sisi bergaris
```

1. Matikan semua sumber daya sebelum mengubah kabel. Biarkan NC kosong.
2. Pasang dioda **paralel sedekat mungkin dengan terminal solenoid**.
   Sambungkan katoda K (bergaris) ke positif solenoid pada jalur NO.
   Sambungkan anoda A (tanpa garis) ke negatif solenoid pada jalur GND.
3. Periksa polaritas dan isolasi sambungan sebelum menyalakan daya.
   **Dioda terbalik dapat menyebabkan hubungan pendek saat relay aktif.**

Lihat [contoh pemasangan dioda pada solenoid DC dari Adafruit](https://learn.adafruit.com/circuitpython-ble-remote-control-on-off/wiring-the-solenoid)
dan [datasheet IRF520 dari Vishay](https://www.vishay.com/docs/91017/irf520.pdf).

**Logika relay dan solenoid fail-secure:**

- Firmware memakai modul relay **aktif LOW**: `GPIO 25 LOW` = relay aktif;
  `GPIO 25 HIGH` = relay mati. Saat boot, firmware mengatur relay mati.
- Untuk solenoid **fail-secure** pada spesifikasi proyek ini, relay aktif
  memberi daya ke solenoid untuk membuka kunci; relay mati memutus daya dan
  mengunci kembali. Firmware membatasi pulsa unlock (default 10 detik) dan
  dapat mematikan relay lebih cepat setelah pintu ditutup.
- Verifikasi karakteristik solenoid dan modul relay dari label/datasheet.
  Jangan lanjutkan pemasangan ke pintu jika solenoid yang tersedia bekerja
  terbalik atau rating kontak relay tidak mencukupi.

### 3c. Sensor Magnet / Limit Switch (per locker)

#### Switch pasif 2-kabel (reed switch atau limit switch)

```text
ESP32 3V3 ──[10 kΩ pull-up]──┬── GPIO 34 (input sensor)
                             │
                             └── NO o/ o C ── ESP32 GND
                                  switch
                         (kontak menutup saat ditekan)
```

Untuk limit switch, gunakan kontak `C` dan `NO`: `C` → GND dan `NO` → titik
GPIO 34/pull-up. Saat pintu tertutup, tuas switch harus tertekan sehingga
kontak menutup dan menarik GPIO ke LOW. Pastikan perilaku mekanis switch cocok
dengan pemasangan pintu; switch yang memakai `NC` dapat membalik logika.

**Pull-up eksternal 10 kΩ wajib untuk switch pasif:** GPIO 34 adalah input-only
dan tidak memiliki pull-up internal. Tanpa pull-up, input dapat mengambang.

#### Modul sensor 3-pin (seperti modul bench test)

```text
ESP32 3V3 ───────── VCC
ESP32 GND ───────── GND
ESP32 GPIO 34 ◄──── OUT
```

Gunakan **3.3V saja** untuk VCC/OUT yang terhubung ke ESP32; jangan memberi 5V
ke OUT karena GPIO ESP32 tidak tahan 5V. Periksa tipe output modul: bila OUT
open-collector/open-drain dan modul tidak memiliki pull-up, pasang pull-up
eksternal 10 kΩ ke 3V3. Untuk modul yang sudah memiliki output/pull-up sendiri,
jangan memasang resistor tambahan kecuali diperlukan oleh datasheet.

Untuk kedua jenis sensor, firmware mengharapkan **pintu tertutup = LOW** dan
**pintu terbuka = HIGH**. Verifikasi level di GPIO 34 dengan multimeter atau
build tes `benchdoor` sebelum memasang sensor permanen. Jika levelnya terbalik,
jangan mengandalkan asumsi wiring; sesuaikan tipe kontak/pemasangan atau
konfirmasikan perubahan logika firmware.

**Untuk locker_02:** gunakan GPIO 34 pada ESP32 kedua; jangan menghubungkan
sensor ke GPIO 34 board pertama.

### 3d. TFT ST7789

#### 3d-1. Modul 7 pin tanpa CS — 1 layar (terbukti di bench test)

| Pin TFT | ESP32              |
| ------- | ------------------ |
| GND     | GND                |
| VCC     | 3V3 (bukan 5V)     |
| SCL     | GPIO 18            |
| SDA     | GPIO 23            |
| DC      | GPIO 16            |
| RES     | **GPIO 5**         |
| BLK     | 3V3 (atau GPIO 19) |

Syarat agar layar merespons: **SPI mode 3** dan **RES dipulsakan dari GPIO**.
Percobaan dengan RES ke 3V3 (mode 0 dan 3) dan RES GPIO + mode 2 tidak
menghasilkan tampilan.

#### 3d-2. Modul dengan pin CS — 2 layar (SPI shared)

_Diagram di bawah belum diuji di hardware. Untuk RES, hasil bench test
menyarankan GPIO daripada 3.3V._

Pada topologi dua controller yang dipilih, setiap ESP32 mengendalikan satu TFT
sendiri dengan wiring 3d-1; bus SPI tidak dibagi antar-board. Diagram berikut
hanya referensi topologi alternatif satu ESP32 dengan dua TFT.

```text
ESP32            TFT Locker_01   TFT Locker_02
─────            ─────────────   ─────────────
GPIO 18 (SCLK) ───┬──────────► SCL               SCL
GPIO 23 (MOSI) ───┼──────────► SDA               SDA
GPIO 19 (BLK)  ───┼──────────► BLK               BLK
3.3V           ───┼──────────► VCC               VCC
GND            ───┼──────────► GND               GND
3.3V           ───┼──────────► RES               RES
GPIO 4         ───┼──────────► CS                -
GPIO 13        ───┼─────────── -                 CS
GPIO 16        ───┼──────────► DC                -
GPIO 17        ───┴─────────── -                 DC
```

**Konsep:** SCLK, MOSI, BLK, VCC, GND, RES **shared** (paralel ke semua
TFT). CS dan DC **individual per TFT** untuk memilih mana yang aktif.

> **Catatan 2 layar tanpa CS (analisis, belum diuji):** tanpa pin CS, layar
> tidak bisa dipilih lewat chip select, jadi dua layar yang berbagi SCL/SDA
> akan menerima data yang sama. Perlu diputuskan: pakai modul yang punya pin
> CS, atau bus SPI terpisah per layar.

---

## 4. Urutan Assembly

### Fase A: Bench Test (1 relay, 1 sensor, 1 TFT)

Jangan langsung rakit 2 locker. Bench test 1 set dulu.

1. **Wiring power** — adaptor 12V + buck converter. Cek output buck = 5V
   pakai multimeter sebelum colok ke ESP32.
2. **Wiring 1 relay** → 1 solenoid + flyback diode. Uji satu kali aktivasi
   singkat dengan solenoid belum terpasang ke pintu; jauhkan tangan dari baut.
   Jangan menghubungkan solenoid langsung ke GPIO ESP32.
3. **Wiring 1 sensor.** Untuk switch pasif, pasang resistor pull-up 10 kΩ;
   untuk modul 3-pin, ikuti diagram dan cek kebutuhan pull-up di datasheet.
   Cek GPIO 34 dengan multimeter (harus ~0V saat pintu tertutup dan ~3.3V
   saat pintu terbuka).
4. **Wiring 1 TFT** (tabel 3d-1). Upload tes mentah (`pio run -e rawtft -t upload`):
   layar harus berganti merah → hijau → biru → putih. Lalu upload `-e bench`
   untuk menguji teks dan QR lewat library.

Kalau 4 test di atas lulus, baru lanjut Fase B.

### Fase B: 2-Locker Assembly

5. Siapkan ESP32 kedua dengan satu relay, solenoid, sensor, dan TFT sesuai
   pin lokal pada bagian 2. Locker kedua memakai GPIO 25/34 pada board kedua.
6. Untuk kedua controller, gunakan profil firmware dan token unik sesuai
   [dokumentasi firmware](../firmware/smart_locker_firmware_documentation.md).
   Mapping Firestore: `locker_01` → `esp32_01`, `locker_02` → `esp32_02`;
   keduanya memakai `lockerIndex: 0`.
7. Ulangi bench test relay dan sensor pada ESP32 kedua sebelum solenoid dipasang
   ke pintu.
8. Setelah tes bench aman, baru mounting kedua set ke lemari.

### Fase C: Integration Test

9. Pastikan masing-masing build memakai `ACTIVE_LOCKERS 1` dan konfigurasi TFT
   sesuai perangkat yang terpasang.
10. Test per locker: rent → buka → tutup → kode unik → akhiri.
11. Cocokkan Serial Monitor dan dashboard admin untuk status controller serta
    locker yang tepat.
12. Setelah satu locker lulus, uji kedua locker dan timeout secara terpisah.

---

## 5. Test Procedure per Komponen

### Test Relay

**Sebelum colok solenoid:**

1. Multimeter di mode continuity.
2. Colok probe ke COM dan NO.
3. Tanpa sinyal: harus **terbuka** (tidak kontinu).
4. Aktifkan relay melalui firmware tes pada GPIO 25: relay klik dan COM-NO
   harus **kontinu**. Jangan menjumper IN1 ke GND saat IN1 masih tersambung
   ke GPIO ESP32.

**Setelah colok solenoid:**

1. Uji singkat saat solenoid belum terpasang ke pintu dan jauhkan tangan dari
   baut/tuas.
2. Relay aktif (GPIO 25 LOW) → solenoid mendapat daya dan membuka kunci;
   relay mati (GPIO 25 HIGH) → daya terputus dan kunci fail-secure kembali
   terkunci.
3. Cek diode dan kabel tidak panas. Jika solenoid/relay berperilaku berbeda,
   hentikan tes dan verifikasi tipe komponennya sebelum pemasangan.

### Test Sensor

1. Multimeter di mode tegangan DC.
2. Probe hitam ke GND, probe merah ke pin GPIO 34.
3. **Pintu terbuka** (magnet jauh/switch tidak tertekan): harus ~3.3V.
4. **Pintu tertutup** (magnet dekat/switch tertekan): harus ~0V.

Untuk switch pasif, jika level selalu 0V atau 3.3V, cek resistor pull-up,
kabel, serta terminal `C`/`NO`. Untuk modul 3-pin, cek VCC 3.3V, GND, OUT, dan
datasheet modul; pastikan OUT tidak pernah melebihi 3.3V.

**Tes firmware (`benchdoor`, TFT terpasang):**

1. `ACTIVE_LOCKERS` harus 1. Upload `pio run -e benchdoor -t upload`.
2. Tekan sekali → satu baris `[DOOR] #N TERTUTUP | tepi mentah=... | bounce=... ms`; lepas → `TERBUKA`.
3. Tekan-lepas cepat 10× → harus 20 event. Bounce mendekati 50 ms → naikkan `SENSOR_DEBOUNCE_MS`.
   _Status 22 Okt 2026: ✅ berfungsi._

### Test TFT

**Tahap 1 — tes mentah (tanpa library):**

1. Wiring sesuai tabel 3d-1.
2. `pio run -e rawtft -t upload`, buka Serial Monitor (115200).
3. Serial: `[RAW] init selesai (RES pin: 5)`, lalu nama warna.
4. Layar berganti merah → hijau → biru → putih tiap 1,5 detik.
   _Status 15 Okt 2026: ✅ berhasil (SPI mode 3, RES GPIO 5)._

**Tahap 2 — library (`pio run -e bench -t upload`):**

1. Serial: `[TFT] Init locker 0 (CS=4, DC=16, RST=5)`.
2. Layar menampilkan "TFT OK", lalu QR (hitam di latar putih) yang berganti
   tiap 5 detik. Scan dengan HP: hasilnya `locker_01.tokXXXX`.
   _Status 22 Okt 2026: ✅ tulisan "TFT OK" dan QR (hitam di latar putih) tampil._
3. Kalau crash/WDT trigger: cek wiring SPI (SCLK, MOSI, DC, RES).

---

## 6. Safety Notes

### Elektrikal

- Matikan adaptor 12V sebelum memasang atau mengubah kabel. Pastikan sambungan
  terminal COM/NO dan solenoid terlindung agar tidak menyentuh rangka logam
  atau kabel lain.
- **Selalu cek polaritas** sebelum colok power. Adaptor 12V salah arah
  bisa rusak ESP32 + relay + buck.
- **Common ground wajib** untuk modul relay non-isolated: kalau ESP32 GND
  tidak terhubung ke GND relay/adaptor, sinyal GPIO dapat tidak terbaca benar.
- **Buck converter dulu di-trim** ke 5V sebelum colok ke ESP32. Buck
  default kadang output 12V, itu bisa rusak ESP32.
- **Diode flyback wajib** untuk solenoid. Tanpa diode, back-EMF bisa
  merusak relay atau ESP32.

### Mekanik

- Solenoid fail-secure: saat listrik mati, pintu **tetap terkunci**.
  Bagus untuk keamanan, tapi hati-hati saat test (jangan terkunci
  di dalam).
- Pastikan kabel tidak terjepit pintu saat locker ditutup.
- Sensor magnet harus **align** saat pintu tertutup. Kalau tidak, pintu
  akan terus dianggap terbuka.

---

## 7. Troubleshooting

| Gejala                                    | Kemungkinan                                    | Solusi                                              |
| ----------------------------------------- | ---------------------------------------------- | --------------------------------------------------- |
| Relay tidak klik saat GPIO LOW            | Wiring IN salah, VCC relay tidak nyambung      | Cek VCC=5V, GND common                              |
| Solenoid bunyi lemah                      | Arus adaptor kurang                            | Ganti adaptor ≥2A                                   |
| Relay klik tapi solenoid tidak gerak      | Flyback diode terbalik                         | Cek orientasi diode                                 |
| Sensor selalu baca LOW                    | Resistor pull-up tidak terpasang               | Pasang 10kΩ ke 3.3V                                 |
| Sensor selalu baca HIGH                   | Kabel sensor putus                             | Cek kontinuitas                                     |
| TFT blank putih                           | Wiring SPI salah                               | Cek SCLK=18, MOSI=23                                |
| TFT crash firmware                        | TFT tidak respons                              | Cek VCC=3.3V, RES (GPIO 5 untuk modul tanpa CS)     |
| TFT backlight nyala, layar gelap          | Modul tanpa CS: SPI mode / reset salah         | SPI mode 3 + RES ke GPIO 5                          |
| QR tidak tampil, Serial bilang "digambar" | `startWrite()`/`endWrite()` di luar `fillRect` | Hapus pembungkus (lihat dokumentasi firmware)       |
| QR hilang saat pintu ditutup | Isi layar mungkin hilang meski URL sama | Periksa log pemulihan dan uji kedua alur sewa di bawah |
| Layar kosong di firmware penuh            | `ACTIVE_LOCKERS` > jumlah layar terpasang      | Samakan `ACTIVE_LOCKERS` dengan jumlah layar        |
| Build gagal `pins_arduino.h` hilang       | Paket framework Arduino-ESP32 rusak            | Hapus & unduh ulang paket di `.platformio\packages` |
| ESP32 reset terus                         | Brownout (arus kurang)                         | Cek buck output ≥2A                                 |
| WiFi tidak connect                        | ESP32 tidak dapat IP                           | Cek kabel antena di board                           |

#### Uji pembanding gangguan TFT saat relay mati

Pada [audit 10 siklus sebelumnya](../AUDIT_DEMO.md), 7 siklus berhasil,
2 kali QR hilang saat pintu ditutup selama sewa, dan 1 kali QR gagal kembali
berotasi setelah akhir sewa. Ketiga gangguan memerlukan restart ESP32.

Gunakan loker kosong, unit yang sama, firmware v3.3 dan urutan sewa yang sama.
Ikuti langkah uji pemulihan QR di bawah untuk setiap siklus.

1. **Tanpa beban.** Matikan daya, putuskan jalur 12 V ke solenoid dan isolasi
   ujung kabel. Nyalakan kembali ESP32, TFT dan modul relay dengan suplai
   yang sesuai. Simulasikan pintu memakai limit switch. Uji 10 siklus.
2. **Dengan beban dan dioda.** Matikan daya, pasang 1N4007 sesuai bagian 3b,
   periksa polaritas, lalu sambungkan kembali solenoid. Pastikan kunci
   tetap terkunci saat standby. Hentikan uji bila solenoid terus tertarik.
   Ulangi 10 siklus.
3. Catat waktu gangguan relatif terhadap `Relay OFF`, `TERTUTUP` dan
   penggambaran QR. Simpan log sebelum mencoba `TFT_RESET` atau restart.

| Kondisi | Sukses / 10 | QR hilang saat sewa | Rotasi gagal setelah akhir sewa | Perlu restart |
|---|---|---|---|---|
| Uji awal tanpa dioda, berbeban | 7 | 2 | 1 | 3 |
| Tanpa beban | Belum diuji | | | |
| Berbeban dengan dioda | Belum diuji | | | |

Jika gangguan juga muncul tanpa solenoid, periksa suplai TFT, jalur SPI,
kabel RES dan log firmware. Jika hanya muncul dengan beban, prioritaskan
pemeriksaan suplai dan jalur arus solenoid. Hasil ini membantu mempersempit
penyebab. Jangan melepas dioda untuk mengulang uji awal berbeban.

#### Uji pemulihan QR pada kedua tahap sewa

1. Saat layanan buka, mulai sewa, buka pintu lalu tutup. Ulangi saat mengakhiri sewa. Pada salah satu percobaan, tunggu lebih dari 10 detik sebelum menutup agar relay sempat terkunci otomatis.
2. Di Serial Monitor (115200), periksa TERBUKA, TERTUTUP dan [Sync] OK. Setelah mulai sewa atau lanjut sewa, periksa redraw tanpa reset. Setelah akhir sewa di v3.3, cari [TFT] Backend: empty dan satu log Reset ST7789 setelah sewa selesai. Pastikan QR bisa dipindai dan berganti selama dua interval berikutnya tanpa reset tambahan.
3. Jika layar tetap rusak, gunakan monitor yang sudah terbuka dan kirim `TFT_RESET` diikuti Enter (LF atau CR). Setelah sync pertama pada v3.2 dengan satu TFT, cari log `[TFT] Reset manual ST7789`. Pastikan banner boot ESP32 tidak muncul dan periksa hasil scan.
4. Untuk membedakan pemicu, bandingkan satu siklus switch saat loker kosong dan relay OFF dengan penutupan saat relay aktif. Catat apakah gangguan muncul saat TERBUKA, TERTUTUP, Relay OFF atau redraw. Jika glitch hanya terjadi saat Relay OFF, periksa catu daya dan gangguan dari beban sebelum mengubah firmware lagi.


---

## 8. Referensi

- **Firmware config:** `firmware/smart-locker/src/config.h`
- **Backend API:** [`../API.md`](../API.md)
- **Firmware docs:** [`../firmware/smart_locker_firmware_documentation.md`](../firmware/smart_locker_firmware_documentation.md)
- **Datasheet:**
  - ESP32: Espressif ESP32 Series Datasheet
  - ST7789: Sitronix ST7789 datasheet
  - Solenoid 12V: sesuai merek yang dibeli
  - Relay: sesuai merek modul

---

## 9. Checklist untuk Alfian

- [ ] Beli resistor 10kΩ (2x) — **prioritas #1**
- [ ] Beli diode 1N4007 (2-4x) — **prioritas #1**
- [ ] Beli adaptor 12V ≥2A
- [ ] Beli buck converter 12V→5V ≥2A
- [ ] Beli terminal block
- [ ] Beli kabel jumper male-female (untuk breadboard test)
- [ ] Bench test 1 relay + 1 solenoid
- [ ] Bench test 1 sensor + pull-up
- [ ] Bench test 1 TFT
- [ ] Siapkan ESP32 kedua dengan relay, sensor, solenoid, dan TFT
- [ ] Provision controller unik dan mapping `locker_02` ke `esp32_02`
- [ ] Bench test satu solenoid pada ESP32 kedua
- [ ] Mounting ke lemari 2 pintu
- [ ] Integration test per locker
- [ ] Dokumentasi foto progress

---

## 10. Kontak

Kalau ada pertanyaan wiring atau firmware behavior:

- **Firmware:** Galuh (pin mapping, logic sensor, TFT)
- **Backend:** Galuh (device token, endpoint, dsb)
- **Fisik/casing:** Alfian (lemari, mounting)

---

## Rekap Perubahan dari Versi 4 Locker

| Section            | Yang diubah                                                             |
| ------------------ | ----------------------------------------------------------------------- |
| Header             | Target 4 → 2 locker + catatan revisi                                    |
| 1. Komponen        | Jumlah: 4 → 2 (solenoid, sensor, resistor, TFT, diode). Adaptor 3A → 2A |
| 2. Pin mapping     | Split jadi "Pin Aktif" (2 locker) dan "Pin Idle" (biarkan kosong)       |
| 3. Wiring diagram  | Semua diagram diupdate untuk 2 TFT + 2 relay + 2 sensor                 |
| 4. Assembly        | Fase B: 4 → 2 locker                                                    |
| 5. Test            | Sama, tidak berubah                                                     |
| 7. Troubleshooting | Adaptor ≥3A → ≥2A                                                       |
| 9. Checklist       | Semua item 4x → 2x, prioritas adaptor                                   |

---

## Rekap Perubahan — Update 15 Okt 2026

| Section            | Yang diubah                                                                                |
| ------------------ | ------------------------------------------------------------------------------------------ |
| Header             | Catatan hasil bench test TFT (7 pin tanpa CS, SPI mode 3, RES GPIO 5)                      |
| 1. Komponen        | Baris TFT: modul bench test tanpa CS                                                       |
| 2. Pin mapping     | Tambah TFT RES (GPIO 5), catatan CS hanya untuk modul ber-CS                               |
| 3c. Sensor         | Catatan limit switch (terminal C + NO), pengujian ditunda                                  |
| 3d. TFT            | Dipecah: 3d-1 modul tanpa CS (terbukti), 3d-2 modul ber-CS (belum diuji) + catatan 2 layar |
| 4. Assembly        | Fase A langkah 4: tes mentah lalu bench                                                    |
| 5. Test TFT        | Tahap 1 (mentah) dan tahap 2 (library) + status                                            |
| 7. Troubleshooting | Tambah: backlight nyala layar gelap; `pins_arduino.h` hilang; RES                          |
| Perbaikan format   | Pagar kode ```` rusak di bagian 3a dan akhir dokumen dihapus                               |

## Rekap Perubahan — Update 22 Okt 2026

| Section            | Yang diubah                                                                  |
| ------------------ | ---------------------------------------------------------------------------- |
| Header             | Status: QR tampil, limit switch lolos bench test                             |
| 3c. Sensor         | Hasil bench test; wiring aktual: modul 3 pin (VCC/GND/OUT → GPIO 34)         |
| 5. Test Sensor     | Tambah tes firmware `benchdoor`                                              |
| 5. Test TFT        | Status QR: tampil                                                            |
| 7. Troubleshooting | Tambah: QR tidak tampil (`startWrite`), layar kosong karena `ACTIVE_LOCKERS` |
