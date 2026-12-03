<?php

namespace App\Controllers\Admin;

use CodeIgniter\HTTP\RedirectResponse;

class PemesananAdminController extends BasisAdminController
{
    public function index(): string
    {
        $statusMentah = strtolower(trim((string) ($this->request->getGet('status') ?? '')));
        $status       = in_array($statusMentah, ['aktif', 'kadaluarsa'], true) ? $statusMentah : '';
        $kataKunci    = trim((string) ($this->request->getGet('cari') ?? ''));
        $urutan       = trim((string) ($this->request->getGet('urut') ?? 'terbaru'));

        $parameterApi = [
            'halaman' => $this->nomorHalaman(),
            'status'  => $status,
            'cari'    => $kataKunci,
            'urut'    => $urutan,
        ];

        $hasil = $this->layananApi->kirimGet('/admin/pemesanan', $parameterApi);

        return view('pages/admin/pemesanan', [
            'judul_halaman'    => 'Data Reservasi',
            'pesan_api'        => $hasil['pesan_error'],
            'ringkasan'        => $hasil['data']['ringkasan'] ?? [],
            'daftar_pemesanan' => $hasil['data']['daftar'] ?? [],
            'paginasi'         => $hasil['data']['paginasi'] ?? [],
            'filter_status'    => $status,
            'kata_kunci'       => $kataKunci,
            'urutan'           => $urutan,
        ]);
    }

    public function ulasan(): string
    {
        $hasil = $this->layananApi->kirimGet('/admin/ulasan', ['halaman' => $this->nomorHalaman()]);

        return view('pages/admin/ulasan', [
            'judul_halaman' => 'Moderasi ulasan',
            'pesan_api' => $hasil['pesan_error'],
            'daftar_ulasan' => $hasil['data']['daftar'] ?? [],
            'paginasi' => $hasil['data']['paginasi'] ?? [],
        ]);
    }

    public function hapusUlasan(int $id): RedirectResponse
    {
        $hasil = $this->layananApi->kirimDelete('/ulasan/' . $id);

        return $this->hasilAksi($hasil, 'admin/ulasan');
    }
}
