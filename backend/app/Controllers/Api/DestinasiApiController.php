<?php

namespace App\Controllers\Api;

use App\Models\DestinasiModel;
use App\Models\FasilitasModel;
use App\Models\GaleriDestinasiModel;
use App\Models\UlasanModel;
use CodeIgniter\HTTP\ResponseInterface;
use CodeIgniter\RESTful\ResourceController;

/**
 * REST API Controller untuk katalog dan detail destinasi wisata Sumatera Utara.
 * Melayani Aplikasi Client Frontend (port 8081) serta 4 kelompok mitra.
 *
 * Anggota 1 (joxtian) — Katalog Eksplorasi & Detail Destinasi
 */
class DestinasiApiController extends ResourceController
{
    protected $modelName = 'App\Models\DestinasiModel';
    protected $format    = 'json';

    /**
     * GET /api/v1/destinasi
     * Mengambil daftar destinasi Sumatera Utara dengan filter dan paginasi.
     */
    public function index(): ResponseInterface
    {
        $destinasiModel = new DestinasiModel();

        // Jika daftar_slug dikirim (misalnya dari Hero Beranda), ambil sekaligus dalam satu kueri
        $daftarSlugMentah = trim((string) $this->request->getGet('daftar_slug'));
        if ($daftarSlugMentah !== '') {
            $daftarSlug      = explode(',', $daftarSlugMentah);
            $daftarBaris     = $destinasiModel->ambilBerdasarkanDaftarSlug($daftarSlug);
            $daftarTerformat = array_map(
                fn (array $baris): array => $this->formatItemDestinasi($baris),
                $daftarBaris
            );
            $jumlahData = count($daftarTerformat);

            return $this->respond([
                'status'      => 'berhasil',
                'pesan'       => 'Daftar destinasi pilihan berhasil diambil.',
                'penyedia'    => 'JejakSumut Tourism API',
                'jumlah_data' => $jumlahData,
                'paginasi'    => [
                    'halaman_sekarang'  => 1,
                    'batas_per_halaman' => max(1, $jumlahData),
                    'total_data'        => $jumlahData,
                    'total_halaman'     => 1,
                ],
                'data' => $daftarTerformat,
            ], ResponseInterface::HTTP_OK);
        }

        // Validasi parameter koordinat spasial opsional untuk pencarian radius mitra
        $lintangMentah = $this->request->getGet('latitude') ?? $this->request->getGet('lat');
        $bujurMentah   = $this->request->getGet('longitude') ?? $this->request->getGet('lng');
        $radiusMentah  = $this->request->getGet('radius_km');

        $adaLintang = $lintangMentah !== null && trim((string) $lintangMentah) !== '';
        $adaBujur   = $bujurMentah !== null && trim((string) $bujurMentah) !== '';
        $adaRadius  = $radiusMentah !== null && trim((string) $radiusMentah) !== '';

        if ($adaLintang !== $adaBujur) {
            return $this->respond([
                'status' => 'gagal',
                'pesan'  => 'Parameter latitude dan longitude harus dikirim berpasangan.',
                'data'   => null,
            ], ResponseInterface::HTTP_UNPROCESSABLE_ENTITY);
        }

        $lintangSpasial = null;
        $bujurSpasial   = null;
        $radiusSpasial  = null;

        if ($adaLintang && $adaBujur) {
            if (! is_numeric($lintangMentah) || ! is_numeric($bujurMentah)) {
                return $this->respond([
                    'status' => 'gagal',
                    'pesan'  => 'Parameter latitude dan longitude harus berupa angka desimal.',
                    'data'   => null,
                ], ResponseInterface::HTTP_UNPROCESSABLE_ENTITY);
            }

            $lintangSpasial = (float) $lintangMentah;
            $bujurSpasial   = (float) $bujurMentah;

            if ($lintangSpasial < -90.0 || $lintangSpasial > 90.0 || $bujurSpasial < -180.0 || $bujurSpasial > 180.0) {
                return $this->respond([
                    'status' => 'gagal',
                    'pesan'  => 'Nilai latitude (-90..90) atau longitude (-180..180) di luar jangkauan.',
                    'data'   => null,
                ], ResponseInterface::HTTP_UNPROCESSABLE_ENTITY);
            }
        }

        if ($adaRadius) {
            if (! $adaLintang || ! $adaBujur) {
                return $this->respond([
                    'status' => 'gagal',
                    'pesan'  => 'Parameter radius_km memerlukan latitude dan longitude.',
                    'data'   => null,
                ], ResponseInterface::HTTP_UNPROCESSABLE_ENTITY);
            }

            if (! is_numeric($radiusMentah) || (float) $radiusMentah <= 0 || (float) $radiusMentah > 2000) {
                return $this->respond([
                    'status' => 'gagal',
                    'pesan'  => 'Parameter radius_km harus bernilai antara 0 hingga 2000 km.',
                    'data'   => null,
                ], ResponseInterface::HTTP_UNPROCESSABLE_ENTITY);
            }

            $radiusSpasial = (float) $radiusMentah;
        }

        // Kumpulkan parameter filter dari query string
        $filterPencarian = [
            'kata_kunci'     => trim((string) $this->request->getGet('kata_kunci')),
            'kategori'       => trim((string) $this->request->getGet('kategori')),
            'kode_kabupaten' => trim((string) $this->request->getGet('kode_kabupaten')),
            'kota'           => trim((string) $this->request->getGet('kota')),
            'harga_maksimal' => $this->request->getGet('harga_maksimal'),
            'urutan'         => trim((string) $this->request->getGet('urutan')),
            'latitude'       => $lintangSpasial,
            'longitude'      => $bujurSpasial,
            'radius_km'      => $radiusSpasial,
        ];

        $halaman    = max(1, (int) ($this->request->getGet('halaman') ?? 1));
        $batasInput = $this->request->getGet('batas') ?? $this->request->getGet('limit') ?? 12;
        $batas      = (int) $batasInput;
        if ($batas < 1) {
            $batas = 12;
        }
        if ($batas > 50) {
            $batas = 50;
        }

        $offset      = ($halaman - 1) * $batas;
        $totalData   = $destinasiModel->hitungKatalogTerfilter($filterPencarian);
        $totalHalaman = $totalData > 0 ? (int) ceil($totalData / $batas) : 1;
        $daftarBaris = $destinasiModel->ambilKatalogTerfilter($filterPencarian, $batas, $offset);

        $daftarTerformat = array_map(
            fn (array $baris): array => $this->formatItemDestinasi($baris),
            $daftarBaris
        );

        return $this->respond([
            'status'      => 'berhasil',
            'pesan'       => 'Daftar destinasi wisata berhasil diambil.',
            'penyedia'    => 'JejakSumut Tourism API',
            'jumlah_data' => count($daftarTerformat),
            'paginasi'    => [
                'halaman_sekarang'  => $halaman,
                'batas_per_halaman' => $batas,
                'total_data'        => $totalData,
                'total_halaman'     => $totalHalaman,
            ],
            'data' => $daftarTerformat,
        ], ResponseInterface::HTTP_OK);
    }

