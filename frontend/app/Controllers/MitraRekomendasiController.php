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
     * GET /mitra/rute?lat_asal=...&lng_asal=...&lat_tujuan=...&lng_tujuan=...&moda=mobil|motor|jalan_kaki
     * Proxy rute jalan raya (OSRM) dengan dukungan pilihan moda, rute alternatif,
     * serta pesan peringatan eksplisit bila rute darat tidak tersedia atau layanan sibuk.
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

        $modaMentah = strtolower(trim((string) $this->request->getGet('moda')));
        $modaAktif  = in_array($modaMentah, ['mobil', 'motor', 'jalan_kaki'], true) ? $modaMentah : 'mobil';

        $profilOsrm = match ($modaAktif) {
            'jalan_kaki' => 'foot',
            default      => 'driving',
        };

        [$latAsal, $lngAsal]     = $koordinatAsal;
        [$latTujuan, $lngTujuan] = $koordinatTujuan;

        $kunciCache = 'jejaksumut_rute_osrm_v2_' . md5(
            $modaAktif . '|'
            . number_format($latAsal, 4, '.', '') . ','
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
            'https://router.project-osrm.org/route/v1/%s/%.6F,%.6F;%.6F,%.6F?overview=full&geometries=geojson&alternatives=true&steps=false',
            $profilOsrm,
            $lngAsal,
            $latAsal,
            $lngTujuan,
            $latTujuan
        );

        $dataRute        = null;
        $sumberGagal     = 'gagal_layanan';
        $pesanPeringatan = 'Server rute sedang tidak merespons. Menampilkan estimasi garis lurus sementara.';

        try {
            $klienHttp = Services::curlrequest([], null, null, false);
            $respon    = $klienHttp->request('GET', $urlOsrm, [
                'timeout'         => 5,
                'connect_timeout' => 4,
                'http_errors'     => false,
                'headers'         => [
                    'Accept'     => 'application/json',
                    'User-Agent' => 'JejakSumut/1.0 (Client-Server Routing Proxy)',
                ],
            ]);

            $statusHttp = $respon->getStatusCode();
            $isiJson    = json_decode((string) $respon->getBody(), true);
            $kodeOsrm   = is_array($isiJson) ? (string) ($isiJson['code'] ?? '') : '';

            if ($statusHttp === 200 && is_array($isiJson) && $kodeOsrm === 'Ok') {
                $daftarRuteMentah = is_array($isiJson['routes'] ?? null) ? array_slice($isiJson['routes'], 0, 3) : [];
                $daftarRuteBersih = [];

                foreach ($daftarRuteMentah as $indeksRute => $ruteMentah) {
                    if (! is_array($ruteMentah)) {
                        continue;
                    }
                    $titikGeoJson = is_array($ruteMentah['geometry']['coordinates'] ?? null)
                        ? $ruteMentah['geometry']['coordinates']
                        : [];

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

                    if (count($daftarKoordinat) < 2) {
                        continue;
                    }

                    $jarakKm     = round(((float) ($ruteMentah['distance'] ?? 0)) / 1000.0, 2);
                    $durasiMenit = $this->hitungDurasiMenitModa(
                        $modaAktif,
                        $jarakKm,
                        (float) ($ruteMentah['duration'] ?? 0)
                    );

                    $daftarRuteBersih[] = [
                        'indeks'       => count($daftarRuteBersih),
                        'label'        => count($daftarRuteBersih) === 0 ? 'Rute Utama' : 'Alternatif ' . count($daftarRuteBersih),
                        'jarak_km'     => $jarakKm,
                        'durasi_menit' => $durasiMenit,
                        'koordinat'    => $daftarKoordinat,
                    ];
                }

                if ($daftarRuteBersih !== []) {
                    $ruteUtama = $daftarRuteBersih[0];
                    $dataRute  = [
                        'moda'             => $modaAktif,
                        'sumber_rute'      => 'jalan_raya',
                        'pesan_peringatan' => null,
                        'jarak_km'         => $ruteUtama['jarak_km'],
                        'durasi_menit'     => $ruteUtama['durasi_menit'],
                        'koordinat'        => $ruteUtama['koordinat'],
                        'daftar_rute'      => $daftarRuteBersih,
                    ];

                    try {
                        cache()->save($kunciCache, $dataRute, 600);
                    } catch (Throwable $kesalahan) {
                        // Abaikan bila penyimpanan cache gagal
                    }
                }
            } elseif ($statusHttp === 429) {
                $sumberGagal     = 'kuota_habis';
                $pesanPeringatan = 'Batas permintaan layanan rute sementara tercapai. Menampilkan estimasi garis lurus; gunakan Google Maps untuk navigasi.';
            } elseif ($statusHttp === 400 || in_array($kodeOsrm, ['NoRoute', 'NoSegment'], true)) {
                $sumberGagal     = 'tidak_tersedia';
                $pesanPeringatan = 'Jalur darat langsung tidak ditemukan (kemungkinan dipisahkan perairan atau di luar jangkauan jalan). Menampilkan estimasi garis lurus.';
            }
        } catch (Throwable $kesalahan) {
            // Pertahankan $sumberGagal = 'gagal_layanan'
        }

        if ($dataRute === null) {
            $jarakLurusKm  = $this->hitungJarakGarisLurusKm($latAsal, $lngAsal, $latTujuan, $lngTujuan);
            $durasiLurus   = $this->hitungDurasiMenitModa($modaAktif, $jarakLurusKm, 0.0);
            $garisLurus    = [
                [$latAsal, $lngAsal],
                [$latTujuan, $lngTujuan],
            ];

            $dataRute = [
                'moda'             => $modaAktif,
                'sumber_rute'      => $sumberGagal,
                'pesan_peringatan' => $pesanPeringatan,
                'jarak_km'         => $jarakLurusKm,
                'durasi_menit'     => $durasiLurus,
                'koordinat'        => $garisLurus,
                'daftar_rute'      => [
                    [
                        'indeks'       => 0,
                        'label'        => 'Estimasi Garis Lurus',
                        'jarak_km'     => $jarakLurusKm,
                        'durasi_menit' => $durasiLurus,
                        'koordinat'    => $garisLurus,
                    ],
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
     * GET /mitra/cari-alamat?q=...
     * Proxy pencarian alamat/lokasi di Sumatera Utara (Nominatim OpenStreetMap) agar mematuhi CSP connect-src 'self'.
     */
    public function cariAlamat(): ResponseInterface
    {
        $kataKunci = trim((string) $this->request->getGet('q'));
        $panjang   = mb_strlen($kataKunci);

        if ($panjang < 2 || $panjang > 120) {
            return $this->response
                ->setStatusCode(ResponseInterface::HTTP_UNPROCESSABLE_ENTITY)
                ->setJSON([
                    'status' => 'gagal',
                    'pesan'  => 'Kata kunci pencarian alamat minimal 2 karakter dan maksimal 120 karakter.',
                    'data'   => [],
                ]);
        }

        $kunciCache = 'jejaksumut_nominatim_v1_' . md5(strtolower($kataKunci));
        try {
            $hasilCache = cache($kunciCache);
            if (is_array($hasilCache)) {
                return $this->response
                    ->setStatusCode(ResponseInterface::HTTP_OK)
                    ->setJSON([
                        'status' => 'berhasil',
                        'data'   => $hasilCache,
                    ]);
            }
        } catch (Throwable $kesalahan) {
            // Lanjutkan memanggil Nominatim jika cache gagal dibaca
        }

        $queryCari = http_build_query([
            'q'              => $kataKunci,
            'format'         => 'json',
            'limit'          => 5,
            'addressdetails' => 1,
            'countrycodes'   => 'id',
            'viewbox'        => '97.0,4.5,100.5,0.2',
        ]);
        $urlNominatim = 'https://nominatim.openstreetmap.org/search?' . $queryCari;

        try {
            $klienHttp = Services::curlrequest([], null, null, false);
            $respon    = $klienHttp->request('GET', $urlNominatim, [
                'timeout'         => 4,
                'connect_timeout' => 4,
                'http_errors'     => false,
                'headers'         => [
                    'Accept'          => 'application/json',
                    'Accept-Language' => 'id-ID,id;q=0.9',
                    'User-Agent'      => 'JejakSumut/1.0 (Pendidikan Client-Server)',
                ],
            ]);

            if ($respon->getStatusCode() !== 200) {
                return $this->response
                    ->setStatusCode(ResponseInterface::HTTP_SERVICE_UNAVAILABLE)
                    ->setJSON([
                        'status' => 'gagal',
                        'pesan'  => 'Layanan pencarian alamat sedang tidak tersedia.',
                        'data'   => [],
                    ]);
            }

            $isiJson      = json_decode((string) $respon->getBody(), true);
            $daftarLokasi = [];

            if (is_array($isiJson)) {
                foreach ($isiJson as $entri) {
                    if (! is_array($entri)) {
                        continue;
                    }
                    $koordinat = $this->validasiKoordinatQuery($entri['lat'] ?? null, $entri['lon'] ?? null);
                    $nama      = trim((string) ($entri['display_name'] ?? ''));
                    if ($koordinat === null || $nama === '') {
                        continue;
                    }

                    $daftarLokasi[] = [
                        'nama' => $nama,
                        'lat'  => $koordinat[0],
                        'lng'  => $koordinat[1],
                    ];
                }
            }

            try {
                cache()->save($kunciCache, $daftarLokasi, 600);
            } catch (Throwable $kesalahan) {
                // Abaikan bila penyimpanan cache gagal
            }

            return $this->response
                ->setStatusCode(ResponseInterface::HTTP_OK)
                ->setJSON([
                    'status' => 'berhasil',
                    'data'   => $daftarLokasi,
                ]);
        } catch (Throwable $kesalahan) {
            return $this->response
                ->setStatusCode(ResponseInterface::HTTP_SERVICE_UNAVAILABLE)
                ->setJSON([
                    'status' => 'gagal',
                    'pesan'  => 'Layanan pencarian alamat sedang tidak tersedia.',
                    'data'   => [],
                ]);
        }
    }

    /**
     * Menghitung estimasi durasi perjalanan (menit) yang realistis sesuai moda transportasi pilihan.
     */
    private function hitungDurasiMenitModa(string $modaAktif, float $jarakKm, float $durasiOsrmDetik): int
    {
        if ($modaAktif === 'jalan_kaki') {
            if ($durasiOsrmDetik > 0 && $jarakKm > 0) {
                $kecepatanKmh = ($jarakKm / ($durasiOsrmDetik / 3600.0));
                if ($kecepatanKmh <= 8.0) {
                    return max(1, (int) round($durasiOsrmDetik / 60.0));
                }
            }
            // Kecepatan jalan kaki rata-rata 4.8 km/jam
            return max(1, (int) round(($jarakKm / 4.8) * 60.0));
        }

        if ($modaAktif === 'motor') {
            if ($durasiOsrmDetik > 0) {
                return max(1, (int) round(($durasiOsrmDetik * 0.85) / 60.0));
            }
            return max(1, (int) round(($jarakKm / 45.0) * 60.0));
        }

        if ($durasiOsrmDetik > 0) {
            return max(1, (int) round($durasiOsrmDetik / 60.0));
        }

        return max(1, (int) round(($jarakKm / 40.0) * 60.0));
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
