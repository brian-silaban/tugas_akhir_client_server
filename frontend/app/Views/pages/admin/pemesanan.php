<?= $this->extend('pages/admin/tata_letak') ?>
<?= $this->section('pengantar_halaman') ?>
Informasi data reservasi kunjungan wisatawan (hanya baca). Klik baris untuk melihat detail lengkap.
<?= $this->endSection() ?>
<?= $this->section('isi') ?>
<?php
$filterStatusTerpilih = in_array(($filter_status ?? ''), ['aktif', 'kadaluarsa'], true) ? $filter_status : '';
$kataKunciAktif       = (string) ($kata_kunci ?? '');
$urutanAktif          = (string) ($urutan ?? 'terbaru');

$opsiFilterStatus = [
    ''           => 'Semua',
    'aktif'      => 'Aktif',
    'kadaluarsa' => 'Kadaluarsa',
];

$opsiUrutan = [
    'terbaru'      => 'Terbaru dibuat',
    'terlama'      => 'Terlama dibuat',
    'nama_asc'     => 'Nama pemesan (A-Z)',
    'nama_desc'    => 'Nama pemesan (Z-A)',
    'tanggal_desc' => 'Tanggal kunjungan (terbaru)',
    'tanggal_asc'  => 'Tanggal kunjungan (terlama)',
    'status_asc'   => 'Status (Aktif dulu)',
    'status_desc'  => 'Status (Kadaluarsa dulu)',
];

$totalReservasi   = (int) ($ringkasan['total'] ?? ($paginasi['total_data'] ?? 0));
$jumlahAktif      = (int) ($ringkasan['aktif'] ?? 0);
$jumlahKadaluarsa = (int) ($ringkasan['kadaluarsa'] ?? 0);
?>

<!-- Ringkasan Jumlah Reservasi Tanpa Nominal Uang -->
<section class="ringkasan-reservasi" aria-label="Ringkasan jumlah reservasi">
    <div class="kartu-ringkas">
        <span>Total Reservasi</span>
        <strong class="angka"><?= esc(number_format($totalReservasi, 0, ',', '.')) ?></strong>
    </div>
    <div class="kartu-ringkas">
        <span>Aktif</span>
        <strong class="angka status-teks-aktif"><?= esc(number_format($jumlahAktif, 0, ',', '.')) ?></strong>
    </div>
    <div class="kartu-ringkas">
        <span>Kadaluarsa</span>
        <strong class="angka status-teks-kadaluarsa"><?= esc(number_format($jumlahKadaluarsa, 0, ',', '.')) ?></strong>
    </div>
</section>

<div class="bilah bilah-reservasi">
    <form method="get" action="<?= esc(site_url('admin/pemesanan'), 'attr') ?>" class="form-filter-reservasi">
        <div class="grup-filter">
            <label for="cari-reservasi">Cari Data</label>
            <input
                type="search"
                id="cari-reservasi"
                name="cari"
                value="<?= esc($kataKunciAktif, 'attr') ?>"
                placeholder="Nama pemesan, email, kode, atau destinasi..."
            />
        </div>

        <div class="grup-filter">
            <label for="filter-status">Status</label>
            <select id="filter-status" name="status">
                <?php foreach ($opsiFilterStatus as $nilai => $label): ?>
                    <option value="<?= esc($nilai, 'attr') ?>" <?= $filterStatusTerpilih === $nilai ? 'selected' : '' ?>>
                        <?= esc($label) ?>
                    </option>
                <?php endforeach ?>
            </select>
        </div>

        <div class="grup-filter">
            <label for="urut-reservasi">Urutkan</label>
            <select id="urut-reservasi" name="urut">
                <?php foreach ($opsiUrutan as $nilai => $label): ?>
                    <option value="<?= esc($nilai, 'attr') ?>" <?= $urutanAktif === $nilai ? 'selected' : '' ?>>
                        <?= esc($label) ?>
                    </option>
                <?php endforeach ?>
            </select>
        </div>

        <div class="aksi">
            <button class="tombol tombol-utama" type="submit">Terapkan</button>
            <a class="tombol tombol-ghost" href="<?= esc(site_url('admin/pemesanan'), 'attr') ?>">Reset</a>
        </div>
    </form>

    <?php if (! $pesan_api): ?>
        <p><?= esc($paginasi['total_data'] ?? 0) ?> data reservasi ditampilkan</p>
    <?php endif ?>
