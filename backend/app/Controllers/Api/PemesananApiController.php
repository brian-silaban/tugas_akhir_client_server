<?php

namespace App\Controllers\Api;

use App\Models\DestinasiModel;
use App\Models\PemesananModel;
use CodeIgniter\HTTP\ResponseInterface;
use CodeIgniter\RESTful\ResourceController;
use DomainException;
use InvalidArgumentException;
use OverflowException;
use RuntimeException;
use Throwable;

/**
 * API Controller modul Pemesanan Tiket Wisata JejakSumut.
 * Seluruh operasi baca memakai SQL View v_ringkasan_pemesanan, operasi tulis memakai
 * transaksi ACID + Stored Function fn_buat_kode_pemesanan, dan pembatalan memakai
 * Stored Procedure sp_batalkan_pemesanan_member (row lock FOR UPDATE).
 *
 * Anggota 4 — Transaksi Pemesanan Tiket & E-Ticket
 */
class PemesananApiController extends ResourceController
{
    protected $format = 'json';

    // =========================================================================
    // GET /api/v1/pemesanan?id_pengguna=X
    // Daftar riwayat tiket milik satu pengguna (dibaca dari SQL View).
    // =========================================================================
    public function index(): ResponseInterface
    {
        $idPengguna = $this->request->getGet('id_pengguna');

        if (empty($idPengguna) || ! is_numeric($idPengguna)) {
            return $this->kirimGagal(
                'Parameter id_pengguna wajib disertakan dan berupa angka.',
                ResponseInterface::HTTP_UNPROCESSABLE_ENTITY
            );
        }

        $tolakAkses = $this->cekKepemilikanPengguna(
            (int) $idPengguna,
            'Akses ditolak. Anda hanya dapat melihat riwayat tiket milik akun sendiri.'
        );
        if ($tolakAkses !== null) {
            return $tolakAkses;
        }

        $pemesananModel = new PemesananModel();

        // Satu query ke SQL View v_ringkasan_pemesanan (tanpa loop query N+1)
        $daftarPemesanan = $pemesananModel->ambilRingkasanPemesanan((int) $idPengguna);

        // Ambil foto semua destinasi terkait dalam satu query WHERE IN
        $daftarIdDestinasi = array_unique(array_column($daftarPemesanan, 'id_destinasi'));
        $petaFoto          = $this->ambilPetaFotoDestinasi($daftarIdDestinasi);

        foreach ($daftarPemesanan as $indeks => $tiket) {
            $idDestinasi = (int) $tiket['id_destinasi'];

            $daftarPemesanan[$indeks]['foto_destinasi']        = $petaFoto[$idDestinasi] ?? '';
            $daftarPemesanan[$indeks]['total_harga_terformat'] = $this->formatRupiah((int) $tiket['total_harga']);
        }

        return $this->respond([
            'status'      => 'berhasil',
            'pesan'       => 'Riwayat pemesanan berhasil diambil.',
            'jumlah_data' => count($daftarPemesanan),
            'data'        => $daftarPemesanan,
        ], ResponseInterface::HTTP_OK);
    }

    // =========================================================================
    // GET /api/v1/pemesanan/{kode_atau_id}
    // Detail satu tiket untuk halaman E-Ticket (dibaca dari SQL View).
    // =========================================================================
    public function show($kodeAtauId = null): ResponseInterface
    {
        $kunci = trim((string) $kodeAtauId);
        $validFormat = $kunci !== '' && (ctype_digit($kunci) || preg_match('/^JSM-[A-Z0-9-]+$/i', $kunci) === 1);
        if (! $validFormat) {
            return $this->kirimGagal('ID atau kode pemesanan tidak valid.', ResponseInterface::HTTP_BAD_REQUEST);
        }

        $pemesananModel = new PemesananModel();
        $tiket          = $pemesananModel->ambilSatuRingkasanBerdasarkanKodeAtauId($kunci);

        if ($tiket === null) {
            return $this->kirimGagal(
                'Tiket dengan referensi ' . $kunci . ' tidak ditemukan.',
                ResponseInterface::HTTP_NOT_FOUND
            );
        }

        $tolakAkses = $this->cekKepemilikanPengguna(
            (int) $tiket['id_pengguna'],
            'Akses ditolak. Tiket ini bukan milik akun Anda.'
        );
        if ($tolakAkses !== null) {
            return $tolakAkses;
        }

        // Lengkapi data E-Ticket dengan alamat, foto, dan jam operasional destinasi
        $destinasiModel = new DestinasiModel();
        $dataDestinasi  = $destinasiModel
            ->select('foto_utama, alamat, jam_buka, jam_tutup')
            ->find((int) $tiket['id_destinasi']);

        $tiket['foto_destinasi']        = $dataDestinasi['foto_utama'] ?? '';
        $tiket['alamat_destinasi']      = $dataDestinasi['alamat'] ?? '';
        $tiket['jam_buka_destinasi']    = $dataDestinasi['jam_buka'] ?? null;
        $tiket['jam_tutup_destinasi']   = $dataDestinasi['jam_tutup'] ?? null;
        $tiket['total_harga_terformat'] = $this->formatRupiah((int) $tiket['total_harga']);

        return $this->respond([
            'status' => 'berhasil',
            'pesan'  => 'Detail tiket berhasil diambil.',
            'data'   => $tiket,
        ], ResponseInterface::HTTP_OK);
    }

