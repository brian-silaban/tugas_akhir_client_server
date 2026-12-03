<?php

namespace App\Controllers;

use App\Libraries\LayananApiMitra;
use CodeIgniter\HTTP\ResponseInterface;

/**
 * Controller proxy sisi-server untuk mengambil rekomendasi per kelompok mitra secara paralel.
 * Menjaga X-API-KEY tetap aman di server, mematuhi CSP connect-src 'self', dan memungkinkan
 * JavaScript di halaman detail melakukan fetch paralel menggunakan Promise.allSettled().
 *
 * Anggota 2 (Brian) — Integrasi Multi-API & Peta Hybrid
 */
class MitraRekomendasiController extends BaseController
{
    /** @var list<string> */
    private array $daftarKodeMitraSah = [
        'transportasi',
        'kuliner',
        'penginapan',
        'tur_guide',
    ];

    /**
     * GET /mitra/rekomendasi/{kodeMitra}?kota=...&nama=...&alamat=...&lat=...&lng=...&batas=3
     * Mengembalikan data rekomendasi tervalidasi (koordinat & urutan jarak terdekat) untuk 1 mitra.
     */
    public function rekomendasi(string $kodeMitra): ResponseInterface
    {
        $kodeBersih = strtolower(trim($kodeMitra));
        if (! in_array($kodeBersih, $this->daftarKodeMitraSah, true)) {
            return $this->response
                ->setStatusCode(ResponseInterface::HTTP_NOT_FOUND)
                ->setJSON([
                    'status' => 'gagal',
                    'pesan'  => 'Kategori layanan mitra tidak ditemukan.',
                    'data'   => null,
                ]);
        }

        $kota = trim((string) $this->request->getGet('kota'));
        if ($kota === '') {
            $kota = 'Sumatera Utara';
        }

        $batasMentah = (int) $this->request->getGet('batas');
        $batasItem   = $batasMentah > 0 ? max(1, min(6, $batasMentah)) : 3;

        $konteksDestinasi = [
            'nama'   => trim((string) $this->request->getGet('nama')),
            'alamat' => trim((string) $this->request->getGet('alamat')),
            'kota'   => $kota,
        ];

        // Validasi koordinat masuk agar nilai tidak valid atau (0, 0) tidak merusak perhitungan jarak/peta
        $koordinatValid = $this->validasiKoordinatQuery(
            $this->request->getGet('lat'),
            $this->request->getGet('lng')
        );
        if ($koordinatValid !== null) {
            $konteksDestinasi['koordinat'] = [
                'garis_lintang' => $koordinatValid[0],
                'garis_bujur'   => $koordinatValid[1],
            ];
        }

        $layananMitra = new LayananApiMitra();
        $hasilMitra   = $layananMitra->ambilRekomendasiPerMitra(
            $kodeBersih,
            $kota,
            $batasItem,
            $konteksDestinasi
        );

        return $this->response
            ->setStatusCode(ResponseInterface::HTTP_OK)
            ->setJSON([
                'status'     => 'berhasil',
                'kode_mitra' => $kodeBersih,
                'data'       => $hasilMitra,
            ]);
    }

    /**
     * Memvalidasi parameter koordinat GET agar hanya menerima angka bumi yang sah.
     *
     * @return array{0: float, 1: float}|null
     */
    private function validasiKoordinatQuery(mixed $lintangMentah, mixed $bujurMentah): ?array
    {
        if (! is_numeric($lintangMentah) || ! is_numeric($bujurMentah)) {
            return null;
        }

        $lintang = (float) $lintangMentah;
        $bujur   = (float) $bujurMentah;

        if (! is_finite($lintang) || ! is_finite($bujur)) {
            return null;
        }

        if ($lintang < -90.0 || $lintang > 90.0 || $bujur < -180.0 || $bujur > 180.0) {
            return null;
        }

        if ($lintang === 0.0 || $bujur === 0.0) {
            return null;
        }

        return [$lintang, $bujur];
    }
}
