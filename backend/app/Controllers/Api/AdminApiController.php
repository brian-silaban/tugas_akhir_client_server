<?php

namespace App\Controllers\Api;

use App\Models\PemesananModel;
use App\Models\UlasanModel;
use CodeIgniter\Database\BaseBuilder;
use CodeIgniter\HTTP\ResponseInterface;

class AdminApiController extends BasisAdminApiController
{
    public function statistik(): ResponseInterface
    {
        $koneksi   = $this->koneksiAdmin();
        $ringkasan = $this->hitungRingkasanReservasi();

        return $this->berhasil([
            'jumlah_destinasi'    => $koneksi->table('v_wisata_lengkap')->countAllResults(),
            'jumlah_pengguna'     => $koneksi->table('pengguna')->countAllResults(),
            'ringkasan_reservasi' => $ringkasan,
            'total_reservasi'     => $ringkasan['total'],
            'ulasan_terbaru'      => $this->kueriUlasan()->limit(5)->get()->getResultArray(),
        ]);
    }

    public function daftarPemesanan(): ResponseInterface
    {
        $status = strtolower(trim((string) ($this->request->getGet('status') ?? '')));
        if (! in_array($status, ['', PemesananModel::STATUS_AKTIF, PemesananModel::STATUS_KADALUARSA], true)) {
            return $this->gagal(422, 'Filter status harus aktif atau kadaluarsa.');
        }

        $kataKunci = mb_substr(trim((string) ($this->request->getGet('cari') ?? '')), 0, 100);
        $urutan    = trim((string) ($this->request->getGet('urut') ?? 'terbaru'));
        $petaUrut  = [
            'terbaru'      => ['dibuat_pada' => 'DESC', 'id' => 'DESC'],
            'terlama'      => ['dibuat_pada' => 'ASC', 'id' => 'ASC'],
            'nama_asc'     => ['nama_pemesan' => 'ASC', 'id' => 'DESC'],
            'nama_desc'    => ['nama_pemesan' => 'DESC', 'id' => 'DESC'],
            'tanggal_desc' => ['tanggal_kunjungan' => 'DESC', 'id' => 'DESC'],
            'tanggal_asc'  => ['tanggal_kunjungan' => 'ASC', 'id' => 'DESC'],
            'status_asc'   => ['status' => 'ASC', 'tanggal_kunjungan' => 'DESC', 'id' => 'DESC'],
            'status_desc'  => ['status' => 'DESC', 'tanggal_kunjungan' => 'DESC', 'id' => 'DESC'],
        ];
        $aturanUrut = $petaUrut[$urutan] ?? $petaUrut['terbaru'];

        $batasMentah = filter_var($this->request->getGet('batas'), FILTER_VALIDATE_INT);
        $batas       = $batasMentah === false ? 25 : min(50, max(1, (int) $batasMentah));
        $hariIniWib  = PemesananModel::tanggalHariIniWib();

        $kueri = $this->koneksiAdmin()->table('v_ringkasan_pemesanan')
            ->select(
                'id, kode_pemesanan, id_pengguna, nama_pemesan, email_pemesan, '
                . 'id_destinasi, nama_destinasi, kota_destinasi, nama_kabupaten_kota, '
                . 'tanggal_kunjungan, jumlah_pengunjung, status, dibuat_pada'
            )
            ->where('status !=', 'dibatalkan');

        if ($status === PemesananModel::STATUS_AKTIF) {
            $kueri->where('tanggal_kunjungan >=', $hariIniWib);
        } elseif ($status === PemesananModel::STATUS_KADALUARSA) {
            $kueri->where('tanggal_kunjungan <', $hariIniWib);
        }

        if ($kataKunci !== '') {
            $kueri->groupStart()
                ->like('nama_pemesan', $kataKunci, 'both', null, true)
                ->orLike('email_pemesan', $kataKunci, 'both', null, true)
                ->orLike('kode_pemesanan', $kataKunci, 'both', null, true)
                ->orLike('nama_destinasi', $kataKunci, 'both', null, true)
                ->orLike('nama_kabupaten_kota', $kataKunci, 'both', null, true)
                ->groupEnd();
        }

        // Hitungan dan daftar memakai filter yang sama; pertahankan kondisi setelah menghitung.
        $jumlah   = $kueri->countAllResults(false);
        $paginasi = $this->buatPaginasi($jumlah, $batas);

        foreach ($aturanUrut as $kolom => $arah) {
            $kueri->orderBy($kolom, $arah);
        }

        $daftar = $kueri->limit($batas, ($paginasi['halaman'] - 1) * $batas)
            ->get()
            ->getResultArray();

        foreach ($daftar as $indeks => $baris) {
            $daftar[$indeks] = PemesananModel::lengkapiStatusReservasi($baris, $hariIniWib);
        }

        return $this->berhasil([
            'ringkasan' => $this->hitungRingkasanReservasi(),
            'daftar'    => $daftar,
            'paginasi'  => $paginasi,
        ]);
    }

    public function daftarUlasan(): ResponseInterface
    {
        $batas    = 10;
        $jumlah   = $this->koneksiAdmin()->table('ulasan')->countAllResults();
        $paginasi = $this->buatPaginasi($jumlah, $batas);
        $daftar   = $this->kueriUlasan()->limit($batas, ($paginasi['halaman'] - 1) * $batas)->get()->getResultArray();

        return $this->berhasil(['daftar' => $daftar, 'paginasi' => $paginasi]);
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

    private function hitungRingkasanReservasi(): array
    {
        $hariIniWib = PemesananModel::tanggalHariIniWib();
        $baris      = $this->koneksiAdmin()->query(
            "SELECT
                COUNT(*) AS total,
                COALESCE(SUM(CASE WHEN tanggal_kunjungan >= ? THEN 1 ELSE 0 END), 0) AS aktif,
                COALESCE(SUM(CASE WHEN tanggal_kunjungan < ? THEN 1 ELSE 0 END), 0) AS kadaluarsa
             FROM v_ringkasan_pemesanan
             WHERE status <> 'dibatalkan'",
            [$hariIniWib, $hariIniWib]
        )->getRowArray();

        $jumlahAktif      = (int) ($baris['aktif'] ?? 0);
        $jumlahKadaluarsa = (int) ($baris['kadaluarsa'] ?? 0);
        $jumlahTotal      = (int) ($baris['total'] ?? ($jumlahAktif + $jumlahKadaluarsa));

        return [
            'total'      => $jumlahTotal,
            'aktif'      => $jumlahAktif,
            'kadaluarsa' => $jumlahKadaluarsa,
        ];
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
