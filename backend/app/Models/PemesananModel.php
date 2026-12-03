<?php

namespace App\Models;

use CodeIgniter\Model;
use DateTimeImmutable;
use DateTimeZone;
use DomainException;
use InvalidArgumentException;
use OverflowException;
use RuntimeException;
use Throwable;

class PemesananModel extends Model
{
    public const STATUS_AKTIF      = 'aktif';
    public const STATUS_KADALUARSA = 'kadaluarsa';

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

            // Batasi jumlah reservasi aktif yang dapat dibuat satu akun dalam sehari
            $batasHarian        = $this->ambilBatasEpassHarian();
            $jumlahAktifHariIni = $this->hitungEpassAktifHariIni($idPengguna);
            if ($jumlahAktifHariIni >= $batasHarian) {
                throw new OverflowException(
                    'Batas maksimal ' . $batasHarian
                    . ' reservasi aktif per akun dalam sehari telah tercapai. Batalkan reservasi aktif atau coba lagi besok.'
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

            $statusSimpan = $this->ambilStatusSimpanUntukDatabase();

            $dataPemesananBaru = [
                'kode_pemesanan'    => $kodePemesanan,
                'id_pengguna'       => $idPengguna,
                'id_destinasi'      => $idDestinasi,
                'tanggal_kunjungan' => $tanggalKunjungan,
                'jumlah_pengunjung' => $jumlahPengunjung,
                'total_harga'       => $totalHarga,
                'status'            => $statusSimpan,
            ];

            $berhasilSimpan = $this->insert($dataPemesananBaru, false);
            if ($berhasilSimpan === false) {
                log_message('error', 'Gagal insert pemesanan: db={db} validasi={val}', [
                    'db'  => json_encode($this->db->error(), JSON_UNESCAPED_UNICODE),
                    'val' => json_encode($this->errors(), JSON_UNESCAPED_UNICODE),
                ]);

                throw new RuntimeException('Gagal menyimpan data pemesanan ke database.');
            }

            if ($this->db->transStatus() === false) {
                throw new RuntimeException('Status transaksi pemesanan gagal.');
            }

            $this->db->transCommit();

            $ringkasanBaru = $this->ambilBerdasarkanKode($kodePemesanan);
            if ($ringkasanBaru !== null) {
                return $ringkasanBaru;
            }

            return self::lengkapiStatusReservasi($dataPemesananBaru);
        } catch (Throwable $kesalahan) {
            // Rollback otomatis sehingga tidak ada data setengah tersimpan
            $this->db->transRollback();
            throw $kesalahan;
        }
    }

