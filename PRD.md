# 📋 PRD.md — Product Requirements Document (JejakSumut)

Dokumen ini adalah acuan teknis tunggal (*Single Source of Truth*) untuk **5 anggota kelompok** dan seluruh **AI Coding Agent (Claude Code, CODEX, Antigravity)** dalam membangun aplikasi **JejakSumut: Jelajahi Pesona Sumatera Utara**.

---

## 1. Arsitektur 3 Projek Terpisah (`backend/`, `frontend/` & `mobile/`)
Sesuai arahan dosen pengampu mata kuliah **Manajemen Database Client Server (`PLMKB502`)** dan rubrik evaluasi di [`Form_Evaluasi_Proyek_MDCS.docx.pdf`](Form_Evaluasi_Proyek_MDCS.docx.pdf), aplikasi dipisahkan menjadi **1 Web API Server (`backend/`)** dan **2 Aplikasi Client lintas platform (`frontend/` Web CI4 & `mobile/` Flutter Android)** di dalam satu repositori agar komunikasi **REST API** terlihat jelas dari hulu ke hilir:

1. **Folder [`backend/`](backend/) — Server REST API & Database PostgreSQL (Default Port `8080`)**:
   - Bertugas sebagai **Web API Server** yang mengelola koneksi ke **PostgreSQL** di Cloud VM Azure, validasi data, autentikasi token HMAC, transaksi ACID, serta menyediakan endpoint **RESTful JSON API** untuk kedua aplikasi client dan 3 kelompok mitra.
2. **Folder [`frontend/`](frontend/) — Client 1: Web UI JejakSumut (Default Port `8081`)**:
   - Bertugas sebagai **Aplikasi Client Web** (Tailwind CSS + View CI4, mendukung mode Wisatawan & Admin).
   - **Dilarang mengakses database PostgreSQL secara langsung**. Seluruh data diambil dan dikirim melalui HTTP Request (`CURLRequest` / `fetch`) ke REST API `backend/` dan REST API 3 kelompok mitra.
3. **Folder [`mobile/`](mobile/) — Client 2: Aplikasi Android Flutter JejakSumut**:
   - Bertugas sebagai **Aplikasi Client Mobile** (Flutter) untuk Wisatawan dan Mode Panel Admin yang terhubung langsung ke REST API `backend/` dan proxy mitra `frontend/`.
4. **Standar Penulisan Kode**:
   - **Wajib Clean Code Berbahasa Indonesia** (lihat [`.agents/rules/clean-code-indonesia.md`](.agents/rules/clean-code-indonesia.md)) — seluruh nama variabel (`$destinasiUtama`), *array key* (`'harga_tiket'`, `'garis_lintang'`), nama tabel/kolom database, dan komentar wajib menggunakan Bahasa Indonesia.

---

## 2. Daftar Role Pengguna & Hak Akses

| Peran (`peran`) | Deskripsi | Hak Akses Fitur |
| :--- | :--- | :--- |
| **Guest** (Tanpa Login) | Pengunjung publik | Melihat Beranda, mencari & memfilter katalog wisata Sumatera Utara, melihat detail destinasi, melihat ulasan, dan melihat rekomendasi mitra dari REST API kelompok lain. |
| **Member** (`peran = 'member'`) | Wisatawan terdaftar | Seluruh akses Guest + menyimpan destinasi ke **Favorit**, membuat **Reservasi E-Pass** (maks. 3 reservasi aktif per hari), melihat **E-Ticket QR Code**, membatalkan reservasi berstatus `aktif`, dan menulis **Ulasan & Rating**. |
| **Admin** (`peran = 'admin'`) | Pengelola platform JejakSumut | Mengakses Dasbor Admin (Web & Mobile), CRUD Destinasi (+ *Optimistic Locking* `versi_data`), memantau **Data Reservasi / Minat Kunjungan** (*read-only* status `aktif`/`kadaluarsa`), dan memoderasi (menghapus) ulasan spam. |

---

## 3. Referensi Skema Database PostgreSQL (`backend/app/Database/`)
> **Status Evaluasi K1 & K2 (`Form_Evaluasi_Proyek_MDCS.docx.pdf`):** Skema sudah memenuhi **3NF**, lengkap dengan constraint (`PK`, `FK`, `UNIQUE`, `CHECK`), `INDEX`, **objek database K2** (`View`, `Trigger`, `Stored Function`, `Stored Procedure`), transaksi ACID di Model, serta skrip role *Least Privilege* di [`backend/app/Database/setup_hak_akses_k2.sql`](backend/app/Database/setup_hak_akses_k2.sql).

