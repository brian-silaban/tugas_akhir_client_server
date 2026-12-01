# Panduan Integrasi REST API JejakSumut (Untuk 4 Kelompok Mitra)

Dokumen ini menjadi panduan pertukaran data **JSON REST API** antara platform wisata Sumatera Utara **JejakSumut** dengan 4 kelompok mitra di kelas:
1. **Penyedia Tur Guide**
2. **Kuliner / Rumah Makan**
3. **Penginapan**
4. **Transportasi**

---

## 1. Alamat Layanan Aktif (VM Azure)

| Layanan | URL Aktif | Keterangan |
| :--- | :--- | :--- |
| **REST API Backend (JSON)** | `https://api-jejaksumut.vulnera.web.id/api/v1` | Endpoint utama untuk diakses aplikasi client/mitra (`621` objek wisata berkoordinat GPS di Sumatera Utara). |
| **Status Server API** | `https://api-jejaksumut.vulnera.web.id/` | Menampilkan status koneksi database `jejaksumut_db` dan daftar rute. |
| **Aplikasi Web Frontend** | `https://jejaksumut.vulnera.web.id/` | Antarmuka pengguna JejakSumut (tujuan tautan `url_detail`). |

---

## 2. Daftar Endpoint Publik JejakSumut untuk Kelompok Mitra

Seluruh endpoint di bawah ini dapat dipanggil langsung dengan metode **`GET`** tanpa token autentikasi dan sudah mendukung **CORS (`Access-Control-Allow-Origin: *`)** untuk pemanggilan langsung dari browser (`fetch` / Leaflet.js) maupun backend mitra:

| Endpoint | Parameter Query Opsional | Kegunaan |
| :--- | :--- | :--- |
| `GET /api/v1/destinasi` *(alias: `GET /api/v1/wisata`)* | `kota`, `kategori`, `kode_kabupaten`, `harga_maksimal`, `kata_kunci`, `latitude`, `longitude`, `radius_km`, `urutan`, `halaman`, `batas` / `limit` (maks `50`) | Mengambil daftar destinasi wisata Sumut beserta koordinat GPS (`DOUBLE PRECISION NOT NULL`), kontak, foto, dan jarak spasial (`jarak_km`). |
| `GET /api/v1/destinasi/{slug_atau_id}` *(alias: `GET /api/v1/wisata/{slug_atau_id}`)* | — | Mengambil detail lengkap 1 destinasi (fasilitas, galeri, pengelola, kontak, ulasan). |
| `GET /api/v1/kategori` | — | Daftar 6 kategori wisata Sumut beserta jumlah objek wisatanya. |
| `GET /api/v1/kabupaten-kota` | — | Daftar 33 kabupaten/kota Sumatera Utara lengkap dengan `kode_kabupaten` dan jumlah destinasi. |

### Contoh Perintah Uji `curl`
```bash
# 1. Mengambil 5 destinasi wisata di sekitar Samosir
curl "https://api-jejaksumut.vulnera.web.id/api/v1/destinasi?kota=Samosir&batas=5"

# 2. Mengambil destinasi dalam radius 30 km dari koordinat (2.68, 98.85) terurut terdekat
curl "https://api-jejaksumut.vulnera.web.id/api/v1/wisata?latitude=2.68&longitude=98.85&radius_km=30&limit=5"

# 3. Mengambil detail lengkap Danau Toba
curl "https://api-jejaksumut.vulnera.web.id/api/v1/destinasi/danau-toba"

# 4. Mengambil daftar 33 kabupaten/kota di Sumatera Utara
curl "https://api-jejaksumut.vulnera.web.id/api/v1/kabupaten-kota"
```