    /**
     * GET /api/v1/destinasi/{slug_atau_id}
     * Mengambil detail lengkap 1 destinasi beserta fasilitas, galeri, dan ulasan terbaru.
     */
    public function show($slugAtauId = null): ResponseInterface
    {
        $kunci = trim((string) $slugAtauId);
        if ($kunci === '') {
            return $this->respond([
                'status' => 'gagal',
                'pesan'  => 'Parameter slug atau ID destinasi wajib diisi.',
                'data'   => null,
            ], ResponseInterface::HTTP_BAD_REQUEST);
        }

        $destinasiModel = new DestinasiModel();
        $destinasi      = $destinasiModel->ambilDetailBerdasarkanSlugAtauId($kunci);

        if ($destinasi === null) {
            return $this->respond([
                'status' => 'gagal',
                'pesan'  => 'Destinasi wisata tidak ditemukan.',
                'data'   => null,
            ], ResponseInterface::HTTP_NOT_FOUND);
        }

        $idDestinasi    = (int) $destinasi['id'];
        $fasilitasModel = new FasilitasModel();
        $galeriModel    = new GaleriDestinasiModel();
        $ulasanModel    = new UlasanModel();

        // Hitung parameter paginasi ulasan (default 4 ulasan per tampilan)
        $halamanUlasanInput = $this->request->getGet('halaman_ulasan');
        $batasUlasanInput   = $this->request->getGet('batas_ulasan');

        $halamanUlasan = is_numeric($halamanUlasanInput) ? max(1, (int) $halamanUlasanInput) : 1;
        $batasUlasan   = is_numeric($batasUlasanInput) ? (int) $batasUlasanInput : 4;
        if ($batasUlasan < 1) {
            $batasUlasan = 4;
        }
        if ($batasUlasan > 50) {
            $batasUlasan = 50;
        }

        $totalUlasan        = (int) ($destinasi['jumlah_ulasan'] ?? 0);
        $totalHalamanUlasan = $totalUlasan > 0 ? (int) ceil($totalUlasan / $batasUlasan) : 1;
        $halamanUlasan      = min($halamanUlasan, $totalHalamanUlasan);
        $offsetUlasan       = ($halamanUlasan - 1) * $batasUlasan;

        $fasilitasRelasi = $fasilitasModel->ambilBerdasarkanDestinasi($idDestinasi);
        $galeri          = $galeriModel->ambilBerdasarkanDestinasi($idDestinasi);
        $ulasanTerbaru   = $ulasanModel->ambilDaftarUlasanDestinasi($idDestinasi, $batasUlasan, $offsetUlasan);

        $dataDetail = $this->formatItemDestinasi($destinasi);
        $dataDetail['klasifikasi_status'] = $destinasi['klasifikasi_status'] ?? null;
        $dataDetail['deskripsi']          = $destinasi['deskripsi'];
        $dataDetail['jam_buka']           = $destinasi['jam_buka'] ?? null;
        $dataDetail['jam_tutup']          = $destinasi['jam_tutup'] ?? null;
        $dataDetail['pengelola']          = $destinasi['pengelola'] ?? null;
        $dataDetail['no_telp']            = $destinasi['no_telp'] ?? null;
        $dataDetail['email']              = $destinasi['email'] ?? null;
        $dataDetail['website_sosial']     = $destinasi['website_sosial'] ?? null;
        $dataDetail['sumber_data']        = $destinasi['sumber_data'] ?? null;
        $dataDetail['sumber_url']         = $destinasi['sumber_url'] ?? null;
        $dataDetail['fasilitas_relasi']   = $fasilitasRelasi;
        $dataDetail['galeri']             = $galeri;
        $dataDetail['ulasan_terbaru']     = $ulasanTerbaru;
        $dataDetail['paginasi_ulasan']    = [
            'halaman_sekarang'  => $halamanUlasan,
            'batas_per_halaman' => $batasUlasan,
            'total_data'        => $totalUlasan,
            'total_halaman'     => $totalHalamanUlasan,
        ];

        return $this->respond([
            'status'   => 'berhasil',
            'pesan'    => 'Detail destinasi wisata berhasil diambil.',
            'penyedia' => 'JejakSumut Tourism API',
            'data'     => $dataDetail,
        ], ResponseInterface::HTTP_OK);
    }

