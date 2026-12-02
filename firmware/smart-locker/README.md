# Smart Locker Firmware (ESP32)

Firmware ESP32 untuk sistem Smart Locker IoT. Berkomunikasi dengan backend
Express di Render via HTTPS, mengeksekusi perintah unlock, melaporkan status
pintu melalui `POST /sync`, dan menampilkan QR dinamis di layar TFT.

## Status Saat Ini

| Modul          | Status     | Catatan                                       |
| -------------- | ---------- | --------------------------------------------- |
| wifi_client    | ✅ Tested  | Koneksi ke WiFi kampus + reconnect            |
| backend_poller | ✅ Tested  | POST /sync tiap 2 detik, parse JSON           |
| lock_control   | ⚠️ Written | Butuh relay, belum test hardware              |
| door_sensor    | ⚠️ Written | Tested via jumper manual                      |
| event_reporter | ⚠️ Written | Belum test end-to-end (quota Firestore habis) |
| tft_render     | ⚠️ Written | Dry-run compile OK, butuh TFT ST7789          |

## Hardware Target

- **Board:** ESP32 38-pin NodeMCU (ESP32-D0WDQ6-V3)
- **Prototype:** 2 locker, masing-masing memakai satu ESP32 controller
- **Per controller:** satu relay aktif-LOW, satu sensor pintu, satu solenoid 12V
  fail-secure, dan satu TFT ST7789 1.3" 240×240 bila terpasang
- Firmware saat ini mengaktifkan satu locker lokal per controller

## Build ESP32

Set token masing-masing controller di PowerShell sebelum build atau upload.
Token harus cocok dengan `authToken` pada Firestore
`controllers/{controller_id}`; jangan simpan token di source atau commit.

```powershell
$env:ESP32_01_DEVICE_TOKEN = "<token esp32_01>"
pio run -e esp32dev

$env:ESP32_02_DEVICE_TOKEN = "<token esp32_02>"
pio run -e esp32_02
pio run -e esp32_02 -t upload
```

Mapping backend untuk topologi ini: `locker_01` → `esp32_01` dan
`locker_02` → `esp32_02`, keduanya dengan `lockerIndex: 0`. Lihat
[`../../docs/firmware/smart_locker_firmware_documentation.md`](../../docs/firmware/smart_locker_firmware_documentation.md)
dan [`../../docs/hardware/HARDWARE_WIRING_GUIDE.md`](../../docs/hardware/HARDWARE_WIRING_GUIDE.md)
untuk provisioning dan bench test.

## Pin Mapping

| Fungsi            | Pin            |
| ----------------- | -------------- |
| Relay 0-3         | 25, 26, 27, 32 |
| Sensor 0-3        | 34, 35, 36, 39 |
| Status LED        | 2              |
| TFT SCLK (shared) | 18             |
| TFT MOSI (shared) | 23             |
| TFT BLK (shared)  | 19             |
| TFT CS 0-3        | 4, 13, 14, 33  |
| TFT DC 0-3        | 16, 17, 21, 22 |

## Struktur Kode