    /**
     * Membatalkan reservasi aktif milik member dengan menghapus baris melalui Stored Procedure
     * sp_batalkan_pemesanan_member() di dalam transaksi ACID PostgreSQL.
     *
     * @return array<string, mixed>|null
     */
    public function batalkanPemesananMemberDenganProsedur(int $idPemesanan, int $idPengguna): ?array
    {
        $this->db->transBegin();

        try {
            $ringkasan = $this->ambilSatuRingkasan($idPemesanan);
            if ($ringkasan === null) {
                $this->db->transRollback();
                return null;
            }

            if ((int) ($ringkasan['id_pengguna'] ?? 0) !== $idPengguna) {
                throw new DomainException('Anda tidak berhak membatalkan reservasi milik pengguna lain.');
            }

            if (self::apakahTanggalKadaluarsa((string) ($ringkasan['tanggal_kunjungan'] ?? ''))) {
                throw new DomainException('Reservasi sudah kadaluarsa karena melewati tanggal kunjungan dan tidak dapat dibatalkan.');
            }

            // 1. Jalur utama: panggil Stored Procedure sp_batalkan_pemesanan_member jika sudah ada dan boleh dieksekusi
            $bisaPanggilProsedurBaru = $this->apakahProsedurBisaDieksekusi('sp_batalkan_pemesanan_member');

            if ($bisaPanggilProsedurBaru) {
                $berhasil = $this->db->query(
                    'CALL sp_batalkan_pemesanan_member(?, ?)',
                    [$idPemesanan, $idPengguna]
                );
            } else {
                // 2. Jalur cadangan bila database produksi belum menjalankan migrasi 000015 atau belum grant EXECUTE
                $hakTabel  = $this->ambilHakAksesTabelPemesanan();
                $bisaHapus = $hakTabel['bisa_hapus'];
                $bisaUbah  = $hakTabel['bisa_ubah'];

                if ($bisaHapus) {
                    log_message('warning', 'Prosedur sp_batalkan_pemesanan_member belum siap; menjalankan DELETE cadangan.');

                    if ($bisaUbah) {
                        $barisKunci = $this->db->query(
                            'SELECT id FROM pemesanan WHERE id = ? AND id_pengguna = ? FOR UPDATE',
                            [$idPemesanan, $idPengguna]
                        )->getRowArray();

                        if ($barisKunci === null) {
                            throw new DomainException('Data reservasi tidak ditemukan atau bukan milik akun Anda.');
                        }
                    }

                    $berhasil = $this->db->query(
                        'DELETE FROM pemesanan WHERE id = ? AND id_pengguna = ?',
                        [$idPemesanan, $idPengguna]
                    );
                } elseif ($this->apakahProsedurBisaDieksekusi('sp_verifikasi_pemesanan')) {
                    // Role jejaksumut_app_publik sebelum migrasi 000015 tidak memiliki hak DELETE, hanya EXECUTE sp_verifikasi_pemesanan
                    log_message('warning', 'Database belum menjalankan migrasi 000015; membatalkan lewat sp_verifikasi_pemesanan.');
                    $berhasil = $this->db->query(
                        "CALL sp_verifikasi_pemesanan(?, 'dibatalkan')",
                        [$idPemesanan]
                    );
                } elseif ($bisaUbah && $this->apakahStatusDibatalkanDidukungDatabase()) {
                    log_message('warning', 'Database belum menjalankan migrasi 000015; membatalkan lewat UPDATE status dibatalkan.');
                    $berhasil = $this->db->query(
                        "UPDATE pemesanan SET status = 'dibatalkan', diperbarui_pada = CURRENT_TIMESTAMP WHERE id = ? AND id_pengguna = ?",
                        [$idPemesanan, $idPengguna]
                    );
                } else {
                    throw new RuntimeException(
                        'Prosedur pembatalan belum tersedia di database. Jalankan php spark migrate pada server backend.'
                    );
                }
            }

            if (! $berhasil || ! $this->db->transStatus()) {
                throw new RuntimeException('Gagal menjalankan prosedur pembatalan reservasi.');
            }

            if (! $this->db->transCommit()) {
                throw new RuntimeException('Gagal menyimpan pembatalan reservasi.');
            }

            return $ringkasan;
        } catch (Throwable $kesalahan) {
            $this->db->transRollback();

            // Petakan pengecualian aturan bisnis dari RAISE EXCEPTION prosedur ke DomainException (HTTP 409)
            $pesanKesalahan = $kesalahan->getMessage();
            if (
                ! ($kesalahan instanceof DomainException)
                && (
                    str_contains($pesanKesalahan, 'tidak berhak membatalkan')
                    || str_contains($pesanKesalahan, 'sudah kadaluarsa')
                    || str_contains($pesanKesalahan, 'tidak ditemukan')
                )
            ) {
                throw new DomainException($pesanKesalahan, 0, $kesalahan);
            }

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
            ->where('status !=', 'dibatalkan')
            ->orderBy('id', 'DESC')
            ->limit($batas, $offset);

        if ($idPengguna !== null) {
            $builder->where('id_pengguna', $idPengguna);
        }

        $daftarPemesanan = $builder->get()->getResultArray();
        $hariIniWib      = self::tanggalHariIniWib();

        foreach ($daftarPemesanan as $indeks => $dataPemesanan) {
            $daftarPemesanan[$indeks] = self::lengkapiStatusReservasi($dataPemesanan, $hariIniWib);
        }

        return $daftarPemesanan;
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
            ->where('status !=', 'dibatalkan')
            ->get()
            ->getRowArray();

        if ($baris === null) {
            return null;
        }

        return self::lengkapiStatusReservasi($baris);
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
            ->where('status !=', 'dibatalkan')
            ->get()
            ->getRowArray();

        if ($baris === null) {
            return null;
        }

        return self::lengkapiStatusReservasi($baris);
    }

    /**
     * Mengambil tanggal hari ini pada zona waktu Sumatera Utara (WIB / Asia/Jakarta).
     */
    public static function tanggalHariIniWib(): string
    {
        return (new DateTimeImmutable('today', new DateTimeZone('Asia/Jakarta')))->format('Y-m-d');
    }

    /**
     * Memeriksa apakah tanggal kunjungan sudah terlewat dari hari ini (WIB).
     */
    public static function apakahTanggalKadaluarsa(?string $tanggalKunjungan, ?string $tanggalAcuanWib = null): bool
    {
        $tanggalBersih = substr(trim((string) $tanggalKunjungan), 0, 10);
        if (preg_match('/^\d{4}-\d{2}-\d{2}$/', $tanggalBersih) !== 1) {
            return false;
        }

        $tanggalAcuan = $tanggalAcuanWib ?? self::tanggalHariIniWib();

        return $tanggalAcuan > $tanggalBersih;
    }

    /**
     * Menentukan kode status reservasi tunggal: 'aktif' jika hari ini <= tanggal kunjungan, selain itu 'kadaluarsa'.
     */
    public static function tentukanStatusReservasi(?string $tanggalKunjungan, ?string $tanggalAcuanWib = null): string
    {
        if (self::apakahTanggalKadaluarsa($tanggalKunjungan, $tanggalAcuanWib)) {
            return self::STATUS_KADALUARSA;
        }

        return self::STATUS_AKTIF;
    }

    /**
     * Menghitung dan menyamakan status reservasi ('aktif' atau 'kadaluarsa') secara konsisten.
     *
     * @param array<string, mixed> $dataPemesanan
     * @return array<string, mixed>
     */
    public static function lengkapiStatusReservasi(array $dataPemesanan, ?string $tanggalAcuanWib = null): array
    {
        $tanggalKunjungan = (string) ($dataPemesanan['tanggal_kunjungan'] ?? '');
        $status           = self::tentukanStatusReservasi($tanggalKunjungan, $tanggalAcuanWib);
        $apakahKadaluarsa = ($status === self::STATUS_KADALUARSA);

        $dataPemesanan['status']                 = $status;
        $dataPemesanan['label_status']           = $apakahKadaluarsa ? 'Kadaluarsa' : 'Aktif';
        $dataPemesanan['apakah_kadaluarsa']      = $apakahKadaluarsa;
        $dataPemesanan['apakah_bisa_dibatalkan'] = ! $apakahKadaluarsa;

        return $dataPemesanan;
    }

    /**
     * Mengambil batas maksimal tiket aktif per akun dalam sehari dari konfigurasi env.
     */
    public function ambilBatasEpassHarian(): int
    {
        $batas = (int) env('JEJAKSUMUT_BATAS_EPASS_HARIAN', 3);

        return max(1, $batas);
    }

    /**
     * Menghitung jumlah reservasi aktif yang dibuat oleh pengguna pada hari ini.
     */
    public function hitungEpassAktifHariIni(int $idPengguna): int
    {
        $zonaWib         = new DateTimeZone('Asia/Jakarta');
        $zonaSistem      = new DateTimeZone(date_default_timezone_get());
        $awalHariWib     = new DateTimeImmutable('today', $zonaWib);
        $awalBesokWib    = $awalHariWib->modify('+1 day');
        $tanggalHariWib  = $awalHariWib->format('Y-m-d');
        $awalHariSistem  = $awalHariWib->setTimezone($zonaSistem)->format('Y-m-d H:i:s');
        $awalBesokSistem = $awalBesokWib->setTimezone($zonaSistem)->format('Y-m-d H:i:s');

        return (int) $this->db->table('pemesanan')
            ->where('id_pengguna', $idPengguna)
            ->where('status !=', 'dibatalkan')
            ->where('tanggal_kunjungan >=', $tanggalHariWib)
            ->where('dibuat_pada >=', $awalHariSistem)
            ->where('dibuat_pada <', $awalBesokSistem)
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

    /**
     * Memeriksa constraint status pada tabel pemesanan PostgreSQL agar tetap kompatibel
     * meskipun database produksi belum menjalankan migrasi 000015.
     */
    private function ambilStatusSimpanUntukDatabase(): string
    {
        try {
            $barisConstraint = $this->db->query(
                "SELECT pg_get_constraintdef(oid) AS definisi
                 FROM pg_constraint
                 WHERE conrelid = 'pemesanan'::regclass
                   AND conname = 'chk_pemesanan_status'
                 LIMIT 1"
            )->getRowArray();

            $definisi = (string) ($barisConstraint['definisi'] ?? '');
            if ($definisi !== '' && ! str_contains($definisi, "'aktif'")) {
                log_message(
                    'warning',
                    'Constraint chk_pemesanan_status masih memakai status lama ({def}); menyimpan sebagai menunggu sementara agar transaksi tidak gagal.',
                    ['def' => $definisi]
                );

                return 'menunggu';
            }
        } catch (Throwable $kesalahan) {
            log_message('warning', 'Gagal memeriksa constraint chk_pemesanan_status: ' . $kesalahan->getMessage());
        }

        return self::STATUS_AKTIF;
    }

    /**
     * Memeriksa apakah suatu Stored Procedure tersedia di schema public dan dapat dieksekusi oleh role aktif.
     */
    private function apakahProsedurBisaDieksekusi(string $namaProsedur): bool
    {
        try {
            $baris = $this->db->query(
                "SELECT 1
                 FROM pg_proc p
                 JOIN pg_namespace n ON n.oid = p.pronamespace
                 WHERE n.nspname = 'public'
                   AND p.proname = ?
                   AND has_function_privilege(p.oid, 'EXECUTE')
                 LIMIT 1",
                [$namaProsedur]
            )->getRowArray();

            return $baris !== null;
        } catch (Throwable $kesalahan) {
            log_message('warning', 'Gagal memeriksa hak EXECUTE prosedur {nama}: {err}', [
                'nama' => $namaProsedur,
                'err'  => $kesalahan->getMessage(),
            ]);

            return false;
        }
    }

    /**
     * Memeriksa hak akses DELETE dan UPDATE role database aktif pada tabel pemesanan.
     *
     * @return array{bisa_hapus: bool, bisa_ubah: bool}
     */
    private function ambilHakAksesTabelPemesanan(): array
    {
        try {
            $baris = $this->db->query(
                "SELECT
                    has_table_privilege('public.pemesanan', 'DELETE') AS bisa_hapus,
                    has_table_privilege('public.pemesanan', 'UPDATE') AS bisa_ubah"
            )->getRowArray();

            return [
                'bisa_hapus' => $this->ubahKeBooleanPg($baris['bisa_hapus'] ?? false),
                'bisa_ubah'  => $this->ubahKeBooleanPg($baris['bisa_ubah'] ?? false),
            ];
        } catch (Throwable $kesalahan) {
            log_message('warning', 'Gagal memeriksa hak akses tabel pemesanan: ' . $kesalahan->getMessage());

            return [
                'bisa_hapus' => false,
                'bisa_ubah'  => false,
            ];
        }
    }

    /**
     * Memeriksa apakah constraint status tabel pemesanan masih mendukung nilai 'dibatalkan' (pra-migrasi 000015).
     */
    private function apakahStatusDibatalkanDidukungDatabase(): bool
    {
        try {
            $barisConstraint = $this->db->query(
                "SELECT pg_get_constraintdef(oid) AS definisi
                 FROM pg_constraint
                 WHERE conrelid = 'pemesanan'::regclass
                   AND conname = 'chk_pemesanan_status'
                 LIMIT 1"
            )->getRowArray();

            $definisi = (string) ($barisConstraint['definisi'] ?? '');

            return $definisi === '' || str_contains($definisi, "'dibatalkan'");
        } catch (Throwable $kesalahan) {
            return false;
        }
    }

    /**
     * Mengonversi nilai boolean PostgreSQL ('t'/'f'/true/1) ke boolean PHP secara aman.
     */
    private function ubahKeBooleanPg(mixed $nilai): bool
    {
        if (is_bool($nilai)) {
            return $nilai;
        }

        $teks = strtolower(trim((string) $nilai));

        return in_array($teks, ['t', 'true', '1', 'yes', 'y'], true);
    }
}