    // =========================================================================
    // POST /api/v1/pemesanan
    // Membuat pesanan baru lewat transaksi ACID di PemesananModel.
    // =========================================================================
    public function create(): ResponseInterface
    {
        $inputJson = $this->request->getJSON(true);

        // Dukung input JSON (dari LayananApiBackend) maupun form POST biasa
        if (! empty($inputJson)) {
            $inputData = $inputJson;
        } else {
            $inputData = $this->request->getPost();
        }

        // Validasi field wajib
        $fieldWajib = ['id_pengguna', 'id_destinasi', 'tanggal_kunjungan', 'jumlah_pengunjung'];
        foreach ($fieldWajib as $namaField) {
            if (empty($inputData[$namaField])) {
                return $this->kirimGagal(
                    'Field ' . $namaField . ' wajib diisi.',
                    ResponseInterface::HTTP_UNPROCESSABLE_ENTITY
                );
            }
        }

        $idPengguna       = (int) $inputData['id_pengguna'];
        $idDestinasi      = (int) $inputData['id_destinasi'];
        $tanggalKunjungan = (string) $inputData['tanggal_kunjungan'];
        $jumlahPengunjung = (int) $inputData['jumlah_pengunjung'];

        $tolakAkses = $this->cekKepemilikanPengguna(
            $idPengguna,
            'Akses ditolak. Anda hanya dapat memesan tiket untuk akun sendiri.'
        );
        if ($tolakAkses !== null) {
            return $tolakAkses;
        }

        // Tanggal harus berformat YYYY-MM-DD dan tidak boleh di masa lampau
        $tanggalValid = \DateTime::createFromFormat('Y-m-d', $tanggalKunjungan);
        if ($tanggalValid === false || $tanggalValid->format('Y-m-d') !== $tanggalKunjungan) {
            return $this->kirimGagal(
                'Format tanggal kunjungan harus YYYY-MM-DD.',
                ResponseInterface::HTTP_UNPROCESSABLE_ENTITY
            );
        }

        if ($tanggalKunjungan < PemesananModel::tanggalHariIniWib()) {
            return $this->kirimGagal(
                'Tanggal kunjungan tidak boleh di masa lampau.',
                ResponseInterface::HTTP_UNPROCESSABLE_ENTITY
            );
        }

        $pemesananModel = new PemesananModel();

        try {
            // Transaksi ACID: advisory lock kuota + FOR SHARE harga + fn_buat_kode_pemesanan + insert
            $tiketBaru = $pemesananModel->buatPemesananDenganTransaksi(
                $idPengguna,
                $idDestinasi,
                $tanggalKunjungan,
                $jumlahPengunjung
            );
        } catch (OverflowException $kesalahan) {
            $batasHarian = $pemesananModel->ambilBatasEpassHarian();
            $this->response
                ->setHeader('X-RateLimit-Limit', (string) $batasHarian)
                ->setHeader('X-RateLimit-Remaining', '0');

            return $this->respond([
                'status' => 'gagal',
                'pesan'  => $kesalahan->getMessage(),
                'data'   => [
                    'batas_harian'          => $batasHarian,
                    'jumlah_aktif_hari_ini' => $batasHarian,
                    'sisa_kuota_hari_ini'   => 0,
                ],
            ], ResponseInterface::HTTP_TOO_MANY_REQUESTS);
        } catch (InvalidArgumentException $kesalahan) {
            return $this->kirimGagal($kesalahan->getMessage(), ResponseInterface::HTTP_UNPROCESSABLE_ENTITY);
        } catch (RuntimeException $kesalahan) {
            // Destinasi tidak ada → 404, kegagalan lain di dalam transaksi → 500
            if (str_contains($kesalahan->getMessage(), 'tidak ditemukan')) {
                return $this->kirimGagal($kesalahan->getMessage(), ResponseInterface::HTTP_NOT_FOUND);
            }

            return $this->kirimGagal($kesalahan->getMessage(), ResponseInterface::HTTP_INTERNAL_SERVER_ERROR);
        } catch (Throwable $kesalahan) {
            log_message('error', 'Gagal membuat pemesanan: ' . $kesalahan->getMessage());

            return $this->kirimGagal(
                'Pemesanan gagal diproses oleh database. Silakan coba lagi.',
                ResponseInterface::HTTP_INTERNAL_SERVER_ERROR
            );
        }

        $batasHarian        = $pemesananModel->ambilBatasEpassHarian();
        $jumlahAktifHariIni = $pemesananModel->hitungEpassAktifHariIni($idPengguna);
        $sisaKuotaHariIni   = max(0, $batasHarian - $jumlahAktifHariIni);

        $this->response
            ->setHeader('X-RateLimit-Limit', (string) $batasHarian)
            ->setHeader('X-RateLimit-Remaining', (string) $sisaKuotaHariIni);

        $tiketBaru['total_harga_terformat'] = $this->formatRupiah((int) $tiketBaru['total_harga']);

        return $this->respond([
            'status'       => 'berhasil',
            'pesan'        => 'Tiket berhasil dipesan dengan kode ' . $tiketBaru['kode_pemesanan'] . '.',
            'kuota_harian' => [
                'batas_harian'          => $batasHarian,
                'jumlah_aktif_hari_ini' => $jumlahAktifHariIni,
                'sisa_kuota_hari_ini'   => $sisaKuotaHariIni,
            ],
            'data' => $tiketBaru,
        ], ResponseInterface::HTTP_CREATED);
    }

