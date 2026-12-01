<?php

namespace App\Models;

use CodeIgniter\Model;
use DomainException;
use InvalidArgumentException;
use OverflowException;
use RuntimeException;
use Throwable;

class PemesananModel extends Model
{
    protected $table          = 'pemesanan';
    protected $primaryKey     = 'id';
    protected $returnType     = 'array';
    protected $useSoftDeletes = false;
    protected $useTimestamps  = true;
    protected $createdField   = 'dibuat_pada';
    protected $updatedField   = 'diperbarui_pada';
    protected $allowedFields  = [
        'kode_pemesanan',
        'id_pengguna',
        'id_destinasi',
        'tanggal_kunjungan',
        'jumlah_pengunjung',
        'total_harga',
        'status',
    ];

    /**
     * Membuat pemesanan tiket baru di dalam transaksi ACID PostgreSQL.
     * Memakai row lock (FOR SHARE) saat membaca harga destinasi dan memanggil
     * Stored Function fn_buat_kode_pemesanan() agar tidak terjadi kode ganda.
     *
     * @return array<string, mixed>
     */
    public function buatPemesananDenganTransaksi(
        int $idPengguna,
        int $idDestinasi,
        string $tanggalKunjungan,
        int $jumlahPengunjung
    ): array {
        if ($jumlahPengunjung < 1) {
            throw new InvalidArgumentException('Jumlah pengunjung minimal 1 orang.');
        }

        // Mulai transaksi ACID; apabila ada langkah gagal di tengah proses akan di-rollback
        $this->db->transBegin();

        try {
            // Kunci per akun selama transaksi agar pemeriksaan kuota harian bebas race condition
            $this->db->query(
                "SELECT pg_advisory_xact_lock(hashtext('batas_epass_harian_' || ?::TEXT))",
                [(string) $idPengguna]
            );

            // Batasi jumlah tiket E-Pass aktif yang dapat dibuat satu akun dalam sehari
            $batasHarian        = $this->ambilBatasEpassHarian();
            $jumlahAktifHariIni = $this->hitungEpassAktifHariIni($idPengguna);
            if ($jumlahAktifHariIni >= $batasHarian) {
                throw new OverflowException(
                    'Batas maksimal ' . $batasHarian
                    . ' tiket E-Pass aktif per akun dalam sehari telah tercapai. Batalkan tiket aktif atau coba lagi besok.'
                );
            }

            // Kunci baca baris destinasi (FOR SHARE) agar harga tiket tetap konsisten selama transaksi
            $queryDestinasi = $this->db->query(
                'SELECT id, harga_tiket FROM fn_kunci_destinasi_pemesanan(?)',
                [$idDestinasi]
            );
            if ($queryDestinasi === false) {
                throw new RuntimeException('Gagal membaca harga destinasi.');
            }
            $dataDestinasi = $queryDestinasi->getRowArray();

            if ($dataDestinasi === null) {
                throw new RuntimeException('Destinasi wisata tidak ditemukan.');
            }

            // Panggil Stored Function PostgreSQL untuk menghasilkan kode pemesanan acak unik (JSM-XXXXX-XXXX)
            $queryKode = $this->db->query(
                'SELECT fn_buat_kode_pemesanan(CURRENT_DATE) AS kode_pemesanan'
            );
            $hasilKode     = $queryKode->getRowArray();
            $kodePemesanan = (string) ($hasilKode['kode_pemesanan'] ?? '');

            if ($kodePemesanan === '') {
                throw new RuntimeException('Gagal menghasilkan kode pemesanan dari fungsi database.');
            }

            // Hitung total harga tiket berdasarkan harga resmi di database
            $hargaSatuan = (int) $dataDestinasi['harga_tiket'];
            $totalHarga  = $hargaSatuan * $jumlahPengunjung;

            $dataPemesananBaru = [
                'kode_pemesanan'    => $kodePemesanan,
                'id_pengguna'       => $idPengguna,
                'id_destinasi'      => $idDestinasi,
                'tanggal_kunjungan' => $tanggalKunjungan,
                'jumlah_pengunjung' => $jumlahPengunjung,
                'total_harga'       => $totalHarga,
                'status'            => 'menunggu',
            ];

            $berhasilSimpan = $this->insert($dataPemesananBaru, false);
            if ($berhasilSimpan === false) {
                throw new RuntimeException('Gagal menyimpan data pemesanan ke database.');
            }

            if ($this->db->transStatus() === false) {
                throw new RuntimeException('Status transaksi pemesanan gagal.');
            }

            $this->db->transCommit();

            return $this->ambilBerdasarkanKode($kodePemesanan) ?? $dataPemesananBaru;
        } catch (Throwable $kesalahan) {
            // Rollback otomatis sehingga tidak ada data setengah tersimpan
            $this->db->transRollback();
            throw $kesalahan;
        }
    }

