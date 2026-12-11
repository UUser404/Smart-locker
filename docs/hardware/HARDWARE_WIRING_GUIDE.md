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
| Sensor magnet / limit switch | 2      | NC atau NO, 2 kabel                 | 1 per locker                                        |
| Resistor                     | 2      | 10 kΩ, 1/4 W                        | **Wajib** pull-up untuk sensor                      |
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
| **Sensor 0**            | 34   | Input-only | Satu sensor pada tiap controller; butuh pull-up eksternal      |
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
pull-up internal. **Wajib pakai resistor 10kΩ ke 3.3V.**

---

## 3. Wiring Diagram

### 3a. Power Distribution

```text
┌──────────────┐
│ Adaptor 12V  │
│    (2A+)     │
└──────┬───────┘
       │
       │ +12V ────┬─────────────────────────────────┐
       │          │                                 │
       │       ┌──┴──┐                           ┌──┴──┐
       │       │Relay│                           │Buck │
       │       │COMx4│                           │12V→5V│
       │       └─────┘                           └──┬──┘
       │                                            │
       │                                           +5V
       │                                            │
       │                                  ┌──────────┴──────┐
       │                                  ▼                 ▼
       │                              ESP32 VIN          Relay VCC
       │
       └──── GND ── Common Ground (semua GND gabung)
```

**Catatan penting:**

- Untuk setiap set, **GND ESP32, relay, buck, dan adaptor 12V harus common**.
- Bila adaptor 12V dipakai bersama, pastikan rating arusnya cukup untuk kedua
  solenoid. Jangan gabungkan output 5V dari dua buck converter.
- Adaptor 12V GND = common ground
- Buck converter GND = common ground

### 3b. Relay → Solenoid (per locker)

```text
ESP32            Relay Module                Solenoid 12V
─────            ────────────                ────────────
GPIO 25 ────────► IN1 ────►│ Relay 1 │
                           │         │
+5V ────────────► VCC      │         │
GND ────────────► GND      │         │
                           │         │
              COM ─────────┴─────────► +12V (dari adaptor)
              NO  ───────────────────► Solenoid +

GND ─────────────────────────────────► Solenoid −
```

**Untuk locker_02:** gunakan rangkaian relay yang sama pada ESP32 kedua:
`IN1` dan GPIO 25 lokal, bukan `IN2`/GPIO 26 pada ESP32 pertama.

**Flyback diode (wajib):**

- Pasang paralel dengan solenoid
- Cathode (garis) → ke Solenoid +
- Anode (polos) → ke Solenoid −
- Fungsi: redam lonjakan tegangan saat solenoid mati

**Kenapa relay aktif LOW?**

- GPIO LOW = relay ON (solenoid energized)
- GPIO HIGH = relay OFF (solenoid de-energized)
- Ini default modul relay murah. Kalau punya kamu aktif HIGH, kabari Galuh
  untuk update firmware.

### 3c. Sensor Magnet / Limit Switch (per locker)

```text
3.3V
 │
10kΩ  ← resistor pull-up (WAJIB)
 │
 ├────── GPIO 34 (sensor locker_01)
 │
Sensor Magnet
(atau limit switch)
 │
GND
```

**Untuk locker_02:** gunakan sensor pada GPIO 34 lokal di ESP32 kedua.

**Limit switch:** sambungkan ke terminal **C** dan **NO** (bukan NC), dan pastikan
pintu benar-benar menekan tuasnya saat tertutup. Kalau tersambung ke NC,
logika terbuka/tertutup terbalik. _Bench test 22 Okt 2026 (`bench_door.cpp`, TFT terpasang): pembacaan dan
debounce ✅._

> **Wiring aktual bench test (dikonfirmasi 23 Okt 2026):** limit switch berupa
> **modul 3 pin**: VCC → 3V3, GND → GND, OUT → GPIO 34. Modul sudah punya
> rangkaian sendiri, jadi resistor 10 kΩ tidak dipakai. Jangan beri VCC 5V
> (OUT bisa melebihi 3,3 V di pin ESP32). Polaritas (tertekan = LOW = TERTUTUP)
> perlu dicek di layar `benchdoor`; jika terbalik, perlu flag inversi di firmware.
> Diagram C/NO + 10 kΩ di atas berlaku untuk limit switch/reed biasa tanpa modul.

**Cara kerja:**

- Pintu **tertutup** → magnet dekat → sensor konduktif → GPIO = **LOW**
- Pintu **terbuka** → magnet jauh → sensor tidak konduktif → GPIO = **HIGH** (karena pull-up)
- Firmware membaca: `door_open = (digitalRead(34) == HIGH)`

**Kalau pakai limit switch**, logikanya sama:

- Ditekan (pintu tertutup) → konduktif → LOW
- Tidak ditekan (pintu terbuka) → terbuka → HIGH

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
3. **Wiring 1 sensor** + resistor pull-up. Test: tempel magnet, cek
   tegangan GPIO 34 dengan multimeter (harus ~0V saat magnet dekat,
   ~3.3V saat jauh).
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
4. Kasih GND ke IN1: relay klik, COM-NO harus **kontinu**.

**Setelah colok solenoid:**

1. Kasih GND ke IN1: solenoid bunyi "tuk", terkunci.
2. Lepas GND: solenoid bunyi lagi, terbuka.
3. Cek diode tidak panas (kalau panas, orientasi salah).

### Test Sensor

1. Multimeter di mode tegangan DC.
2. Probe hitam ke GND, probe merah ke pin GPIO 34.
3. **Pintu terbuka** (magnet jauh): harus ~3.3V.
4. **Pintu tertutup** (magnet dekat): harus ~0V.

Kalau selalu 0V atau selalu 3.3V: cek resistor pull-up, cek kabel, cek
orientasi sensor.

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

- **Selalu cek polaritas** sebelum colok power. Adaptor 12V salah arah
  bisa rusak ESP32 + relay + buck.
- **Common ground wajib.** Kalau ESP32 GND tidak terhubung ke adaptor
  GND, relay tidak akan trigger meski GPIO LOW.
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
| Layar kosong di firmware penuh            | `ACTIVE_LOCKERS` > jumlah layar terpasang      | Samakan `ACTIVE_LOCKERS` dengan jumlah layar        |
| Build gagal `pins_arduino.h` hilang       | Paket framework Arduino-ESP32 rusak            | Hapus & unduh ulang paket di `.platformio\packages` |
| ESP32 reset terus                         | Brownout (arus kurang)                         | Cek buck output ≥2A                                 |
| WiFi tidak connect                        | ESP32 tidak dapat IP                           | Cek kabel antena di board                           |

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
