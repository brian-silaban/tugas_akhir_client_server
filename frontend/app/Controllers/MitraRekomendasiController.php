<?php

namespace App\Controllers;

use App\Libraries\LayananApiMitra;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;
use Throwable;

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
        $batasItem   = $batasMentah > 0 ? max(1, min(20, $batasMentah)) : 12;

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
     * GET /mitra/rute?lat_asal=...&lng_asal=...&lat_tujuan=...&lng_tujuan=...
     * Proxy rute jalan raya (OSRM) agar pemanggilan tetap melalui domain sendiri sesuai CSP.
     */
    public function rute(): ResponseInterface
    {
        $koordinatAsal = $this->validasiKoordinatQuery(
            $this->request->getGet('lat_asal'),
            $this->request->getGet('lng_asal')
        );
        $koordinatTujuan = $this->validasiKoordinatQuery(
            $this->request->getGet('lat_tujuan'),
            $this->request->getGet('lng_tujuan')
        );

        if ($koordinatAsal === null || $koordinatTujuan === null) {
            return $this->response
                ->setStatusCode(ResponseInterface::HTTP_UNPROCESSABLE_ENTITY)
                ->setJSON([
                    'status' => 'gagal',
                    'pesan'  => 'Koordinat asal dan tujuan wajib valid untuk menghitung jalur rute.',
                    'data'   => null,
                ]);
        }

        [$latAsal, $lngAsal]     = $koordinatAsal;
        [$latTujuan, $lngTujuan] = $koordinatTujuan;

        $kunciCache = 'jejaksumut_rute_osrm_' . md5(
            number_format($latAsal, 4, '.', '') . ','
            . number_format($lngAsal, 4, '.', '') . ';'
            . number_format($latTujuan, 4, '.', '') . ','
            . number_format($lngTujuan, 4, '.', '')
        );

        try {
            $dataCache = cache($kunciCache);
            if (is_array($dataCache) && ! empty($dataCache['koordinat'])) {
                return $this->response
                    ->setStatusCode(ResponseInterface::HTTP_OK)
                    ->setJSON([
                        'status' => 'berhasil',
                        'data'   => $dataCache,
                    ]);
            }
        } catch (Throwable $kesalahan) {
            // Abaikan error pembacaan cache dan lanjutkan mengambil rute dari OSRM
        }

        $urlOsrm = sprintf(
            'https://router.project-osrm.org/route/v1/driving/%.6F,%.6F;%.6F,%.6F?overview=full&geometries=geojson',
            $lngAsal,
            $latAsal,
            $lngTujuan,
            $latTujuan
        );

        $dataRute = null;
        try {
            $klienHttp = Services::curlrequest([], null, null, false);
            $respon    = $klienHttp->request('GET', $urlOsrm, [
                'timeout'     => 4,
                'http_errors' => false,
                'headers'     => [
                    'Accept'     => 'application/json',
                    'User-Agent' => 'JejakSumut/1.0',
                ],
            ]);

            if ($respon->getStatusCode() === 200) {
                $isiJson      = json_decode((string) $respon->getBody(), true);
                $rutePertama  = is_array($isiJson['routes'][0] ?? null) ? $isiJson['routes'][0] : null;
                $titikGeoJson = is_array($rutePertama['geometry']['coordinates'] ?? null)
                    ? $rutePertama['geometry']['coordinates']
                    : [];

                if (($isiJson['code'] ?? '') === 'Ok' && count($titikGeoJson) >= 2) {
                    $daftarKoordinat = [];
                    foreach ($titikGeoJson as $pasanganTitik) {
                        if (is_array($pasanganTitik) && count($pasanganTitik) >= 2) {
                            // OSRM memakai urutan [lng, lat], sedangkan Leaflet memakai [lat, lng]
                            $daftarKoordinat[] = [
                                (float) $pasanganTitik[1],
                                (float) $pasanganTitik[0],
                            ];
                        }
                    }

                    if (count($daftarKoordinat) >= 2) {
                        $jarakKm     = round(((float) ($rutePertama['distance'] ?? 0)) / 1000.0, 2);
                        $durasiMenit = max(1, (int) round(((float) ($rutePertama['duration'] ?? 0)) / 60.0));

                        $dataRute = [
                            'sumber_rute'  => 'jalan_raya',
                            'jarak_km'     => $jarakKm,
                            'durasi_menit' => $durasiMenit,
                            'koordinat'    => $daftarKoordinat,
                        ];

                        try {
                            cache()->save($kunciCache, $dataRute, 600);
                        } catch (Throwable $kesalahan) {
                            // Abaikan bila penyimpanan cache gagal
                        }
                    }
                }
            }
        } catch (Throwable $kesalahan) {
            // Lanjutkan ke fallback garis lurus bila koneksi OSRM gagal atau timeout
        }

        if ($dataRute === null) {
            $dataRute = [
                'sumber_rute'  => 'garis_lurus',
                'jarak_km'     => $this->hitungJarakGarisLurusKm($latAsal, $lngAsal, $latTujuan, $lngTujuan),
                'durasi_menit' => null,
                'koordinat'    => [
                    [$latAsal, $lngAsal],
                    [$latTujuan, $lngTujuan],
                ],
            ];
        }

        return $this->response
            ->setStatusCode(ResponseInterface::HTTP_OK)
            ->setJSON([
                'status' => 'berhasil',
                'data'   => $dataRute,
            ]);
    }

    /**
     * Menghitung jarak garis lurus dua titik koordinat (km) untuk fallback rute non-jalan darat.
     */
    private function hitungJarakGarisLurusKm(float $latAsal, float $lngAsal, float $latTujuan, float $lngTujuan): float
    {
        $radiusBumiKm = 6371.0;
        $selisihLat   = deg2rad($latTujuan - $latAsal);
        $selisihLng   = deg2rad($lngTujuan - $lngAsal);

        $komponen = sin($selisihLat / 2) * sin($selisihLat / 2)
            + cos(deg2rad($latAsal)) * cos(deg2rad($latTujuan))
            * sin($selisihLng / 2) * sin($selisihLng / 2);

        $sudut = 2 * atan2(sqrt($komponen), sqrt(1 - $komponen));

        return round($radiusBumiKm * $sudut, 2);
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