    /**
     * Mengubah status pemesanan melalui Stored Procedure sp_verifikasi_pemesanan()
     * di dalam transaksi ACID PostgreSQL.
     *
     * @return array<string, mixed>|null
     */
    public function ubahStatusDenganProsedur(int $idPemesanan, string $statusBaru): ?array
    {
        if (! in_array($statusBaru, ['lunas', 'dibatalkan'], true)) {
            throw new InvalidArgumentException('Status tujuan tidak valid.');
        }

        $this->db->transBegin();

        try {
            // Tahan kunci sampai CALL selesai agar pembatalan member juga ikut terserialisasi.
            $pemesanan = $this->db->query(
                'SELECT status FROM pemesanan WHERE id = ? FOR UPDATE',
                [$idPemesanan]
            )->getRowArray();

            if ($pemesanan === null) {
                $this->db->transRollback();
                return null;
            }
            if ($pemesanan['status'] !== 'menunggu') {
                throw new DomainException('Pemesanan sudah diproses. Muat ulang daftar pemesanan.');
            }

            $berhasil = $this->db->query('CALL sp_verifikasi_pemesanan(?, ?)', [$idPemesanan, $statusBaru]);
            if (! $berhasil || ! $this->db->transStatus()) {
                throw new RuntimeException('Gagal menjalankan prosedur verifikasi pemesanan.');
            }

            $ringkasan = $this->ambilSatuRingkasan($idPemesanan);
            if (! $this->db->transCommit()) {
                throw new RuntimeException('Gagal menyimpan status pemesanan.');
            }

            return $ringkasan;
        } catch (Throwable $kesalahan) {
            $this->db->transRollback();
            throw $kesalahan;
        }
    }

    /**
     * Mengambil daftar ringkasan pemesanan dari SQL View v_ringkasan_pemesanan.
     *
     * @return list<array<string, mixed>>
     */
    public function ambilRingkasanPemesanan(?int $idPengguna = null, int $batas = 20, int $offset = 0): array
    {
        $builder = $this->db->table('v_ringkasan_pemesanan')
            ->orderBy('id', 'DESC')
            ->limit($batas, $offset);

        if ($idPengguna !== null) {
            $builder->where('id_pengguna', $idPengguna);
        }

        return $builder->get()->getResultArray();
    }

    /**
     * Mengambil satu ringkasan pemesanan berdasarkan ID dari SQL View v_ringkasan_pemesanan.
     *
     * @return array<string, mixed>|null
     */
    public function ambilSatuRingkasan(int $idPemesanan): ?array
    {
        $baris = $this->db->table('v_ringkasan_pemesanan')
            ->where('id', $idPemesanan)
            ->get()
            ->getRowArray();

        if ($baris === null) {
            return null;
        }

        return $baris;
    }

    /**
     * Mengambil satu ringkasan pemesanan berdasarkan kode pemesanan unik dari SQL View.
     *
     * @return array<string, mixed>|null
     */
    public function ambilBerdasarkanKode(string $kodePemesanan): ?array
    {
        $baris = $this->db->table('v_ringkasan_pemesanan')
            ->where('kode_pemesanan', $kodePemesanan)
            ->get()
            ->getRowArray();

        if ($baris === null) {
            return null;
        }

        return $baris;
    }

    /**
     * Mengambil batas maksimal tiket E-Pass aktif per akun dalam sehari dari konfigurasi env.
     */
    public function ambilBatasEpassHarian(): int
    {
        $batas = (int) env('JEJAKSUMUT_BATAS_EPASS_HARIAN', 3);

        return max(1, $batas);
    }

    /**
     * Menghitung jumlah tiket E-Pass aktif yang dibuat oleh pengguna pada hari ini.
     */
    public function hitungEpassAktifHariIni(int $idPengguna): int
    {
        $tanggalHariIni = date('Y-m-d');
        $awalHariIni    = $tanggalHariIni . ' 00:00:00';
        $awalBesok      = date('Y-m-d 00:00:00', strtotime($tanggalHariIni . ' +1 day'));

        return (int) $this->db->table('pemesanan')
            ->where('id_pengguna', $idPengguna)
            ->where('status !=', 'dibatalkan')
            ->where('tanggal_kunjungan >=', $tanggalHariIni)
            ->where('dibuat_pada >=', $awalHariIni)
            ->where('dibuat_pada <', $awalBesok)
            ->countAllResults();
    }

    /**
     * Mengambil satu ringkasan pemesanan berdasarkan ID numerik atau kode pemesanan acak.
     *
     * @return array<string, mixed>|null
     */
    public function ambilSatuRingkasanBerdasarkanKodeAtauId(string|int $kodeAtauId): ?array
    {
        $kunci = trim((string) $kodeAtauId);
        if ($kunci === '') {
            return null;
        }

        if (ctype_digit($kunci)) {
            return $this->ambilSatuRingkasan((int) $kunci);
        }

        return $this->ambilBerdasarkanKode(strtoupper($kunci));
    }
}