Skema database PostgreSQL berbahasa Indonesia di [`backend/app/Database/`](backend/app/Database/) (10 tabel + 2 SQL View + Trigger & Stored Function/Procedure untuk 336 objek wisata pada dataset seed awal di 33 kabupaten/kota Sumatera Utara, berkembang dinamis di database server):
1. **`kabupaten_kota`**: `kode_kabupaten` (PK), `nama_kabupaten_kota` (Unique), `jenis_daerah`, `ibu_kota`
2. **`pengguna`**: `id` (PK), `nama`, `email` (Unique), `kata_sandi`, `peran` (`'admin'` | `'member'`), `foto_profil`, `dibuat_pada`, `diperbarui_pada`
3. **`kategori`**: `id` (PK), `nama`, `slug` (Unique), `deskripsi`, `dibuat_pada`, `diperbarui_pada`
4. **`destinasi`**: `id` (PK), `id_kategori` (FK ke `kategori.id`), `kode_kabupaten` (FK ke `kabupaten_kota.kode_kabupaten`), `nama`, `slug` (Unique), `sub_kategori`, `klasifikasi_status`, `kota`, `provinsi` (`'Sumatera Utara'`), `alamat`, `garis_lintang`, `garis_bujur`, `harga_tiket`, `label_harga_tiket`, `keterangan_tiket`, `jam_buka`, `jam_tutup`, `deskripsi`, `fasilitas` (JSON string), `pengelola`, `no_telp`, `email`, `website_sosial`, `foto_utama`, `sumber_data`, `sumber_url`, `rata_rating`, `jumlah_ulasan`, `dibuat_pada`, `diperbarui_pada`
5. **`fasilitas`** & **`destinasi_fasilitas`**: Master fasilitas (`id`, `nama`, `slug`) dan relasi many-to-many `(id_destinasi, id_fasilitas)`
6. **`galeri_destinasi`**: `id` (PK), `id_destinasi` (FK ke `destinasi.id`), `url_foto`, `keterangan`, `dibuat_pada`
7. **`pemesanan`**: `id` (PK), `kode_pemesanan` (Unique, format `JSM-XXXXX-XXXX`), `id_pengguna` (FK ke `pengguna.id`), `id_destinasi` (FK ke `destinasi.id`, `ON DELETE RESTRICT`), `tanggal_kunjungan`, `jumlah_pengunjung`, `total_harga`, `status` (`'aktif'` | `'kadaluarsa'`), `dibuat_pada`, `diperbarui_pada`
8. **`ulasan`**: `id` (PK), `id_pengguna` (FK ke `pengguna.id`), `id_destinasi` (FK ke `destinasi.id`), `rating` (1–5), `komentar`, `dibuat_pada`, `diperbarui_pada`
9. **`favorit`**: `id` (PK), `id_pengguna` (FK ke `pengguna.id`), `id_destinasi` (FK ke `destinasi.id`), `dibuat_pada` (Unique: `id_pengguna + id_destinasi`)

### Objek Database K2 (Terpasang di Migrasi `000010`–`000015` & `schema_postgresql.sql`)
- **2 SQL Views**:
  - `v_wisata_lengkap` — Gabungan `destinasi`, `kabupaten_kota`, dan `kategori`.
  - `v_ringkasan_pemesanan` — Gabungan `pemesanan`, `pengguna` (tanpa kata sandi), `destinasi`, `kabupaten_kota`, serta `fn_status_reservasi(tanggal_kunjungan)`.
- **3 Stored Functions**:
  - `fn_status_reservasi(DATE)` — Penentu status tunggal `'aktif'` atau `'kadaluarsa'` berbasis tanggal WIB (`Asia/Jakarta`).
  - `fn_kunci_destinasi_pemesanan(INTEGER)` — Mengunci baris harga destinasi (`FOR SHARE`) saat transaksi reservasi berlangsung (`SECURITY DEFINER`).
  - `fn_buat_kode_pemesanan(DATE)` — Generator kode acak anti-IDOR `JSM-XXXXX-XXXX` memakai `gen_random_uuid()`.
