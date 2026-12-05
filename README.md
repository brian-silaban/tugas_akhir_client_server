# JejakSumut — Platform Direktori, Pemesanan Tiket & Ekosistem Wisata Sumatera Utara

Proyek Akhir Mata Kuliah **Manajemen Database Client Server (`PLMKB502`)**  
Program Studi D-4 Teknologi Rekayasa Perangkat Lunak — Politeknik Negeri Medan  
Dosen Penguji: **Donny Sanjaya, M.Kom.**

---

## 1. Gambaran Umum & Pembagian Modul Kelompok

**JejakSumut** adalah sistem berbasis arsitektur **Client-Server terpisah** untuk eksplorasi destinasi wisata di Provinsi Sumatera Utara (`336` objek wisata pada dataset seed awal di `33` kabupaten/kota dan berkembang dinamis pada database server), reservasi E-Pass elektronik, ulasan wisatawan, pengelolaan destinasi oleh administrator, serta integrasi lintas-layanan melalui REST API dengan **3 kelompok mitra** (Transportasi, Kuliner, dan Penginapan).

| Modul | Fokus Utama | Direktori / Komponen Kunci |
| :--- | :--- | :--- |
| **Anggota 1 (Joxtians)** | Beranda, Katalog, Detail Destinasi, Peta Radius & Pembuat Utama Aplikasi Mobile Flutter | `DestinasiApiController`, `KategoriApiController`, `JejakSumutSeeder`, `Home`, `DestinasiController`, `mobile/` & APK rilis |
| **Anggota 2 (Brian)** | Arsitektur Client-Server, Integrasi 3 API Mitra, Keamanan/Performa, Postman & Deployment VM Azure | `LayananApiBackend`, `LayananApiMitra`, `MitraTransportController`, `rekomendasi_mitra.php`, `HeaderKeamananFilter`, `setup_hak_akses_k2.sql`, `postman/`, HTTPS `vulnera.web.id` |
| **Anggota 3 (Hafiz)** | Autentikasi Token HMAC, RBAC (`401`/`403`), Rate Limiting, Sesi, Favorit & QA/Demo | `AutentikasiApiController`, `FavoritApiController`, `AutentikasiTokenFilter`, `PeranAdminFilter`, `AutentikasiController`, `FavoritController`, validasi koordinat/WIB, `ALUR_DEMO.md` |
| **Anggota 4 (Samuel)** | Transaksi Reservasi E-Pass (ACID), Status Otomatis, E-Ticket, Ulasan & Penyempurnaan Tiket/Admin Mobile | `PemesananApiController`, `UlasanApiController`, `PemesananModel`, `UlasanModel`, `PemesananController`, `etiket.php`, pembatalan tiket & pembatasan Panel Admin di `mobile/` |
| **Anggota 5 (Andreas)** | Panel Pengelola / Admin, *Optimistic Locking* (`409`), Pembersihan Fitur & Dokumentasi Arsitektur | `AdminApiController`, `DestinasiAdminApiController`, `Controllers/Admin/*`, `Views/pages/admin/*`, `panel-admin.css`, `README.md`, penghapusan lupa sandi & Tour Guide |

---

## 2. Arsitektur Sistem Client-Server

Sistem dipisahkan secara tegas menjadi **1 Web API Server (`backend/`)**, **2 Aplikasi Client lintas platform** (**Web CI4 `frontend/`** dan **Mobile Flutter `mobile/`** — masing-masing mendukung mode Wisatawan dan Panel Pengelola/Admin), serta **1 Database Server PostgreSQL** terpisah di Cloud VM Azure (`<IP_VM_AZURE>`). Seluruh aplikasi client dilarang mengakses PostgreSQL secara langsung dan wajib berkomunikasi melalui protokol HTTP/JSON.

```mermaid
flowchart LR
    C1["Aplikasi Client 1\nWeb Client Wisatawan & Admin\n(CI4 Frontend · Port 8081 / 8086)"]
    C2["Aplikasi Client 2\nMobile Android Wisatawan & Admin\n(Flutter · mobile/)"]
    API["Web API Server\nJejakSumut REST API v1\n(CI4 Backend · Port 8080)"]
    DB[("Database Server\nPostgreSQL jejaksumut_db\n(Cloud VM Azure · Port 5432)")]
    MITRA["3 REST API Kelompok Mitra\n(Transportasi, Kuliner,\nPenginapan)"]

    C1 -- "HTTP/JSON + Bearer Token" --> API
    C2 -- "HTTP/JSON + Bearer Token" --> API
    C1 -- "HTTP GET + X-API-KEY (Timeout & Fallback)" --> MITRA
    C2 -- "HTTP GET via Proxy Mitra" --> C1
    MITRA -- "GET /api/v1/destinasi" --> API
    API -- "Role Publik & Admin (Least Privilege)" --> DB
```

