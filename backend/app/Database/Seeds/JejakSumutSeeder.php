<?php

namespace App\Database\Seeds;

use CodeIgniter\Database\Seeder;
use RuntimeException;

class JejakSumutSeeder extends Seeder
{
    /**
     * Menjalankan pengisian data real JejakSumut (Sumatera Utara) secara idempotent.
     */
    public function run()
    {
        $jalurDataset = APPPATH . 'Database/Seeds/data/wisata_sumut_lengkap.json';
        if (! is_file($jalurDataset)) {
            throw new RuntimeException('File dataset wisata Sumatera Utara tidak ditemukan: ' . $jalurDataset);
        }

        $isiJson = file_get_contents($jalurDataset);
        $dataset = json_decode((string) $isiJson, true);
        if (! is_array($dataset) || empty($dataset['objek_wisata']) || empty($dataset['kabupaten_kota'])) {
            throw new RuntimeException('Format file dataset wisata_sumut_lengkap.json tidak valid.');
        }

        $waktuSekarang = date('Y-m-d H:i:s');

        // Pengisian akun member awal menggunakan koneksi default (jejaksumut_app_publik)
        $this->isiPenggunaAwal($waktuSekarang);

        // Gunakan grup koneksi 'admin' jika tersedia untuk menyinkronkan data master destinasi
        $konfigurasiDb = config('Database');
        $koneksiAwal   = $this->db;
        if (! empty($konfigurasiDb->admin)) {
            $this->db = \Config\Database::connect('admin');
        }

        try {
            $this->isiKabupatenKota($dataset['kabupaten_kota']);
            $petaKategori = $this->isiKategoriWisata($waktuSekarang);
            $petaFasilitas = $this->isiMasterFasilitas($dataset['objek_wisata']);
            $this->isiDestinasiDanRelasi($dataset['objek_wisata'], $petaKategori, $petaFasilitas, $waktuSekarang);
            $this->sinkronkanSequencePostgres();
        } finally {
            $this->db = $koneksiAwal;
        }
    }

    /**
     * Mengisi akun awal secara idempotent.
     */
    private function isiPenggunaAwal(string $waktuSekarang): void
    {
        $daftarPengguna = [
            [
                'nama'            => 'Raka Pratama',
                'email'           => 'raka@jejaksumut.id',
                'kata_sandi'      => password_hash('member123', PASSWORD_DEFAULT),
                'peran'           => 'member',
                'foto_profil'     => null,
                'dibuat_pada'     => $waktuSekarang,
                'diperbarui_pada' => $waktuSekarang,
            ],
            [
                'nama'            => 'Nadia Kusuma',
                'email'           => 'nadia@jejaksumut.id',
                'kata_sandi'      => password_hash('member123', PASSWORD_DEFAULT),
                'peran'           => 'member',
                'foto_profil'     => null,
                'dibuat_pada'     => $waktuSekarang,
                'diperbarui_pada' => $waktuSekarang,
            ],
        ];

        // Akun admin baru hanya dibuat bila operator memasok kata sandi sendiri.
        $kataSandiAdmin = (string) env('JEJAKSUMUT_KATA_SANDI_ADMIN_AWAL', '');
        if ($kataSandiAdmin !== '') {
            if (strlen($kataSandiAdmin) < 16) {
                throw new \InvalidArgumentException('Kata sandi admin awal minimal 16 karakter.');
            }

            $daftarPengguna[] = [
                'nama'            => 'Admin JejakSumut',
                'email'           => 'admin@jejaksumut.id',
                'kata_sandi'      => password_hash($kataSandiAdmin, PASSWORD_DEFAULT),
                'peran'           => 'admin',
                'foto_profil'     => null,
                'dibuat_pada'     => $waktuSekarang,
                'diperbarui_pada' => $waktuSekarang,
            ];
        }

        $barisExisting = $this->db->table('pengguna')->select('email')->get()->getResultArray();
        $emailTerdaftar = array_flip(array_column($barisExisting, 'email'));

        $penggunaBaru = [];
        foreach ($daftarPengguna as $pengguna) {
            if (! isset($emailTerdaftar[$pengguna['email']])) {
                $penggunaBaru[] = $pengguna;
            }
        }

        if ($penggunaBaru !== []) {
            $this->db->table('pengguna')->insertBatch($penggunaBaru);
        }
    }

