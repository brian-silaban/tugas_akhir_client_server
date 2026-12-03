<?php

namespace App\Controllers\Api;

use App\Models\PemesananModel;
use App\Models\UlasanModel;
use CodeIgniter\Database\BaseBuilder;
use CodeIgniter\HTTP\ResponseInterface;
use DomainException;

class AdminApiController extends BasisAdminApiController
{
    public function statistik(): ResponseInterface
    {
        $koneksi    = $this->koneksiAdmin();
        $hariIniWib = PemesananModel::tanggalHariIniWib();

        // Hitung status E-Pass otomatis berdasarkan tanggal kunjungan (WIB) tanpa cron job.
        $ringkasan = $koneksi->query(
            "SELECT
                CASE
                    WHEN status = 'menunggu' AND tanggal_kunjungan < CAST(? AS DATE) THEN 'kedaluwarsa'
                    WHEN status = 'menunggu' THEN 'aktif'
                    ELSE status
                END AS status_epass,
                COUNT(*) AS jumlah,
                COALESCE(SUM(total_harga), 0) AS total
             FROM v_ringkasan_pemesanan
             GROUP BY 1",
            [$hariIniWib]
        )->getResultArray();

        $jumlahAktif       = 0;
        $jumlahKedaluwarsa = 0;
        $jumlahLunas       = 0;
        $jumlahDibatalkan  = 0;
        $pendapatan        = 0;

        foreach ($ringkasan as $baris) {
            $statusEpass = (string) ($baris['status_epass'] ?? '');
            $jumlahBaris = (int) ($baris['jumlah'] ?? 0);

            if ($statusEpass === 'aktif') {
                $jumlahAktif = $jumlahBaris;
            } elseif ($statusEpass === 'kedaluwarsa') {
                $jumlahKedaluwarsa = $jumlahBaris;
            } elseif ($statusEpass === 'lunas') {
                $jumlahLunas = $jumlahBaris;
                $pendapatan  = (int) ($baris['total'] ?? 0);
            } elseif ($statusEpass === 'dibatalkan') {
                $jumlahDibatalkan = $jumlahBaris;
            }
        }

        $totalReservasi = $jumlahAktif + $jumlahKedaluwarsa + $jumlahLunas + $jumlahDibatalkan;
        $jumlahPemesanan = [
            'menunggu'    => $jumlahAktif,
            'aktif'       => $jumlahAktif,
            'kedaluwarsa' => $jumlahKedaluwarsa,
            'lunas'       => $jumlahLunas,
            'dibatalkan'  => $jumlahDibatalkan,
            'total'       => $totalReservasi,
        ];

        return $this->berhasil([
            'jumlah_destinasi' => $koneksi->table('v_wisata_lengkap')->countAllResults(),
            'jumlah_pengguna'  => $koneksi->table('pengguna')->countAllResults(),
            'jumlah_pemesanan' => $jumlahPemesanan,
            'total_reservasi'  => $totalReservasi,
            'total_pendapatan' => $pendapatan,
            'ulasan_terbaru'   => $this->kueriUlasan()->limit(5)->get()->getResultArray(),
        ]);
    }