---

## 3. Perancangan Database PostgreSQL, Normalisasi 3NF & Objek Database (`K1` & `K2`)

Skema database berada pada [`backend/app/Database/schema_postgresql.sql`](backend/app/Database/schema_postgresql.sql) dan dikelola bertahap melalui [`backend/app/Database/Migrations/`](backend/app/Database/Migrations/).

### A. Pemenuhan Bentuk Normal Ketiga (3NF) & Atribut Terkontrol
Seluruh tabel master dan transaksi (`kabupaten_kota`, `pengguna`, `kategori`, `destinasi`, `fasilitas`, `destinasi_fasilitas`, `galeri_destinasi`, `pemesanan`, `ulasan`, `favorit`) memenuhi **3NF** karena setiap atribut bukan kunci bergantung penuh pada Primary Key tanpa ketergantungan transitif.

Beberapa kolom turunan pada tabel `destinasi` dipertahankan secara terkontrol (*intentional denormalization*) demi efisiensi kueri katalog dan keutuhan riwayat:
- `rata_rating` dan `jumlah_ulasan` disinkronkan otomatis di tingkat DBMS oleh trigger `trg_sinkronkan_rating_destinasi` setiap kali baris pada tabel `ulasan` bertambah, berubah, atau dihapus.
- `kota` dan `label_harga_tiket` diselaraskan oleh backend saat penyimpanan data berdasarkan referensi `kabupaten_kota` dan `harga_tiket`.
- `total_harga` pada tabel `pemesanan` disimpan sebagai *snapshot* nilai transaksi saat pembelian agar perubahan harga tiket destinasi di kemudian hari tidak mengubah histori transaksi lama.

### B. Ringkasan Tabel, Indeks, Constraint & Objek Database
- **10 Tabel Utama**: `kabupaten_kota`, `pengguna`, `kategori`, `destinasi`, `fasilitas`, `destinasi_fasilitas`, `galeri_destinasi`, `pemesanan`, `ulasan`, `favorit`.
- **Constraint Integritas**: `PRIMARY KEY`, `FOREIGN KEY` (`ON DELETE RESTRICT` pada `pemesanan.id_destinasi` untuk melindungi riwayat transaksi, `ON DELETE CASCADE` pada relasi galeri/fasilitas/ulasan/favorit), `UNIQUE` (`email`, `slug`, `kode_pemesanan`, pasangan `(id_pengguna, id_destinasi)`), dan `CHECK` (`peran`, `harga_tiket >= 0`, `jumlah_pengunjung >= 1`, `total_harga >= 0`, `status`, `rating BETWEEN 1 AND 5`).
- **Indeks Kueri Utama**: `destinasi_id_kategori`, `destinasi_kode_kabupaten`, `destinasi_kota`, `destinasi_harga_tiket`, `destinasi_koordinat`, `destinasi_rating_ulasan`, `pengguna_email_lower` (`LOWER(email)`), `pemesanan_id_pengguna`, `pemesanan_id_destinasi`, `pemesanan_status_dibuat_pada`, `pemesanan_pengguna_kuota_harian`, `ulasan_id_pengguna`, `ulasan_id_destinasi`.
- **2 SQL Views**:
  - `v_wisata_lengkap`: gabungan informasi lengkap `destinasi`, `kabupaten_kota`, dan `kategori`.
  - `v_ringkasan_pemesanan`: ringkasan reservasi lengkap bersama nama pemesan, lokasi, dan `fn_status_reservasi(tanggal_kunjungan)` tanpa mengekspos `kata_sandi`.