    /**
     * Mengisi 33 kabupaten/kota di Provinsi Sumatera Utara secara idempotent.
     */
    private function isiKabupatenKota(array $dataKabupaten): void
    {
        $barisExisting = $this->db->table('kabupaten_kota')->select('kode_kabupaten')->get()->getResultArray();
        $kodeTerdaftar = array_flip(array_column($barisExisting, 'kode_kabupaten'));

        $kabupatenBaru = [];
        foreach ($dataKabupaten as $wilayah) {
            $kode = (string) $wilayah['kode_kabupaten'];
            if (! isset($kodeTerdaftar[$kode])) {
                $kabupatenBaru[] = [
                    'kode_kabupaten'      => $kode,
                    'nama_kabupaten_kota' => (string) $wilayah['nama_kabupaten_kota'],
                    'jenis_daerah'        => (string) $wilayah['jenis_daerah'],
                    'ibu_kota'            => (string) $wilayah['ibu_kota'],
                ];
            }
        }

        if ($kabupatenBaru !== []) {
            $this->db->table('kabupaten_kota')->insertBatch($kabupatenBaru);
        }
    }

    /**
     * Mengisi 6 kategori wisata Sumatera Utara dan mengembalikan peta nama => id.
     *
     * @return array<string, int>
     */
    private function isiKategoriWisata(string $waktuSekarang): array
    {
        $daftarKategori = [
            [
                'id'              => 1,
                'nama'            => 'Wisata Alam',
                'slug'            => 'wisata-alam',
                'deskripsi'       => 'Air terjun, danau, gunung, bukit, gua, pemandian alam, hutan wisata, dan sungai.',
                'dibuat_pada'     => $waktuSekarang,
                'diperbarui_pada' => $waktuSekarang,
            ],
            [
                'id'              => 2,
                'nama'            => 'Wisata Bahari & Pantai',
                'slug'            => 'wisata-bahari-pantai',
                'deskripsi'       => 'Pantai, pulau wisata, terumbu karang, dan spot selancar/snorkeling.',
                'dibuat_pada'     => $waktuSekarang,
                'diperbarui_pada' => $waktuSekarang,
            ],
            [
                'id'              => 3,
                'nama'            => 'Wisata Budaya & Sejarah',
                'slug'            => 'wisata-budaya-sejarah',
                'deskripsi'       => 'Candi, situs arkeologi, istana, museum, rumah adat, monumen, dan cagar budaya.',
                'dibuat_pada'     => $waktuSekarang,
                'diperbarui_pada' => $waktuSekarang,
            ],
            [
                'id'              => 4,
                'nama'            => 'Wisata Religi',
                'slug'            => 'wisata-religi',
                'deskripsi'       => 'Masjid bersejarah, gereja bersejarah/bukit doa, vihara, pagoda, dan kuil.',
                'dibuat_pada'     => $waktuSekarang,
                'diperbarui_pada' => $waktuSekarang,
            ],
            [
                'id'              => 5,
                'nama'            => 'Wisata Buatan & Edukasi',
                'slug'            => 'wisata-buatan-edukasi',
                'deskripsi'       => 'Taman kota, taman rekreasi, kebun binatang, agrowisata, waterpark, dan spot edukasi.',
                'dibuat_pada'     => $waktuSekarang,
                'diperbarui_pada' => $waktuSekarang,
            ],
            [
                'id'              => 6,
                'nama'            => 'Desa Wisata',
                'slug'            => 'desa-wisata',
                'deskripsi'       => 'Desa wisata resmi terdaftar Kemenpar/Disbudparekraf (Rintisan, Berkembang, Maju, Mandiri).',
                'dibuat_pada'     => $waktuSekarang,
                'diperbarui_pada' => $waktuSekarang,
            ],
        ];

        $barisExisting = $this->db->table('kategori')->select('id, slug')->get()->getResultArray();
        $slugTerdaftar = array_flip(array_column($barisExisting, 'slug'));

        $kategoriBaru = [];
        foreach ($daftarKategori as $kategori) {
            if (! isset($slugTerdaftar[$kategori['slug']])) {
                $kategoriBaru[] = $kategori;
            }
        }

        if ($kategoriBaru !== []) {
            $this->db->table('kategori')->insertBatch($kategoriBaru);
        }

        $semuaKategori = $this->db->table('kategori')->select('id, nama')->get()->getResultArray();
        $petaKategori  = [];
        foreach ($semuaKategori as $baris) {
            $petaKategori[$baris['nama']] = (int) $baris['id'];
        }

        return $petaKategori;
    }

