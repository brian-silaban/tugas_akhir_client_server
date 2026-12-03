<?php

namespace App\Controllers\Api;

use App\Models\UlasanModel;
use CodeIgniter\HTTP\ResponseInterface;
use CodeIgniter\RESTful\ResourceController;
use InvalidArgumentException;
use RuntimeException;
use Throwable;

/**
 * API Controller modul Ulasan & Rating Bintang JejakSumut.
 * Penyimpanan ulasan berjalan di dalam transaksi ACID; kolom rata_rating dan
 * jumlah_ulasan di tabel destinasi diperbarui oleh Trigger trg_sinkronkan_rating_destinasi.
 *
 * Anggota 4 — Sistem Ulasan & Rating (1–5 Bintang)
 */
class UlasanApiController extends ResourceController
{
    protected $format = 'json';

    // =========================================================================
    // GET /api/v1/ulasan?id_destinasi=X
    // Daftar ulasan untuk satu destinasi beserta nama pengulas.
    // =========================================================================
    public function index(): ResponseInterface
    {
        $idDestinasi = $this->request->getGet('id_destinasi');

        if (empty($idDestinasi) || ! is_numeric($idDestinasi)) {
            return $this->kirimGagal(
                'Parameter id_destinasi wajib disertakan dan berupa angka.',
                ResponseInterface::HTTP_UNPROCESSABLE_ENTITY
            );
        }

        $halamanInput = $this->request->getGet('halaman');
        $batasInput   = $this->request->getGet('batas');

        $halaman = is_numeric($halamanInput) ? max(1, (int) $halamanInput) : 1;
        $batas   = is_numeric($batasInput) ? (int) $batasInput : 4;
        if ($batas < 1) {
            $batas = 4;
        }
        if ($batas > 100) {
            $batas = 100;
        }

        $ulasanModel  = new UlasanModel();
        $ringkasan    = $ulasanModel->ambilRingkasanRatingDestinasi((int) $idDestinasi);
        $totalHalaman = $ringkasan['jumlah_ulasan'] > 0 ? (int) ceil($ringkasan['jumlah_ulasan'] / $batas) : 1;
        $halaman      = min($halaman, $totalHalaman);
        $offset       = ($halaman - 1) * $batas;
        $daftarUlasan = $ulasanModel->ambilDaftarUlasanDestinasi((int) $idDestinasi, $batas, $offset);

        return $this->respond([
            'status'        => 'berhasil',
            'pesan'         => 'Daftar ulasan berhasil diambil.',
            'jumlah_ulasan' => $ringkasan['jumlah_ulasan'],
            'rata_rating'   => $ringkasan['rata_rating'],
            'paginasi'      => [
                'halaman_sekarang'  => $halaman,
                'batas_per_halaman' => $batas,
                'total_data'        => $ringkasan['jumlah_ulasan'],
                'total_halaman'     => $totalHalaman,
            ],
            'data'          => $daftarUlasan,
        ], ResponseInterface::HTTP_OK);
    }

    // =========================================================================
    // POST /api/v1/ulasan
    // Menyimpan ulasan baru lewat transaksi ACID di UlasanModel.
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
        $fieldWajib = ['id_pengguna', 'id_destinasi', 'rating', 'komentar'];
        foreach ($fieldWajib as $namaField) {
            if (! isset($inputData[$namaField]) || (string) $inputData[$namaField] === '') {
                return $this->kirimGagal(
                    'Field ' . $namaField . ' wajib diisi.',
                    ResponseInterface::HTTP_UNPROCESSABLE_ENTITY
                );
            }
        }

        $idPengguna  = (int) $inputData['id_pengguna'];
        $idDestinasi = (int) $inputData['id_destinasi'];
        $nilaiRating = (int) $inputData['rating'];
        $isiKomentar = trim((string) $inputData['komentar']);

        // Pastikan pengguna hanya menulis ulasan atas nama akunnya sendiri (kecuali admin)
        $dataToken = AutentikasiApiController::verifikasiHeaderOtorisasi(
            $this->request->getHeaderLine('Authorization')
        );
        if (
            $dataToken !== null
            && ($dataToken['peran'] ?? '') !== 'admin'
            && (int) $dataToken['id_pengguna'] !== $idPengguna
        ) {
            return $this->kirimGagal(
                'Akses ditolak. Anda hanya dapat mengirim ulasan menggunakan akun sendiri.',
                ResponseInterface::HTTP_FORBIDDEN
            );
        }

        if ($nilaiRating < 1 || $nilaiRating > 5) {
            return $this->kirimGagal(
                'Rating harus berupa angka antara 1 sampai 5.',
                ResponseInterface::HTTP_UNPROCESSABLE_ENTITY
            );
        }

        // Komentar minimal 10 karakter agar tidak berisi spam satu kata
        if (mb_strlen($isiKomentar) < 10) {
            return $this->kirimGagal(
                'Komentar ulasan minimal 10 karakter.',
                ResponseInterface::HTTP_UNPROCESSABLE_ENTITY
            );
        }

        $ulasanModel = new UlasanModel();

        // Satu pengguna hanya boleh mengulas satu destinasi sekali
        $ulasanLama = $ulasanModel
            ->where('id_pengguna', $idPengguna)
            ->where('id_destinasi', $idDestinasi)
            ->first();

        if ($ulasanLama !== null) {
            return $this->kirimGagal(
                'Kamu sudah pernah mengulas destinasi wisata ini.',
                ResponseInterface::HTTP_CONFLICT
            );
        }

        try {
            // Transaksi ACID: insert ulasan → Trigger memperbarui rating destinasi → commit/rollback
            $hasilSimpan = $ulasanModel->simpanUlasanDenganTransaksi(
                $idPengguna,
                $idDestinasi,
                $nilaiRating,
                $isiKomentar
            );
        } catch (InvalidArgumentException $kesalahan) {
            return $this->kirimGagal($kesalahan->getMessage(), ResponseInterface::HTTP_UNPROCESSABLE_ENTITY);
        } catch (RuntimeException $kesalahan) {
            if (str_contains($kesalahan->getMessage(), 'tidak ditemukan')) {
                return $this->kirimGagal($kesalahan->getMessage(), ResponseInterface::HTTP_NOT_FOUND);
            }

            return $this->kirimGagal($kesalahan->getMessage(), ResponseInterface::HTTP_INTERNAL_SERVER_ERROR);
        } catch (Throwable $kesalahan) {
            log_message('error', 'Gagal menyimpan ulasan: ' . $kesalahan->getMessage());

            return $this->kirimGagal(
                'Ulasan gagal disimpan oleh database. Silakan coba lagi.',
                ResponseInterface::HTTP_INTERNAL_SERVER_ERROR
            );
        }

        return $this->respond([
            'status' => 'berhasil',
            'pesan'  => 'Ulasan tersimpan. Terima kasih sudah berbagi pengalaman.',
            'data'   => $hasilSimpan,
        ], ResponseInterface::HTTP_CREATED);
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