    public function daftarPemesanan(): ResponseInterface
    {
        $status = (string) ($this->request->getGet('status') ?? '');
        if (! in_array($status, ['', 'aktif', 'menunggu', 'kedaluwarsa', 'lunas', 'dibatalkan'], true)) {
            return $this->gagal(422, 'Filter status harus aktif, menunggu, kedaluwarsa, lunas, atau dibatalkan.');
        }

        $batasMentah = filter_var($this->request->getGet('batas'), FILTER_VALIDATE_INT);
        $batas       = $batasMentah === false ? 25 : min(50, max(1, (int) $batasMentah));
        $hariIniWib  = PemesananModel::tanggalHariIniWib();

        $kueri = $this->koneksiAdmin()->table('v_ringkasan_pemesanan');
        if ($status === 'aktif' || $status === 'menunggu') {
            $kueri->where('status', 'menunggu')->where('tanggal_kunjungan >=', $hariIniWib);
        } elseif ($status === 'kedaluwarsa') {
            $kueri->where('status', 'menunggu')->where('tanggal_kunjungan <', $hariIniWib);
        } elseif ($status !== '') {
            $kueri->where('status', $status);
        }

        // Hitungan dan daftar memakai filter yang sama; pertahankan kondisi setelah menghitung.
        $jumlah   = $kueri->countAllResults(false);
        $paginasi = $this->buatPaginasi($jumlah, $batas);
        $daftar   = $kueri->orderBy('dibuat_pada', 'DESC')->orderBy('id', 'DESC')
            ->limit($batas, ($paginasi['halaman'] - 1) * $batas)->get()->getResultArray();

        foreach ($daftar as $indeks => $baris) {
            $daftar[$indeks] = PemesananModel::lengkapiStatusEpass($baris, $hariIniWib);
        }

        return $this->berhasil(['daftar' => $daftar, 'paginasi' => $paginasi]);
    }

    public function daftarUlasan(): ResponseInterface
    {
        $batas    = 10;
        $jumlah   = $this->koneksiAdmin()->table('ulasan')->countAllResults();
        $paginasi = $this->buatPaginasi($jumlah, $batas);
        $daftar   = $this->kueriUlasan()->limit($batas, ($paginasi['halaman'] - 1) * $batas)->get()->getResultArray();

        return $this->berhasil(['daftar' => $daftar, 'paginasi' => $paginasi]);
    }

    public function ubahStatusPemesanan($id): ResponseInterface
    {
        $statusBaru = $this->bacaMasukan()['status'] ?? null;
        if (! in_array($statusBaru, ['lunas', 'dibatalkan'], true)) {
            return $this->gagal(422, 'Status harus lunas atau dibatalkan.');
        }

        $modelPemesanan = new PemesananModel($this->koneksiAdmin());
        try {
            $pemesanan = $modelPemesanan->ubahStatusDenganProsedur((int) $id, $statusBaru);
        } catch (DomainException $kesalahan) {
            return $this->gagal(409, $kesalahan->getMessage());
        }

        if ($pemesanan === null) {
            return $this->gagal(404, 'Pemesanan tidak ditemukan.');
        }

        return $this->berhasil($pemesanan, 'Status pemesanan berhasil diperbarui.');
    }

    public function hapusUlasan($id): ResponseInterface
    {
        $koneksi = $this->koneksiAdmin();
        $modelUlasan = new UlasanModel($koneksi);

        // Trigger PostgreSQL menyinkronkan rating pada transaksi penghapusan yang sama.
        if (! $modelUlasan->delete((int) $id)) {
            return $this->gagal(500, 'Ulasan gagal dihapus.');
        }
        if ($koneksi->affectedRows() === 0) {
            return $this->gagal(404, 'Ulasan tidak ditemukan.');
        }

        return $this->berhasil(null, 'Ulasan berhasil dihapus.');
    }

    private function kueriUlasan(): BaseBuilder
    {
        return $this->koneksiAdmin()->table('ulasan')
            ->select('ulasan.id, ulasan.rating, ulasan.komentar, ulasan.dibuat_pada, pengguna.nama AS nama_pengguna, destinasi.nama AS nama_destinasi')
            ->join('pengguna', 'pengguna.id = ulasan.id_pengguna')
            ->join('destinasi', 'destinasi.id = ulasan.id_destinasi')
            ->orderBy('ulasan.id', 'DESC');
    }

    private function buatPaginasi(int $jumlah, int $batas = 25): array
    {
        $totalHalaman = max(1, (int) ceil($jumlah / $batas));
        $halaman = filter_var($this->request->getGet('halaman'), FILTER_VALIDATE_INT);

        return [
            'halaman' => min($totalHalaman, max(1, (int) $halaman)),
            'total_halaman' => $totalHalaman,
            'total_data' => $jumlah,
        ];
    }
}