    /**
     * Mengisi 17 master fasilitas aktif dan mengembalikan peta nama => id.
     *
     * @return array<string, int>
     */
    private function isiMasterFasilitas(array $daftarObjek): array
    {
        $fasilitasUnik = [];
        foreach ($daftarObjek as $objek) {
            foreach ($this->saringFasilitasAktif($objek['fasilitas'] ?? []) as $namaFasilitas) {
                $fasilitasUnik[$namaFasilitas] = $this->buatSlug($namaFasilitas);
            }
        }

        $barisExisting = $this->db->table('fasilitas')->select('nama')->get()->getResultArray();
        $namaTerdaftar = array_flip(array_column($barisExisting, 'nama'));

        $fasilitasBaru = [];
        foreach ($fasilitasUnik as $nama => $slug) {
            if (! isset($namaTerdaftar[$nama])) {
                $fasilitasBaru[] = [
                    'nama' => $nama,
                    'slug' => $slug,
                ];
            }
        }

        if ($fasilitasBaru !== []) {
            $this->db->table('fasilitas')->insertBatch($fasilitasBaru);
        }

        $semuaFasilitas = $this->db->table('fasilitas')->select('id, nama')->get()->getResultArray();
        $petaFasilitas  = [];
        foreach ($semuaFasilitas as $baris) {
            $petaFasilitas[$baris['nama']] = (int) $baris['id'];
        }

        return $petaFasilitas;
    }