- **1 Stored Procedure**: `sp_batalkan_pemesanan_member(INTEGER, INTEGER)` — Pembatalan reservasi aktif member dengan *row locking* (`FOR UPDATE`) dan validasi kepemilikan.
- **2 Trigger Functions (+ Triggers)**:
  - `trg_sinkronkan_rating_destinasi` (`fn_sinkronkan_rating_destinasi()`, `SECURITY DEFINER`) — Otomatis menghitung ulang `rata_rating` & `jumlah_ulasan` di `destinasi` saat tabel `ulasan` berubah.
  - `trg_*_diperbarui_pada` (`fn_perbarui_waktu_ubah()`) — Otomatis memperbarui timestamp `diperbarui_pada` saat `UPDATE`.
- **3 Role User *Least Privilege* ([`setup_hak_akses_k2.sql`](backend/app/Database/setup_hak_akses_k2.sql))**:
  - `jejaksumut_app_publik` (Aplikasi Client Publik & Member), `jejaksumut_app_admin` (Aplikasi Client Panel Admin — *read-only* pada `pemesanan`), dan `jejaksumut_mitra_readonly` (Akses Read-Only katalog).

---

## 4. Kontrak & Spesifikasi REST API (`backend/`)

### A. Endpoint REST API di `backend/` (Dipakai oleh `frontend/`, `mobile/`, & 3 Kelompok Mitra)

#### 1. `GET /api/v1/destinasi` *(alias: `GET /api/v1/wisata`)*
*(Endpoint publik wisata Sumatera Utara untuk dikonsumsi oleh kelompok **Kuliner/Rumah Makan**, **Penginapan**, dan **Transportasi**)*
- **Query Params Opsional**:
  - `?kota=Samosir` (Filter berdasarkan Kabupaten/Kota di Sumatera Utara — *case-insensitive*, misal: `Medan`, `Samosir`, `Toba`, `Karo`, `Langkat`, `Nias Selatan`, `Tapanuli Tengah`)
  - `?kategori=alam-kaldera` (Filter berdasarkan slug kategori)
  - `?harga_maksimal=50000` (Filter batas harga tiket)
  - `?kata_kunci=toba` (Pencarian nama/deskripsi)
- **Contoh Response `200 OK`**:
  ```json
  {
    "status": "berhasil",
    "penyedia": "JejakSumut Tourism API",
    "jumlah_data": 1,
    "data": [
      {
        "id": 1,
        "nama": "Bukit Holbung & Kaldera Danau Toba",
        "slug": "bukit-holbung-danau-toba",
        "kategori": "Alam & Geopark",
        "kota": "Samosir",
        "provinsi": "Sumatera Utara",
        "alamat": "Desa Hariara Pohan, Kec. Harian, Kabupaten Samosir, Sumatera Utara",
        "koordinat": {
          "garis_lintang": 2.5338,
          "garis_bujur": 98.7042
        },
        "harga_tiket": 15000,
        "jam_operasional": "06:00 - 18:00",
        "rata_rating": 4.9,
        "jumlah_ulasan": 1640,
        "foto_utama": "https://upload.wikimedia.org/wikipedia/commons/c/c4/Lake_Toba_and_the_surrounding_hills.jpg",
        "url_detail": "http://localhost:8081/destinasi/bukit-holbung-danau-toba"
      }
    ]
  }
  ```

#### 2. Endpoint Lainnya pada `backend/` (`/api/v1/...`)
- **Kategori, Wilayah & Detail Destinasi**:
  - `GET /api/v1/kategori` & `GET /api/v1/kabupaten-kota` — Daftar kategori & 33 kabupaten/kota Sumatera Utara.
  - `GET /api/v1/destinasi/{slug_atau_id}` *(alias: `GET /api/v1/wisata/{slug_atau_id}`)* — Detail lengkap 1 destinasi beserta `fasilitas_relasi`, `galeri`, dan `ulasan_terbaru`.
  - `GET /api/v1/admin/destinasi/{id}`, `POST /api/v1/destinasi`, `PUT /api/v1/destinasi/{id}`, `DELETE /api/v1/destinasi/{id}` — Endpoint CRUD Destinasi (Wajib Token Admin; menolak dengan `401` tanpa token, `403` jika bukan admin, `409` bila konflik `versi_data` atau masih memiliki riwayat pemesanan, `422` jika input tidak valid).
