<?php

namespace App\Database\Seeds;

use CodeIgniter\Database\Seeder;

class UlasanSeeder extends Seeder
{
    /**
     * Daftar slug destinasi unggulan Sumatera Utara dengan rating cenderung tinggi.
     *
     * @var list<string>
     */
    private array $daftarSlugIkonik = [
        'danau-toba',
        'pulau-samosir',
        'air-terjun-ponot',
        'istana-maimun',
        'bukit-lawang',
        'lembah-bakkara',
        'bukit-sibea-bea',
        'air-terjun-sipiso-piso',
        'masjid-raya-al-mashun',
        'bukit-holbung',
        'geosite-sipinsur',
        'salib-kasih',
        'rumah-tjong-a-fie',
        'graha-maria-annai-velangkanni',
        'desa-wisata-bawomataluo',
        'taman-nasional-gunung-leuser',
    ];

    /**
     * Mengisi 80 akun wisatawan dan ~50 ulasan bervariasi per destinasi secara idempoten.
     */
    public function run()
    {
        $waktuSekarang      = date('Y-m-d H:i:s');
        $daftarIdPengulas   = $this->isiAkunPengulas($waktuSekarang);
        $daftarDestinasi    = $this->ambilDaftarDestinasiAktif();

        if ($daftarIdPengulas === [] || $daftarDestinasi === []) {
            return;
        }

        $this->isiUlasanSemuaDestinasi($daftarDestinasi, $daftarIdPengulas);
        $this->sinkronkanSequenceAman(['pengguna', 'ulasan']);
    }

    /**
     * Menyiapkan 80 akun pengulas member khusus tanpa menyentuh akun pengguna yang sudah ada.
     *
     * @return list<int>
     */
    private function isiAkunPengulas(string $waktuSekarang): array
    {
        $daftarNama = [
            'Rizky Siregar', 'Putri Sinaga', 'Aulia Nasution', 'Bagas Tarigan', 'Dewi Ginting',
            'Fajar Hutabarat', 'Siti Harahap', 'Kevin Simanjuntak', 'Nabila Lubis', 'Yusuf Sembiring',
            'Indah Pasaribu', 'Dimas Silalahi', 'Rani Purba', 'Andika Tanjung', 'Maya Manullang',
            'Hendra Situmorang', 'Citra Batubara', 'Ilham Ritonga', 'Sari Pardede', 'Arif Pane',
            'Nadia Sihombing', 'Reza Matondang', 'Lestari Hutasoit', 'Taufik Daulay', 'Wulan Karo',
            'Bima Sagala', 'Dina Hutagalung', 'Iqbal Pohan', 'Fitri Marpaung', 'Yoga Tambunan',
            'Rina Nainggolan', 'Fikri Hasibuan', 'Mona Napitupulu', 'Agung Siagian', 'Tina Lumbantobing',
            'Bayu Dalimunthe', 'Vina Simarmata', 'Dedi Munthe', 'Kiki Barus', 'Farhan Saragih',
            'Grace Telaumbanua', 'Robby Zendrato', 'Mela Halawa', 'Yogi Zebua', 'Siska Mendrofa',
            'Adit Pratama', 'Lia Rahmawati', 'Galih Santoso', 'Nisa Kurniawati', 'Rama Hidayat',
            'Eka Wulandari', 'Doni Saputra', 'Tari Permatasari', 'Wahyu Nugroho', 'Ayu Puspita',
            'Rian Setiawan', 'Mega Anggraini', 'Feri Gunawan', 'Nina Oktaviani', 'Budi Hartono',
            'Cahya Ramadhani', 'Rizal Hakim', 'Selvi Andini', 'Teguh Prasetyo', 'Devi Sartika',
            'Anton Sihaloho', 'Yuni Simbolon', 'Hafiz Pulungan', 'Mita Rangkuti', 'Oki Bangun',
            'Elsa Sitepu', 'Darma Berutu', 'Sinta Manik', 'Rendra Kudadiri', 'Yanti Damanik',
            'Irfan Syahputra', 'Karin Maharani', 'Daffa Mahendra', 'Tiara Azhari', 'Naufal Akbar',
        ];

        $sandiTerenkripsi = password_hash('wisatawan123', PASSWORD_DEFAULT);
        $daftarEmail      = [];
        $dataKandidat     = [];

        foreach ($daftarNama as $indeks => $namaPengulas) {
            $nomorUrut = str_pad((string) ($indeks + 1), 2, '0', STR_PAD_LEFT);
            $email     = 'wisatawan' . $nomorUrut . '@jejaksumut.id';

            $daftarEmail[]  = $email;
            $dataKandidat[] = [
                'nama'            => $namaPengulas,
                'email'           => $email,
                'kata_sandi'      => $sandiTerenkripsi,
                'peran'           => 'member',
                'foto_profil'     => null,
                'dibuat_pada'     => $waktuSekarang,
                'diperbarui_pada' => $waktuSekarang,
            ];
        }

        $barisTerdaftar = $this->db->table('pengguna')
            ->select('email')
            ->whereIn('email', $daftarEmail)
            ->get()
            ->getResultArray();
        $petaEmailTerdaftar = array_flip(array_column($barisTerdaftar, 'email'));

        $akunBaru = [];
        foreach ($dataKandidat as $kandidat) {
            if (! isset($petaEmailTerdaftar[$kandidat['email']])) {
                $akunBaru[] = $kandidat;
            }
        }

        if ($akunBaru !== []) {
            $this->db->table('pengguna')->insertBatch($akunBaru);
        }

        $barisPengulas = $this->db->table('pengguna')
            ->select('id')
            ->whereIn('email', $daftarEmail)
            ->orderBy('id', 'ASC')
            ->get()
            ->getResultArray();

        $daftarId = [];
        foreach ($barisPengulas as $baris) {
            $daftarId[] = (int) $baris['id'];
        }

        return $daftarId;
    }

    /**
     * Mengambil seluruh destinasi aktif beserta nama kategori utamanya.
     *
     * @return list<array<string, mixed>>
     */
    private function ambilDaftarDestinasiAktif(): array
    {
        return $this->db->table('destinasi')
            ->select(
                'destinasi.id,
                 destinasi.nama,
                 destinasi.slug,
                 destinasi.kota,
                 destinasi.sub_kategori,
                 destinasi.klasifikasi_status,
                 kategori.nama AS nama_kategori'
            )
            ->join('kategori', 'kategori.id = destinasi.id_kategori')
            ->orderBy('destinasi.id', 'ASC')
            ->get()
            ->getResultArray();
    }

