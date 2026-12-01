<?php
/**
 * Komponen: Peta Interaktif Hybrid & Rekomendasi Layanan 4 Kelompok Mitra Sumatera Utara
 * Dipanggil oleh halaman Detail Destinasi (frontend/app/Views/pages/destinasi/detail.php).
 *
 * Halaman dirender cepat terlebih dahulu, lalu JavaScript (js/peta-mitra-hybrid.js) memanggil
 * 4 endpoint proxy /mitra/rekomendasi/{kode} secara paralel memakai Promise.allSettled().
 * Peta Leaflet di bagian atas tersinkronisasi dua arah dengan kartu mitra di bawahnya.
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

$layananMitra     = new LayananApiMitra();
$daftarMitraMeta  = $layananMitra->ambilDaftarKonfigurasiMitra();
$kodeTabAwal      = $daftarMitraMeta[0]['kode_mitra'] ?? 'transportasi';

$lintangMentah    = $destinasi['koordinat']['garis_lintang'] ?? ($destinasi['garis_lintang'] ?? null);
$bujurMentah      = $destinasi['koordinat']['garis_bujur'] ?? ($destinasi['garis_bujur'] ?? null);
$lintangDestinasi = null;
$bujurDestinasi   = null;

if (is_numeric($lintangMentah) && is_numeric($bujurMentah)) {
    $latAngka = (float) $lintangMentah;
    $lngAngka = (float) $bujurMentah;
    $rentangSah = is_finite($latAngka) && is_finite($lngAngka)
        && $latAngka >= -90.0 && $latAngka <= 90.0
        && $lngAngka >= -180.0 && $lngAngka <= 180.0
        && ! ($latAngka === 0.0 && $lngAngka === 0.0);

    if ($rentangSah) {
        $lintangDestinasi = $latAngka;
        $bujurDestinasi   = $lngAngka;
    }
}

$konfigurasiHybrid = [
    'url_proxy_mitra' => base_url('mitra/rekomendasi'),
    'url_proxy_tarif' => base_url('mitra/transportasi/tarif'),
    'kota'            => $kotaAktif,
    'batas'           => 3,
    'destinasi'       => [
        'nama'   => trim((string) ($destinasi['nama'] ?? 'Destinasi Wisata Sumatera Utara')),
        'alamat' => trim((string) ($destinasi['alamat'] ?? '')),
        'kota'   => $kotaAktif,
        'lat'    => $lintangDestinasi,
        'lng'    => $bujurDestinasi,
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
    <div class="flex flex-col sm:flex-row sm:items-end justify-between gap-3">
        <div>
            <span class="font-label-caps text-label-caps text-primary uppercase inline-flex items-center gap-1.5">
                <span class="material-symbols-outlined text-sm" aria-hidden="true">hub</span>
                Layanan Pendukung &amp; Peta Sekitar
            </span>
            <h2 class="font-headline-md text-headline-md text-on-surface mt-1.5">
                Layanan Mitra Sekitar <?= esc($kotaAktif) ?>
            </h2>
            <p class="font-body-md text-body-md text-on-surface-variant mt-1">
                Klik pin di peta atau pilih kartu layanan di bawah untuk melihat lokasi penginapan, transportasi, kuliner, dan pemandu wisata.
            </p>
        </div>

        <span
            id="indikator-muat-mitra"
            class="inline-flex items-center gap-1.5 text-xs font-medium text-on-surface-variant px-3 py-1.5 rounded-full bg-surface-container shrink-0 self-start sm:self-auto tabular-nums"
            aria-live="polite"
        >
            <span class="w-2 h-2 rounded-full bg-primary animate-pulse" aria-hidden="true"></span>
            <span>Memuat 4 layanan mitra...</span>
        </span>
    </div>

    <!-- Kontainer Peta Interaktif Hybrid (Leaflet.js) -->
    <div id="peta-hybrid-mitra" class="mt-6 rounded-2xl border border-surface-variant/60 bg-surface-container-lowest p-3 sm:p-4 shadow-sm">
        <div class="flex flex-wrap items-center justify-between gap-2 mb-3">
            <div class="flex flex-wrap items-center gap-x-4 gap-y-1.5 text-xs text-on-surface-variant">
                <span class="inline-flex items-center gap-1.5 font-semibold text-on-surface">
                    <span class="w-2.5 h-2.5 rounded-full bg-[#b53801]" aria-hidden="true"></span>
                    <span>Destinasi</span>
                </span>
                <span class="inline-flex items-center gap-1.5">
                    <span class="w-2.5 h-2.5 rounded-full bg-[#00545b]" aria-hidden="true"></span>
                    <span>Transportasi</span>
                </span>
                <span class="inline-flex items-center gap-1.5">
                    <span class="w-2.5 h-2.5 rounded-full bg-[#d97706]" aria-hidden="true"></span>
                    <span>Kuliner</span>
                </span>
                <span class="inline-flex items-center gap-1.5">
                    <span class="w-2.5 h-2.5 rounded-full bg-[#3b6843]" aria-hidden="true"></span>
                    <span>Penginapan</span>
                </span>
                <span class="inline-flex items-center gap-1.5">
                    <span class="w-2.5 h-2.5 rounded-full bg-[#4b5563]" aria-hidden="true"></span>
                    <span>Tur Guide</span>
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
                <button
                    type="button"
                    id="tombol-tampilkan-semua-pin"
                    class="inline-flex items-center gap-1 px-3 py-1.5 rounded-lg border border-primary/50 text-primary hover:bg-primary hover:text-on-primary text-xs font-semibold transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary"
                >
                    <span class="material-symbols-outlined text-sm" aria-hidden="true">zoom_out_map</span>
                    <span>Semua Pin</span>
                </button>
            </div>
        </div>

        <div
            id="kanvas-peta-hybrid"
            class="w-full h-80 sm:h-96 rounded-xl overflow-hidden border border-surface-variant/60 bg-surface-container relative z-0"
            role="region"
            aria-label="Peta interaktif destinasi dan layanan mitra"
        ></div>

        <p id="status-peta-hybrid" class="hidden mt-2.5 text-xs text-on-surface-variant flex items-center gap-1.5"></p>
    </div>

    <!-- Navigasi 4 Tab Layanan Mitra (Di Bawah Peta — Mode Hybrid) -->
    <div role="tablist" aria-label="Pilih kategori layanan mitra" class="flex flex-wrap gap-2 mt-6">
        <?php foreach ($daftarMitraMeta as $infoMitra) : ?>
            <?php
            $kodeMitra       = (string) $infoMitra['kode_mitra'];
            $apakahTabAktif  = ($kodeMitra === $kodeTabAwal);
            $kelasTombol     = $apakahTabAktif
                ? 'bg-primary text-on-primary shadow-sm'
                : 'bg-surface-container text-on-surface-variant hover:bg-surface-container-high hover:text-on-surface';
            ?>
            <button
                type="button"
                role="tab"
                id="tab-mitra-<?= esc($kodeMitra) ?>"
                aria-controls="panel-mitra-<?= esc($kodeMitra) ?>"
                aria-selected="<?= $apakahTabAktif ? 'true' : 'false' ?>"
                data-tab-mitra="<?= esc($kodeMitra) ?>"
                class="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl font-label-md text-label-md transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary <?= esc($kelasTombol) ?>"
            >
                <span class="material-symbols-outlined text-base" aria-hidden="true"><?= esc((string) ($infoMitra['ikon'] ?? 'hub')) ?></span>
                <span><?= esc((string) ($infoMitra['nama_layanan'] ?? $kodeMitra)) ?></span>
                <span data-jumlah-mitra="<?= esc($kodeMitra) ?>" class="tabular-nums text-xs opacity-80">(…)</span>
                <span
                    class="w-2 h-2 rounded-full bg-outline-variant animate-pulse"
                    data-titik-mitra="<?= esc($kodeMitra) ?>"
                    data-live-api="false"
                    aria-hidden="true"
                ></span>
            </button>
        <?php endforeach; ?>
    </div>

    <!-- Panel Daftar Kartu Setiap Kategori Mitra (Terisi Otomatis oleh Promise.allSettled) -->
    <?php foreach ($daftarMitraMeta as $infoMitra) : ?>
        <?php
        $kodeMitra        = (string) $infoMitra['kode_mitra'];
        $apakahPanelAktif = ($kodeMitra === $kodeTabAwal);
        $kelasHiddenPanel = $apakahPanelAktif ? '' : 'hidden';
        ?>
        <div
            role="tabpanel"
            id="panel-mitra-<?= esc($kodeMitra) ?>"
            aria-labelledby="tab-mitra-<?= esc($kodeMitra) ?>"
            data-panel-mitra="<?= esc($kodeMitra) ?>"
            class="mt-5 <?= esc($kelasHiddenPanel) ?>"
        >
            <div class="pb-3 mb-5 border-b border-surface-variant/40">
                <p data-deskripsi-mitra="<?= esc($kodeMitra) ?>" class="font-body-sm text-body-sm text-on-surface-variant">
                    Memeriksa layanan <?= esc((string) ($infoMitra['nama_layanan'] ?? $kodeMitra)) ?> di sekitar <?= esc($kotaAktif) ?>...
                </p>
            </div>

            <?php if ($kodeMitra === 'transportasi') : ?>
                <div id="wadah-form-cek-tarif-mitra" class="hidden mb-6"></div>
            <?php endif; ?>

            <div data-daftar-kartu-mitra="<?= esc($kodeMitra) ?>" class="grid grid-cols-1 sm:grid-cols-2 gap-5">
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
    <?php endforeach; ?>
</section>
