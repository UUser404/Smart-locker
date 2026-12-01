# Keputusan Alur QR: Kamera Bawaan HP

**Status:** Diputuskan sebagai alur pelanggan yang digunakan (1 Desember 2026).

Dokumen ini awalnya ditulis sebagai rancangan perubahan. Setelah diskusi tim,
alur yang dipilih adalah kamera bawaan HP membaca QR dan membuka tautan web.
Dengan demikian, QR harus berisi URL web, bukan hanya `locker_id` dan token.
Dokumen ini menjadi catatan keputusan; implementasi dan kontrak endpoint
terbaru tetap mengacu pada kode dan [API](../API.md).

## Alur pelanggan

1. Pengguna mengarahkan kamera bawaan HP ke layar TFT locker.
2. Kamera membaca URL QR dan menawarkan untuk membuka halaman web.
3. Halaman web membaca `locker_id` dari path dan `token` dari query string.
4. Web memvalidasi status locker ke backend, lalu menampilkan alur sesuai status.

Contoh bentuk URL (domain mengikuti konfigurasi deployment):

```text
https://<domain-web>/<locker_id>?token=<token>
```

Setelah form dikirim, web memanggil `POST /api/lockers/{locker_id}/rent`
dengan `nama`, `no_hp`, dan `token`.

## Catatan implementasi

- Backend membentuk URL QR menggunakan `WEB_BASE_URL` dan menyertakannya
  pada response firmware. Nilai domain harus berasal dari konfigurasi
  deployment, bukan placeholder di dokumen.
- Firmware menampilkan isi QR dari response backend; firmware tidak perlu
  menyusun ulang URL.
- Web mem-parsing path dan query parameter dari URL. Pemindaian QR di dalam
  halaman web bukan alur utama yang dipilih.
- Akses kamera dilakukan oleh aplikasi kamera HP. Halaman web tetap harus
  tersedia melalui HTTPS untuk deployment publik.

> Konfigurasi `WEB_BASE_URL` harus tersedia di environment backend. Jangan
> menaruh URL layanan sementara atau kredensial deployment di dokumen ini.