    /**
     * Membuat dan menyisipkan ulasan bervariasi untuk seluruh destinasi secara bertahap per 20 destinasi.
     *
     * @param list<array<string, mixed>> $daftarDestinasi
     * @param list<int>                  $daftarIdPengulas
     */
    private function isiUlasanSemuaDestinasi(array $daftarDestinasi, array $daftarIdPengulas): void
    {
        $kelompokDestinasi = array_chunk($daftarDestinasi, 20);

        foreach ($kelompokDestinasi as $potonganDestinasi) {
            $this->db->transBegin();

            try {
                $daftarBarisInsert = [];

                foreach ($potonganDestinasi as $destinasi) {
                    $barisDestinasi = $this->bangunUlasanSatuDestinasi($destinasi, $daftarIdPengulas);
                    foreach ($barisDestinasi as $baris) {
                        $daftarBarisInsert[] = $baris;
                    }
                }

                if ($daftarBarisInsert !== []) {
                    foreach (array_chunk($daftarBarisInsert, 250) as $potonganUlasan) {
                        $this->db->table('ulasan')->insertBatch($potonganUlasan);
                    }
                }

                if ($this->db->transStatus() === false) {
                    throw new \RuntimeException('Transaksi pengisian ulasan gagal.');
                }

                $this->db->transCommit();
            } catch (\Throwable $kesalahan) {
                $this->db->transRollback();
                throw $kesalahan;
            }
        }
    }

    /**
     * Membangun daftar ulasan baru yang belum ada untuk satu destinasi wisata.
     *
     * @param array<string, mixed> $destinasi
     * @param list<int>            $daftarIdPengulas
     * @return list<array<string, mixed>>
     */
    private function bangunUlasanSatuDestinasi(array $destinasi, array $daftarIdPengulas): array
    {
        $idDestinasi       = (int) $destinasi['id'];
        $slug              = (string) $destinasi['slug'];
        $benihDestinasi    = (int) sprintf('%u', crc32($slug . ':' . $idDestinasi));
        $profilDestinasi   = $this->tentukanProfilDestinasi($destinasi, $benihDestinasi);
        $targetJumlah      = $profilDestinasi['target_jumlah'];
        $bobotRating       = $profilDestinasi['bobot_rating'];

        // Cek pengulas yang sudah ada agar seeder aman dijalankan ulang (idempoten)
        $ulasanExisting = $this->db->table('ulasan')
            ->select('id_pengguna')
            ->where('id_destinasi', $idDestinasi)
            ->get()
            ->getResultArray();

        $petaPengulasExisting = [];
        foreach ($ulasanExisting as $baris) {
            $petaPengulasExisting[(int) $baris['id_pengguna']] = true;
        }

        $jumlahExisting = count($petaPengulasExisting);
        if ($jumlahExisting >= $targetJumlah) {
            return [];
        }

        $daftarPengulasTerurut = $this->urutkanPengulasDeterministik($daftarIdPengulas, $benihDestinasi);
        $jumlahDibutuhkan      = $targetJumlah - $jumlahExisting;
        $daftarPengulasTerpilih = [];

        foreach ($daftarPengulasTerurut as $idPengulas) {
            if (isset($petaPengulasExisting[$idPengulas])) {
                continue;
            }

            $daftarPengulasTerpilih[] = $idPengulas;
            if (count($daftarPengulasTerpilih) >= $jumlahDibutuhkan) {
                break;
            }
        }

        if ($daftarPengulasTerpilih === []) {
            return [];
        }

        // Sebar tanggal kunjungan secara kronologis dari Juni 2025 sampai November 2026
        $batasAwalTimestamp  = strtotime('2025-06-01 07:30:00');
        $batasAkhirTimestamp = strtotime('2026-11-30 20:45:00');
        $rentangDetik        = $batasAkhirTimestamp - $batasAwalTimestamp;
        $totalTerpilih       = count($daftarPengulasTerpilih);

        $daftarWaktu = [];
        for ($urutan = 0; $urutan < $totalTerpilih; $urutan++) {
            $benihItem     = (int) sprintf('%u', crc32($benihDestinasi . ':waktu:' . $urutan));
            $offsetWaktu   = $this->ambilIndeksDeterministik($benihItem, $rentangDetik);
            $daftarWaktu[] = $batasAwalTimestamp + $offsetWaktu;
        }
        sort($daftarWaktu);

        $kelompokKonteks = $this->tentukanKelompokKonteks(
            (string) $destinasi['nama_kategori'],
            (string) $destinasi['sub_kategori']
        );

        $hasilUlasan = [];
        foreach ($daftarPengulasTerpilih as $urutan => $idPengulas) {
            $benihUlasan = (int) sprintf('%u', crc32($benihDestinasi . ':' . $idPengulas . ':' . $urutan));
            $rating      = $this->pilihRatingBerdasarkanBobot($benihUlasan, $bobotRating);
            $komentar    = $this->susunKomentarNatural($destinasi, $kelompokKonteks, $rating, $benihUlasan, $urutan);
            $waktuTulis  = date('Y-m-d H:i:s', $daftarWaktu[$urutan]);

            $hasilUlasan[] = [
                'id_pengguna'     => $idPengulas,
                'id_destinasi'    => $idDestinasi,
                'rating'          => $rating,
                'komentar'        => $komentar,
                'dibuat_pada'     => $waktuTulis,
                'diperbarui_pada' => $waktuTulis,
            ];
        }

        return $hasilUlasan;
    }

    /**
     * Menentukan target jumlah ulasan dan distribusi bobot rating tiap destinasi.
     *
     * @param array<string, mixed> $destinasi
     * @return array{target_jumlah: int, bobot_rating: array<int, int>}
     */
    private function tentukanProfilDestinasi(array $destinasi, int $benihDestinasi): array
    {
        $slug              = (string) $destinasi['slug'];
        $subKategori       = (string) $destinasi['sub_kategori'];
        $klasifikasiStatus = (string) ($destinasi['klasifikasi_status'] ?? '');

        if (in_array($slug, $this->daftarSlugIkonik, true)) {
            $targetJumlah = 52 + $this->ambilIndeksDeterministik($benihDestinasi, 7);

            return [
                'target_jumlah' => $targetJumlah,
                'bobot_rating'  => [5 => 76, 4 => 20, 3 => 4, 2 => 0, 1 => 0],
            ];
        }

        $adalahRintisan = strcasecmp($klasifikasiStatus, 'Rintisan') === 0
            || stripos($subKategori, 'Rintisan') !== false;

        if ($adalahRintisan) {
            $targetJumlah = 42 + $this->ambilIndeksDeterministik($benihDestinasi, 9);
            $varianMutu   = $this->ambilIndeksDeterministik($benihDestinasi + 17, 3);

            if ($varianMutu === 0) {
                $bobot = [5 => 48, 4 => 32, 3 => 14, 2 => 4, 1 => 2];
            } elseif ($varianMutu === 1) {
                $bobot = [5 => 36, 4 => 34, 3 => 20, 2 => 7, 1 => 3];
            } else {
                $bobot = [5 => 28, 4 => 34, 3 => 24, 2 => 10, 1 => 4];
            }

            return [
                'target_jumlah' => $targetJumlah,
                'bobot_rating'  => $bobot,
            ];
        }

        $targetJumlah = 45 + $this->ambilIndeksDeterministik($benihDestinasi, 11);
        $varianMutu   = $this->ambilIndeksDeterministik($benihDestinasi + 31, 3);

        if ($varianMutu === 0) {
            $bobot = [5 => 58, 4 => 28, 3 => 10, 2 => 3, 1 => 1];
        } elseif ($varianMutu === 1) {
            $bobot = [5 => 44, 4 => 34, 3 => 15, 2 => 5, 1 => 2];
        } else {
            $bobot = [5 => 32, 4 => 34, 3 => 22, 2 => 8, 1 => 4];
        }

        return [
            'target_jumlah' => $targetJumlah,
            'bobot_rating'  => $bobot,
        ];
    }