- **Autentikasi**:
  - `POST /api/v1/auth/masuk` *(alias `/api/v1/autentikasi/masuk`)* — Validasi email & kata sandi pengguna, mengembalikan token autentikasi HMAC-SHA256.
  - `POST /api/v1/auth/daftar` *(alias `/api/v1/autentikasi/daftar`)* — Registrasi member baru.
  - `POST /api/v1/auth/ganti-sandi` *(alias `/api/v1/autentikasi/ganti-sandi`)* — Mengubah kata sandi akun, menghanguskan token lama, dan mengembalikan `token_baru` bila dalam sesi login.
- **Transaksi Member & Admin**:
  - `GET /api/v1/pemesanan`, `GET /api/v1/pemesanan/{kode_atau_id}`, & `POST /api/v1/pemesanan` — Daftar, detail E-Ticket, & pembuatan reservasi E-Pass (Database Transaction ACID + batas kuota harian 3 reservasi aktif / `429`).
  - `PATCH /api/v1/pemesanan/{kode_atau_id}/batal` — Pembatalan reservasi berstatus `aktif` lewat `sp_batalkan_pemesanan_member`.
  - `GET /api/v1/ulasan?id_destinasi={id}` & `POST /api/v1/ulasan` — Daftar & pengiriman rating/komentar ulasan baru.
  - `GET /api/v1/favorit`, `GET /api/v1/favorit/{id}`, & `POST /api/v1/favorit/ubah` — Daftar, cek status, & tambah/hapus favorit.
  - `GET /api/v1/admin/statistik`, `GET /api/v1/admin/pemesanan`, `GET /api/v1/admin/ulasan`, & `DELETE /api/v1/ulasan/{id}` — Statistik Admin (*read-only* tanpa pendapatan), daftar data reservasi (`aktif`/`kadaluarsa`), dan moderasi ulasan.

---

### B. Integrasi 3 REST API Kelompok Mitra di `frontend/` & `mobile/`
Di halaman Detail Destinasi (`/destinasi/{slug}` pada Web & `HalamanDetailDestinasi` pada Mobile), aplikasi `frontend/` memanggil library `frontend/app/Libraries/LayananApiMitra.php` dengan parameter `kota` di Sumatera Utara (misal: `Medan`, `Samosir`, `Karo`, `Langkat`) untuk mengambil data dari **3 kelompok mitra di kelas** (dan `mobile/` mengaksesnya melalui proxy `/mitra/rekomendasi/{kategori}`):
1. **Kelompok Kuliner / Rumah Makan** (`PARTNER_KULINER_API_URL`)
2. **Kelompok Penginapan** (`PARTNER_HOTEL_API_URL`)
3. **Kelompok Transportasi** (`PARTNER_TRANSPORT_API_URL`)

Konfigurasi endpoint dan mekanisme fallback disimpan di `frontend/.env`:
1. **Konfigurasi di `frontend/.env`** (sesuai contoh di [`frontend/env`](frontend/env)):
   ```ini
   JEJAKSUMUT_BACKEND_API_URL = 'http://localhost:8080/api/v1'
   PARTNER_KULINER_API_URL    = 'http://localhost:8082/api/kuliner'
   PARTNER_HOTEL_API_URL     = 'http://localhost:8083/api/penginapan'
   PARTNER_TRANSPORT_API_URL = 'http://localhost:8084/api/transportasi'
   PARTNER_API_TIMEOUT       = 5
   MODE_CADANGAN_MOCK        = true
   ```
2. **Mekanisme Timeout & Fallback Otomatis**:
   - Setiap request HTTP dibatasi `PARTNER_API_TIMEOUT = 5` detik dan dijalankan paralel.
   - Jika server salah satu dari 3 kelompok mitra belum siap atau mati saat demo, `LayananApiMitra` mengisolasi error atau mengembalikan data **Mock Fallback Sumatera Utara** berlabel `"sumber_data": "simulasi_fallback"` sehingga halaman tidak pernah *error*.

---

## 5. Pembagian Tugas 5 Anggota Kelompok (Sesuai Commit History Git)

Dengan pemisahan folder `backend/`, `frontend/`, dan `mobile/`, pembagian tugas 5 anggota kelompok tercatat rapi pada riwayat commit Git tanpa bentrok:

### 👤 Anggota 1 (Joxtians) — Beranda, Katalog Eksplorasi, Detail Destinasi, Peta Radius & Aplikasi Mobile Flutter (`mobile/`)
- **Backend (`backend/`)**:
  - `DestinasiModel.php`, `KategoriModel.php`, `GaleriDestinasiModel.php`, `JejakSumutSeeder.php`, `DestinasiApiController.php`, `KategoriApiController.php`, status koneksi root `Home.php`, serta perbaikan data reservasi & dasbor admin.