    // =========================================================================
    // PATCH /api/v1/pemesanan/{kode_atau_id}/batal
    // Membatalkan tiket aktif milik Member lewat Stored Procedure sp_batalkan_pemesanan_member.
    // =========================================================================
    public function batalkan($kodeAtauId = null): ResponseInterface
    {
        $kunci = trim((string) $kodeAtauId);
        $validFormat = $kunci !== '' && (ctype_digit($kunci) || preg_match('/^JSM-[A-Z0-9-]+$/i', $kunci) === 1);
        if (! $validFormat) {
            return $this->kirimGagal('ID atau kode pemesanan tidak valid.', ResponseInterface::HTTP_BAD_REQUEST);
        }

        $pemesananModel = new PemesananModel();
        $tiket          = $pemesananModel->ambilSatuRingkasanBerdasarkanKodeAtauId($kunci);

        if ($tiket === null) {
            return $this->kirimGagal('Tiket tidak ditemukan.', ResponseInterface::HTTP_NOT_FOUND);
        }

        $tolakAkses = $this->cekKepemilikanPengguna(
            (int) $tiket['id_pengguna'],
            'Kamu tidak berhak membatalkan tiket milik pengguna lain.'
        );
        if ($tolakAkses !== null) {
            return $tolakAkses;
        }

        // Baca body JSON opsional dengan aman (permintaan PATCH boleh dikirim tanpa body)
        $inputData = [];
        $isiMentah = trim((string) $this->request->getBody());
        if ($isiMentah !== '') {
            try {
                $inputJson = $this->request->getJSON(true);
                if (is_array($inputJson)) {
                    $inputData = $inputJson;
                }
            } catch (Throwable $kesalahanJson) {
                $inputData = $this->request->getRawInput();
            }
        }

        $idPengirim = (int) ($inputData['id_pengguna'] ?? 0);
        if ($idPengirim > 0 && $idPengirim !== (int) $tiket['id_pengguna']) {
            return $this->kirimGagal(
                'Kamu tidak berhak membatalkan tiket milik pengguna lain.',
                ResponseInterface::HTTP_FORBIDDEN
            );
        }

        // Reservasi hanya bisa dibatalkan selama masih berstatus Aktif (belum melewati tanggal kunjungan).
        if (! empty($tiket['apakah_kadaluarsa']) || ($tiket['status'] ?? '') !== PemesananModel::STATUS_AKTIF) {
            return $this->kirimGagal(
                'Reservasi sudah kadaluarsa karena melewati tanggal kunjungan dan tidak dapat dibatalkan.',
                ResponseInterface::HTTP_CONFLICT
            );
        }

        try {
            // Stored Procedure mengunci baris (FOR UPDATE) dan membatalkan reservasi aktif milik member.
            $tiketTerhapus = $pemesananModel->batalkanPemesananMemberDenganProsedur(
                (int) $tiket['id'],
                (int) $tiket['id_pengguna']
            );
        } catch (DomainException $kesalahan) {
            return $this->kirimGagal(
                $kesalahan->getMessage(),
                ResponseInterface::HTTP_CONFLICT
            );
        } catch (Throwable $kesalahan) {
            log_message('error', 'Gagal membatalkan pemesanan: ' . $kesalahan->getMessage());

            return $this->kirimGagal(
                'Gagal membatalkan reservasi pada server. Silakan coba lagi.',
                ResponseInterface::HTTP_INTERNAL_SERVER_ERROR
            );
        }

        if ($tiketTerhapus === null) {
            return $this->kirimGagal(
                'Tiket tidak ditemukan atau sudah dibatalkan sebelumnya.',
                ResponseInterface::HTTP_NOT_FOUND
            );
        }

        return $this->respond([
            'status' => 'berhasil',
            'pesan'  => 'Reservasi dengan kode ' . $tiket['kode_pemesanan'] . ' berhasil dibatalkan.',
            'data'   => $tiketTerhapus,
        ], ResponseInterface::HTTP_OK);
    }