</div>

<div class="bungkus-tabel" role="region" aria-label="Informasi data reservasi wisatawan" tabindex="0">
    <table>
        <thead>
            <tr>
                <th scope="col">Kode &amp; Dibuat</th>
                <th scope="col">Pemesan &amp; Kontak</th>
                <th scope="col">Destinasi / Layanan</th>
                <th scope="col">Tanggal Kunjungan</th>
                <th scope="col">Status</th>
            </tr>
        </thead>
        <tbody>
            <?php foreach ($daftar_pemesanan as $pemesanan): ?>
                <?php
                $infoStatus       = tentukanStatusReservasi($pemesanan);
                $tanggalKunjungan = date('d/m/Y', strtotime((string) ($pemesanan['tanggal_kunjungan'] ?? 'now')));
                $tanggalDibuat    = ! empty($pemesanan['dibuat_pada'])
                    ? date('d/m/Y H:i', strtotime((string) $pemesanan['dibuat_pada'])) . ' WIB'
                    : '-';
                $payloadDetail = [
                    'kode'         => (string) ($pemesanan['kode_pemesanan'] ?? '-'),
                    'nama'         => (string) ($pemesanan['nama_pemesan'] ?? '-'),
                    'kontak'       => (string) ($pemesanan['email_pemesan'] ?? '-'),
                    'destinasi'    => (string) ($pemesanan['nama_destinasi'] ?? '-'),
                    'kota'         => (string) ($pemesanan['nama_kabupaten_kota'] ?? $pemesanan['kota_destinasi'] ?? 'Sumatera Utara'),
                    'tanggal'      => $tanggalKunjungan,
                    'jumlah'       => (int) ($pemesanan['jumlah_pengunjung'] ?? 1) . ' orang',
                    'status_kode'  => $infoStatus['kode'],
                    'status_label' => $infoStatus['label'],
                    'dibuat'       => $tanggalDibuat,
                ];
                ?>
                <tr class="baris-klik-detail"
                    tabindex="0"
                    role="button"
                    aria-label="Lihat detail reservasi <?= esc((string) ($pemesanan['kode_pemesanan'] ?? ''), 'attr') ?>"
                    data-detail-reservasi="<?= esc((string) json_encode($payloadDetail, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES), 'attr') ?>">
                    <th scope="row" class="angka">
                        <?= esc((string) ($pemesanan['kode_pemesanan'] ?? '-')) ?>
                        <small>Dibuat <?= esc($tanggalDibuat) ?></small>
                    </th>
                    <td>
                        <strong><?= esc((string) ($pemesanan['nama_pemesan'] ?? '-')) ?></strong>
                        <small><?= esc((string) ($pemesanan['email_pemesan'] ?? '-')) ?></small>
                    </td>
                    <td>
                        <?= esc((string) ($pemesanan['nama_destinasi'] ?? '-')) ?>
                        <small><?= esc((string) (int) ($pemesanan['jumlah_pengunjung'] ?? 1)) ?> orang · <?= esc((string) ($pemesanan['nama_kabupaten_kota'] ?? $pemesanan['kota_destinasi'] ?? 'Sumatera Utara')) ?></small>
                    </td>
                    <td class="angka"><?= esc($tanggalKunjungan) ?></td>
                    <td>
                        <span class="status <?= esc($infoStatus['kode'], 'attr') ?>">
                            <?= esc($infoStatus['label']) ?>
                        </span>
                    </td>
                </tr>
            <?php endforeach ?>
            <?php if ($daftar_pemesanan === []): ?>
                <tr><td colspan="5"><?= $pesan_api ? 'Data gagal dimuat.' : 'Tidak ada reservasi yang sesuai dengan pencarian atau filter.' ?></td></tr>
            <?php endif ?>
        </tbody>
    </table>
</div>

<?= view('pages/admin/paginasi', [
    'paginasi'       => $paginasi,
    'rute_paginasi'  => 'admin/pemesanan',
    'query_paginasi' => array_filter([
        'status' => $filterStatusTerpilih,
        'cari'   => $kataKunciAktif,
        'urut'   => $urutanAktif !== 'terbaru' ? $urutanAktif : '',
    ], static fn ($nilai): bool => $nilai !== ''),
]) ?>

<?= view('pages/admin/modal_detail_reservasi') ?>
<?= $this->endSection() ?>
