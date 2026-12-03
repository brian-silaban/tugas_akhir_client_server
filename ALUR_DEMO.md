# Panduan & Skenario Demo Presentasi — JejakSumut

Dokumen ini berisi urutan lengkap demonstrasi aplikasi **JejakSumut** (*Jelajahi Pesona Sumatera Utara*) di hadapan dosen penguji, mencakup integrasi **Client-Server**, **Peta Interaktif Hybrid (Leaflet.js)**, **Transaksi E-Pass**, **Keamanan API**, dan **Ketahanan Multi-API Mitra**.

---

## 0. Persiapan Sebelum Demo

1. **Pastikan layanan PostgreSQL aktif** dan kedua file `.env` sudah terkonfigurasi:
   - `backend/.env` terhubung ke database PostgreSQL (`indwalk_db` / `jejaksumut_db`) serta memiliki `API_TOKEN_SECRET`.
   - `frontend/.env` mengarah ke `JEJAKSUMUT_BACKEND_API_URL = 'http://localhost:8080/api/v1'` dan URL 4 kelompok mitra.
2. **Jalankan kedua server pada 2 tab terminal terpisah**:
   ```powershell
   # Terminal 1 — Backend REST API (Port 8080)
   cd backend
   php spark serve --port 8080
   ```
   ```powershell
   # Terminal 2 — Frontend Client Web (Port 8081)
   cd frontend
   php spark serve --port 8081
   ```
3. Buka browser dan akses **`http://localhost:8081`**.

---

## 1. Beranda & Katalog Destinasi (`/`, `/destinasi`)

1. Tampilkan halaman beranda **`http://localhost:8081/`** dengan desain *Warm Organic & Editorial Travel* (tipografi *Playfair Display* & *Plus Jakarta Sans*, palet warna *Warm Stone*, *Toba Ocean Teal*, *Terracotta*).
2. Lakukan pencarian atau filter berdasarkan **kabupaten/kota Sumatera Utara** dan **kategori wisata**, lalu buka halaman **`/destinasi`** untuk menunjukkan daftar kartu katalog yang diambil melalui REST API Backend (`GET /api/v1/destinasi`).
3. Pilih salah satu destinasi wisata (misalnya **Danau Toba** atau destinasi di Medan) untuk masuk ke halaman detail **`/destinasi/{slug}`**.

---

## 2. Eksplorasi Peta Interaktif Hybrid, Marker Clustering, Radius & Checkbox Per Item

Pada halaman **`/destinasi/{slug}`**, gulir ke seksi **"Layanan Mitra Sekitar ..."** (`#peta-hybrid-mitra`):

1. **Tampilan Semua Pin + Marker Clustering (Tanpa Batasan Zoom)**:
   - Seluruh pin mitra tampil di semua level zoom tanpa pesan penyembunyian `zoom < 13`. Saat zoom jauh dan pin berdekatan, peta menggabungkannya menjadi **pin klaster berangka** yang otomatis pecah saat diklik atau di-zoom.
2. **Radius Layanan Ala Google Maps & Titik Pusat Dinamis**:
   - Ubah **Titik Pusat** menggunakan pencarian alamat (`/mitra/cari-alamat`), tombol **Lokasi Saya** (Geolocation), atau tombol **Geser Pusat** (pin pusat dapat digeser langsung).
   - Geser **Slider Radius (`1–50 km`)** atau centang **Semua wilayah** untuk memperbarui lingkaran radius secara real-time, menyaring mitra terdekat, serta menampilkan hitungan `"X mitra dalam radius Y km"`.
3. **Checkbox Per Item (`Indeterminate`) & Pemisahan 3 State**:
   - Gunakan pencarian teks, filter rating (`4.0+`, `4.5+`, `4.8+`), filter **Buka sekarang**, dan kotak **kategori** untuk menyaring daftar.
   - Centang atau hapus centang **checkbox pada masing-masing kartu mitra**, gunakan checkbox master **Pilih semua** (dengan state *indeterminate* otomatis saat sebagian terpilih), atau klik **Hapus semua pilihan**.
   - Klik nama/kartu mitra untuk memfokuskan peta dan membuka kartu popup tanpa memunculkan pin lain; arahkan kursor (*hover*) untuk melihat sorotan sinkron antara daftar dan pin.