    /**
     * Mengurutkan daftar ID pengulas secara acak namun deterministik untuk satu destinasi.
     *
     * @param list<int> $daftarIdPengulas
     * @return list<int>
     */
    private function urutkanPengulasDeterministik(array $daftarIdPengulas, int $benihDestinasi): array
    {
        $pasanganSkor = [];
        foreach ($daftarIdPengulas as $idPengulas) {
            $kunciHash      = (int) sprintf('%u', crc32($benihDestinasi . ':pengulas:' . $idPengulas));
            $pasanganSkor[] = [
                'skor' => $kunciHash,
                'id'   => $idPengulas,
            ];
        }

        usort($pasanganSkor, static function (array $barisA, array $barisB): int {
            if ($barisA['skor'] === $barisB['skor']) {
                return $barisA['id'] <=> $barisB['id'];
            }

            return $barisA['skor'] <=> $barisB['skor'];
        });

        $hasil = [];
        foreach ($pasanganSkor as $item) {
            $hasil[] = $item['id'];
        }

        return $hasil;
    }

    /**
     * Mengambil indeks bilangan bulat deterministik di rentang [0, batas - 1].
     */
    private function ambilIndeksDeterministik(int $benih, int $batas): int
    {
        if ($batas <= 1) {
            return 0;
        }

        $nilaiPositif = (int) sprintf('%u', crc32((string) $benih));

        return $nilaiPositif % $batas;
    }

    /**
     * Memilih nilai rating 1-5 sesuai distribusi bobot persentase.
     *
     * @param array<int, int> $bobotRating
     */
    private function pilihRatingBerdasarkanBobot(int $benihUlasan, array $bobotRating): int
    {
        $totalBobot = array_sum($bobotRating);
        $angkaAcak  = $this->ambilIndeksDeterministik($benihUlasan + 101, max(1, $totalBobot));
        $akumulasi  = 0;

        foreach ([5, 4, 3, 2, 1] as $nilaiBintang) {
            $akumulasi += $bobotRating[$nilaiBintang] ?? 0;
            if ($angkaAcak < $akumulasi) {
                return $nilaiBintang;
            }
        }

        return 4;
    }

    /**
     * Memetakan kategori dan sub-kategori destinasi ke kelompok kalimat ulasan yang sesuai.
     */
    private function tentukanKelompokKonteks(string $namaKategori, string $subKategori): string
    {
        if ($subKategori === 'Air Terjun') {
            return 'air_terjun';
        }
        if ($subKategori === 'Danau') {
            return 'danau';
        }
        if ($subKategori === 'Gunung & Kawah') {
            return 'gunung';
        }
        if ($namaKategori === 'Wisata Bahari & Pantai') {
            return 'bahari';
        }
        if ($namaKategori === 'Wisata Budaya & Sejarah') {
            return 'budaya';
        }
        if ($namaKategori === 'Wisata Religi') {
            return 'religi';
        }
        if ($namaKategori === 'Wisata Buatan & Edukasi') {
            return 'buatan';
        }
        if ($namaKategori === 'Desa Wisata') {
            return 'desa';
        }

        return 'alam';
    }

    /**
     * Menyusun komentar wisatawan berbahasa Indonesia natural dari komponen kalimat kontekstual.
     *
     * @param array<string, mixed> $destinasi
     */
    private function susunKomentarNatural(
        array $destinasi,
        string $kelompokKonteks,
        int $rating,
        int $benihUlasan,
        int $urutan
    ): string {
        $nama = trim((string) $destinasi['nama']);
        $kota = trim((string) $destinasi['kota']);

        $bankPembuka   = $this->ambilBankPembuka($rating);
        $bankObservasi = $this->ambilBankObservasi($kelompokKonteks, $rating);
        $bankSaran     = $this->ambilBankSaran($rating);

        $pembuka   = $bankPembuka[$this->ambilIndeksDeterministik($benihUlasan + 11, count($bankPembuka))];
        $observasi = $bankObservasi[$this->ambilIndeksDeterministik($benihUlasan + 29, count($bankObservasi))];
        $saran     = $bankSaran[$this->ambilIndeksDeterministik($benihUlasan + 53, count($bankSaran))];

        $observasi = str_replace(['{nama}', '{kota}'], [$nama, $kota], $observasi);
        $pembuka   = str_replace(['{nama}', '{kota}'], [$nama, $kota], $pembuka);

        $polaKalimat = ($urutan + $this->ambilIndeksDeterministik($benihUlasan + 71, 4)) % 4;
        if ($polaKalimat === 0) {
            return $pembuka . ' ' . $observasi . ' ' . $saran;
        }
        if ($polaKalimat === 1) {
            return $observasi . ' ' . $saran;
        }
        if ($polaKalimat === 2) {
            return $pembuka . ' ' . $observasi;
        }

        return $observasi . ' ' . $pembuka . ' ' . $saran;
    }

