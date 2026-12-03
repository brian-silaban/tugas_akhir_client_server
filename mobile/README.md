# JejakSumut Mobile (`mobile/`) — Aplikasi Client 2 (Flutter Android)

Aplikasi mobile resmi **JejakSumut** (*Jelajahi Pesona Sumatera Utara*) berbasis **Flutter** sebagai **Aplikasi Client 2** pada proyek akhir Manajemen Database Client Server (`PLMKB502`). Seluruh data destinasi, autentikasi, reservasi E-Pass, ulasan, favorit, dan pengelolaan admin berkomunikasi langsung melalui **REST API Backend (`backend/`)** serta **Proxy Mitra (`frontend/`)** tanpa koneksi database langsung.

---

## Fitur Utama

### Mode Wisatawan (Guest & Member)
- **Beranda & Katalog Sumatera Utara**: Eksplorasi destinasi wisata dengan filter kabupaten/kota, kategori, batas harga, pengurutan, dan pencarian teks.
- **Detail Destinasi & Peta Mitra Hybrid**: Informasi lengkap wisata, galeri foto, ulasan berpaginasi, serta peta interaktif (`flutter_map`) untuk melihat rekomendasi **3 kelompok mitra** (Transportasi, Kuliner, Penginapan), filter radius, lokasi GPS pengguna, pencarian alamat, dan rute OSRM.
- **Autentikasi & Keamanan Sesi**: Masuk, daftar, dan ganti kata sandi memakai Bearer Token HMAC-SHA256 (`PengelolaSesi` + `SharedPreferences`), dengan pembaruan `token_baru` otomatis saat kata sandi diubah.
- **Favorit, Reservasi E-Pass & QR Code**: Simpan destinasi favorit, pesan tiket kunjungan berbayar (dengan batas kuota harian 3 reservasi aktif / `429`), tampilkan E-Pass QR Code (`qr_flutter`) berstatus otomatis **Aktif / Kadaluarsa** (WIB), dan batalkan reservasi aktif via Stored Procedure `sp_batalkan_pemesanan_member`.

### Mode Panel Pengelola (Khusus Akun Admin)
- **Dasbor Admin**: Ringkasan KPI jumlah destinasi, pengguna terdaftar, serta statistik reservasi (`total`, `aktif`, `kadaluarsa`) secara *read-only*.
- **CRUD Destinasi + *Optimistic Locking***: Tambah, ubah, dan hapus destinasi wisata lengkap dengan pemilih titik koordinat di peta, penanganan konflik edit `409 Conflict` (`versi_data`), serta penolakan aman `409` bila destinasi memiliki riwayat reservasi (`ON DELETE RESTRICT`).
- **Data Reservasi & Moderasi Ulasan**: Pencarian, filter status (`aktif`/`kadaluarsa`), dan moderasi hapus ulasan spam.

---

## Konfigurasi Server Bawaan

Konfigurasi alamat server dikelola di [`lib/inti/konfigurasi_server.dart`](lib/inti/konfigurasi_server.dart) dan dapat diubah langsung di dalam aplikasi lewat tab **Akun → Pengaturan Server API & Mitra**:
- **URL Backend REST API bawaan**: `https://api-jejaksumut.vulnera.web.id/api/v1`
- **URL Proxy Mitra bawaan**: `https://jejaksumut.vulnera.web.id`

---

## Struktur Direktori `lib/`

```text
lib/
├── main.dart                     # Entry point & inisialisasi konfigurasi/sesi
├── inti/                         # Tema visual, format wisata, konfigurasi server, pengelola sesi
├── layanan/                      # HTTP Client REST API Backend, Proxy Mitra & OSRM, exception API
├── model/                        # Model JSON (Destinasi, Kategori, Wilayah, Pengguna, Reservasi, Ulasan, Mitra)
├── komponen/                     # Kartu destinasi, gambar cadangan, badge status, peta mitra hybrid
└── halaman/
    ├── admin/                    # Dasbor, daftar & form destinasi (versi_data), reservasi, ulasan admin
    └── *.dart                    # Halaman utama, beranda, katalog, detail, masuk/daftar, favorit, tiket, e-tiket, akun
```

---

## Perintah Pengembangan & Pengujian

```bash
cd mobile

# 1. Pasang seluruh dependensi Flutter
flutter pub get

# 2. Jalankan aplikasi di emulator atau perangkat Android terhubung
flutter run

# 3. Jalankan seluruh unit test
flutter test

# 4. Bangun APK release
flutter build apk --release
```

APK hasil build tersimpan di [`rilis/jejaksumut.apk`](rilis/jejaksumut.apk).