- **3 Stored Functions & 1 Stored Procedure**:
  - `fn_status_reservasi(DATE)`: sumber kebenaran status reservasi otomatis berbasis zona waktu WIB (`'aktif'` atau `'kadaluarsa'`).
  - `fn_kunci_destinasi_pemesanan(INTEGER)`: mengunci baris harga destinasi (`FOR SHARE`) saat transaksi tiket berlangsung dengan hak akses minimum (`SECURITY DEFINER`).
  - `fn_buat_kode_pemesanan(DATE)`: menghasilkan kode reservasi acak anti-IDOR unik (`JSM-XXXXX-XXXX`) memakai `gen_random_uuid()`.
  - `sp_batalkan_pemesanan_member(INTEGER, INTEGER)`: membatalkan reservasi aktif milik member dengan penguncian baris `FOR UPDATE` dan validasi kepemilikan serta masa berlaku.
- **2 Trigger Functions (+ Triggers) & Transaksi ACID**:
  - `trg_sinkronkan_rating_destinasi` (`fn_sinkronkan_rating_destinasi()`, `AFTER INSERT OR UPDATE OR DELETE ON ulasan`) dan `trg_*_diperbarui_pada` (`fn_perbarui_waktu_ubah()`, `BEFORE UPDATE`).
  - Transaksi ACID (`transBegin`, `transCommit`, `transRollback`) + `pg_advisory_xact_lock` diterapkan pada pembuatan reservasi (kuota harian maks. 3 tiket aktif), pembatalan reservasi, penyimpanan ulasan, serta penyuntingan & penghapusan destinasi admin.
- **3 Role PostgreSQL *Least Privilege*** ([`setup_hak_akses_k2.sql`](backend/app/Database/setup_hak_akses_k2.sql)):
  - `jejaksumut_app_publik`: baca katalog/view, tulis transaksi `pengguna`, `pemesanan` (`SELECT`/`INSERT`, pembatalan via `sp_batalkan_pemesanan_member`), `ulasan`, dan `favorit`.
  - `jejaksumut_app_admin`: CRUD master wisata (`kategori`, `destinasi`, `fasilitas`, `galeri_destinasi`), hanya baca (`SELECT`) pada `pemesanan` & `v_ringkasan_pemesanan`, serta `SELECT`/`DELETE` moderasi `ulasan`, tanpa hak DDL.
  - `jejaksumut_mitra_readonly`: hanya `SELECT` pada katalog wisata publik.

### C. Entity Relationship Diagram (ERD)

```mermaid
erDiagram
    KABUPATEN_KOTA ||--o{ DESTINASI : "lokasi"
    KATEGORI ||--o{ DESTINASI : "kategori"
    DESTINASI ||--o{ DESTINASI_FASILITAS : "memiliki"
    FASILITAS ||--o{ DESTINASI_FASILITAS : "terpasang pada"
    DESTINASI ||--o{ GALERI_DESTINASI : "galeri"
    PENGGUNA ||--o{ PEMESANAN : "memesan"
    DESTINASI ||--o{ PEMESANAN : "dipesan (RESTRICT)"
    PENGGUNA ||--o{ ULASAN : "menulis"
    DESTINASI ||--o{ ULASAN : "diulas"
    PENGGUNA ||--o{ FAVORIT : "menyimpan"
    DESTINASI ||--o{ FAVORIT : "difavoritkan"

    KABUPATEN_KOTA {
        varchar kode_kabupaten PK
        varchar nama_kabupaten_kota UK
        varchar jenis_daerah
        varchar ibu_kota
    }
    PENGGUNA {
        serial id PK
        varchar nama
        varchar email UK
        varchar kata_sandi
        varchar peran "admin | member"
    }
    KATEGORI {
        serial id PK
        varchar nama
        varchar slug UK
        text deskripsi
    }
    DESTINASI {
        serial id PK
        int id_kategori FK
        varchar kode_kabupaten FK
        varchar nama
        varchar slug UK
        varchar kota
        double garis_lintang
        double garis_bujur
        int harga_tiket
        numeric rata_rating
        int jumlah_ulasan
    }
    FASILITAS {
        serial id PK
        varchar nama UK
        varchar slug UK
    }
    DESTINASI_FASILITAS {
        int id_destinasi PK,FK
        int id_fasilitas PK,FK
    }
    GALERI_DESTINASI {
        serial id PK
        int id_destinasi FK
        text url_foto
        varchar keterangan
    }
    PEMESANAN {
        serial id PK
        varchar kode_pemesanan UK
        int id_pengguna FK
        int id_destinasi FK
        date tanggal_kunjungan
        int jumlah_pengunjung
        int total_harga
        varchar status "aktif | kadaluarsa"
    }
    ULASAN {
        serial id PK
        int id_pengguna FK
        int id_destinasi FK
        smallint rating "1-5"
        text komentar
    }
    FAVORIT {
        serial id PK
        int id_pengguna FK
        int id_destinasi FK
    }
```

