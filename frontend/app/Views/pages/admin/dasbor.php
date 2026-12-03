<?= $this->extend('pages/admin/tata_letak') ?>
<?= $this->section('pengantar_halaman') ?>
Ringkasan informasi data reservasi wisatawan, katalog destinasi, ulasan terbaru, dan status layanan API.
<?= $this->endSection() ?>
<?= $this->section('aksi_halaman') ?>
<div class="aksi">
    <a class="tombol tombol-ghost" href="<?= esc(site_url('admin?segarkan=1'), 'attr') ?>">
        <span class="material-symbols-outlined" aria-hidden="true">refresh</span> Perbarui data
    </a>
</div>
<?= $this->endSection() ?>

<?= $this->section('isi') ?>
<?php if ($statistik !== []): ?>
    <?php
    $ringkasanReservasi = is_array($statistik['ringkasan_reservasi'] ?? null)
        ? $statistik['ringkasan_reservasi']
        : [];
    $jumlahAktif      = (int) ($ringkasanReservasi['aktif'] ?? 0);
    $jumlahKadaluarsa = (int) ($ringkasanReservasi['kadaluarsa'] ?? 0);
    $totalReservasi   = (int) ($ringkasanReservasi['total']
        ?? $statistik['total_reservasi']
        ?? ($jumlahAktif + $jumlahKadaluarsa));
    ?>
    <section class="kisi-kpi-utama" aria-label="Statistik Data Reservasi dan Platform JejakSumut">
        <div class="kartu-kpi unggulan">
            <div class="kepala-kpi">
                <span class="label-kpi">Data Reservasi / Minat Kunjungan</span>
                <span class="ikon-kpi" aria-hidden="true">
                    <span class="material-symbols-outlined">confirmation_number</span>
                </span>
            </div>
            <strong class="angka-kpi"><?= esc(number_format($totalReservasi, 0, ',', '.')) ?></strong>
            <div class="kaki-kpi">
                <span><?= esc(number_format($jumlahAktif, 0, ',', '.')) ?> aktif · <?= esc(number_format($jumlahKadaluarsa, 0, ',', '.')) ?> kadaluarsa</span>
            </div>
        </div>

        <a class="kartu-kpi" href="<?= esc(site_url('admin/destinasi'), 'attr') ?>">
            <div class="kepala-kpi">
                <span class="label-kpi">Katalog Destinasi</span>
                <span class="ikon-kpi" aria-hidden="true">
                    <span class="material-symbols-outlined">landscape</span>
                </span>
            </div>
            <strong class="angka-kpi"><?= esc(number_format((int) ($statistik['jumlah_destinasi'] ?? 0), 0, ',', '.')) ?></strong>
            <div class="kaki-kpi">
                <span>Objek wisata Sumut</span>
                <span class="material-symbols-outlined" aria-hidden="true">arrow_forward</span>
            </div>
        </a>

        <div class="kartu-kpi">
            <div class="kepala-kpi">
                <span class="label-kpi">Pengguna Terdaftar</span>
                <span class="ikon-kpi" aria-hidden="true">
                    <span class="material-symbols-outlined">group</span>
                </span>
            </div>
            <strong class="angka-kpi"><?= esc(number_format((int) ($statistik['jumlah_pengguna'] ?? 0), 0, ',', '.')) ?></strong>
            <div class="kaki-kpi">
                <span>Akun terdaftar di platform</span>
            </div>
        </div>
    </section>
<?php else: ?>
    <div class="keadaan-kosong" role="status">
        <h2>Ringkasan belum tersedia</h2>
        <p>Statistik tidak dapat dimuat. Periksa koneksi layanan API, lalu perbarui data.</p>
    </div>
<?php endif ?>