4. **Kotak Legenda Warna Pin & Pusat Destinasi**:
   - Tunjukkan kotak **Keterangan Pin** di pojok kiri bawah peta: **Hijau** (Wisata), **Oranye** (Kuliner), **Biru** (Penginapan), **Ungu** (Transportasi), **Kuning** (Tour Guide).
   - Klik **Pusat Destinasi** untuk mengembalikan titik pusat dan kamera peta ke titik wisata utama.

---

## 3. Jalur Rute Multi-Moda (OSRM) & Kartu Mini Popup Informatif

1. **Rute Jalan Raya, Pilihan Moda & Rute Alternatif**:
   - Klik tombol **Rute** pada kartu daftar atau di dalam popup pin:
     - Peta menggambar polyline **jalur rute jalan raya** (OSRM melalui proxy `/mitra/rute`) dari titik pusat aktif menuju mitra.
     - Pada bilah info rute (`#info-jalur-peta`), ganti moda perjalanan (**Mobil**, **Motor**, **Jalan Kaki**), pilih **rute alternatif** jika tersedia, klik **Buka di Google Maps**, atau klik **Hapus Rute**.
     - Jika jalur darat tidak tersedia/gagal, sistem menampilkan peringatan eksplisit beserta estimasi garis lurus.
2. **Anatomi Kartu Mini Popup Informatif**:
   - Tunjukkan elemen di dalam popup Leaflet (field kosong otomatis disembunyikan):
     1. **Foto lokasi** dengan gambar cadangan otomatis.
     2. **Badge kategori + jarak (`km`)** + **rating & jumlah ulasan**.
     3. **Judul lokasi**, **status Buka/Tutup**, dan **jam operasional**.
     4. **Estimasi tarif/harga**, **alamat lengkap**, **estimasi waktu tempuh**, **nomor telepon**, serta **chip daftar layanan**.
     5. Tombol aksi **Rute**, **Telepon**, **WhatsApp**, dan **Lihat detail**.

> **Catatan Log Validasi Koordinat**: Data koordinat mitra yang kosong, tidak valid, atau tertukar (`lat`/`lng`) dicatat dengan nama mitra dan penyebabnya di `frontend/writable/logs/` agar mudah diaudit.

---

## 4. Autentikasi Member & Fitur Favorit (`/masuk`, `/favorit-saya`)

1. Klik **Daftar** (`/daftar`) atau **Masuk** (`/masuk`) dan login menggunakan akun member.
2. Tunjukkan bahwa backend menerbitkan **token bertanda tangan HMAC-SHA256** (`POST /api/v1/auth/masuk`) yang disimpan di sesi frontend dan dikirim melalui header `Authorization: Bearer <token>`.
3. Pada halaman detail destinasi, klik **ikon hati (Favorit)** → buka menu **Favorit Saya** (`/favorit-saya`) untuk memastikan destinasi tersimpan.
4. Uji cepat proteksi akses: dalam kondisi *logout*, akses `/favorit-saya` → otomatis diarahkan ke `/masuk`.

---

## 5. Pemesanan Tiket Acak, Uji Rate Limiting Harian & Panel Data Reservasi Admin

1. **Buat Pemesanan (`POST /pemesanan/buat` → `POST /api/v1/pemesanan`)**:
   - Pada *sticky card* kanan di halaman detail destinasi berbayar, pilih tanggal kunjungan hari ini/mendatang dan jumlah pengunjung, lalu klik **Pesan Tiket Kunjungan**.
   - Sistem langsung mengarahkan ke halaman **`/pemesanan/etiket/{id}`** dengan:
     - **Kode tiket acak unik** (`JSM-XXXXX-XXXX`) hasil *Stored Function* `fn_buat_kode_pemesanan`.
     - Status otomatis **"Aktif"** (hanya ada 2 status: `Aktif` dan `Kadaluarsa`).