---

## 4. Spesifikasi REST API v1 & Keamanan (`K3`, `K4`, `K5`)

Seluruh endpoint mengembalikan payload JSON dengan struktur seragam: `status` (`"berhasil"` / `"gagal"`), `pesan`, dan `data`, dengan kode status HTTP yang sesuai (`200`, `201`, `400`, `401`, `403`, `404`, `409`, `422`, `429`).

| Kelompok Endpoint | Metode & Rute | Otorisasi | Kegunaan Utama |
| :--- | :--- | :--- | :--- |
| **Kesehatan Layanan** | `GET /` | Publik | Status koneksi PostgreSQL & ringkasan jumlah data |
| **Katalog Publik** | `GET /api/v1/destinasi` *(alias `/wisata`)* | Publik | Daftar destinasi dengan filter, radius spasial, paginasi, atau `?daftar_slug=` |
| | `GET /api/v1/destinasi/{slug_atau_id}` *(alias `/wisata/{...}`)* | Publik | Detail lengkap 1 destinasi, fasilitas, galeri & ulasan berpaginasi |
| | `GET /api/v1/kategori`, `GET /api/v1/kabupaten-kota` | Publik | Daftar kategori dan 33 kabupaten/kota Sumatera Utara |
| | `GET /api/v1/ulasan?id_destinasi={id}` | Publik | Daftar ulasan & rating rata-rata destinasi |
| **Autentikasi** | `POST /api/v1/auth/masuk`, `POST /api/v1/auth/daftar` | Publik (Rate-limited) | Login (token HMAC 24 jam) & registrasi member baru *(alias `/autentikasi/*`)* |
| | `POST /api/v1/auth/ganti-sandi` | Token / Rate-limited | Pembaruan kata sandi (otomatis menghanguskan token lama & menerbitkan `token_baru`) |
| **Member Terproteksi** | `GET /api/v1/favorit`, `GET /api/v1/favorit/{id}`, `POST /api/v1/favorit/ubah` | Bearer Token | Daftar, cek status, dan toggle favorit milik akun sendiri (`id_pengguna`) |
| | `GET /api/v1/pemesanan`, `GET /api/v1/pemesanan/{kode_atau_id}` | Bearer Token | Riwayat & detail E-Ticket milik akun sendiri (`aktif` / `kadaluarsa`) |
| | `POST /api/v1/pemesanan`, `PATCH /api/v1/pemesanan/{kode_atau_id}/batal` | Bearer Token | Reservasi E-Pass (ACID, batas 3/hari → `429`) & pembatalan via `sp_batalkan_pemesanan_member` |
| | `POST /api/v1/ulasan` | Bearer Token | Kirim ulasan & rating bintang (1–5) per akun |
| **Panel Pengelola** | `GET /api/v1/admin/statistik`, `GET /api/v1/admin/pemesanan`, `GET /api/v1/admin/ulasan` | Bearer Admin (`peranAdmin`) | Statistik ringkasan (read-only tanpa nominal uang), daftar reservasi, & moderasi ulasan |
| | `GET /api/v1/admin/destinasi/{id}` | Bearer Admin | Data edit destinasi + hash `versi_data` (SHA-256) |
| | `POST /api/v1/destinasi`, `PUT /api/v1/destinasi/{id}`, `DELETE /api/v1/destinasi/{id}` | Bearer Admin | CRUD destinasi dengan optimistic locking (`409` bila konflik versi/relasi `RESTRICT`) |
| | `DELETE /api/v1/ulasan/{id}` | Bearer Admin | Moderasi hapus ulasan spam (otomatis memicu trigger sinkronisasi rating) |