    /**
     * Mengembalikan daftar kalimat pembuka sesuai tingkat rating bintang.
     *
     * @return list<string>
     */
    private function ambilBankPembuka(int $rating): array
    {
        if ($rating === 5) {
            return [
                'Kunjungan ke {nama} akhir pekan lalu benar-benar memuaskan.',
                'Datang pagi-pagi ke sini ternyata keputusan yang tepat.',
                'Tempatnya jauh lebih bagus dari bayangan sebelum berangkat.',
                'Salah satu spot favorit kami selama berkeliling di {kota}.',
                'Berangkat bareng keluarga ke {nama} dan semuanya betah berlama-lama.',
                'Suasananya masih asri dan sangat tertata untuk ukuran wisata daerah.',
                'Perjalanan menuju lokasi langsung terbayar begitu sampai di area utama.',
                'Sangat layak masuk daftar singgah kalau sedang melintas di {kota}.',
                'Cuaca cerah bikin pengalaman di {nama} makin berkesan.',
                'Tidak nyesel menyempatkan waktu mampir ke tempat ini.',
                'Pengelolaan lokasi sudah rapi dan pengelola di pintu masuk juga ramah.',
                'Sudah dua kali datang ke {nama} dan suasananya tetap bikin nyaman.',
            ];
        }

        if ($rating === 4) {
            return [
                'Secara keseluruhan kunjungan ke {nama} cukup menyenangkan.',
                'Tempatnya bagus dan cocok buat melepas penat di akhir pekan.',
                'Pengalaman mampir ke sini cukup berkesan bersama teman-teman.',
                'Lokasi di {kota} ini nyaman dikunjungi, meski ada beberapa hal kecil yang bisa dibenahi.',
                'Cocok untuk wisata keluarga dengan biaya yang masih masuk akal.',
                'Pemandangan dan suasananya bagus, hanya saja pas siang agak ramai.',
                'Aksesnya masih aman dilalui kendaraan pribadi dengan kecepatan santai.',
                'Cukup puas dengan kondisi tempatnya yang masih terjaga kebersihannya.',
                'Menghabiskan waktu sekitar dua jam di {nama} terasa pas dan santai.',
                'Warga dan penjaga di sekitar area parkir cukup membantu memberi arahan.',
                'Recommended buat yang cari suasana tenang di sekitar {kota}.',
                'Untuk wisata akhir pekan dekat kota, tempat ini sudah sangat oke.',
            ];
        }

        if ($rating === 3) {
            return [
                'Tempatnya lumayan untuk singgah sebentar kalau kebetulan lewat {kota}.',
                'Kondisinya standar saja, tidak terlalu buruk tapi juga belum istimewa.',
                'Potensi alam di {nama} sebenarnya bagus, cuma penataannya masih perlu ditingkatkan.',
                'Cukup oke buat cari udara segar, walau fasilitas pendukungnya masih terbatas.',
                'Perjalanan ke lokasi agak menguras tenaga karena beberapa ruas jalan bergelombang.',
                'Area wisatanya cukup tenang, namun papan petunjuk arah menuju titik utama masih minim.',
                'Lumayan buat foto-foto santai, meski tidak banyak aktivitas tambahan di lokasi.',
                'Datang saat hari kerja agak sepi sehingga sebagian kios tutup.',
                'Kebersihan di beberapa sudut area duduk masih perlu perhatian pengelola.',
                'Cukup sesuai dengan harga tiketnya yang masih terjangkau.',
                'Masih dalam tahap penataan, jadi ekspektasinya jangan terlalu tinggi dulu.',
                'View utamanya menarik, sayangnya tempat berteduh saat hujan belum memadai.',
            ];
        }

        if ($rating === 2) {
            return [
                'Agak kecewa karena kondisi di lapangan kurang terawat dibanding ekspektasi.',
                'Akses jalan menuju {nama} cukup sempit dan beberapa bagian berlubang.',
                'Fasilitas umum seperti toilet dan tempat duduk terlihat kurang dibersihkan.',
                'Saat kami datang tidak ada petugas yang berjaga untuk memberi informasi.',
                'Penunjuk arah dari jalan raya masih kurang jelas sehingga sempat nyasar.',
                'Sayang sekali potensi tempat di {kota} ini tidak diimbangi perawatan rutin.',
                'Area parkir masih berupa tanah dan agak becek sehabis turun hujan.',
                'Cukup ramai saat libur tapi penataan pengunjung dan sampah belum rapi.',
                'Kurang nyaman untuk anak kecil karena beberapa jalur masih licin.',
                'Hanya bertahan sekitar setengah jam karena fasilitas penunjangnya minim.',
                'Tempatnya sepi dan beberapa sudut bangunan tampak dibiarkan rusak.',
                'Perlu perbaikan serius dari pengelola supaya pengunjung betah datang lagi.',
            ];
        }

        return [
            'Kurang berkesan karena saat kami tiba akses menuju titik utama sedang rusak.',
            'Kondisi lokasi sangat minim perawatan dan banyak sampah berserakan.',
            'Jalan masuk menuju {nama} terlalu sempit dan sulit untuk mobil berpapasan.',
            'Hampir tidak ada fasilitas umum yang berfungsi dengan baik di area wisata.',
            'Informasi di pintu masuk tidak jelas dan tidak ada pengelola di tempat.',
            'Sangat disayangkan karena area yang bagus terlihat terbengkalai.',
            'Parkiran tidak tertata dan tidak ada tempat berteduh yang layak.',
            'Pengalaman berkunjung kurang nyaman karena jalanan berbatu cukup parah.',
            'Belum siap menerima banyak pengunjung karena penataannya masih berantakan.',
            'Sebagian jalur ditutup sementara tanpa ada papan pemberitahuan di gerbang.',
            'Kotor di area pinggir dan bau kurang sedap di dekat kamar mandi umum.',
            'Terpaksa langsung putar balik lebih cepat karena kondisi kurang mendukung.',
        ];
    }