    // =========================================================================
    // HELPER INTERNAL
    // =========================================================================

    /**
     * Mengambil foto utama beberapa destinasi sekaligus dalam satu query.
     *
     * @param list<int|string> $daftarIdDestinasi
     * @return array<int, string>
     */
    private function ambilPetaFotoDestinasi(array $daftarIdDestinasi): array
    {
        if ($daftarIdDestinasi === []) {
            return [];
        }

        $destinasiModel = new DestinasiModel();
        $barisFoto      = $destinasiModel
            ->select('id, foto_utama')
            ->whereIn('id', $daftarIdDestinasi)
            ->findAll();

        $petaFoto = [];
        foreach ($barisFoto as $baris) {
            $petaFoto[(int) $baris['id']] = (string) ($baris['foto_utama'] ?? '');
        }

        return $petaFoto;
    }

    /**
     * Memformat angka menjadi teks rupiah, contoh: Rp 25.000.
     */
    private function formatRupiah(int $nominal): string
    {
        return 'Rp ' . number_format($nominal, 0, ',', '.');
    }

    /**
     * Memastikan pemesanan hanya diakses atau diubah oleh pemilik akunnya (kecuali admin).
     */
    private function cekKepemilikanPengguna(int $idPenggunaTarget, string $pesanTolak): ?ResponseInterface
    {
        $dataToken = AutentikasiApiController::verifikasiHeaderOtorisasi(
            $this->request->getHeaderLine('Authorization')
        );

        if (
            $dataToken !== null
            && ($dataToken['peran'] ?? '') !== 'admin'
            && (int) $dataToken['id_pengguna'] !== $idPenggunaTarget
        ) {
            return $this->kirimGagal($pesanTolak, ResponseInterface::HTTP_FORBIDDEN);
        }

        return null;
    }

    /**
     * Menyusun respons JSON gagal dengan format seragam.
     */
    private function kirimGagal(string $pesan, int $kodeStatus): ResponseInterface
    {
        return $this->respond([
            'status' => 'gagal',
            'pesan'  => $pesan,
            'data'   => null,
        ], $kodeStatus);
    }
}