2. **Uji Batas Order Harian (*Rate Limiting*)**:
   - Batas default adalah **3 reservasi aktif per akun dalam sehari** (`JEJAKSUMUT_BATAS_EPASS_HARIAN=3`).
   - Lakukan pemesanan tiket hingga mencapai batas (3 reservasi hari ini), lalu coba buat **pesanan ke-4**.
   - Backend akan menolak dengan **HTTP `429 Too Many Requests`** dan frontend menampilkan pesan peringatan yang jelas:
     *"Batas maksimal 3 reservasi aktif per akun dalam sehari telah tercapai. Batalkan reservasi aktif atau coba lagi besok."*
   - (Opsional) Batalkan salah satu tiket aktif agar kuota kembali tersedia, menunjukkan transaksi ACID & *Stored Procedure* `sp_batalkan_pemesanan_member`.
3. **Panel Admin — Data Reservasi (Read-Only)**:
   - Buka `/admin` → kartu **Data Reservasi / Minat Kunjungan** hanya menampilkan informasi total, aktif, dan kadaluarsa (tanpa kartu E-Pass Aktif, tanpa nominal uang, dan tanpa link redirect).
   - Klik baris reservasi untuk membuka **Modal Detail Informasi** (atau gunakan pencarian, filter `Semua / Aktif / Kadaluarsa`, dan pengurutan di menu **Data Reservasi**).

---

## 6. Simulasi Status Kadaluarsa Otomatis

Sistem mengevaluasi status reservasi secara otomatis berdasarkan tanggal kunjungan (`Asia/Jakarta` / WIB) via `fn_status_reservasi(DATE)` dan `PemesananModel::tentukanStatusReservasi()` tanpa perlu cron job:
- `hari ini <= tanggal_kunjungan` → **Aktif**
- `hari ini > tanggal_kunjungan` → **Kadaluarsa**

**Cara Simulasi Saat Demo**:
1. Ambil ID atau `kode_pemesanan` salah satu reservasi berstatus `aktif`.
2. Ubah `tanggal_kunjungan` baris tersebut menjadi tanggal kemarin langsung di PostgreSQL:
   ```sql
   UPDATE pemesanan
   SET tanggal_kunjungan = CURRENT_DATE - INTERVAL '1 day'
   WHERE kode_pemesanan = 'JSM-XXXXX-XXXX';
   ```
3. Muat ulang halaman **`/pemesanan`**, **`/pemesanan/etiket/{id}`**, dan **`/admin/pemesanan`**:
   - Status otomatis berubah menjadi **Kadaluarsa** secara konsisten di daftar, detail, dan filter.
   - QR Code menjadi redup (*nonaktif*), tombol *Batalkan Tiket* disembunyikan, dan muncul ajakan **Pesan Ulang Destinasi**.

---

## 7. Simulasi Jika 1 Server API Kelompok Mitra Mati (*Resilience*)

Arsitektur frontend memanggil 4 kelompok mitra secara paralel menggunakan `Promise.allSettled()` di `frontend/public/js/peta-mitra-hybrid.js`, dengan batas *timeout* ketat di `LayananApiMitra.php`.

**Cara Simulasi Saat Demo**:
1. Matikan salah satu server API mitra, atau ubah sementara salah satu URL mitra di `frontend/.env` ke alamat/port yang tidak aktif (misalnya `PARTNER_KULINER_API_URL = "http://localhost:9999/api"` dan set `MODE_CADANGAN_MOCK = false` jika ingin menunjukkan kondisi benar-benar mati tanpa mock).
2. Bersihkan cache singkat di `frontend/writable/cache/` bila sebelumnya data sempat ter-cache.
3. Muat ulang halaman **`/destinasi/{slug}`**:
   - **Hasil yang diharapkan**: Halaman **tidak crash**; tab mitra yang mati tetap menampilkan pesan informatif bahwa layanan tidak dapat dihubungi, sementara **3 layanan mitra lainnya tetap tampil normal** di peta dan daftar kartu.