    /**
     * Memformat satu baris destinasi menjadi payload JSON konsisten sesuai kontrak PRD.md.
     *
     * @param array<string, mixed> $baris
     * @return array<string, mixed>
     */
    private function formatItemDestinasi(array $baris): array
    {
        $urlFrontend  = rtrim((string) env('JEJAKSUMUT_FRONTEND_URL', 'http://localhost:8081'), '/');
        $garisLintang = (float) $baris['garis_lintang'];
        $garisBujur   = (float) $baris['garis_bujur'];
        $fotoTampil   = (string) ($baris['foto_tampil'] ?? $baris['foto_utama'] ?? '');

        // Siapkan kontak utama dari no_telp atau email agar langsung terbaca oleh kartu popup mitra
        $noTelp      = trim((string) ($baris['no_telp'] ?? ''));
        $emailKontak = trim((string) ($baris['email'] ?? ''));
        $kontakUtama = $noTelp !== '' ? $noTelp : $emailKontak;

        $hasil = [
            'id'                  => (int) $baris['id'],
            'nama'                => $baris['nama'],
            'slug'                => $baris['slug'],
            'kategori'            => $baris['nama_kategori'] ?? '',
            'slug_kategori'       => $baris['slug_kategori'] ?? '',
            'sub_kategori'        => $baris['sub_kategori'] ?? '',
            'klasifikasi_status'  => $baris['klasifikasi_status'] ?? null,
            'kode_kabupaten'      => $baris['kode_kabupaten'] ?? '',
            'nama_kabupaten_kota' => $baris['nama_kabupaten_kota'] ?? $baris['kota'],
            'kota'                => $baris['kota'],
            'provinsi'            => $baris['provinsi'] ?? 'Sumatera Utara',
            'alamat'              => $baris['alamat'] ?? null,
            'latitude'            => $garisLintang,
            'longitude'           => $garisBujur,
            'koordinat'           => [
                'garis_lintang' => $garisLintang,
                'garis_bujur'   => $garisBujur,
            ],
            'harga_tiket'       => (int) ($baris['harga_tiket'] ?? 0),
            'label_harga_tiket' => $baris['label_harga_tiket'] ?? 'Gratis (Rp 0)',
            'keterangan_tiket'  => $baris['keterangan_tiket'] ?? '',
            'jam_operasional'   => $baris['jam_operasional'] ?? 'Informasi jam operasional belum tersedia',
            'deskripsi'         => $baris['deskripsi'] ?? '',
            'kontak'            => $kontakUtama,
            'pengelola'         => $baris['pengelola'] ?? null,
            'daftar_fasilitas'  => $baris['daftar_fasilitas'] ?? [],
            'rata_rating'       => (float) ($baris['rata_rating'] ?? 0),
            'jumlah_ulasan'     => (int) ($baris['jumlah_ulasan'] ?? 0),
            'foto_utama'        => $fotoTampil,
            'foto_url'          => $fotoTampil,
            'url_detail'        => $urlFrontend . '/destinasi/' . $baris['slug'],
        ];

        if (isset($baris['jarak_km']) && is_numeric($baris['jarak_km'])) {
            $hasil['jarak_km'] = round((float) $baris['jarak_km'], 2);
        }

        return $hasil;
    }
}