    /**
     * Mengembalikan kalimat observasi spesifik berdasarkan konteks jenis wisata dan rating.
     *
     * @return list<string>
     */
    private function ambilBankObservasi(string $kelompokKonteks, int $rating): array
    {
        $positif = $rating >= 4;

        $petaObservasi = [
            'air_terjun' => $positif ? [
                'Debit airnya deras dan udara sejuk terasa seketika begitu mendekati kolam bawah.',
                'Jalur tangga menuju air terjun masih cukup aman dilalui meski tetap perlu alas kaki tidak licin.',
                'Suara gemericik air dan rimbunnya pepohonan di sekitar tebing bikin suasana terasa segar.',
                'Airnya jernih dan dingin, cocok buat cuci muka atau sekadar merendam kaki di tepian batu.',
                'Area di sekitar aliran sungai masih bersih dengan latar tebing batu yang bagus difoto.',
                'Dari titik parkir ke lokasi air terjun memang jalan kaki sebentar, tapi jalurnya teduh.',
                'Embun air terjun terasa sampai area pandang saat debit air sedang penuh.',
                'Batu-batu besar di pinggiran kolam tertata alami dan airnya tidak keruh.',
                'Pagi hari cahaya matahari masuk di sela kanopi hutan sehingga pemandangannya makin cantik.',
                'Banyak spot teduh di pinggir aliran air untuk duduk santai sambil bekal minuman.',
                'Tangga pengaman di turunan utama membantu pengunjung yang datang bersama anak remaja.',
                'Air terjun di {kota} ini punya aliran bertingkat yang terlihat jelas dari gardu pandang.',
            ] : [
                'Tangga turun menuju aliran air agak licin karena lumut, jadi harus sangat berhati-hati.',
                'Saat musim kemarau debit airnya berkurang dan di tepian batu terlihat beberapa sampah plastik.',
                'Jalur setapak ke air terjun cukup curam dan pegangan kayunya ada yang mulai goyah.',
                'Tempat ganti pakaian di dekat kolam masih sangat sederhana dan kurang penerangan.',
                'Bebatuan di dekat aliran deras kurang diberi batas aman untuk anak-anak.',
                'Setelah hujan deras air sungai cepat keruh dan jalur tanah berubah berlumpur.',
                'Papan peringatan titik licin masih kurang terlihat di beberapa turunan.',
                'Warung sekitar air terjun sebagian tutup di hari biasa sehingga susah cari minum.',
                'Sampah bekas kemasan makanan masih tertinggal di sela bebatuan pinggir kolam.',
                'Kamar bilas hanya tersedia sedikit dan antre cukup lama saat pengunjung ramai.',
                'Akses dari parkiran menuju bawah lumayan menguras napas karena anak tangga tidak rata.',
                'Kurang tempat duduk untuk beristirahat sejenak setelah naik dari lembah air terjun.',
            ],
            'danau' => $positif ? [
                'Hamparan air danau dengan latar perbukitan hijau di {kota} terlihat tenang sekali.',
                'Angin sepoi-sepoi di pinggir danau bikin betah duduk lama sambil menikmati camilan.',
                'Air danaunya jernih dan pantulan bukit saat pagi hari tampak sangat bersih.',
                'Area tepian danau cukup lapang untuk gelar tikar bersama keluarga.',
                'Dari dermaga kecil di pinggiran, panorama perairan danau terlihat luas tanpa halangan.',
                'Sore hari menjelang matahari terbenam warna langit di atas danau terlihat hangat.',
                'Suasananya tidak terlalu bising sehingga cocok buat yang ingin rehat dari hiruk pikuk kota.',
                'Banyak sudut duduk menghadap air yang rapi dan terhindar dari sampah.',
                'Suhu udara di kawasan danau ini sejuk, terutama sebelum pukul sepuluh pagi.',
                'Perahu warga yang melintas pelan di kejauhan menambah kesan damai tepi danau.',
                'Jalur pejalan kaki di tepian cukup nyaman dipakai jalan santai sambil foto.',
                'Pemandangan perbukitan di seberang danau tampak jelas saat langit tidak berkabut.',
            ] : [
                'Pinggiran danau di beberapa titik mulai banyak enceng gondok dan ranting terbawa arus.',
                'Tempat duduk di tepi danau masih sedikit dan banyak yang catnya mengelupas.',
                'Angin sore cukup kencang sementara gazebo berteduh belum memadai.',
                'Bau amis dari keramba di salah satu sisi agak terasa saat angin mengarah ke darat.',
                'Akses turun ke bibir danau agak curam dan belum ada pagar pembatas yang rapi.',
                'Di hari libur parkiran di pinggir jalan cepat penuh dan bikin lalu lintas tersendat.',
                'Kebersihan di sekitar tempat pemancingan tepi danau perlu lebih sering dibersihkan.',
                'Penerangan di area tepi danau masih kurang kalau pengunjung bertahan sampai magrib.',
                'Tidak banyak papan informasi tentang kedalaman atau batas aman bermain air.',
                'Beberapa dermaga kayu terlihat mulai lapuk dan perlu perbaikan berkala.',
                'Kios minuman mematok harga agak tinggi dibanding warung di luar kawasan.',
                'Jalan lingkar menuju sisi danau ini masih bergelombang di beberapa ratus meter terakhir.',
            ],
            'gunung' => $positif ? [
                'Pemandangan dari ketinggian benar-benar terbuka lebar menghadap gugusan bukit di {kota}.',
                'Kabut tipis di pagi hari perlahan terbuka dan memperlihatkan lembah hijau di bawahnya.',
                'Jalur pendakian atau akses ke puncak cukup jelas dengan patok penanda di persimpangan.',
                'Udara pegunungannya dingin dan bersih, sangat menyegarkan buat paru-paru.',
                'Dari titik pandang atas, matahari terbit terlihat utuh tanpa tertutup bangunan.',
                'Trek menanjak sebanding dengan bentang alam luas yang langsung menyambut di atas.',
                'Banyak spot foto alami berlatar punggungan bukit dan awan rendah.',
                'Rumput di lereng bukit terawat alami dan cocok untuk duduk menikmati pemandangan.',
                'Penduduk di pos awal ramah memberi informasi perkiraan waktu tempuh ke puncak.',
                'Suhu sejuk bikin jalan menanjak tidak cepat terasa gerah asalkan ritmenya santai.',
                'Lanskap kawah dan bebatuan di kawasan ini tampak unik dilihat langsung.',
                'Berdiri di puncak {nama} bikin ukuran perbukitan di sekitarnya terasa megah.',
            ] : [
                'Jalur menanjak banyak yang tergerus air hujan sehingga agak berpasir dan licin.',
                'Penanda jalur di percabangan bukit masih kurang banyak untuk pendaki pemula.',
                'Saat kabut tebal turun jarak pandang pendek sekali sementara shelter di atas minim.',
                'Sampah botol plastik masih terlihat di beberapa titik istirahat sepanjang jalur.',
                'Angin di punggungan bukit sangat kencang dan tidak ada penahan angin atau pos jaga.',
                'Parkiran di kaki bukit kurang teratur dan akses masuknya sempit untuk mobil.',
                'Biaya parkir dan pungutan di beberapa pos terasa kurang seragam.',
                'Area perkemahan di atas belum dilengkapi sumber air bersih maupun toilet sederhana.',
                'Jalur tanah merah cukup becek kalau malam sebelumnya turun hujan.',
                'Pos registrasi di pintu masuk tidak selalu ada petugasnya saat pagi buta.',
                'Rumput liar menutupi sebagian jalur setapak menuju titik pandang kedua.',
                'Tangga tanah tanpa pegangan di tanjakan curam cukup menyulitkan pengunjung pemula.',
            ],
            'bahari' => $positif ? [
                'Pasir pantainya cukup bersih dengan air laut jernih berwarna kehijauan di tepian.',
                'Ombak di tepi pantai cenderung bersahabat untuk main air di area dangkal.',
                'Deretan pohon kelapa dan cemara laut memberi keteduhan alami di sepanjang bibir pantai.',
                'Angin laut sejuk berembus terus sehingga duduk di pondok tepi pantai terasa nyaman.',
                'Menjelang senja, siluet pulau dan perahu nelayan di perairan {kota} terlihat indah.',
                'Terumbu karang dan ikan kecil masih terlihat di sisi perairan yang agak tenang.',
                'Garis pantainya luas, enak buat jalan santai atau lari pagi menyusuri pasir.',
                'Air lautnya bersih tanpa banyak limbah kiriman di bagian pantai utama.',
                'Pondok-pondok duduk di pinggir pantai tertata rapi dan tidak mengganggu pandangan ke laut.',
                'Kapal penyeberangan dari dermaga sekitar tertib dan pemandunya komunikatif.',
                'Cocok buat liburan santai bareng keluarga dengan hamparan pasir yang landai.',
                'Suara debur ombak di {nama} bikin suasana langsung rileks sejak turun dari kendaraan.',
            ] : [
                'Di beberapa bagian garis pantai masih terlihat sampah ranting dan plastik terbawa pasang.',
                'Air tawar untuk bilas setelah berenang di laut masih berbayar dan antreannya panjang.',
                'Gazebo di tepi pantai sebagian kayunya mulai rapuh dan atapnya bocor.',
                'Saat ombak pasang tinggi area pasir menyempit dan tidak ada bendera penanda aman.',
                'Akses jalan masuk dari jalan lintas menuju pantai masih berlubang di beberapa titik.',
                'Harga sewa tikar atau pondok di pinggir pantai kurang tercantum secara terbuka.',
                'Area teduh alami masih sedikit sehingga kalau datang tengah hari terasa sangat terik.',
                'Kamar mandi bilas kurang terawat dan pintunya ada yang tidak bisa dikunci.',
                'Suara musik dari beberapa warung agak terlalu keras dan mengganggu ketenangan pantai.',
                'Parkiran di bawah pohon terlalu berdekatan sehingga mobil agak susah putar balik.',
                'Banyak karang mati dan pecahan cangkang di pinggir pantai sehingga perlu pakai sandal.',
                'Petunjuk arah menuju dermaga atau titik penyeberangan ke pulau masih membingungkan.',
            ],
            'budaya' => $positif ? [
                'Arsitektur bangunan dan ornamen tradisionalnya masih terawat baik serta penuh detail sejarah.',
                'Informasi mengenai latar belakang sejarah dan adat setempat cukup membantu pengunjung.',
                'Banyak koleksi benda pusaka dan ukiran khas daerah yang jarang ditemui di tempat lain.',
                'Halaman di sekitar bangunan bersejarah tertata bersih dengan taman kecil yang rapi.',
                'Pemandu lokal menjelaskan cerita masa lalu dengan runtut dan mudah dipahami.',
                'Nuansa klasik di {nama} langsung terasa begitu melewati gerbang utama.',
                'Spot foto dengan latar bangunan tradisional dan situs cagar budaya terlihat sangat autentik.',
                'Cocok jadi wisata edukasi sejarah bagi pelajar maupun wisatawan luar daerah.',
                'Ukiran dinding dan struktur atap adatnya memperlihatkan keahlian perajin masa lampau.',
                'Suasana di dalam area situs tenang sehingga pengunjung bisa mengamati detailnya dengan leluasa.',
                'Papan keterangan di beberapa titik utama sudah cukup informatif untuk dibaca mandiri.',
                'Pelestarian warisan budaya di {kota} lewat tempat ini patut diapresiasi.',
            ] : [
                'Papan informasi sejarah di dalam area banyak yang pudar atau kurang lengkap penjelasannya.',
                'Beberapa bagian kayu dan cat bangunan tampak kusam karena kurang perawatan berkala.',
                'Saat berkunjung tidak ada pemandu atau penjaga yang bisa ditanyai soal cerita situs.',
                'Pencahayaan di ruang pamer atau dalam bangunan agak redup sehingga detail sulit dilihat.',
                'Area sekitar situs kurang bersih dari daun kering dan rumput liar yang tinggi.',
                'Jam buka di lokasi kadang tidak sesuai dengan jadwal yang tertera di gerbang.',
                'Fasilitas toilet untuk pengunjung letaknya tersembunyi dan kurang terawat.',
                'Sebagian ruangan dikunci tanpa keterangan perbaikan atau jadwal akses.',
                'Tempat parkir di depan situs bersejarah terlalu sempit untuk rombongan bus kecil.',
                'Penataan pedagang suvenir di dekat pintu masuk agak menutupi tampak depan bangunan.',
                'Label koleksi belum dilengkapi penjelasan singkat untuk pengunjung umum.',
                'Atap di bagian selasar ada yang bocor ketika hujan turun cukup deras.',
            ],
            'religi' => $positif ? [
                'Suasana tempat ibadah dan lingkungannya terasa sangat khidmat, tenang, dan bersih.',
                'Arsitektur bangunannya megah dan unik dengan detail ukiran yang memikat perhatian.',
                'Area halaman yang luas memudahkan pengunjung beribadah maupun berfoto dengan tertib.',
                'Pengurus lokasi ramah menyambut tamu yang datang dari berbagai latar belakang.',
                'Kebersihan area wudhu, kamar mandi, dan taman di sekelilingnya terjaga sangat baik.',
                'Dari pelataran atas, pemandangan sekitar {kota} terlihat luas dan menyejukkan hati.',
                'Aturan berpakaian dan tata tertib pengunjung tertulis jelas di pintu masuk.',
                'Banyak tempat duduk teduh di pelataran untuk beristirahat sambil menikmati ketenangan.',
                'Cahaya matahari pagi yang masuk ke area bangunan menambah kesan damai.',
                'Pengelolaan parkir dan alur masuk peziarah tertata rapi tanpa saling berdesakan.',
                'Selain untuk beribadah, bangunan di {nama} menyimpan nilai sejarah arsitektur yang kuat.',
                'Sangat nyaman dikunjungi bersama orang tua karena jalurnya rata dan aman.',
            ] : [
                'Saat hari besar atau akhir pekan area parkir cepat penuh sampai meluber ke bahu jalan.',
                'Papan aturan kunjungan untuk wisatawan umum perlu dipasang lebih jelas di depan gerbang.',
                'Kebersihan di kamar mandi luar masih perlu ditingkatkan ketika rombongan besar berdatangan.',
                'Penjaja di sekitar gerbang masuk agak mendesak pengunjung saat baru turun kendaraan.',
                'Beberapa bagian bangunan luar sedang butuh pengecatan ulang agar tampak lebih rapi.',
                'Kurang tersedia tempat penitipan alas kaki atau loker yang aman saat ramai.',
                'Area teduh di pelataran luar masih minim ketika matahari sedang terik.',
                'Petunjuk arah menuju lokasi dari jalan utama belum terlalu menonjol.',
                'Alur keluar masuk rombongan bus di halaman parkir sering membuat antrean panjang.',
                'Pengeras suara untuk pengumuman pengunjung di halaman terasa kurang jelas.',
                'Beberapa tangga menuju area atas belum dilengkapi pegangan tangan yang kokoh.',
                'Informasi sejarah pembangunan tempat religi ini masih sulit ditemukan di lokasi.',
            ],
            'buatan' => $positif ? [
                'Taman dan wahana rekreasi tertata rapi, bersih, dan ramah untuk anak-anak.',
                'Banyak area terbuka hijau dan bangku taman yang nyaman untuk piknik keluarga.',
                'Spot foto tematik di beberapa sudut terlihat terawat dan warna catnya masih cerah.',
                'Jalur jalan kaki di dalam kawasan mulus dan aman bagi orang tua maupun stroller.',
                'Harga tiket masuknya sebanding dengan fasilitas taman dan area bermain yang tersedia.',
                'Di sore hari suasananya ramai warga lokal yang bersantai atau berolahraga ringan.',
                'Pepohonan rindang di taman kota ini bikin suasana tetap adem meski cuaca cerah.',
                'Fasilitas musala, toilet, dan tempat sampah cukup mudah ditemukan di tiap sudut.',
                'Area edukasi dan pengenalan satwa/tanaman di {nama} bagus untuk liburan anak sekolah.',
                'Penataan pedagang jajanan di sisi luar tertib sehingga area taman tetap bersih.',
                'Lampu taman mulai menyala menjelang magrib dan suasananya terasa hangat.',
                'Cocok buat tempat kumpul santai di {kota} tanpa harus menempuh perjalanan jauh.',
            ] : [
                'Beberapa wahana bermain anak terlihat berkarat dan butuh perawatan keselamatan.',
                'Cat pada bangku taman dan spot foto sudah banyak yang pudar serta terkelupas.',
                'Rumput di sebagian lapangan kurang rapi dipotong dan ada genangan setelah hujan.',
                'Toilet umum di sudut taman kurang air bersih dan baunya agak mengganggu.',
                'Tempat sampah sudah penuh tapi belum segera diangkut saat akhir pekan.',
                'Area parkir berbayar namun kurang pengawasan petugas ketika pengunjung padat.',
                'Kandang atau area edukasi terkesan sempit dan kurang papan informasi penjelas.',
                'Penerangan di beberapa jalur taman mati saat sore menjelang malam.',
                'Banyak pedagang keliling masuk sampai ke area duduk sehingga terkesan semrawut.',
                'Kolam hias di tengah taman airnya agak keruh dan kurang dibersihkan.',
                'Harga tiket beberapa wahana tambahan di dalam area terasa kurang transparan.',
                'Tempat berteduh saat hujan sangat terbatas dibanding luas area tamannya.',
            ],
            'desa' => $positif ? [
                'Masyarakat desanya ramah sekali dan menyambut wisatawan dengan hangat.',
                'Suasana pedesaan di {kota} masih asri dengan hamparan sawah dan kebun warga yang hijau.',
                'Banyak kegiatan khas kampung yang bisa dilihat langsung sambil mengenal tradisi lokal.',
                'Lingkungan permukiman di {nama} bersih dan tertata apik untuk jalan kaki santai.',
                'Produk kerajinan dan olahan warga lokal menarik untuk dibeli sebagai oleh-oleh.',
                'Udara pagi di desa wisata ini segar sekali, jauh dari polusi dan kebisingan.',
                'Kelompok sadar wisata setempat cukup sigap membantu mengarahkan tamu yang baru tiba.',
                'Perpaduan panorama alam sekitar desa dan kearifan budayanya terasa sangat autentik.',
                'Homestay dan warung makan warga harganya bersahabat dan porsinya pas.',
                'Banyak sudut kampung yang masih mempertahankan rumah tradisional dan kebun pekarangan.',
                'Cocok buat wisata santai sambil belajar kehidupan sehari-hari masyarakat setempat.',
                'Akses jalan desa sudah baik sehingga kendaraan roda empat bisa masuk sampai balai warga.',
            ] : [
                'Sebagai desa wisata, penanda rute antar spot di dalam kampung masih kurang jelas.',
                'Saat hari kerja belum banyak aktivitas wisata yang buka tanpa reservasi lebih dulu.',
                'Kontak pengelola atau pusat informasi desa di lokasi agak sulit dicari saat baru datang.',
                'Jalan lingkungan di beberapa dusun masih sempit kalau berpapasan dua mobil.',
                'Toilet khusus tamu wisata masih terbatas dan menyatu dengan fasilitas seadanya.',
                'Tempat parkir terpusat belum tersedia jelas sehingga kendaraan parkir di tepi jalan desa.',
                'Informasi paket atau jam kunjungan desa wisata belum terpampang di papan balai desa.',
                'Beberapa spot foto buatan warga mulai pudar karena kurang biaya perawatan.',
                'Warung kuliner khas desa belum buka penuh di luar hari libur atau akhir pekan.',
                'Sinyal seluler di beberapa titik dusun agak lemah untuk navigasi peta digital.',
                'Pengelolaan sampah di tepi jalan masuk desa masih perlu dibenahi bersama.',
                'Masih dalam tahap perintisan sehingga fasilitas wisata belum selengkap destinasi besar.',
            ],
            'alam' => $positif ? [
                'Lanskap alam di {nama} masih terjaga alami dengan pepohonan rindang dan udara bersih.',
                'Suasana tenangnya cocok untuk melepas penat sambil menikmati pemandangan hijau {kota}.',
                'Akses ke titik pandang utama cukup mudah dan dikelilingi bentang alam yang asri.',
                'Banyak spot teduh di bawah pohon besar untuk duduk santai bersama keluarga.',
                'Kebersihan kawasan alam ini relatif terjaga berkat kesadaran pengunjung dan pengelola.',
                'Cahaya pagi di antara pepohonan dan perbukitan menciptakan suasana yang menyegarkan.',
                'Aliran air dan vegetasi di sekitar lokasi terlihat sehat dan tidak rusak.',
                'Dari titik tertinggi di area ini, hamparan alam sekitar {kota} terlihat sangat luas.',
                'Biaya masuknya ramah di kantong dan cocok untuk rekreasi singkat akhir pekan.',
                'Jalur jalan kaki di dalam kawasan rapi dan aman dilalui berbagai usia.',
                'Udara sejuk langsung terasa begitu turun dari kendaraan di area parkir.',
                'Tempat yang pas untuk menenangkan pikiran jauh dari keramaian lalu lintas.',
            ] : [
                'Jalur pejalan kaki di dalam kawasan masih berupa tanah yang licin saat basah.',
                'Penunjuk arah di dalam area wisata alam ini belum lengkap sehingga mudah bingung.',
                'Tempat duduk dan gazebo istirahat masih sedikit dan beberapa papan kayunya lapuk.',
                'Sampah plastik masih terlihat di semak-semak pinggir area istirahat.',
                'Fasilitas toilet dan air bersih di lokasi belum memadai saat pengunjung ramai.',
                'Akses jalan menuju kawasan cukup berbatu di beberapa kilometer terakhir.',
                'Belum ada pos informasi yang siaga untuk menjelaskan rute aman di dalam area.',
                'Area parkir masih sempit dan berdebu ketika cuaca sedang terik.',
                'Beberapa titik tepian jurang atau sungai belum dipasangi pagar pembatas.',
                'Penerangan jalur sangat minim jika berkunjung mendekati sore hari.',
                'Warung makan di sekitar lokasi sangat terbatas, jadi perlu bawa bekal sendiri.',
                'Perawatan taman dan pemangkasan rumput liar terlihat kurang rutin dilakukan.',
            ],
        ];

        return $petaObservasi[$kelompokKonteks] ?? $petaObservasi['alam'];
    }

