<?php
/**
 * Komponen: Peta Interaktif Hybrid, Multi-Filter Checkbox & Rekomendasi 4 Kelompok Mitra
 * Dipanggil oleh halaman Detail Destinasi (frontend/app/Views/pages/destinasi/detail.php).
 *
 * Halaman dirender cepat terlebih dahulu, lalu JavaScript (js/peta-mitra-hybrid.js) memanggil
 * 4 endpoint proxy /mitra/rekomendasi/{kode} secara paralel memakai Promise.allSettled().
 * Peta Leaflet tersinkronisasi dua arah dengan filter kotak ceklis, radius layanan,
 * jalur rute ke mitra, serta daftar kartu terurut jarak terdekat.
 *
 * Anggota 2 (Brian) — Integrasi Multi-API & Hybrid UI
 *
 * @var string|null               $kota
 * @var array<string, mixed>|null $destinasi
 */

use App\Libraries\LayananApiMitra;

$kotaAktif = trim((string) ($kota ?? ''));
if ($kotaAktif === '' && is_array($destinasi ?? null)) {
    $kotaAktif = trim((string) ($destinasi['kota'] ?? $destinasi['nama_kabupaten_kota'] ?? ''));
}
if ($kotaAktif === '') {
    $kotaAktif = 'Sumatera Utara';
}

$layananMitra    = new LayananApiMitra();
$daftarMitraMeta = $layananMitra->ambilDaftarKonfigurasiMitra();

$lintangMentah    = $destinasi['koordinat']['garis_lintang'] ?? ($destinasi['garis_lintang'] ?? null);
$bujurMentah      = $destinasi['koordinat']['garis_bujur'] ?? ($destinasi['garis_bujur'] ?? null);
$lintangDestinasi = null;
$bujurDestinasi   = null;

if (is_numeric($lintangMentah) && is_numeric($bujurMentah)) {
    $latAngka   = (float) $lintangMentah;
    $lngAngka   = (float) $bujurMentah;
    $rentangSah = is_finite($latAngka) && is_finite($lngAngka)
        && $latAngka >= -90.0 && $latAngka <= 90.0
        && $lngAngka >= -180.0 && $lngAngka <= 180.0
        && $latAngka !== 0.0 && $lngAngka !== 0.0;

    if ($rentangSah) {
        $lintangDestinasi = $latAngka;
        $bujurDestinasi   = $lngAngka;
    }
}

$warnaAksenMitra = [
    'transportasi' => '#7c3aed',
    'kuliner'      => '#ea580c',
    'penginapan'   => '#2563eb',
    'tur_guide'    => '#eab308',
];

$konfigurasiHybrid = [
    'url_proxy_mitra' => base_url('mitra/rekomendasi'),
    'url_proxy_tarif' => base_url('mitra/transportasi/tarif'),
    'url_proxy_rute'  => base_url('mitra/rute'),
    'kota'            => $kotaAktif,
    'batas'           => 12,
    'destinasi'       => [
        'nama'              => trim((string) ($destinasi['nama'] ?? 'Destinasi Wisata Sumatera Utara')),
        'alamat'            => trim((string) ($destinasi['alamat'] ?? '')),
        'kota'              => $kotaAktif,
        'kategori'          => trim((string) ($destinasi['kategori'] ?? 'Wisata Sumut')),
        'harga_tiket'       => (int) ($destinasi['harga_tiket'] ?? 0),
        'label_harga_tiket' => trim((string) ($destinasi['label_harga_tiket'] ?? 'Gratis')),
        'jam_operasional'   => trim((string) ($destinasi['jam_operasional'] ?? 'Informasi jam operasional belum tersedia')),
        'rata_rating'       => (float) ($destinasi['rata_rating'] ?? 0),
        'jumlah_ulasan'     => (int) ($destinasi['jumlah_ulasan'] ?? 0),
        'foto_utama'        => trim((string) ($destinasi['foto_utama'] ?? '')),
        'lat'               => $lintangDestinasi,
        'lng'               => $bujurDestinasi,
    ],
    'daftar_mitra'    => $daftarMitraMeta,
];
?>

<section
    id="bagian-rekomendasi-mitra"
    data-konfigurasi-mitra="<?= esc((string) json_encode($konfigurasiHybrid, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE), 'attr') ?>"
    data-animasi="naik"
    class="mt-12 pt-8 border-t border-surface-variant/50"
    aria-label="Peta Hybrid dan Rekomendasi Layanan Mitra Sumatera Utara"