    /**
     * Menyinkronkan seluruh objek wisata Sumatera Utara aktif beserta tabel pivot destinasi_fasilitas secara penuh.
     *
     * @param array<string, int> $petaKategori
     * @param array<string, int> $petaFasilitas
     */
    private function isiDestinasiDanRelasi(
        array $daftarObjek,
        array $petaKategori,
        array $petaFasilitas,
        string $waktuSekarang
    ): void {
        $this->db->transBegin();

        try {
            $daftarIdDataset = [];
            foreach ($daftarObjek as $objek) {
                $daftarIdDataset[(int) $objek['id_wisata']] = true;
            }

            $barisExisting = $this->db->table('destinasi')->select('id')->get()->getResultArray();
            $idTerdaftar   = [];
            $idDihapus     = [];
            foreach ($barisExisting as $baris) {
                $idLama = (int) $baris['id'];
                if (isset($daftarIdDataset[$idLama])) {
                    $idTerdaftar[$idLama] = true;
                } else {
                    $idDihapus[] = $idLama;
                }
            }

            // Hapus entri destinasi yang sudah dikeluarkan dari dataset bersih (misal 616..621)
            if ($idDihapus !== []) {
                foreach (array_chunk($idDihapus, 100) as $potonganId) {
                    $this->db->table('destinasi_fasilitas')->whereIn('id_destinasi', $potonganId)->delete();
                    $this->db->table('destinasi')->whereIn('id', $potonganId)->delete();
                }
            }

            $slugTerpakai        = [];
            $destinasiBaru       = [];
            $destinasiDiperbarui = [];
            $relasiTarget        = [];

            foreach ($daftarObjek as $objek) {
                $idDestinasi       = (int) $objek['id_wisata'];
                $nama              = trim((string) $objek['nama']);
                $kota              = trim((string) $objek['kabupaten_kota']);
                $kategoriUtama     = trim((string) $objek['kategori_utama']);
                $subKategori       = trim((string) $objek['sub_kategori']);
                $klasifikasiStatus = $this->nilaiAtauNull($objek['klasifikasi_status'] ?? null);
                $fasilitasAktif    = $this->saringFasilitasAktif($objek['fasilitas'] ?? []);

                // Pastikan slug unik di antara seluruh destinasi aktif
                $slugDasar = $this->buatSlug($nama);
                $slug      = $slugDasar;
                if (isset($slugTerpakai[$slug])) {
                    $slug = $slugDasar . '-' . $this->buatSlug($kota);
                }
                if (isset($slugTerpakai[$slug])) {
                    $slug .= '-' . $idDestinasi;
                }
                $slugTerpakai[$slug] = true;

                // Deskripsi fallback otomatis bila kosong di dataset
                $deskripsi = trim((string) ($objek['deskripsi'] ?? ''));
                if ($deskripsi === '') {
                    $bagianStatus = $klasifikasiStatus !== null ? ' (' . $klasifikasiStatus . ')' : '';
                    $deskripsi    = $nama . ' merupakan objek wisata ' . $subKategori . $bagianStatus
                        . ' yang berlokasi di ' . $kota . ', Provinsi Sumatera Utara.';
                }

                // URL foto fallback per kategori bila gambar_url kosong
                $fotoUtama = trim((string) ($objek['gambar_url'] ?? ''));
                if ($fotoUtama === '') {
                    $fotoUtama = $this->ambilFotoCadanganKategori($kategoriUtama);
                }

                $fasilitasJson = $fasilitasAktif !== []
                    ? json_encode($fasilitasAktif, JSON_UNESCAPED_UNICODE)
                    : null;

                // Pastikan koordinat GPS valid (NOT NULL dan tidak bernilai 0, 0)
                $koordinatTervalidasi = $this->validasiKoordinatDataset(
                    $objek['latitude'] ?? null,
                    $objek['longitude'] ?? null
                );

                $jamBuka  = $this->nilaiAtauNull($objek['jam_buka'] ?? null);
                $jamTutup = $this->nilaiAtauNull($objek['jam_tutup'] ?? null);

                $dataUmum = [
                    'id_kategori'        => $petaKategori[$kategoriUtama] ?? 1,
                    'kode_kabupaten'     => (string) $objek['kode_kabupaten'],
                    'nama'               => $nama,
                    'slug'               => $slug,
                    'sub_kategori'       => $subKategori,
                    'klasifikasi_status' => $klasifikasiStatus,
                    'kota'               => $kota,
                    'provinsi'           => 'Sumatera Utara',
                    'alamat'             => $this->nilaiAtauNull($objek['alamat'] ?? null),
                    'garis_lintang'      => $koordinatTervalidasi['garis_lintang'],
                    'garis_bujur'        => $koordinatTervalidasi['garis_bujur'],
                    'harga_tiket'        => (int) ($objek['harga_tiket_rp'] ?? 0),
                    'label_harga_tiket'  => (string) ($objek['harga_tiket'] ?? 'Gratis (Rp 0)'),
                    'keterangan_tiket'   => (string) ($objek['keterangan_tiket'] ?? 'Belum ada tarif resmi terpublikasi'),
                    'deskripsi'          => $deskripsi,
                    'fasilitas'          => $fasilitasJson,
                    'pengelola'          => $this->nilaiAtauNull($objek['pengelola'] ?? null),
                    'no_telp'            => $this->nilaiAtauNull($objek['no_telp'] ?? null),
                    'email'              => $this->nilaiAtauNull($objek['email'] ?? null),
                    'website_sosial'     => $this->nilaiAtauNull($objek['website_sosial'] ?? null),
                    'foto_utama'         => $fotoUtama,
                    'sumber_data'        => $this->nilaiAtauNull($objek['sumber_data'] ?? null),
                    'sumber_url'         => $this->nilaiAtauNull($objek['sumber_url'] ?? null),
                    'diperbarui_pada'    => $waktuSekarang,
                ];

                if ($jamBuka !== null) {
                    $dataUmum['jam_buka'] = $jamBuka;
                }
                if ($jamTutup !== null) {
                    $dataUmum['jam_tutup'] = $jamTutup;
                }

                if (isset($idTerdaftar[$idDestinasi])) {
                    $destinasiDiperbarui[$idDestinasi] = $dataUmum;
                } else {
                    $destinasiBaru[] = array_merge(
                        ['id' => $idDestinasi],
                        $dataUmum,
                        [
                            'jam_buka'      => $jamBuka,
                            'jam_tutup'     => $jamTutup,
                            'rata_rating'   => 0.00,
                            'jumlah_ulasan' => 0,
                            'dibuat_pada'   => $waktuSekarang,
                        ]
                    );
                }

                foreach ($fasilitasAktif as $namaFasilitas) {
                    if (! isset($petaFasilitas[$namaFasilitas])) {
                        continue;
                    }
                    $idFasilitas                               = $petaFasilitas[$namaFasilitas];
                    $kunciRelasi                               = $idDestinasi . ':' . $idFasilitas;
                    $relasiTarget[$kunciRelasi]                = [
                        'id_destinasi' => $idDestinasi,
                        'id_fasilitas' => $idFasilitas,
                    ];
                }
            }

            // Hindari bentrok UNIQUE slug saat baris lama bergeser ID sebelum diperbarui
            if ($destinasiDiperbarui !== []) {
                $daftarIdUpdate = array_keys($destinasiDiperbarui);
                foreach (array_chunk($daftarIdUpdate, 200) as $potonganId) {
                    $placeholders = implode(',', array_fill(0, count($potonganId), '?'));
                    $this->db->query(
                        "UPDATE destinasi SET slug = '__sync_tmp_' || id WHERE id IN ({$placeholders})",
                        $potonganId
                    );
                }

                foreach ($destinasiDiperbarui as $idUpdate => $dataUpdate) {
                    $this->db->table('destinasi')->where('id', $idUpdate)->update($dataUpdate);
                }
            }

            if ($destinasiBaru !== []) {
                foreach (array_chunk($destinasiBaru, 100) as $potongan) {
                    $this->db->table('destinasi')->insertBatch($potongan);
                }
            }

            // Sinkronkan relasi pivot destinasi_fasilitas agar cocok persis dengan dataset terbaru
            $relasiExisting = $this->db->table('destinasi_fasilitas')
                ->select('id_destinasi, id_fasilitas')
                ->get()
                ->getResultArray();
            $relasiTerdaftar = [];
            foreach ($relasiExisting as $rel) {
                $kunciRelasi                   = $rel['id_destinasi'] . ':' . $rel['id_fasilitas'];
                $relasiTerdaftar[$kunciRelasi] = [
                    'id_destinasi' => (int) $rel['id_destinasi'],
                    'id_fasilitas' => (int) $rel['id_fasilitas'],
                ];
            }

            foreach ($relasiTerdaftar as $kunciRelasi => $relLama) {
                if (! isset($relasiTarget[$kunciRelasi])) {
                    $this->db->table('destinasi_fasilitas')
                        ->where('id_destinasi', $relLama['id_destinasi'])
                        ->where('id_fasilitas', $relLama['id_fasilitas'])
                        ->delete();
                }
            }

            $relasiBaru = [];
            foreach ($relasiTarget as $kunciRelasi => $relTarget) {
                if (! isset($relasiTerdaftar[$kunciRelasi])) {
                    $relasiBaru[] = $relTarget;
                }
            }

            if ($relasiBaru !== []) {
                foreach (array_chunk($relasiBaru, 250) as $potongan) {
                    $this->db->table('destinasi_fasilitas')->insertBatch($potongan);
                }
            }

            $this->db->transCommit();
        } catch (\Throwable $galat) {
            $this->db->transRollback();
            throw $galat;
        }
    }