    /**
     * Mengembalikan daftar kalimat tips atau penutup sesuai rating bintang.
     *
     * @return list<string>
     */
    private function ambilBankSaran(int $rating): array
    {
        if ($rating === 5) {
            return [
                'Datanglah sekitar jam 8 pagi supaya belum terlalu ramai dan udaranya masih segar.',
                'Jangan lupa bawa kamera atau ponsel dengan baterai penuh karena banyak sudut bagus.',
                'Siapkan uang tunai secukupnya karena beberapa loket dan warung belum terima QRIS.',
                'Pakai sepatu atau sandal yang nyaman untuk jalan kaki mengelilingi area.',
                'Bawa air minum sendiri dan tetap jaga kebersihan dengan membawa pulang sampah.',
                'Kalau datang saat akhir pekan, usahakan berangkat lebih awal biar gampang dapat parkir.',
                'Bawa jaket tipis atau topi tergantung cuaca karena angin di area terbuka cukup terasa.',
                'Pastikan cek prakiraan cuaca sebelum berangkat agar pemandangan terlihat maksimal.',
                'Cocok sekali dijadikan agenda seharian penuh bareng keluarga atau rombongan teman.',
                'Luangkan waktu mampir ke warung warga sekitar untuk mencicipi jajanan hangat.',
                'Datang menjelang sore juga enak karena cahayanya lembut dan tidak terlalu panas.',
                'Pastikan kendaraan dalam kondisi prima sebelum berangkat menyusuri jalur menuju lokasi.',
            ];
        }

        if ($rating === 4) {
            return [
                'Sebaiknya datang pagi sebelum siang supaya suasana lebih tenang dan parkir masih lega.',
                'Bawa alas kaki yang nyaman serta uang pecahan kecil untuk parkir dan tiket masuk.',
                'Siapkan jas hujan lipat atau payung terutama kalau berkunjung di musim hujan.',
                'Bawa air minum dan camilan ringan secukupnya dari kota sebelum masuk kawasan.',
                'Kalau bawa anak kecil, tetap awasi di area terbuka agar tetap aman selama bermain.',
                'Cek peta rute lebih dulu karena di beberapa simpang papan petunjuknya kecil.',
                'Lebih nyaman berkunjung di hari biasa supaya tidak perlu antre di titik foto.',
                'Tetap ikuti arahan warga atau penjaga lokal supaya kunjungan berjalan lancar.',
                'Gunakan tabir surya atau topi jika datang antara pukul sebelas sampai dua siang.',
                'Parkirkan kendaraan di area resmi yang dijaga warga supaya lebih aman.',
                'Luangkan waktu sekitar dua sampai tiga jam agar bisa menikmati seluruh sudutnya.',
                'Semoga ke depan fasilitas toilet dan tempat duduknya makin ditambah pengelola.',
            ];
        }

        if ($rating === 3) {
            return [
                'Sebaiknya jadikan tempat persinggahan sambil menuju destinasi lain di sekitarnya.',
                'Tanyakan dulu kondisi jalan ke warga sekitar sebelum masuk terlalu jauh.',
                'Bawa perlengkapan pribadi termasuk tisu dan air minum karena fasilitas masih terbatas.',
                'Datanglah saat cuaca cerah karena jalur tanah akan kurang nyaman saat hujan.',
                'Siapkan ekspektasi yang realistis dan nikmati saja suasana alam yang ada.',
                'Usahakan tidak datang terlalu sore karena penerangan jalan keluar masih minim.',
                'Semoga pengelola segera merapikan papan petunjuk arah dan kebersihan area duduk.',
                'Pakai kendaraan yang suspensinya nyaman kalau jalan masuk belum beraspal mulus.',
                'Hubungi kontak pengelola lebih dulu jika berencana datang dalam rombongan besar.',
                'Bawa uang tunai pas untuk retribusi lokal dan parkir di sekitar pintu masuk.',
                'Hindari datang saat puncak liburan kalau tidak suka suasana terlalu padat di ruang sempit.',
                'Dengan sedikit pembenahan fasilitas umum, tempat ini pasti bisa jauh lebih menarik.',
            ];
        }

        if ($rating === 2) {
            return [
                'Perlu persiapan ekstra seperti bekal minum dan alas kaki anti licin kalau tetap mau ke sini.',
                'Sebaiknya cek kondisi terbaru dari warga lokal sebelum memutuskan berangkat.',
                'Pengelola perlu segera memperbaiki fasilitas toilet dan membersihkan sampah yang menumpuk.',
                'Kurang disarankan untuk membawa lansia atau balita sampai akses jalannya diperbaiki.',
                'Pastikan kendaraan kuat menanjak atau melewati jalan bergelombang sebelum ke lokasi.',
                'Semoga ada perhatian dari pengelola setempat agar potensinya tidak sia-sia.',
                'Jika mencari fasilitas lengkap dan rapi, lebih baik pilih destinasi lain yang lebih siap.',
                'Datanglah di siang hari saja dan hindari bertahan sampai gelap demi keamanan.',
                'Butuh penambahan papan informasi dan tempat sampah di titik-titik kumpul pengunjung.',
                'Transparansi tarif parkir dan tiket masuk juga sebaiknya segera dirapikan.',
                'Akan jauh lebih nyaman kalau ada petugas resmi yang berjaga di pos pintu masuk.',
                'Untuk sementara cukup sekali saja berkunjung sambil menunggu pembenahan di masa depan.',
            ];
        }

        return [
            'Sebaiknya tunda dulu kunjungan ke sini sampai pengelola selesai memperbaiki akses dan fasilitas.',
            'Pengelola dan dinas terkait perlu turun tangan membenahi kebersihan serta keamanan jalur.',
            'Jangan lupa cari informasi kondisi terkini terlebih dahulu agar tidak kecewa di jalan.',
            'Untuk rombongan keluarga, sangat disarankan mencari alternatif lokasi lain yang lebih terawat.',
            'Perlu pembenahan mendasar mulai dari jalan masuk, papan arah, hingga kamar mandi umum.',
            'Sayang sekali jika tempat di daerah ini dibiarkan tanpa pengelolaan yang jelas.',
            'Pastikan bertanya ke warga di jalan utama sebelum memasuki akses jalan kecilnya.',
            'Semoga evaluasi dari pengunjung bisa mendorong perbaikan nyata dalam waktu dekat.',
            'Hindari datang saat cuaca mendung atau hujan karena kondisi jalan sangat berisiko licin.',
            'Belum direkomendasikan sebelum ada kepastian jadwal buka dan petugas jaga resmi.',
            'Perlu penataan ulang area parkir serta penyediaan tempat sampah yang memadai.',
            'Lebih baik alihkan rencana liburan ke destinasi terdekat lain yang fasilitasnya sudah siap.',
        ];
    }

    /**
     * Menyelaraskan sequence tabel jika role database saat ini memiliki hak UPDATE pada sequence.
     *
     * @param list<string> $daftarTabel
     */
    private function sinkronkanSequenceAman(array $daftarTabel): void
    {
        foreach ($daftarTabel as $namaTabel) {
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
}