>
    <!-- Header Seksi Layanan Pendukung Perjalanan -->
    <div>
        <span class="font-label-caps text-label-caps text-primary uppercase inline-flex items-center gap-1.5">
            <span class="material-symbols-outlined text-sm" aria-hidden="true">hub</span>
            Layanan Pendukung &amp; Peta Sekitar
        </span>
        <h2 class="font-headline-md text-headline-md text-on-surface mt-1.5">
            Layanan Mitra Sekitar <?= esc($kotaAktif) ?>
        </h2>
        <p class="font-body-md text-body-md text-on-surface-variant mt-1">
            Centang kategori mitra, atur radius layanan, lalu klik pin di peta atau kartu di bawah untuk melihat informasi lengkap beserta jalur rutenya.
        </p>
    </div>

    <!-- Kontainer Peta Interaktif Hybrid (Leaflet.js) -->
    <div id="peta-hybrid-mitra" class="mt-6 rounded-2xl border border-surface-variant/60 bg-surface-container-lowest p-3 sm:p-4 shadow-sm">
        <div class="flex flex-wrap items-center justify-between gap-2.5 mb-3">
            <div class="flex flex-wrap items-center gap-2 text-xs text-on-surface-variant">
                <label for="pilih-radius-mitra" class="inline-flex items-center gap-1.5 font-semibold text-on-surface">
                    <span class="material-symbols-outlined text-base text-primary" aria-hidden="true">radar</span>
                    <span>Radius Layanan:</span>
                </label>
                <select
                    id="pilih-radius-mitra"
                    class="rounded-lg border border-outline-variant/80 bg-surface-container-lowest px-2.5 py-1.5 text-xs font-semibold text-on-surface tabular-nums focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary"
                >
                    <option value="5">Dalam 5 km</option>
                    <option value="10">Dalam 10 km</option>
                    <option value="25" selected>Dalam 25 km</option>
                    <option value="50">Dalam 50 km</option>
                    <option value="100">Dalam 100 km</option>
                    <option value="semua">Semua Wilayah</option>
                </select>
                <span
                    id="ringkasan-radius-peta"
                    aria-live="polite"
                    class="inline-flex items-center gap-1.5 text-xs font-medium text-on-surface-variant tabular-nums"
                >
                    Memuat layanan di sekitar lokasi...
                </span>
            </div>

            <div class="flex flex-wrap items-center gap-2">
                <button
                    type="button"
                    id="tombol-fokus-destinasi"
                    class="inline-flex items-center gap-1 px-3 py-1.5 rounded-lg border border-outline-variant/80 bg-surface-container-lowest hover:bg-surface-container text-xs font-medium text-on-surface transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary"
                >
                    <span class="material-symbols-outlined text-sm text-tertiary-container" aria-hidden="true">my_location</span>
                    <span>Fokus Destinasi</span>
                </button>
            </div>
        </div>

        <div
            id="kanvas-peta-hybrid"
            tabindex="0"
            class="w-full h-80 sm:h-96 rounded-xl overflow-hidden border border-surface-variant/60 bg-surface-container relative z-0 touch-none focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary"
            role="region"
            aria-label="Peta interaktif destinasi dan layanan mitra"
        ></div>

        <!-- Bilah Informasi Jalur Rute Menuju Mitra (Muncul saat Pin atau Kartu Diklik) -->
        <div
            id="info-jalur-peta"
            class="hidden mt-3 rounded-xl border border-primary/25 bg-[#eef5f6] px-3.5 py-2.5 flex flex-wrap items-center justify-between gap-2.5"
            aria-live="polite"
        ></div>

        <p id="status-peta-hybrid" class="hidden mt-2.5 text-xs text-on-surface-variant flex items-center gap-1.5"></p>
    </div>

    <!-- Filter Kotak Checkbox Multi-Pilih (Bisa Centang 1, Beberapa, atau Semua Kategori) -->
    <div class="mt-6">
        <div class="flex flex-wrap items-center justify-between gap-2 mb-3">
            <span class="text-xs font-semibold text-on-surface-variant">
                Filter Kategori di Peta &amp; Daftar (centang satu atau lebih):
            </span>
            <button
                type="button"
                id="tombol-pilih-semua-mitra"
                class="text-xs font-semibold text-primary hover:underline focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary rounded px-1.5 py-0.5"
            >
                Hapus Semua
            </button>
        </div>

        <div
            role="group"
            aria-label="Pilih satu atau lebih kategori layanan mitra"
            class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-2.5"
        >
            <?php foreach ($daftarMitraMeta as $infoMitra) : ?>
                <?php
                $kodeMitra    = (string) $infoMitra['kode_mitra'];
                $warnaAksen   = $warnaAksenMitra[$kodeMitra] ?? '#00545b';
                $warnaTeksCek = $kodeMitra === 'tur_guide' ? '#1e1b19' : '#ffffff';
                ?>
                <label
                    for="cek-mitra-<?= esc($kodeMitra) ?>"
                    data-kotak-mitra="<?= esc($kodeMitra) ?>"
                    class="filter-mitra-kotak filter-mitra-kotak-aktif"
                    style="--warna-mitra: <?= esc($warnaAksen, 'attr') ?>; --warna-teks-ceklis: <?= esc($warnaTeksCek, 'attr') ?>;"
                >
                    <input
                        type="checkbox"
                        id="cek-mitra-<?= esc($kodeMitra) ?>"
                        value="<?= esc($kodeMitra) ?>"
                        data-filter-mitra="<?= esc($kodeMitra) ?>"
                        checked
                        class="sr-only"
                    />
                    <span class="filter-mitra-ceklis" aria-hidden="true">
                        <span class="material-symbols-outlined text-[14px] leading-none">check</span>
                    </span>
                    <span class="material-symbols-outlined text-base shrink-0 filter-mitra-ikon" aria-hidden="true">
                        <?= esc((string) ($infoMitra['ikon'] ?? 'hub')) ?>
                    </span>
                    <span class="min-w-0 flex-1 truncate font-label-md text-label-md">
                        <?= esc((string) ($infoMitra['nama_layanan'] ?? $kodeMitra)) ?>
                    </span>
                    <span data-jumlah-mitra="<?= esc($kodeMitra) ?>" class="tabular-nums text-xs opacity-80 shrink-0">(…)</span>
                    <span
                        class="w-2 h-2 rounded-full bg-outline-variant animate-pulse shrink-0"
                        data-titik-mitra="<?= esc($kodeMitra) ?>"
                        data-live-api="false"
                        aria-hidden="true"
                    ></span>
                </label>
            <?php endforeach; ?>
        </div>
    </div>

    <!-- Bilah Ringkasan Daftar Terpadu & Form Cek Tarif Transportasi -->
    <div class="mt-5">
        <div
            id="info-status-daftar-mitra"
            class="pb-3 mb-5 border-b border-surface-variant/40 flex flex-wrap items-center justify-between gap-2 text-xs text-on-surface-variant"
            aria-live="polite"
        >
            <span>Memeriksa layanan mitra di sekitar <?= esc($kotaAktif) ?>...</span>
        </div>

        <div id="wadah-form-cek-tarif-mitra" class="hidden mb-6"></div>

        <div id="daftar-kartu-mitra-terpadu" class="grid grid-cols-1 sm:grid-cols-2 gap-5">
            <!-- Skeleton loading sementara sebelum fetch paralel selesai -->
            <div class="sm:col-span-2 rounded-2xl border border-surface-variant/50 bg-surface-container-lowest p-5 animate-pulse">
                <div class="h-4 w-32 bg-surface-container-high rounded mb-3"></div>
                <div class="h-5 w-3/4 bg-surface-container rounded mb-2"></div>
                <div class="h-3.5 w-1/2 bg-surface-container rounded"></div>
            </div>
            <div class="rounded-2xl border border-surface-variant/50 bg-surface-container-lowest p-5 animate-pulse">
                <div class="h-32 w-full bg-surface-container rounded-xl mb-3"></div>
                <div class="h-4 w-2/3 bg-surface-container rounded mb-2"></div>
                <div class="h-3 w-1/2 bg-surface-container rounded"></div>
            </div>
            <div class="rounded-2xl border border-surface-variant/50 bg-surface-container-lowest p-5 animate-pulse">
                <div class="h-32 w-full bg-surface-container rounded-xl mb-3"></div>
                <div class="h-4 w-2/3 bg-surface-container rounded mb-2"></div>
                <div class="h-3 w-1/2 bg-surface-container rounded"></div>
            </div>
        </div>
    </div>
</section>