**Kontrol Keamanan Utama:**
- Token Bearer ditandatangani dengan **HMAC-SHA256** (berlaku 24 jam) dan terikat pada sidik hash kata sandi pengguna sehingga otomatis hangus apabila kata sandi diganti.
- Filter **`AutentikasiTokenFilter`** (`401`) dan **`PeranAdminFilter`** (`403`) memvalidasi ulang keberadaan akun, sidik kata sandi, dan peran admin langsung ke PostgreSQL pada tiap permintaan.
- Seluruh kueri menggunakan Query Builder / *parameterized binding* (`?`) untuk mencegah SQL Injection, form web dilindungi **CSRF token** (termasuk proses keluar akun via `POST`), output View dibungkus `esc()`, serta respons API & Web dilengkapi `HeaderKeamananFilter` (`HSTS`, `CSP`, `X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`, dan penghapusan `X-Powered-By`).
- Pembatasan laju permintaan (*Rate Limiting*) aktif pada autentikasi (`masuk`, `daftar`, `ganti-sandi`) dan seluruh endpoint terproteksi (`60 req/menit`).

---

## 5. Panduan Instalasi & Menjalankan Dua Aplikasi Client (`K6`)

### Prasyarat
- PHP 8.2+ dengan ekstensi `pgsql`, `curl`, `intl`, `mbstring`, `json`
- Composer
- PostgreSQL 14+ (tersambung ke Cloud VM Azure atau instance lokal terpisah)
- Flutter SDK (`3.x` / Dart `3.13+`) untuk menjalankan atau mengompilasi aplikasi Client 2 (`mobile/`)

### Langkah Setup Awal
1. Pasang dependensi Composer pada masing-masing aplikasi:
   ```bash
   cd backend && composer install
   cd ../frontend && composer install
   ```
2. Salin template konfigurasi lingkungan:
   ```bash
   cp backend/env backend/.env
   cp frontend/env frontend/.env
   ```
3. Konfigurasikan `backend/.env`:
   - Isi koneksi PostgreSQL (`database.default.hostname`, `database`, `username`, `password`, `DBDriver = Postgre`, `port = 5432`).
   - Isi `JEJAKSUMUT_KUNCI_TOKEN` dengan kunci acak minimal 32 karakter (misal hasil `openssl rand -hex 32`).
   - Opsional untuk produksi: atur `CI_ENVIRONMENT = production`, `JEJAKSUMUT_DB_ENCRYPT = true`, serta `JEJAKSUMUT_DB_ADMIN_USER` & `JEJAKSUMUT_DB_ADMIN_PASSWORD` sesuai role pada [`setup_hak_akses_k2.sql`](backend/app/Database/setup_hak_akses_k2.sql).
4. Jalankan migrasi & seeder pada database baru (lewati langkah seeder apabila memakai database bersama yang sudah terisi):
   ```bash
   cd backend
   php spark migrate
   # Hanya untuk inisialisasi database baru:
   JEJAKSUMUT_KATA_SANDI_ADMIN_AWAL="GantiSandiAdminYangKuat16" php spark db:seed MainSeeder
   ```
   Untuk menerapkan hak akses *least privilege* pada PostgreSQL:
   ```bash
   psql -U postgres -d jejaksumut_db -f backend/app/Database/setup_hak_akses_k2.sql
   ```

### Menjalankan Server API dan Dua Aplikasi Client Secara Bersamaan
Buka 3 terminal terpisah dari direktori proyek:

1. **Web API Server (`backend/`) — Port `8080`**:
   ```bash
   cd backend
   env CI_ENVIRONMENT=production app_baseURL=http://localhost:8080/ \
     JEJAKSUMUT_FRONTEND_URL=http://localhost:8081 \
     php spark serve --port 8080
   ```
2. **Aplikasi Client 1: Web Wisatawan (`frontend/`) — Port `8081`**:
   ```bash
   cd frontend
   env CI_ENVIRONMENT=production app_baseURL=http://localhost:8081/ \
     JEJAKSUMUT_MODE_CLIENT=wisatawan \
     JEJAKSUMUT_BACKEND_API_URL=http://localhost:8080/api/v1 \
     JEJAKSUMUT_PANEL_ADMIN_URL=http://localhost:8086/admin \
     php spark serve --port 8081
   ```
3. **Aplikasi Client 2: Mobile Flutter Android (`mobile/`)**:
   ```bash
   cd mobile
   flutter pub get
   flutter run
   ```
   - APK rilis siap pasang tersedia di [`mobile/rilis/jejaksumut.apk`](mobile/rilis/jejaksumut.apk).
   - Untuk mengarahkan aplikasi Mobile ke server lokal atau Cloud VM Azure saat demo, buka tab **Akun → Pengaturan Server API & Mitra** lalu masukkan URL Backend (`https://api-jejaksumut.vulnera.web.id/api/v1` atau `http://<IP-laptop>:8080/api/v1`) dan URL Proxy Mitra (`https://jejaksumut.vulnera.web.id` atau `http://<IP-laptop>:8081`).