<div class="kisi-dasbor-utama">
    <section class="panel-kartu" aria-labelledby="judul-pemesanan-terbaru">
        <div class="kepala-bagian">
            <div>
                <h2 id="judul-pemesanan-terbaru">Data Reservasi / Minat Kunjungan Terbaru</h2>
                <p class="keterangan-bagian">Informasi reservasi terbaru (hanya baca). Klik baris untuk melihat detail.</p>
            </div>
        </div>

        <?php if (! empty($pemesanan_terbaru)): ?>
            <div class="bungkus-tabel-ringkas" role="region" aria-label="Data reservasi terbaru" tabindex="0">
                <table>
                    <thead>
                        <tr>
                            <th scope="col">Pemesan &amp; Kontak</th>
                            <th scope="col">Destinasi / Layanan</th>
                            <th scope="col">Tanggal Kunjungan</th>
                            <th scope="col">Status</th>
                        </tr>
                    </thead>
                    <tbody>
                        <?php foreach ($pemesanan_terbaru as $pesanan): ?>
                            <?php
                            $infoStatus       = tentukanStatusReservasi($pesanan);
                            $tanggalKunjungan = date('d/m/Y', strtotime((string) ($pesanan['tanggal_kunjungan'] ?? 'now')));
                            $tanggalDibuat    = ! empty($pesanan['dibuat_pada'])
                                ? date('d/m/Y H:i', strtotime((string) $pesanan['dibuat_pada'])) . ' WIB'
                                : '-';
                            $payloadDetail = [
                                'kode'         => (string) ($pesanan['kode_pemesanan'] ?? '-'),
                                'nama'         => (string) ($pesanan['nama_pemesan'] ?? '-'),
                                'kontak'       => (string) ($pesanan['email_pemesan'] ?? '-'),
                                'destinasi'    => (string) ($pesanan['nama_destinasi'] ?? '-'),
                                'kota'         => (string) ($pesanan['nama_kabupaten_kota'] ?? $pesanan['kota_destinasi'] ?? 'Sumatera Utara'),
                                'tanggal'      => $tanggalKunjungan,
                                'jumlah'       => (int) ($pesanan['jumlah_pengunjung'] ?? 1) . ' orang',
                                'status_kode'  => $infoStatus['kode'],
                                'status_label' => $infoStatus['label'],
                                'dibuat'       => $tanggalDibuat,
                            ];
                            ?>
                            <tr class="baris-klik-detail"
                                tabindex="0"
                                role="button"
                                aria-label="Lihat detail reservasi <?= esc((string) ($pesanan['nama_pemesan'] ?? ''), 'attr') ?>"
                                data-detail-reservasi="<?= esc((string) json_encode($payloadDetail, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES), 'attr') ?>">
                                <td>
                                    <strong><?= esc((string) ($pesanan['nama_pemesan'] ?? '-')) ?></strong>
                                    <small><?= esc((string) ($pesanan['email_pemesan'] ?? '-')) ?></small>
                                </td>
                                <td>
                                    <?= esc((string) ($pesanan['nama_destinasi'] ?? '-')) ?>
                                    <small><?= esc((string) (int) ($pesanan['jumlah_pengunjung'] ?? 1)) ?> orang · <?= esc((string) ($pesanan['kode_pemesanan'] ?? '-')) ?></small>
                                </td>
                                <td class="angka"><?= esc($tanggalKunjungan) ?></td>
                                <td>
                                    <span class="status <?= esc($infoStatus['kode'], 'attr') ?>">
                                        <?= esc($infoStatus['label']) ?>
                                    </span>
                                </td>
                            </tr>
                        <?php endforeach ?>
                    </tbody>
                </table>
            </div>
        <?php else: ?>
            <p class="pesan-kosong-halus">Belum ada data reservasi yang tercatat.</p>
        <?php endif ?>
    </section>

    <div class="kolom-kanan-dasbor">
        <section class="panel-kartu" aria-labelledby="judul-koneksi">
            <h2 id="judul-koneksi">Status Layanan API</h2>
            <p class="keterangan-bagian">Backend JejakSumut &amp; 4 API kelompok mitra.</p>
            <ul class="daftar-koneksi">
                <?php $backendAktif = $status_backend['terhubung'] && $status_backend['status_kode'] >= 200 && $status_backend['status_kode'] < 300 ?>
                <li>
                    <div>
                        <strong>JejakSumut Backend</strong>
                        <small><?= esc($status_backend['pesan']) ?></small>
                    </div>
                    <span class="status <?= $backendAktif ? 'aktif' : 'putus' ?>">
                        <?= $backendAktif ? esc($status_backend['waktu_respon_ms']) . ' ms' : 'Offline' ?>
                    </span>
                </li>
                <?php foreach ($status_mitra as $mitra): ?>
                    <li>
                        <div>
                            <strong><?= esc($mitra['nama_layanan']) ?></strong>
                            <small>
                                <?php if ($mitra['url_api'] === ''): ?>URL belum diatur
                                <?php elseif ($mitra['terhubung']): ?>Terhubung langsung
                                <?php else: ?>Cadangan simulasi lokal
                                <?php endif ?>
                            </small>
                        </div>
                        <?php if ($mitra['terhubung']): ?>
                            <span class="status aktif"><?= esc($mitra['waktu_respon_ms']) ?> ms</span>
                        <?php elseif ($mitra['sumber_aktif'] === 'simulasi_fallback'): ?>
                            <span class="status simulasi">Simulasi</span>
                        <?php else: ?>
                            <span class="status putus">Offline</span>
                        <?php endif ?>
                    </li>
                <?php endforeach ?>
            </ul>
        </section>

        <section class="panel-kartu" aria-labelledby="judul-ulasan">
            <div class="kepala-bagian">
                <div>
                    <h2 id="judul-ulasan">Ulasan Terbaru</h2>
                    <p class="keterangan-bagian">Masukan wisatawan pada destinasi.</p>
                </div>
                <a href="<?= esc(site_url('admin/ulasan'), 'attr') ?>">Lihat semua</a>
            </div>
            <?php if ($statistik !== [] && ! empty($statistik['ulasan_terbaru'])): ?>
                <ul class="daftar-koneksi daftar-ringkas">
                    <?php foreach ($statistik['ulasan_terbaru'] as $ulasan): ?>
                        <li>
                            <div>
                                <strong><?= esc($ulasan['nama_destinasi']) ?></strong>
                                <small><?= esc($ulasan['nama_pengguna']) ?></small>
                                <p><?= esc($ulasan['komentar']) ?></p>
                            </div>
                            <span class="status rating" aria-label="Rating <?= esc($ulasan['rating'], 'attr') ?> dari 5">
                                <span class="material-symbols-outlined" aria-hidden="true">star</span>
                                <?= esc($ulasan['rating']) ?>/5
                            </span>
                        </li>
                    <?php endforeach ?>
                </ul>
            <?php else: ?>
                <p class="pesan-kosong-halus">Belum ada ulasan dari wisatawan.</p>
            <?php endif ?>
        </section>
    </div>
</div>

<?= view('pages/admin/modal_detail_reservasi') ?>
<?= $this->endSection() ?>
