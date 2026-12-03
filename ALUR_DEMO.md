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

## 2. Eksplorasi Peta Interaktif Hybrid, Multi-Checkbox Filter & Radius Layanan

Pada halaman **`/destinasi/{slug}`**, gulir ke seksi **"Layanan Mitra Sekitar ..."** (`#peta-hybrid-mitra`):

1. **Tampilan Pin Mitra Otomatis & Radius Layanan (Ala Google Maps)**:
   - Seluruh pin layanan mitra yang masuk ke dalam radius langsung tampil di peta tanpa tersembunyi oleh batasan zoom, dengan jarak otomatis dihitung memakai `map.distance()`.
   - Ubah dropdown **Radius Layanan** (`5 km`, `10 km`, `25 km`, `50 km`, `100 km`, `Semua Wilayah`) untuk menunjukkan penyaringan pin dan kartu layanan secara real-time beserta lingkaran jangkauan radius (jika radius `25 km` kosong saat halaman dimuat, sistem otomatis menyesuaikan ke radius terdekat yang memiliki layanan).
2. **Kotak Checkbox Multi-Pilih**:
   - Centang/hapus centang satu atau lebih kotak kategori (**Transportasi**, **Kuliner**, **Penginapan**, **Tour Guide**) atau klik **Pilih Semua / Hapus Semua** untuk membuktikan bahwa pin di peta dan daftar kartu di bawah langsung tersinkronisasi persis sesuai kategori yang dicentang.
3. **Kotak Legenda Warna Pin & Fokus Destinasi**:
   - Tunjukkan kotak **Keterangan Pin** di pojok kiri bawah peta: **Hijau** (Wisata), **Oranye** (Kuliner), **Biru** (Penginapan), **Ungu** (Transportasi), **Kuning** (Tour Guide).
   - Klik **Fokus Destinasi** untuk mengembalikan kamera peta ke titik wisata utama dan membuka popup informasinya.

---

## 3. Jalur Rute ke Mitra (OSRM) & Kartu Mini Popup Informatif

1. **Sinkronisasi Dua Arah & Jalur Rute Jalan Raya**:
   - Klik salah satu **kartu layanan mitra** (atau tombol **Lihat Jalur & Peta**) maupun **pin mitra langsung di peta**:
     - Peta menggambar **jalur rute jalan raya** (OSRM melalui proxy `/mitra/rute`, atau garis putus-putus bila lintas perairan) dari lokasi wisata menuju mitra tersebut.
     - Muncul bilah info rute di bawah peta dengan jarak tempuh (`km`), estimasi durasi perjalanan, tautan **Buka Navigasi Google Maps**, dan tombol **Tutup Jalur**.
2. **Anatomi Kartu Mini Popup Informatif**:
   - Tunjukkan elemen di dalam popup Leaflet:
     1. **Foto lokasi** dengan gambar cadangan otomatis.
     2. **Badge kategori + jarak (`km`)** + **rating bintang (`★`)**.
     3. **Judul lokasi** dan **estimasi tarif/harga**.
     4. **Metadata terstruktur**: alamat, jarak/estimasi waktu tempuh rute jalan, serta kontak/jadwal.
     5. **Deskripsi singkat** (maks 2 baris) + tombol aksi **Chat WhatsApp** / **Lihat Layanan** dan **Rute Maps**.

---

## 4. Autentikasi Member & Fitur Favorit (`/masuk`, `/favorit-saya`)

1. Klik **Daftar** (`/daftar`) atau **Masuk** (`/masuk`) dan login menggunakan akun member.
2. Tunjukkan bahwa backend menerbitkan **token bertanda tangan HMAC-SHA256** (`POST /api/v1/auth/masuk`) yang disimpan di sesi frontend dan dikirim melalui header `Authorization: Bearer <token>`.
3. Pada halaman detail destinasi, klik **ikon hati (Favorit)** → buka menu **Favorit Saya** (`/favorit-saya`) untuk memastikan destinasi tersimpan.
4. Uji cepat proteksi akses: dalam kondisi *logout*, akses `/favorit-saya` → otomatis diarahkan ke `/masuk`.

---

## 5. Pemesanan Tiket E-Pass Acak & Uji Rate Limiting Harian