4. **Opsional — Menjalankan Panel Pengelola Web sebagai proses terpisah (`frontend/` — Port `8086`)**:
   ```bash
   cd frontend
   env CI_ENVIRONMENT=production app_baseURL=http://localhost:8086/ \
     JEJAKSUMUT_MODE_CLIENT=admin \
     JEJAKSUMUT_BACKEND_API_URL=http://localhost:8080/api/v1 \
     session_cookieName=jejaksumut_admin \
     security_cookieName=jejaksumut_admin_csrf \
     php spark serve --port 8086
   ```

---

## 6. Panduan Pengujian & Demo Teknis (`K7` & `K9`)

### A. Demo Konkurensi & Konsistensi Data Lintas Client (`K7`)
1. **Sinkronisasi Lintas Aplikasi (Web ↔ Mobile)**:
   - Buat reservasi tiket atau ulasan di Client 1 (**Web** `http://localhost:8081`), lalu buka menu **Tiket Saya** / **Detail Destinasi** atau **Mode Panel Admin → Data Reservasi** di Client 2 (**Mobile Flutter**) — data langsung tampil sinkron dari satu PostgreSQL Server melalui REST API yang sama.
   - Tambah atau ubah harga destinasi dari Client 2 (**Mobile Admin**) → langsung tampil di katalog Client 1 (**Web**), atau hapus destinasi berelasi → ditolak `409 Conflict` (`ON DELETE RESTRICT`).
2. **Perlindungan Konflik Edit (*Optimistic Locking* + `FOR UPDATE`)**:
   - Buka form edit destinasi yang sama (`GET /api/v1/admin/destinasi/{id}`) pada dua client Admin terpisah (misal **Web Admin** dan **Mobile Admin**). Keduanya menerima `versi_data` SHA-256 yang sama.
   - Simpan perubahan pada client pertama (`200 OK`, `versi_data` diperbarui).
   - Simpan perubahan pada client kedua dengan `versi_data` lama: backend mengunci baris dengan `SELECT ... FOR UPDATE`, mendeteksi ketidakcocokan `versi_data`, lalu menolak dengan `409 Conflict` (`data.konflik = "versi_data"`). Panel Admin menampilkan pesan konflik sambil mempertahankan isian untuk disalin dan menyediakan tombol **Muat data terbaru**.

### B. Pengujian Otomatis (PHPUnit, Flutter Test) & Koleksi Postman
- **Unit Test Dasar (Backend, Frontend Web, dan Mobile Flutter)**:
  ```bash
  cd backend && php vendor/bin/phpunit --no-coverage tests/unit/HealthTest.php
  cd frontend && php vendor/bin/phpunit --no-coverage tests/unit/HealthTest.php
  cd mobile && flutter test
  ```
- **Uji Integrasi Konkurensi (`KonflikDestinasiTest.php`)** pada database pengujian terpisah:
  ```bash
  cd backend
  JEJAKSUMUT_UJI_API_URL=http://localhost:8080/api/v1 \
  JEJAKSUMUT_UJI_TOKEN_ADMIN="<token_admin_uji>" \
  php vendor/bin/phpunit --no-coverage tests/integration/KonflikDestinasiTest.php
  ```
- **Koleksi Postman**: Impor [`postman/JejakSumut_API.postman_collection.json`](postman/JejakSumut_API.postman_collection.json) beserta environment [`JejakSumut_Lokal.postman_environment.json`](postman/JejakSumut_Lokal.postman_environment.json) atau [`JejakSumut_VM_Azure.postman_environment.json`](postman/JejakSumut_VM_Azure.postman_environment.json). Folder `01` hingga `06` sudah mencakup seluruh skenario **Checklist Demo Teknis** (`401`, `403`, `409` konflik versi & relasi `RESTRICT`, `422`, dan uji SQL Injection). Informasi konsumsi API bagi 3 kelompok mitra tersedia di [`postman/PANDUAN_API_MITRA.md`](postman/PANDUAN_API_MITRA.md).