- **Frontend Web (`frontend/`)**:
  - `Home.php`, `DestinasiController.php`, `welcome_message.php`, `pages/destinasi/*`, perbaikan UX halaman masuk/daftar & peta mitra hybrid/radius.
- **Mobile Flutter (`mobile/`)**:
  - Pembuatan utama aplikasi Android Flutter (`mobile/lib/*`, `mobile/android/*`, serta build APK rilis `mobile/rilis/jejaksumut.apk`).

### 👤 Anggota 2 (Brian) — Arsitektur Client-Server, Integrasi 3 API Mitra, Keamanan/Performa, Postman & Deployment VM Azure
- **Arsitektur, Keamanan & Database**:
  - Pemisahan arsitektur `backend/` & `frontend/`, objek DB K2 (`View`, `Trigger`, `Function`, *least-privilege* `setup_hak_akses_k2.sql`), `HeaderKeamananFilter`, penguatan token HMAC/CSRF/anti-IDOR, optimasi performa, dan deployment Cloud VM Azure (`70.153.136.38`) + domain HTTPS `vulnera.web.id`.
- **Frontend Web (`frontend/`)**:
  - `LayananApiBackend.php`, `LayananApiMitra.php` (live API **Kuliner**, **Penginapan / Singgah Medan**, dan **Transportasi** + `MitraTransportController` + Mock Fallback), `rekomendasi_mitra.php`, perombakan UI/UX Beranda & Hero Carousel, serta penyempurnaan peta mitra & ulasan.
- **Dokumentasi & Pengujian API (`postman/`)**:
  - Koleksi Postman `JejakSumut_API.postman_collection.json`, environment Lokal & VM Azure, serta `PANDUAN_API_MITRA.md`.

### 👤 Anggota 3 (Hafiz) — Autentikasi Token HMAC (`401`/`403`), Rate Limiting, Sesi, Favorit & QA/Demo
- **Backend (`backend/`)**:
  - `PenggunaModel.php`, `FavoritModel.php`, `AutentikasiApiController.php`, `FavoritApiController.php`, `AutentikasiTokenFilter.php`, `PeranAdminFilter.php`, validasi ketat koordinat & kuota harian WIB.
- **Frontend & Dokumentasi**:
  - `AutentikasiController.php`, `FavoritController.php`, `AutentikasiFilter.php`, `AdminFilter.php`, `pages/autentikasi/*`, `pages/member/favorit.php`, styling kartu mini popup & legenda pin peta, serta `ALUR_DEMO.md`.

### 👤 Anggota 4 (Samuel) — Transaksi Reservasi E-Pass (ACID), E-Ticket, Sistem Ulasan & Penyempurnaan Mobile
- **Backend (`backend/`)**:
  - `PemesananModel.php` (transaksi ACID, status otomatis `aktif`/`kadaluarsa`, pembatalan via `sp_batalkan_pemesanan_member`), `UlasanModel.php`, `PemesananApiController.php`, `UlasanApiController.php`.
- **Frontend Web (`frontend/`)**:
  - `PemesananController.php`, `UlasanController.php`, `pages/member/pemesanan.php`, `pages/member/etiket.php`, `components/bagian_ulasan.php`.
- **Mobile Flutter (`mobile/`)**:
  - Perbaikan pembatalan tiket mobile, pembatasan akun admin agar langsung masuk Panel Admin Mobile, dan perapihan Peta Interaktif Mitra mobile.

### 👤 Anggota 5 (Andreas) — Panel Pengelola (Admin), *Optimistic Locking* (`409`), Pembersihan Fitur & Dokumentasi
- **Backend (`backend/`)**:
  - `BasisAdminApiController.php`, `AdminApiController.php`, `DestinasiAdminApiController.php` (*Optimistic Locking* `versi_data` + `FOR UPDATE`), serta pembersihan rute usang.
- **Frontend & Lintas Platform**:
  - `Controllers/Admin/*` (`DasborController`, `DestinasiAdminController`, `PemesananAdminController`), `Views/pages/admin/*`, `public/css/panel-admin.css`, proteksi *double-submit* form pemesanan, notifikasi SweetAlert2 toast, perapihan `README.md`, serta penghapusan fitur lupa sandi dan integrasi Tour Guide di Web & Mobile.