1. **Buat Pemesanan E-Pass (`POST /pemesanan/buat` → `POST /api/v1/pemesanan`)**:
   - Pada *sticky card* kanan di halaman detail destinasi, pilih tanggal kunjungan hari ini/mendatang dan jumlah pengunjung, lalu klik **Pesan Tiket Kunjungan**.
   - Sistem langsung mengarahkan ke halaman **`/pemesanan/etiket/{id}`** dengan:
     - **Kode tiket acak unik** (`JSM-XXXXX-XXXX`) hasil *Stored Function* `fn_buat_kode_pemesanan`.
     - Status awal **"Aktif / Bayar di Loket"**.
     - **QR Code verifikasi loket** beserta keterangan tepat di bawahnya:
       > *"Tunjukkan e-pass ini di loket saat membayar. Tiket otomatis hangus jika melewati tanggal kunjungan."*
2. **Uji Batas Order E-Pass Harian (*Rate Limiting*)**:
   - Batas default adalah **3 tiket E-Pass aktif per akun dalam sehari** (`JEJAKSUMUT_BATAS_EPASS_HARIAN=3`).
   - Lakukan pemesanan tiket hingga mencapai batas (3 tiket aktif hari ini), lalu coba buat **pesanan ke-4**.
   - Backend akan menolak dengan **HTTP `429 Too Many Requests`** dan frontend menampilkan pesan peringatan yang jelas:
     *"Batas maksimal 3 tiket E-Pass aktif per akun dalam sehari telah tercapai. Batalkan tiket aktif atau coba lagi besok."*
   - (Opsional) Batalkan salah satu tiket aktif agar kuota kembali tersedia, menunjukkan transaksi ACID & *Stored Procedure* `sp_verifikasi_pemesanan`.

---

## 6. Simulasi Status Kedaluwarsa E-Pass

Sistem mengevaluasi status E-Pass secara otomatis berdasarkan tanggal kunjungan (`Asia/Jakarta` / WIB) tanpa perlu cron job:
- `hari ini <= tanggal_kunjungan` → **Aktif / Bayar di Loket**
- `hari ini > tanggal_kunjungan` → **Kedaluwarsa**

**Cara Simulasi Saat Demo**:
1. Ambil ID atau `kode_pemesanan` salah satu tiket berstatus `menunggu`.
2. Ubah `tanggal_kunjungan` baris tersebut menjadi tanggal kemarin langsung di PostgreSQL:
   ```sql
   UPDATE pemesanan
   SET tanggal_kunjungan = CURRENT_DATE - INTERVAL '1 day'
   WHERE kode_pemesanan = 'JSM-XXXXX-XXXX';
   ```
3. Muat ulang halaman **`/pemesanan`** dan **`/pemesanan/etiket/{id}`**:
   - Status otomatis berubah menjadi **Kedaluwarsa**.
   - QR Code menjadi redup (*nonaktif*), label berubah menjadi **Kedaluwarsa**, tombol *Batalkan Tiket* disembunyikan, dan muncul ajakan **Pesan Ulang Destinasi**.

---

## 7. Simulasi Jika 1 Server API Kelompok Mitra Mati (*Resilience*)

Arsitektur frontend memanggil 4 kelompok mitra secara paralel menggunakan `Promise.allSettled()` di `frontend/public/js/peta-mitra-hybrid.js`, dengan batas *timeout* ketat di `LayananApiMitra.php`.

**Cara Simulasi Saat Demo**:
1. Matikan salah satu server API mitra, atau ubah sementara salah satu URL mitra di `frontend/.env` ke alamat/port yang tidak aktif (misalnya `PARTNER_KULINER_API_URL = "http://localhost:9999/api"` dan set `MODE_CADANGAN_MOCK = false` jika ingin menunjukkan kondisi benar-benar mati tanpa mock).
2. Bersihkan cache singkat di `frontend/writable/cache/` bila sebelumnya data sempat ter-cache.
3. Muat ulang halaman **`/destinasi/{slug}`**:
   - **Hasil yang diharapkan**: Halaman **tidak crash**; tab mitra yang mati tetap menampilkan pesan informatif bahwa layanan tidak dapat dihubungi, sementara **3 layanan mitra lainnya tetap tampil normal** di peta dan daftar kartu.