### Contoh Respons JSON Aktual (`GET /api/v1/destinasi?kota=Samosir&batas=1`)
```json
{
  "status": "berhasil",
  "penyedia": "JejakSumut Tourism API",
  "jumlah_data": 1,
  "paginasi": {
    "halaman_sekarang": 1,
    "batas_per_halaman": 1,
    "total_data": 69,
    "total_halaman": 69
  },
  "data": [
    {
      "id": 667,
      "nama": "Danau Toba",
      "slug": "danau-toba",
      "kategori": "Wisata Alam",
      "slug_kategori": "wisata-alam",
      "sub_kategori": "Danau",
      "kode_kabupaten": "1217",
      "nama_kabupaten_kota": "Kabupaten Samosir",
      "kota": "Kabupaten Samosir",
      "provinsi": "Sumatera Utara",
      "latitude": 2.68,
      "longitude": 98.85,
      "koordinat": {
        "garis_lintang": 2.68,
        "garis_bujur": 98.85
      },
      "harga_tiket": 0,
      "label_harga_tiket": "Gratis (Rp 0)",
      "jam_operasional": "24 Jam (00:00 - 23:59)",
      "deskripsi": "...",
      "kontak": "",
      "rata_rating": 0,
      "jumlah_ulasan": 0,
      "foto_utama": "...",
      "foto_url": "...",
      "url_detail": "https://jejaksumut.vulnera.web.id/destinasi/danau-toba"
    }
  ]
}
```

---

## 3. Format API yang Dikonsumsi JejakSumut dari Kelompok Mitra

Pada halaman Detail Destinasi, aplikasi Frontend JejakSumut (`LayananApiMitra.php`) akan memanggil endpoint masing-masing kelompok mitra dengan parameter:

```text
GET <URL_API_MITRA>?kota=<nama_kota>
```
Contoh panggilan dari JejakSumut:
- `GET http://<host-mitra>/api/tur_guide?kota=Samosir`
- `GET http://<host-mitra>/api/kuliner?kota=Medan`
- `GET http://<host-mitra>/api/penginapan?kota=Karo`
- `GET http://<host-mitra>/api/transportasi?kota=Langkat`

*(Catatan: JejakSumut otomatis memangkas kata `"Kabupaten "` atau `"Kota "` sebelum mengirim query `?kota=` sehingga `"Kabupaten Samosir"` dikirim sebagai `kota=Samosir`).*

### Format Respons JSON Ideal dari Mitra
```json
{
  "status": "berhasil",
  "data": [
    {
      "nama": "Pemandu Kaldera Samosir & Bukit Holbung",
      "kategori": "Tur Alam & Budaya Batak",
      "kota": "Samosir",
      "alamat": "Jl. Lingkar Tuk-tuk Siadong, Simanindo",
      "latitude": 2.6710,
      "longitude": 98.8590,
      "harga": 275000,
      "satuan_harga": "/ paket",
      "rating": 4.9,
      "jumlah_ulasan": 148,
      "kontak": "0812-6500-4120",
      "deskripsi": "Pendampingan rute Bukit Holbung hingga Desa Adat Tomok.",
      "foto_url": "https://contoh.id/gambar.jpg",
      "url_detail": "http://localhost:8085/paket/1"
    }
  ]
}
```
*(Catatan kontrak untuk **Peta Hybrid** & **Validasi Koordinat**:
- Sertakan field `nama`, `kategori`, `deskripsi`, `latitude`, `longitude`, `kontak`, dan `foto_url` (atau `foto`).
- Untuk **Tour Guide** & **Transportasi**, isi `latitude` & `longitude` dengan koordinat **Titik Kumpul / Basecamp / Terminal / Stasiun**.
- Batas waktu permintaan ke API mitra diset `5–6 detik` secara paralel melalui proxy CI4 `Promise.allSettled()`. Adapter kami tetap mendukung variasi key pembungkus seperti `items`, `results`, `hasil`, atau array langsung, serta variasi nama kolom seperti `tarif`/`harga_mulai` atau `nama_paket`/`nama_hotel`.)*

---

## 4. Cara Pakai Koleksi Postman

1. Buka aplikasi **Postman**.
2. Klik **Import**, lalu pilih 3 file berikut dari folder [`postman/`](.):
   - `JejakSumut_API.postman_collection.json`
   - `JejakSumut_VM_Azure.postman_environment.json` *(untuk mengetes langsung server VM Azure)*
   - `JejakSumut_Lokal.postman_environment.json` *(untuk mengetes server di laptop lokal)*
3. Di pojok kanan atas Postman, pilih Environment **`JejakSumut — VM Azure (Online)`** atau **`JejakSumut — Lokal Development`**.
4. Jalankan folder **`01`** dan **`02`** untuk menguji endpoint publik, serta folder **`03`** dan **`04`** untuk menguji transaksi pemesanan tiket dan ulasan.