    /**
     * Menyelaraskan sequence auto-increment PostgreSQL setelah seeding eksplisit dengan ID.
     */
    private function sinkronkanSequencePostgres(): void
    {
        $daftarTabel = [
            'kategori',
            'destinasi',
            'fasilitas',
            'pengguna',
            'galeri_destinasi',
            'pemesanan',
            'ulasan',
            'favorit',
        ];

        foreach ($daftarTabel as $namaTabel) {
            // Lewati tabel yang sequence-nya tidak boleh diubah oleh role least-privilege saat ini
            $barisIzin = $this->db->query(
                "SELECT has_sequence_privilege(pg_get_serial_sequence('{$namaTabel}', 'id'), 'UPDATE') AS boleh_ubah"
            )->getRowArray();

            if (empty($barisIzin['boleh_ubah']) || $barisIzin['boleh_ubah'] === 'f') {
                continue;
            }

            $this->db->query(
                "SELECT setval(
                    pg_get_serial_sequence('{$namaTabel}', 'id'),
                    COALESCE((SELECT MAX(id) FROM {$namaTabel}), 1),
                    (SELECT COUNT(*) > 0 FROM {$namaTabel})
                )"
            );
        }
    }

    /**
     * Menyaring daftar fasilitas agar mengabaikan teks placeholder dataset.
     *
     * @return list<string>
     */
    private function saringFasilitasAktif(array $daftarFasilitas): array
    {
        $hasil = [];
        foreach ($daftarFasilitas as $item) {
            $namaBersih = trim((string) $item);
            if ($namaBersih === '' || strcasecmp($namaBersih, 'Belum ada fasilitas untuk ditampilkan') === 0) {
                continue;
            }
            $hasil[] = $namaBersih;
        }

        return array_values(array_unique($hasil));
    }

    /**
     * Menghasilkan slug URL lowercase bersih dari string teks.
     */
    private function buatSlug(string $teks): string
    {
        $slug = strtolower(trim((string) preg_replace('/[^a-zA-Z0-9]+/', '-', $teks), '-'));

        return $slug !== '' ? $slug : 'wisata';
    }

    /**
     * Memvalidasi koordinat dataset agar selalu bernilai float valid dan tidak NULL atau (0, 0).
     *
     * @return array{garis_lintang: float, garis_bujur: float}
     */
    private function validasiKoordinatDataset(mixed $lintangMentah, mixed $bujurMentah): array
    {
        // Gunakan titik pusat Sumatera Utara jika dataset tidak memiliki koordinat valid
        $lintangBawaan = 3.5952;
        $bujurBawaan   = 98.6722;

        if (! is_numeric($lintangMentah) || ! is_numeric($bujurMentah)) {
            return [
                'garis_lintang' => $lintangBawaan,
                'garis_bujur'   => $bujurBawaan,
            ];
        }

        $lintang = (float) $lintangMentah;
        $bujur   = (float) $bujurMentah;

        $koordinatSah = is_finite($lintang)
            && is_finite($bujur)
            && $lintang >= -90.0
            && $lintang <= 90.0
            && $bujur >= -180.0
            && $bujur <= 180.0
            && ! ($lintang === 0.0 && $bujur === 0.0);

        if (! $koordinatSah) {
            return [
                'garis_lintang' => $lintangBawaan,
                'garis_bujur'   => $bujurBawaan,
            ];
        }

        return [
            'garis_lintang' => $lintang,
            'garis_bujur'   => $bujur,
        ];
    }

    /**
     * Mengubah string kosong menjadi null agar bersih di PostgreSQL.
     */
    private function nilaiAtauNull(mixed $nilai): ?string
    {
        if ($nilai === null) {
            return null;
        }

        $teks = trim((string) $nilai);

        return $teks !== '' ? $teks : null;
    }

    /**
     * Mengembalikan URL foto cadangan sesuai kategori wisata Sumatera Utara.
     */
    private function ambilFotoCadanganKategori(string $namaKategori): string
    {
        $petaFoto = [
            'Wisata Alam'             => 'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c4/Lake_Toba_and_the_surrounding_hills.jpg/1280px-Lake_Toba_and_the_surrounding_hills.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail',
            'Wisata Bahari & Pantai'  => 'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e1/Ndulu_pantai_sorake.jpg/1280px-Ndulu_pantai_sorake.jpg',
            'Wisata Budaya & Sejarah' => 'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6c/Maimun_Palace_Medan_Indonesia.jpg/1280px-Maimun_Palace_Medan_Indonesia.jpg',
            'Wisata Religi'           => 'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/71/TamanLumbini20110607.jpg/1280px-TamanLumbini20110607.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail',
            'Wisata Buatan & Edukasi' => 'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6f/Taman_Budaya_Medan.jpg/1280px-Taman_Budaya_Medan.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail',
            'Desa Wisata'             => 'https://upload.wikimedia.org/wikipedia/commons/a/a3/Bakkara_Village%2C_North_Sumatra%2C_Indonesia.jpg',
        ];

        return $petaFoto[$namaKategori] ?? $petaFoto['Wisata Alam'];
    }
}
