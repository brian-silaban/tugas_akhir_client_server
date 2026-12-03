/**
 * Peta Interaktif Hybrid (Leaflet.js), Multi-Filter Checkbox, Radius Layanan & Jalur Rute
 *
 * Fitur utama:
 * 1. Mengambil data 4 kelompok mitra (Transportasi, Kuliner, Penginapan, Tur Guide) secara paralel
 *    melalui proxy CI4 memakai Promise.allSettled() sehingga kegagalan 1 mitra tidak mengganggu 3 lainnya.
 * 2. Memvalidasi seluruh koordinat masuk (numerik, rentang -90..90 / -180..180, bukan 0 atau kosong).
 * 3. Filter kotak ceklis multi-pilih: pengguna bisa mencentang 1, beberapa, atau semua kategori,
 *    dan pin peta serta daftar kartu di bawah langsung tersinkronisasi penuh.
 * 4. Radius layanan otomatis & interaktif ala Google Maps tanpa batasan zoom < 13.
 * 5. Jalur rute jalan raya (OSRM) dari destinasi wisata ke mitra saat pin atau kartu diklik,
 *    lengkap dengan kartu popup informatif (foto, badge, rating, tarif, rute, kontak, & aksi).
 *
 * Anggota 2 (Brian) — Integrasi Multi-API & Hybrid UI
 */
(function () {
    'use strict';

    const konfigurasiKategoriPin = {
        destinasi: {
            label: 'Wisata',
            warna: '#16a34a',
            warnaTeks: '#ffffff',
            fotoCadangan: 'https://images.unsplash.com/photo-1501854140801-50d01698950b?auto=format&fit=crop&w=640&q=80',
        },
        kuliner: {
            label: 'Kuliner',
            warna: '#ea580c',
            warnaTeks: '#ffffff',
            fotoCadangan: 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=640&q=80',
        },
        penginapan: {
            label: 'Penginapan',
            warna: '#2563eb',
            warnaTeks: '#ffffff',
            fotoCadangan: 'https://images.unsplash.com/photo-1566073771259-6a8506099945?auto=format&fit=crop&w=640&q=80',
        },
        transportasi: {
            label: 'Transportasi',
            warna: '#7c3aed',
            warnaTeks: '#ffffff',
            fotoCadangan: 'https://images.unsplash.com/photo-1544620347-c4fd4a3d5957?auto=format&fit=crop&w=640&q=80',
        },
        tur_guide: {
            label: 'Tour Guide',
            warna: '#eab308',
            warnaTeks: '#1e1b19',
            fotoCadangan: 'https://images.unsplash.com/photo-1551632811-561732d1e306?auto=format&fit=crop&w=640&q=80',
        },
    };

    const warnaPerMitra = {
        destinasi: konfigurasiKategoriPin.destinasi.warna,
        kuliner: konfigurasiKategoriPin.kuliner.warna,
        penginapan: konfigurasiKategoriPin.penginapan.warna,
        transportasi: konfigurasiKategoriPin.transportasi.warna,
        tur_guide: konfigurasiKategoriPin.tur_guide.warna,
    };

    const warnaTeksPinPerMitra = {
        destinasi: konfigurasiKategoriPin.destinasi.warnaTeks,
        kuliner: konfigurasiKategoriPin.kuliner.warnaTeks,
        penginapan: konfigurasiKategoriPin.penginapan.warnaTeks,
        transportasi: konfigurasiKategoriPin.transportasi.warnaTeks,
        tur_guide: konfigurasiKategoriPin.tur_guide.warnaTeks,
    };

    const ikonPerMitra = {
        destinasi: 'location_on',
        transportasi: 'directions_bus',
        kuliner: 'restaurant',
        penginapan: 'hotel',
        tur_guide: 'hiking',
    };

    function normalisasiKodeMitra(nilaiMentah) {
        const teks = String(nilaiMentah || '').trim().toLowerCase();
        if (teks === 'destinasi' || teks === 'wisata') {
            return 'destinasi';
        }
        if (teks === 'kuliner' || teks.indexOf('kuliner') !== -1 || teks.indexOf('makan') !== -1 || teks.indexOf('restoran') !== -1) {
            return 'kuliner';
        }
        if (teks === 'penginapan' || teks.indexOf('inap') !== -1 || teks.indexOf('hotel') !== -1) {
            return 'penginapan';
        }
        if (teks === 'transportasi' || teks.indexOf('transport') !== -1 || teks.indexOf('bus') !== -1 || teks.indexOf('travel') !== -1) {
            return 'transportasi';
        }
        if (teks === 'tur_guide' || teks.indexOf('guide') !== -1 || teks.indexOf('pemandu') !== -1) {
            return 'tur_guide';
        }
        return 'kuliner';
    }

    function formatRupiahJs(angka) {
        const nilai = Number(angka || 0);
        if (!Number.isFinite(nilai) || nilai <= 0) {
            return 'Gratis';
        }
        return 'Rp ' + Math.round(nilai).toLocaleString('id-ID');
    }

    function formatJarakKmJs(jarakKm) {
        const angka = (typeof jarakKm === 'number') ? jarakKm : Number(jarakKm);
        if (jarakKm === null || jarakKm === undefined || jarakKm === '' || !Number.isFinite(angka) || angka < 0) {
            return '';
        }
        return angka.toLocaleString('id-ID', {
            minimumFractionDigits: 1,
            maximumFractionDigits: 1,
        }) + ' km';
    }

    function formatDurasiMenitJs(durasiMenit) {
        const menit = Number(durasiMenit);
        if (!Number.isFinite(menit) || menit <= 0) {
            return '';
        }
        const bulat = Math.round(menit);
        if (bulat < 60) {
            return '± ' + bulat + ' mnt';
        }
        const jam = Math.floor(bulat / 60);
        const sisaMenit = bulat % 60;
        if (sisaMenit === 0) {
            return '± ' + jam + ' jam';
        }
        return '± ' + jam + ' jam ' + sisaMenit + ' mnt';
    }

    function buatSvgCadanganFoto(judulTeks) {
        const teksAman = String(judulTeks || 'JejakSumut').slice(0, 28).replace(/[<>&"']/g, '');
        const svg =
            '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="140" viewBox="0 0 320 140">' +
            '<rect width="320" height="140" fill="#f4ece8"/>' +
            '<path d="M96 96l34-38 26 28 20-22 48 32H96z" fill="#bec8ca"/>' +
            '<circle cx="122" cy="48" r="10" fill="#d97706" opacity="0.65"/>' +
            '<text x="160" y="120" text-anchor="middle" font-family="sans-serif" font-size="11" fill="#6f797a">' +
            teksAman +
            '</text></svg>';
        return 'data:image/svg+xml;charset=UTF-8,' + encodeURIComponent(svg);
    }

    /**
     * Mengubah nomor kontak menjadi format WhatsApp internasional (08... -> 628...).
     */
    function formatNomorWhatsApp(dataMitra) {
        const daftarKandidat = [
            dataMitra.whatsapp,
            dataMitra.no_wa,
            dataMitra.kontak,
            dataMitra.no_telp,
            dataMitra.telepon,
            dataMitra.no_hp,
        ];

        for (let i = 0; i < daftarKandidat.length; i += 1) {
            const teks = String(daftarKandidat[i] || '').trim();
            if (!teks) {
                continue;
            }

            const hasilCocok = teks.match(/(?:\+?62|0)[\s.-]*8[\d\s.-]{6,15}/);
            if (!hasilCocok) {
                continue;
            }

            let angka = hasilCocok[0].replace(/\D/g, '');
            if (angka.startsWith('08')) {
                angka = '62' + angka.slice(1);
            } else if (angka.startsWith('8')) {
                angka = '62' + angka;
            }

            if (angka.length >= 10 && angka.length <= 15) {
                return angka;
            }
        }

        return '';
    }

    function buatIkonSvgWhatsApp() {
        const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
        svg.setAttribute('viewBox', '0 0 24 24');
        svg.setAttribute('width', '14');
        svg.setAttribute('height', '14');
        svg.setAttribute('fill', 'currentColor');
        svg.setAttribute('aria-hidden', 'true');

        const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
        path.setAttribute(
            'd',
            'M12.04 2C6.58 2 2.13 6.45 2.13 11.91c0 1.75.46 3.45 1.32 4.95L2.05 22l5.25-1.38c1.45.79 3.08 1.21 4.74 1.21 5.46 0 9.91-4.45 9.91-9.91C21.95 6.45 17.5 2 12.04 2zm5.77 14.12c-.24.68-1.41 1.3-1.95 1.38-.5.08-1.13.11-1.83-.11-.42-.13-.96-.31-1.66-.61-2.92-1.26-4.82-4.2-4.97-4.4-.15-.2-1.19-1.58-1.19-3.02 0-1.44.75-2.15 1.02-2.44.27-.29.59-.37.78-.37.2 0 .39 0 .56.01.18.01.42-.07.66.5.24.59.83 2.02.9 2.17.07.15.12.32.02.52-.1.2-.15.32-.3.5-.15.17-.31.38-.44.51-.15.15-.3.31-.13.61.17.29.76 1.25 1.63 2.02 1.12 1 2.06 1.31 2.36 1.46.3.15.47.12.64-.08.17-.2.74-.86.94-1.16.2-.29.4-.24.67-.15.27.1 1.73.82 2.03.96.3.15.49.22.56.34.08.12.08.7-.16 1.38z'
        );
        svg.appendChild(path);
        return svg;
    }

    function buatBarisMetaPopup(namaIkon, teksIsi) {
        const baris = document.createElement('div');
        baris.className = 'popup-mitra-meta-item';

        const ikon = document.createElement('span');
        ikon.className = 'material-symbols-outlined popup-mitra-meta-ikon';
        ikon.setAttribute('aria-hidden', 'true');
        ikon.textContent = namaIkon;

        const teks = document.createElement('span');
        teks.className = 'popup-mitra-meta-teks';
        teks.textContent = teksIsi;

        baris.appendChild(ikon);
        baris.appendChild(teks);
        return { baris: baris, teksEl: teks };
    }

    const wadahMitra = document.getElementById('bagian-rekomendasi-mitra');
    if (!wadahMitra) {
        return;
    }

    const konfigurasiMentah = wadahMitra.getAttribute('data-konfigurasi-mitra') || '{}';
    let konfigurasi = {};
    try {
        konfigurasi = JSON.parse(konfigurasiMentah);
    } catch (kesalahan) {
        return;
    }

    const urlProxyMitra = String(konfigurasi.url_proxy_mitra || '').replace(/\/+$/, '');
    const urlProxyTarif = String(konfigurasi.url_proxy_tarif || '');
    const urlProxyRute = String(konfigurasi.url_proxy_rute || '');
    const kotaAktif = String(konfigurasi.kota || 'Sumatera Utara');
    const batasPerMitra = Number(konfigurasi.batas || 12);
    const infoDestinasi = konfigurasi.destinasi || {};
    const daftarMitraMeta = Array.isArray(konfigurasi.daftar_mitra) ? konfigurasi.daftar_mitra : [];

    if (!urlProxyMitra || daftarMitraMeta.length === 0) {
        return;
    }

    const metaPerKodeMitra = {};
    daftarMitraMeta.forEach(function (meta) {
        const kode = String(meta.kode_mitra || '');
        if (kode) {
            metaPerKodeMitra[kode] = meta;
        }
    });

    const daftarCheckboxMitra = wadahMitra.querySelectorAll('[data-filter-mitra]');
    const daftarKotakMitra = wadahMitra.querySelectorAll('[data-kotak-mitra]');
    const tombolPilihSemuaEl = document.getElementById('tombol-pilih-semua-mitra');
    const infoStatusDaftarEl = document.getElementById('info-status-daftar-mitra');
    const wadahDaftarTerpaduEl = document.getElementById('daftar-kartu-mitra-terpadu');
    const ringkasanRadiusEl = document.getElementById('ringkasan-radius-peta');
    const infoJalurPetaEl = document.getElementById('info-jalur-peta');
    const statusPetaEl = document.getElementById('status-peta-hybrid');
    const kanvasPetaEl = document.getElementById('kanvas-peta-hybrid');
    const pilihRadiusEl = document.getElementById('pilih-radius-mitra');
    const tombolFokusDestinasi = document.getElementById('tombol-fokus-destinasi');

    const kategoriTerpilih = new Set(Object.keys(metaPerKodeMitra));
    const hasilPerMitra = {};
    const dataMentahPerMitra = {};
    const daftarTampilPerMitra = {};
    const layerPerMitra = {};
    const pinBerdasarkanKunci = {};
    const kartuBerdasarkanKunci = {};
    const cacheRuteJs = {};

    let petaHybrid = null;
    let pinDestinasiUtama = null;
    let lingkaranRadius = null;
    let layerJalurAktif = null;
    let kunciPinRuteAktif = null;
    let radiusAktifKm = 25;
    let formTarifSudahDibangun = false;

    /**
     * Memvalidasi koordinat GPS agar nilai kosong, NaN, atau di luar rentang bumi tidak merusak peta.
     */
    function validasiKoordinatJs(latMentah, lngMentah) {
        if (latMentah === null || latMentah === undefined || typeof latMentah === 'boolean' ||
            lngMentah === null || lngMentah === undefined || typeof lngMentah === 'boolean') {
            return null;
        }

        if (String(latMentah).trim() === '' || String(lngMentah).trim() === '') {
            return null;
        }

        const lat = Number(latMentah);
        const lng = Number(lngMentah);

        if (!Number.isFinite(lat) || !Number.isFinite(lng)) {
            return null;
        }
        if (lat < -90 || lat > 90 || lng < -180 || lng > 180) {
            return null;
        }
        if (lat === 0 || lng === 0) {
            return null;
        }

        return { lat: lat, lng: lng };
    }

    /**
     * Menghitung jarak garis lurus dua koordinat GPS dalam kilometer memakai map.distance() Leaflet.
     */
    function hitungJarakKmJs(lat1, lng1, lat2, lng2) {
        if (petaHybrid && typeof petaHybrid.distance === 'function') {
            const jarakMeter = petaHybrid.distance([lat1, lng1], [lat2, lng2]);
            if (Number.isFinite(jarakMeter)) {
                return Math.round((jarakMeter / 1000) * 100) / 100;
            }
        }

        const radiusBumiKm = 6371;
        const selisihLat = ((lat2 - lat1) * Math.PI) / 180;
        const selisihLng = ((lng2 - lng1) * Math.PI) / 180;
        const komponen =
            Math.sin(selisihLat / 2) * Math.sin(selisihLat / 2) +
            Math.cos((lat1 * Math.PI) / 180) *
                Math.cos((lat2 * Math.PI) / 180) *
                Math.sin(selisihLng / 2) *
                Math.sin(selisihLng / 2);

        const sudut = 2 * Math.atan2(Math.sqrt(komponen), Math.sqrt(1 - komponen));
        return Math.round(radiusBumiKm * sudut * 100) / 100;
    }

    function buatUrlGoogleMapsRute(koordinatTujuan) {
        if (!koordinatTujuan) {
            return '';
        }
        const tujuan = koordinatTujuan.lat + ',' + koordinatTujuan.lng;
        if (koordinatDestinasi) {
            const asal = koordinatDestinasi.lat + ',' + koordinatDestinasi.lng;
            return 'https://www.google.com/maps/dir/?api=1&origin=' + encodeURIComponent(asal) +
                '&destination=' + encodeURIComponent(tujuan) + '&travelmode=driving';
        }
        return 'https://www.google.com/maps?q=' + encodeURIComponent(tujuan);
    }

    function buatIkonPinLeaflet(kodeJenis, ukuranBesar) {
        if (typeof window.L === 'undefined') {
            return null;
        }
        const warna = warnaPerMitra[kodeJenis] || '#7c3aed';
        const warnaTeks = warnaTeksPinPerMitra[kodeJenis] || '#ffffff';
        const namaIkon = ikonPerMitra[kodeJenis] || 'place';
        const dimensi = ukuranBesar ? 38 : 32;
        const ukuranIkon = ukuranBesar ? '19px' : '16px';

        const elemenPin = document.createElement('div');
        elemenPin.style.width = dimensi + 'px';
        elemenPin.style.height = dimensi + 'px';
        elemenPin.style.borderRadius = '9999px';
        elemenPin.style.backgroundColor = warna;
        elemenPin.style.border = '2.5px solid #ffffff';
        elemenPin.style.boxShadow = '0 4px 10px rgba(0,0,0,0.28)';
        elemenPin.style.display = 'flex';
        elemenPin.style.alignItems = 'center';
        elemenPin.style.justifyContent = 'center';
        elemenPin.style.color = warnaTeks;

        const ikonSpan = document.createElement('span');
        ikonSpan.className = 'material-symbols-outlined';
        ikonSpan.style.fontSize = ukuranIkon;
        ikonSpan.style.lineHeight = '1';
        ikonSpan.textContent = namaIkon;
        elemenPin.appendChild(ikonSpan);

        return window.L.divIcon({
            html: elemenPin,
            className: 'pin-jejaksumut',
            iconSize: [dimensi, dimensi],
            iconAnchor: [dimensi / 2, dimensi / 2],
            popupAnchor: [0, -(dimensi / 2)],
        });
    }

    /**
     * Membangun kartu mini popup informatif untuk pin Destinasi Utama.
     */
    function buatKontenPopupDestinasi(dataDestinasi, koordinat) {
        const kartu = document.createElement('div');
        kartu.className = 'popup-mitra-kartu';

        const fotoUtama = String(dataDestinasi.foto_utama || '').trim();
        const svgCadangan = buatSvgCadanganFoto(dataDestinasi.nama || 'Wisata Sumatera Utara');
        const wadahFoto = document.createElement('div');
        wadahFoto.className = 'popup-mitra-wadah-foto';

        const img = document.createElement('img');
        img.className = 'popup-mitra-foto';
        img.alt = String(dataDestinasi.nama || 'Destinasi Wisata');
        img.loading = 'lazy';
        img.src = /^https?:\/\//i.test(fotoUtama) ? fotoUtama : konfigurasiKategoriPin.destinasi.fotoCadangan;
        img.addEventListener('error', function () {
            if (img.src !== svgCadangan) {
                img.src = svgCadangan;
            }
        });
        wadahFoto.appendChild(img);
        kartu.appendChild(wadahFoto);

        const isi = document.createElement('div');
        isi.className = 'popup-mitra-isi';

        const barisHeader = document.createElement('div');
        barisHeader.className = 'popup-mitra-header-baris';

        const lencana = document.createElement('span');
        lencana.className = 'popup-mitra-badge';
        lencana.style.backgroundColor = warnaPerMitra.destinasi;
        lencana.style.color = warnaTeksPinPerMitra.destinasi;
        lencana.textContent = 'Wisata Utama · ' + String(dataDestinasi.kategori || 'Wisata Sumut');
        barisHeader.appendChild(lencana);

        const ratingAngka = Number(dataDestinasi.rata_rating || 0);
        if (ratingAngka > 0) {
            const ratingEl = document.createElement('span');
            ratingEl.className = 'popup-mitra-rating';
            const bintang = document.createElement('span');
            bintang.className = 'material-symbols-outlined text-[13px] text-amber-600';
            bintang.style.fontVariationSettings = "'FILL' 1";
            bintang.setAttribute('aria-hidden', 'true');
            bintang.textContent = 'star';
            const nilaiRating = document.createElement('span');
            nilaiRating.textContent = ratingAngka.toFixed(1) + ' (' + Number(dataDestinasi.jumlah_ulasan || 0).toLocaleString('id-ID') + ')';
            ratingEl.appendChild(bintang);
            ratingEl.appendChild(nilaiRating);
            barisHeader.appendChild(ratingEl);
        }
        isi.appendChild(barisHeader);

        const judul = document.createElement('h3');
        judul.className = 'popup-mitra-judul';
        judul.textContent = String(dataDestinasi.nama || 'Destinasi Wisata');
        isi.appendChild(judul);

        const hargaEl = document.createElement('p');
        hargaEl.className = 'popup-mitra-harga';
        const hargaTiket = Number(dataDestinasi.harga_tiket || 0);
        hargaEl.textContent = hargaTiket > 0
            ? formatRupiahJs(hargaTiket) + ' / orang'
            : String(dataDestinasi.label_harga_tiket || 'Gratis');
        isi.appendChild(hargaEl);

        const metaDaftar = document.createElement('div');
        metaDaftar.className = 'popup-mitra-meta-daftar';

        const teksJam = String(dataDestinasi.jam_operasional || '').trim();
        if (teksJam) {
            metaDaftar.appendChild(buatBarisMetaPopup('schedule', teksJam).baris);
        }
        const teksAlamat = String(dataDestinasi.alamat || dataDestinasi.kota || 'Sumatera Utara').trim();
        metaDaftar.appendChild(
            buatBarisMetaPopup('location_on', teksAlamat + ' (' + koordinat.lat.toFixed(4) + ', ' + koordinat.lng.toFixed(4) + ')').baris
        );
        isi.appendChild(metaDaftar);

        const tombolMaps = document.createElement('a');
        tombolMaps.href = 'https://www.google.com/maps?q=' + koordinat.lat + ',' + koordinat.lng;
        tombolMaps.target = '_blank';
        tombolMaps.rel = 'noopener noreferrer';
        tombolMaps.className = 'popup-mitra-tombol-rute w-full';
        const ikonMaps = document.createElement('span');
        ikonMaps.className = 'material-symbols-outlined text-[15px]';
        ikonMaps.setAttribute('aria-hidden', 'true');
        ikonMaps.textContent = 'open_in_new';
        const labelMaps = document.createElement('span');
        labelMaps.textContent = 'Buka di Google Maps';
        tombolMaps.appendChild(ikonMaps);
        tombolMaps.appendChild(labelMaps);
        isi.appendChild(tombolMaps);

        kartu.appendChild(isi);
        return kartu;
    }

    /**
     * Membangun kartu mini popup informatif untuk setiap pin layanan mitra.
     */
    function buatKontenPopupMitra(kodeJenis, dataMitra, kunciPin) {
        const kodeMitra = normalisasiKodeMitra(kodeJenis || dataMitra.kategori || dataMitra.sub_label);
        const infoPin = konfigurasiKategoriPin[kodeMitra] || konfigurasiKategoriPin.kuliner;
        const jarakMentah = dataMitra.jarak_km;

        const kartu = document.createElement('div');
        kartu.className = 'popup-mitra-kartu';

        // 1. Foto lokasi
        const wadahFoto = document.createElement('div');
        wadahFoto.className = 'popup-mitra-wadah-foto';

        const urlFoto = String(dataMitra.foto_url || dataMitra.foto || '').trim();
        const svgCadangan = buatSvgCadanganFoto(dataMitra.nama || infoPin.label);
        const gambarLokasi = document.createElement('img');
        gambarLokasi.className = 'popup-mitra-foto';
        gambarLokasi.alt = String(dataMitra.nama || infoPin.label);
        gambarLokasi.loading = 'lazy';
        gambarLokasi.src = /^https?:\/\//i.test(urlFoto) ? urlFoto : infoPin.fotoCadangan;
        gambarLokasi.addEventListener('error', function () {
            if (gambarLokasi.src !== infoPin.fotoCadangan && !gambarLokasi.dataset.sudahCadangan) {
                gambarLokasi.dataset.sudahCadangan = '1';
                gambarLokasi.src = infoPin.fotoCadangan;
                return;
            }
            gambarLokasi.src = svgCadangan;
        });
        wadahFoto.appendChild(gambarLokasi);
        kartu.appendChild(wadahFoto);

        const wadahIsi = document.createElement('div');
        wadahIsi.className = 'popup-mitra-isi';

        // 2. Baris header: badge kategori + jarak + rating
        const barisHeader = document.createElement('div');
        barisHeader.className = 'popup-mitra-header-baris';

        const lencana = document.createElement('span');
        lencana.className = 'popup-mitra-badge';
        lencana.style.backgroundColor = infoPin.warna;
        lencana.style.color = infoPin.warnaTeks;

        const teksJarak = formatJarakKmJs(jarakMentah);
        const labelKategori = String(dataMitra.sub_label || infoPin.label);
        lencana.textContent = teksJarak ? (infoPin.label + ' • ' + teksJarak) : labelKategori;
        barisHeader.appendChild(lencana);

        const ratingAngka = Number(dataMitra.rating || 0);
        if (ratingAngka > 0) {
            const ratingEl = document.createElement('span');
            ratingEl.className = 'popup-mitra-rating';
            const bintang = document.createElement('span');
            bintang.className = 'material-symbols-outlined text-[13px] text-amber-600';
            bintang.style.fontVariationSettings = "'FILL' 1";
            bintang.setAttribute('aria-hidden', 'true');
            bintang.textContent = 'star';
            const nilaiRating = document.createElement('span');
            nilaiRating.textContent = ratingAngka.toFixed(1) + ' (' + Number(dataMitra.jumlah_ulasan || 0).toLocaleString('id-ID') + ')';
            ratingEl.appendChild(bintang);
            ratingEl.appendChild(nilaiRating);
            barisHeader.appendChild(ratingEl);
        }
        wadahIsi.appendChild(barisHeader);

        // 3. Judul lokasi
        const judulLokasi = document.createElement('h3');
        judulLokasi.className = 'popup-mitra-judul';
        judulLokasi.textContent = String(dataMitra.nama || 'Layanan Mitra');
        wadahIsi.appendChild(judulLokasi);

        // 4. Harga / estimasi tarif
        const tarifEl = document.createElement('p');
        tarifEl.className = 'popup-mitra-harga';
        if (dataMitra.teks_harga_khusus) {
            tarifEl.textContent = String(dataMitra.teks_harga_khusus);
        } else {
            const hargaAngka = Number(dataMitra.harga || 0);
            if (hargaAngka > 0) {
                tarifEl.textContent = formatRupiahJs(hargaAngka) + (dataMitra.satuan_harga ? ' ' + String(dataMitra.satuan_harga) : '');
            } else {
                tarifEl.textContent = labelKategori + ' · ' + String(dataMitra.kota || kotaAktif);
            }
        }
        wadahIsi.appendChild(tarifEl);

        // 5. Blok metadata terstruktur (alamat, info jalur rute, kontak/jadwal)
        const daftarMeta = document.createElement('div');
        daftarMeta.className = 'popup-mitra-meta-daftar';

        const teksAlamat = String(dataMitra.alamat || dataMitra.kota || kotaAktif).trim();
        if (teksAlamat) {
            daftarMeta.appendChild(buatBarisMetaPopup('location_on', teksAlamat).baris);
        }

        const barisRute = buatBarisMetaPopup(
            'directions',
            teksJarak ? ('Jarak lurus ' + teksJarak + ' · Memuat jalur jalan...') : 'Menghitung jalur rute...'
        );
        barisRute.teksEl.setAttribute('data-info-rute-popup', kunciPin);
        daftarMeta.appendChild(barisRute.baris);

        const teksKontak = String(dataMitra.kontak || '').trim();
        if (teksKontak) {
            daftarMeta.appendChild(buatBarisMetaPopup('call', teksKontak).baris);
        }
        wadahIsi.appendChild(daftarMeta);

        // 6. Deskripsi singkat maks 2 baris
        const teksDeskripsi = String(dataMitra.deskripsi || '').trim();
        if (teksDeskripsi) {
            const deskripsiSingkat = document.createElement('p');
            deskripsiSingkat.className = 'popup-mitra-deskripsi';
            deskripsiSingkat.textContent = teksDeskripsi;
            wadahIsi.appendChild(deskripsiSingkat);
        }

        // 7. Baris tombol aksi (maksimal 1 tombol primary + 1 tombol secondary)
        const wadahAksi = document.createElement('div');
        wadahAksi.className = 'popup-mitra-aksi-grup';

        const nomorWa = formatNomorWhatsApp(dataMitra);
        const urlEksternal = String(dataMitra.url_eksternal || '').trim();
        const koordinatPin = validasiKoordinatJs(dataMitra.latitude, dataMitra.longitude);
        const urlMapsRute = buatUrlGoogleMapsRute(koordinatPin);

        if (nomorWa) {
            const tombolWa = document.createElement('a');
            tombolWa.href = 'https://wa.me/' + nomorWa;
            tombolWa.target = '_blank';
            tombolWa.rel = 'noopener noreferrer';
            tombolWa.className = 'popup-mitra-tombol-wa';
            tombolWa.appendChild(buatIkonSvgWhatsApp());
            const labelWa = document.createElement('span');
            labelWa.textContent = 'Chat WhatsApp';
            tombolWa.appendChild(labelWa);
            wadahAksi.appendChild(tombolWa);
        } else if (/^https?:\/\//i.test(urlEksternal)) {
            const tombolLayanan = document.createElement('a');
            tombolLayanan.href = urlEksternal;
            tombolLayanan.target = '_blank';
            tombolLayanan.rel = 'noopener noreferrer';
            tombolLayanan.className = 'popup-mitra-tombol-primer';
            const ikonLayanan = document.createElement('span');
            ikonLayanan.className = 'material-symbols-outlined text-[15px]';
            ikonLayanan.setAttribute('aria-hidden', 'true');
            ikonLayanan.textContent = 'open_in_new';
            const labelLayanan = document.createElement('span');
            labelLayanan.textContent = 'Lihat Layanan';
            tombolLayanan.appendChild(ikonLayanan);
            tombolLayanan.appendChild(labelLayanan);
            wadahAksi.appendChild(tombolLayanan);
        }

        if (urlMapsRute) {
            const tombolMaps = document.createElement('a');
            tombolMaps.href = urlMapsRute;
            tombolMaps.target = '_blank';
            tombolMaps.rel = 'noopener noreferrer';
            tombolMaps.className = wadahAksi.childElementCount === 0
                ? 'popup-mitra-tombol-primer w-full'
                : 'popup-mitra-tombol-rute';
            const ikonRute = document.createElement('span');
            ikonRute.className = 'material-symbols-outlined text-[15px]';
            ikonRute.setAttribute('aria-hidden', 'true');
            ikonRute.textContent = 'directions';
            const labelRute = document.createElement('span');
            labelRute.textContent = wadahAksi.childElementCount === 0 ? 'Buka Rute Google Maps' : 'Rute Maps';
            tombolMaps.appendChild(ikonRute);
            tombolMaps.appendChild(labelRute);
            wadahAksi.appendChild(tombolMaps);
        }

        if (wadahAksi.childElementCount > 0) {
            wadahIsi.appendChild(wadahAksi);
        }

        kartu.appendChild(wadahIsi);
        return {
            elemenKartu: kartu,
            elemenInfoRute: barisRute.teksEl,
        };
    }

    const koordinatDestinasi = validasiKoordinatJs(infoDestinasi.lat, infoDestinasi.lng);
    if (!koordinatDestinasi) {
        radiusAktifKm = null;
        if (pilihRadiusEl) {
            pilihRadiusEl.value = 'semua';
            pilihRadiusEl.disabled = true;
            pilihRadiusEl.setAttribute('title', 'Filter radius membutuhkan koordinat GPS destinasi utama.');
        }
    } else if (pilihRadiusEl && pilihRadiusEl.value !== 'semua') {
        const nilaiAwal = Number(pilihRadiusEl.value);
        radiusAktifKm = Number.isFinite(nilaiAwal) && nilaiAwal > 0 ? nilaiAwal : 25;
    }

    function tambahkanLegendaDalamPeta() {
        if (!petaHybrid || typeof window.L === 'undefined') {
            return;
        }

        const kontrolLegenda = window.L.control({ position: 'bottomleft' });
        kontrolLegenda.onAdd = function () {
            const kotak = window.L.DomUtil.create('div', 'jejaksumut-legenda-peta');
            kotak.setAttribute('aria-label', 'Legenda keterangan warna pin peta');

            const judulLegenda = document.createElement('p');
            judulLegenda.className = 'jejaksumut-legenda-judul';
            judulLegenda.textContent = 'Keterangan Pin';
            kotak.appendChild(judulLegenda);

            const daftarLegendaEl = document.createElement('div');
            daftarLegendaEl.className = 'jejaksumut-legenda-daftar';

            const daftarBarisLegenda = [
                { label: 'Wisata', warna: warnaPerMitra.destinasi },
                { label: 'Kuliner', warna: warnaPerMitra.kuliner },
                { label: 'Penginapan', warna: warnaPerMitra.penginapan },
                { label: 'Transportasi', warna: warnaPerMitra.transportasi },
                { label: 'Tour Guide', warna: warnaPerMitra.tur_guide },
            ];

            daftarBarisLegenda.forEach(function (entri) {
                const baris = document.createElement('div');
                baris.className = 'jejaksumut-legenda-baris';

                const titik = document.createElement('span');
                titik.className = 'jejaksumut-legenda-titik';
                titik.style.backgroundColor = entri.warna;
                titik.setAttribute('aria-hidden', 'true');

                const teks = document.createElement('span');
                teks.textContent = entri.label;

                baris.appendChild(titik);
                baris.appendChild(teks);
                daftarLegendaEl.appendChild(baris);
            });

            kotak.appendChild(daftarLegendaEl);
            window.L.DomEvent.disableClickPropagation(kotak);
            window.L.DomEvent.disableScrollPropagation(kotak);
            return kotak;
        };

        kontrolLegenda.addTo(petaHybrid);
    }

    function perbaruiLingkaranRadiusPeta() {
        if (!petaHybrid || typeof window.L === 'undefined') {
            return;
        }

        if (lingkaranRadius) {
            petaHybrid.removeLayer(lingkaranRadius);
            lingkaranRadius = null;
        }

        if (!koordinatDestinasi || typeof radiusAktifKm !== 'number' || radiusAktifKm <= 0) {
            return;
        }

        lingkaranRadius = window.L.circle([koordinatDestinasi.lat, koordinatDestinasi.lng], {
            radius: radiusAktifKm * 1000,
            color: '#00545b',
            weight: 1.5,
            opacity: 0.55,
            dashArray: '6, 6',
            fillColor: '#00545b',
            fillOpacity: 0.05,
            interactive: false,
        }).addTo(petaHybrid);
    }

    function apakahDiDalamKontrolPeta(target) {
        if (!target || typeof target.closest !== 'function') {
            return false;
        }
        return Boolean(target.closest('.jejaksumut-legenda-peta, .leaflet-control, .leaflet-popup'));
    }

    function pasangInteraksiZoomGoogleMaps() {
        if (!kanvasPetaEl || !petaHybrid) {
            return;
        }

        kanvasPetaEl.addEventListener('wheel', function (event) {
            if (!event.ctrlKey || !petaHybrid || apakahDiDalamKontrolPeta(event.target)) {
                return;
            }

            event.preventDefault();
            event.stopPropagation();

            const batasBawah = petaHybrid.getMinZoom();
            const batasAtas = petaHybrid.getMaxZoom();
            const selisihZoom = Math.max(-0.6, Math.min(0.6, -event.deltaY * 0.015));
            const zoomTarget = Math.max(batasBawah, Math.min(batasAtas, petaHybrid.getZoom() + selisihZoom));
            const titikKursor = petaHybrid.mouseEventToContainerPoint(event);

            petaHybrid.setZoomAround(titikKursor, zoomTarget, { animate: false });
        }, { passive: false, capture: true });

        let waktuKlikKananTerakhir = 0;
        kanvasPetaEl.addEventListener('contextmenu', function (event) {
            if (!petaHybrid || apakahDiDalamKontrolPeta(event.target)) {
                return;
            }

            const waktuSekarang = Date.now();
            if (waktuSekarang - waktuKlikKananTerakhir <= 380) {
                event.preventDefault();
                waktuKlikKananTerakhir = 0;

                const zoomTarget = Math.max(petaHybrid.getMinZoom(), petaHybrid.getZoom() - 1);
                const titikKursor = petaHybrid.mouseEventToContainerPoint(event);
                petaHybrid.setZoomAround(titikKursor, zoomTarget);
                return;
            }

            waktuKlikKananTerakhir = waktuSekarang;
        });

        wadahMitra.addEventListener('transitionend', function (event) {
            if (event.target === wadahMitra && petaHybrid) {
                petaHybrid.invalidateSize({ pan: false });
            }
        });

        if ('ResizeObserver' in window) {
            const pengamatUkuran = new window.ResizeObserver(function () {
                if (petaHybrid) {
                    petaHybrid.invalidateSize({ pan: false });
                }
            });
            pengamatUkuran.observe(kanvasPetaEl);
        }
    }

    function tampilkanStatusPeta(teks) {
        if (!statusPetaEl) {
            return;
        }
        statusPetaEl.replaceChildren();
        const ikon = document.createElement('span');
        ikon.className = 'material-symbols-outlined text-sm text-primary shrink-0';
        ikon.setAttribute('aria-hidden', 'true');
        ikon.textContent = 'info';

        const pesan = document.createElement('span');
        pesan.textContent = teks;

        statusPetaEl.appendChild(ikon);
        statusPetaEl.appendChild(pesan);
        statusPetaEl.classList.remove('hidden');
    }

    function sembunyikanStatusPeta() {
        if (!statusPetaEl) {
            return;
        }
        statusPetaEl.replaceChildren();
        statusPetaEl.classList.add('hidden');
    }

    function inisialisasiPetaLeaflet() {
        if (!kanvasPetaEl || typeof window.L === 'undefined') {
            tampilkanStatusPeta('Peta interaktif tidak dapat dimuat pada peramban saat ini.');
            return;
        }

        const pusatAwal = koordinatDestinasi ? [koordinatDestinasi.lat, koordinatDestinasi.lng] : [2.95, 98.95];
        const zoomAwal = koordinatDestinasi ? 12 : 8;

        petaHybrid = window.L.map(kanvasPetaEl, {
            center: pusatAwal,
            zoom: zoomAwal,
            scrollWheelZoom: true,
            doubleClickZoom: true,
            touchZoom: true,
            boxZoom: true,
            keyboard: true,
            zoomControl: true,
            zoomSnap: 0.25,
            zoomDelta: 0.5,
            wheelDebounceTime: 20,
            wheelPxPerZoomLevel: 90,
            minZoom: 5,
            maxZoom: 19,
        });

        petaHybrid.scrollWheelZoom?.enable();
        petaHybrid.doubleClickZoom?.enable();
        petaHybrid.touchZoom?.enable();
        petaHybrid.boxZoom?.enable();
        petaHybrid.keyboard?.enable();

        window.L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
            maxZoom: 19,
            attribution: '&copy; OpenStreetMap contributors',
        }).addTo(petaHybrid);

        if (koordinatDestinasi) {
            pinDestinasiUtama = window.L.marker([koordinatDestinasi.lat, koordinatDestinasi.lng], {
                icon: buatIkonPinLeaflet('destinasi', true),
                zIndexOffset: 500,
            }).addTo(petaHybrid);

            pinDestinasiUtama.bindPopup(
                buatKontenPopupDestinasi(infoDestinasi, koordinatDestinasi),
                { maxWidth: 300, minWidth: 256 }
            );
        } else {
            tampilkanStatusPeta('Koordinat GPS destinasi utama belum tersedia; menampilkan peta wilayah Sumatera Utara.');
        }

        daftarMitraMeta.forEach(function (meta) {
            const kode = String(meta.kode_mitra || '');
            if (kode) {
                layerPerMitra[kode] = window.L.layerGroup().addTo(petaHybrid);
            }
        });

        tambahkanLegendaDalamPeta();
        perbaruiLingkaranRadiusPeta();
        pasangInteraksiZoomGoogleMaps();
    }

    /**
     * Menghapus jalur rute aktif dan menyembunyikan bilah info rute di bawah peta.
     */
    function hapusJalurAktif() {
        kunciPinRuteAktif = null;
        if (layerJalurAktif && petaHybrid) {
            petaHybrid.removeLayer(layerJalurAktif);
        }
        layerJalurAktif = null;

        if (infoJalurPetaEl) {
            infoJalurPetaEl.replaceChildren();
            infoJalurPetaEl.classList.add('hidden');
        }
    }

    function renderBilahInfoJalur(entriPin, teksDetail, sumberRute) {
        if (!infoJalurPetaEl || !entriPin) {
            return;
        }

        infoJalurPetaEl.replaceChildren();
        infoJalurPetaEl.classList.remove('hidden');

        const kolomInfo = document.createElement('div');
        kolomInfo.className = 'flex items-center gap-2.5 min-w-0';

        const titikWarna = document.createElement('span');
        titikWarna.className = 'w-3 h-3 rounded-full shrink-0 border border-white shadow-xs';
        titikWarna.style.backgroundColor = warnaPerMitra[entriPin.kodeMitra] || '#00545b';
        titikWarna.setAttribute('aria-hidden', 'true');

        const teksWrap = document.createElement('div');
        teksWrap.className = 'min-w-0';

        const judulRute = document.createElement('p');
        judulRute.className = 'text-xs font-bold text-on-surface truncate';
        judulRute.textContent = 'Rute ke ' + String(entriPin.item.nama || 'Mitra');

        const subRute = document.createElement('p');
        subRute.className = 'text-xs text-on-surface-variant tabular-nums';
        subRute.textContent = teksDetail + (sumberRute === 'jalan_raya' ? ' (Jalur Jalan Raya)' : '');

        teksWrap.appendChild(judulRute);
        teksWrap.appendChild(subRute);
        kolomInfo.appendChild(titikWarna);
        kolomInfo.appendChild(teksWrap);

        const kolomAksi = document.createElement('div');
        kolomAksi.className = 'flex items-center gap-2 shrink-0';

        const urlMaps = buatUrlGoogleMapsRute(entriPin.koordinat);
        if (urlMaps) {
            const tautanMaps = document.createElement('a');
            tautanMaps.href = urlMaps;
            tautanMaps.target = '_blank';
            tautanMaps.rel = 'noopener noreferrer';
            tautanMaps.className = 'inline-flex items-center gap-1 px-2.5 py-1.5 rounded-lg border border-primary/40 bg-white text-primary hover:bg-primary hover:text-on-primary text-xs font-semibold transition-colors';
            const ikonNav = document.createElement('span');
            ikonNav.className = 'material-symbols-outlined text-sm';
            ikonNav.setAttribute('aria-hidden', 'true');
            ikonNav.textContent = 'directions';
            const teksNav = document.createElement('span');
            teksNav.textContent = 'Buka Navigasi Google Maps';
            tautanMaps.appendChild(ikonNav);
            tautanMaps.appendChild(teksNav);
            kolomAksi.appendChild(tautanMaps);
        }

        const tombolTutup = document.createElement('button');
        tombolTutup.type = 'button';
        tombolTutup.id = 'tombol-tutup-jalur';
        tombolTutup.className = 'inline-flex items-center gap-1 px-2.5 py-1.5 rounded-lg border border-outline-variant/80 bg-white hover:bg-surface-container text-xs font-medium text-on-surface transition-colors';
        const ikonTutup = document.createElement('span');
        ikonTutup.className = 'material-symbols-outlined text-sm';
        ikonTutup.setAttribute('aria-hidden', 'true');
        ikonTutup.textContent = 'close';
        const teksTutup = document.createElement('span');
        teksTutup.textContent = 'Tutup Jalur';
        tombolTutup.appendChild(ikonTutup);
        tombolTutup.appendChild(teksTutup);
        tombolTutup.addEventListener('click', hapusJalurAktif);
        kolomAksi.appendChild(tombolTutup);

        infoJalurPetaEl.appendChild(kolomInfo);
        infoJalurPetaEl.appendChild(kolomAksi);
    }

    function gambarPolylineJalur(entriPin, dataRute, sesuaikanKamera) {
        if (!petaHybrid || typeof window.L === 'undefined' || !Array.isArray(dataRute.koordinat) || dataRute.koordinat.length < 2) {
            return;
        }

        if (layerJalurAktif) {
            petaHybrid.removeLayer(layerJalurAktif);
        }

        const apakahJalanRaya = dataRute.sumber_rute === 'jalan_raya';
        const warnaJalur = warnaPerMitra[entriPin.kodeMitra] || '#00545b';

        // Lapisan casing putih + garis jalur berwarna agar tetap kontras di atas peta OSM
        const garisCasing = window.L.polyline(dataRute.koordinat, {
            color: '#ffffff',
            weight: 7,
            opacity: 0.95,
            lineCap: 'round',
            lineJoin: 'round',
            interactive: false,
        });

        const garisInti = window.L.polyline(dataRute.koordinat, {
            color: warnaJalur,
            weight: 4.5,
            opacity: 0.95,
            dashArray: apakahJalanRaya ? null : '8, 7',
            lineCap: 'round',
            lineJoin: 'round',
            interactive: false,
        });

        layerJalurAktif = window.L.layerGroup([garisCasing, garisInti]).addTo(petaHybrid);

        const teksJarak = formatJarakKmJs(dataRute.jarak_km);
        const teksDurasi = formatDurasiMenitJs(dataRute.durasi_menit);
        const bagianInfo = [];
        if (teksJarak) {
            bagianInfo.push(teksJarak);
        }
        if (teksDurasi) {
            bagianInfo.push(teksDurasi);
        }
        const ringkasRute = bagianInfo.length > 0 ? bagianInfo.join(' · ') : 'Jalur tersedia';

        if (entriPin.elemenInfoRute) {
            entriPin.elemenInfoRute.textContent = (apakahJalanRaya ? 'Rute jalan: ' : 'Jarak garis lurus: ') + ringkasRute;
        }
        renderBilahInfoJalur(entriPin, ringkasRute, dataRute.sumber_rute);

        if (sesuaikanKamera) {
            const batasRute = garisInti.getBounds();
            if (batasRute && batasRute.isValid()) {
                petaHybrid.fitBounds(batasRute, { padding: [48, 48], maxZoom: 15 });
            }
        }
    }

    /**
     * Mengambil dan menggambar jalur jalan raya dari titik wisata ke pin mitra terpilih.
     */
    async function tampilkanJalurKeMitra(kunciPin, entriPin, opsi) {
        const sesuaikanKamera = Boolean(opsi && opsi.sesuaikanKamera);
        if (!petaHybrid || !entriPin || !entriPin.koordinat) {
            return;
        }

        if (!koordinatDestinasi) {
            if (sesuaikanKamera) {
                petaHybrid.flyTo([entriPin.koordinat.lat, entriPin.koordinat.lng], 14, { duration: 0.6 });
            }
            return;
        }

        kunciPinRuteAktif = kunciPin;

        // Jika rute sudah ada di cache browser, langsung gambar ulang secara instan
        if (cacheRuteJs[kunciPin]) {
            gambarPolylineJalur(entriPin, cacheRuteJs[kunciPin], sesuaikanKamera);
            return;
        }

        // Gambar pratinjau garis putus-putus sementara selama memanggil proxy OSRM
        const dataPratinjau = {
            sumber_rute: 'garis_lurus',
            jarak_km: entriPin.jarakKm,
            durasi_menit: null,
            koordinat: [
                [koordinatDestinasi.lat, koordinatDestinasi.lng],
                [entriPin.koordinat.lat, entriPin.koordinat.lng],
            ],
        };
        gambarPolylineJalur(entriPin, dataPratinjau, sesuaikanKamera);
        renderBilahInfoJalur(entriPin, 'Mengambil jalur jalan raya...', 'garis_lurus');

        if (!urlProxyRute) {
            return;
        }

        try {
            const param = new URLSearchParams({
                lat_asal: String(koordinatDestinasi.lat),
                lng_asal: String(koordinatDestinasi.lng),
                lat_tujuan: String(entriPin.koordinat.lat),
                lng_tujuan: String(entriPin.koordinat.lng),
            });
            const respon = await fetch(urlProxyRute + '?' + param.toString(), {
                headers: { Accept: 'application/json' },
            });
            const isiJson = await respon.json();

            if (!respon.ok || isiJson.status !== 'berhasil' || !isiJson.data) {
                return;
            }

            cacheRuteJs[kunciPin] = isiJson.data;

            // Pastikan pengguna belum berpindah mengklik pin mitra lain saat request berlangsung
            if (kunciPinRuteAktif !== kunciPin) {
                return;
            }

            gambarPolylineJalur(entriPin, isiJson.data, sesuaikanKamera);
        } catch (kesalahan) {
            // Pertahankan pratinjau garis lurus bila proxy rute sedang gagal
        }
    }

    function fokusKeDestinasiUtama() {
        if (!petaHybrid || !koordinatDestinasi) {
            return;
        }
        petaHybrid.flyTo([koordinatDestinasi.lat, koordinatDestinasi.lng], 13, { duration: 0.6 });
        if (pinDestinasiUtama) {
            pinDestinasiUtama.openPopup();
        }
    }

    function sesuaikanBatasPeta() {
        if (!petaHybrid || typeof window.L === 'undefined') {
            return;
        }

        const daftarTitik = [];
        if (koordinatDestinasi) {
            daftarTitik.push([koordinatDestinasi.lat, koordinatDestinasi.lng]);
        }

        Object.keys(pinBerdasarkanKunci).forEach(function (kunci) {
            const entriPin = pinBerdasarkanKunci[kunci];
            if (!entriPin || !entriPin.marker || !kategoriTerpilih.has(entriPin.kodeMitra)) {
                return;
            }
            const pos = entriPin.marker.getLatLng();
            daftarTitik.push([pos.lat, pos.lng]);
        });

        if (daftarTitik.length === 1) {
            if (lingkaranRadius) {
                petaHybrid.fitBounds(lingkaranRadius.getBounds(), { padding: [24, 24], maxZoom: 13 });
                return;
            }
            petaHybrid.setView(daftarTitik[0], 13);
            return;
        }

        if (daftarTitik.length > 1) {
            const batas = window.L.latLngBounds(daftarTitik);
            if (lingkaranRadius) {
                batas.extend(lingkaranRadius.getBounds());
            }
            petaHybrid.fitBounds(batas, { padding: [36, 36], maxZoom: 14 });
        }
    }

    function sorotKartu(kunciTarget) {
        Object.keys(kartuBerdasarkanKunci).forEach(function (kunci) {
            const kartu = kartuBerdasarkanKunci[kunci];
            if (!kartu) {
                return;
            }
            const aktif = (kunci === kunciTarget);
            kartu.classList.toggle('ring-2', aktif);
            kartu.classList.toggle('ring-primary', aktif);
            kartu.classList.toggle('shadow-md', aktif);
        });
    }

    function fokusPinDariKartu(kunciPin) {
        const entriPin = pinBerdasarkanKunci[kunciPin];
        sorotKartu(kunciPin);

        if (!entriPin || !petaHybrid) {
            return;
        }

        if (kanvasPetaEl) {
            const posisi = kanvasPetaEl.getBoundingClientRect();
            const diLuarViewport = posisi.top < 70 || posisi.bottom > window.innerHeight;
            if (diLuarViewport) {
                document.getElementById('peta-hybrid-mitra')?.scrollIntoView({
                    behavior: 'smooth',
                    block: 'center',
                });
            }
        }

        // Pastikan kategori pin aktif di peta sebelum membuka popup dan menggambar rute
        if (!kategoriTerpilih.has(entriPin.kodeMitra)) {
            kategoriTerpilih.add(entriPin.kodeMitra);
            perbaruiTampilanCheckbox();
            sinkronkanLayerPetaDenganFilter();
            renderSemuaKartuTerpadu();
        }

        const layerGrup = layerPerMitra[entriPin.kodeMitra];
        if (layerGrup && !petaHybrid.hasLayer(layerGrup)) {
            layerGrup.addTo(petaHybrid);
        }

        tampilkanJalurKeMitra(kunciPin, entriPin, { sesuaikanKamera: true });
        window.setTimeout(function () {
            entriPin.marker.openPopup();
        }, 250);
    }

    function sinkronkanLayerPetaDenganFilter() {
        if (!petaHybrid) {
            return;
        }

        Object.keys(layerPerMitra).forEach(function (kode) {
            const layer = layerPerMitra[kode];
            if (!layer) {
                return;
            }

            if (kategoriTerpilih.has(kode)) {
                if (!petaHybrid.hasLayer(layer)) {
                    layer.addTo(petaHybrid);
                }
            } else if (petaHybrid.hasLayer(layer)) {
                petaHybrid.removeLayer(layer);
            }
        });

        if (kunciPinRuteAktif) {
            const entriAktif = pinBerdasarkanKunci[kunciPinRuteAktif];
            if (!entriAktif || !kategoriTerpilih.has(entriAktif.kodeMitra)) {
                hapusJalurAktif();
            }
        }
    }

    function perbaruiTampilanCheckbox() {
        daftarCheckboxMitra.forEach(function (checkbox) {
            const kode = checkbox.getAttribute('data-filter-mitra');
            checkbox.checked = Boolean(kode && kategoriTerpilih.has(kode));
        });

        daftarKotakMitra.forEach(function (kotak) {
            const kode = kotak.getAttribute('data-kotak-mitra');
            const aktif = Boolean(kode && kategoriTerpilih.has(kode));
            kotak.classList.toggle('filter-mitra-kotak-aktif', aktif);
        });

        if (tombolPilihSemuaEl) {
            const semuaTercentang = kategoriTerpilih.size === Object.keys(metaPerKodeMitra).length;
            tombolPilihSemuaEl.textContent = semuaTercentang ? 'Hapus Semua' : 'Pilih Semua';
        }
    }

    function buatKartuMitra(kodeMitra, indeks, item, namaLayanan, apakahSorotanUtama) {
        const kunciPin = kodeMitra + '_' + indeks;
        const koordinatItem = validasiKoordinatJs(item.latitude, item.longitude);
        const infoPin = konfigurasiKategoriPin[kodeMitra] || konfigurasiKategoriPin.kuliner;

        const artikel = document.createElement('article');
        if (apakahSorotanUtama) {
            artikel.className = 'sm:col-span-2 bg-surface-container-lowest rounded-2xl overflow-hidden border border-surface-variant/50 shadow-sm hover:shadow-md transition-all group grid grid-cols-1 sm:grid-cols-12';
        } else {
            artikel.className = 'bg-surface-container-lowest rounded-2xl overflow-hidden border border-surface-variant/50 shadow-sm hover:shadow-md transition-all group flex flex-col justify-between h-full';
        }

        if (koordinatItem) {
            artikel.classList.add('cursor-pointer');
            artikel.setAttribute('data-kunci-pin', kunciPin);
            artikel.setAttribute('title', 'Klik untuk melihat lokasi dan jalur rute pada peta');
        }

        // 1. Bagian Gambar, Badge Kategori Warna Pin & Lencana Jarak
        const wadahFoto = document.createElement('div');
        wadahFoto.className = apakahSorotanUtama
            ? 'sm:col-span-5 relative aspect-[16/10] sm:aspect-auto sm:min-h-[220px] bg-surface-container overflow-hidden'
            : 'relative aspect-[16/10] w-full overflow-hidden bg-surface-container';

        const img = document.createElement('img');
        img.src = String(item.foto || infoPin.fotoCadangan);
        img.alt = String(item.nama || 'Layanan Mitra Sumatera Utara');
        img.loading = 'lazy';
        img.className = 'w-full h-full object-cover group-hover:scale-105 transition-transform duration-500 ease-out';
        img.addEventListener('error', function () {
            img.src = infoPin.fotoCadangan;
        });
        wadahFoto.appendChild(img);

        const wadahBadgeAtas = document.createElement('div');
        wadahBadgeAtas.className = 'absolute top-3 left-3 right-3 flex flex-wrap items-center gap-1.5';

        const lencanaKategori = document.createElement('span');
        lencanaKategori.className = 'px-2.5 py-1 rounded-full text-[11px] font-bold shadow-sm';
        lencanaKategori.style.backgroundColor = infoPin.warna;
        lencanaKategori.style.color = infoPin.warnaTeks;
        lencanaKategori.textContent = infoPin.label;
        wadahBadgeAtas.appendChild(lencanaKategori);

        if (item.sub_label && String(item.sub_label).toLowerCase() !== infoPin.label.toLowerCase()) {
            const lencanaSub = document.createElement('span');
            lencanaSub.className = 'px-2.5 py-1 rounded-full bg-surface-container-lowest/95 backdrop-blur-sm text-primary text-[11px] font-bold shadow-sm';
            lencanaSub.textContent = String(item.sub_label);
            wadahBadgeAtas.appendChild(lencanaSub);
        }
        wadahFoto.appendChild(wadahBadgeAtas);

        const teksJarak = formatJarakKmJs(item.jarak_km);
        if (teksJarak) {
            const lencanaJarak = document.createElement('span');
            lencanaJarak.className = 'absolute bottom-3 right-3 text-xs font-semibold tabular-nums px-2.5 py-1 rounded-full bg-black/75 text-white backdrop-blur-sm inline-flex items-center gap-1';
            const ikonJarak = document.createElement('span');
            ikonJarak.className = 'material-symbols-outlined text-xs';
            ikonJarak.setAttribute('aria-hidden', 'true');
            ikonJarak.textContent = 'near_me';
            const spanJarak = document.createElement('span');
            spanJarak.textContent = teksJarak;
            lencanaJarak.appendChild(ikonJarak);
            lencanaJarak.appendChild(spanJarak);
            wadahFoto.appendChild(lencanaJarak);
        }

        // 2. Bagian Konten Teks
        const wadahIsi = document.createElement('div');
        wadahIsi.className = apakahSorotanUtama
            ? 'sm:col-span-7 p-5 flex flex-col justify-between gap-4'
            : 'flex flex-col justify-between flex-1';

        const bagianAtas = document.createElement('div');
        bagianAtas.className = apakahSorotanUtama ? '' : 'p-5';

        const barisMeta = document.createElement('div');
        barisMeta.className = 'flex items-center justify-between gap-2 text-outline font-body-sm text-body-sm';

        const spanKota = document.createElement('span');
        spanKota.className = 'inline-flex items-center gap-1 truncate';
        const ikonKota = document.createElement('span');
        ikonKota.className = 'material-symbols-outlined text-xs text-primary';
        ikonKota.setAttribute('aria-hidden', 'true');
        ikonKota.textContent = 'pin_drop';
        const teksKota = document.createElement('span');
        teksKota.className = 'truncate';
        teksKota.textContent = String(item.kota || kotaAktif);
        spanKota.appendChild(ikonKota);
        spanKota.appendChild(teksKota);

        const spanRating = document.createElement('span');
        spanRating.className = 'font-metric-rating text-metric-rating text-on-surface inline-flex items-center gap-0.5 shrink-0 tabular-nums';
        const ikonBintang = document.createElement('span');
        ikonBintang.className = 'material-symbols-outlined text-xs text-amber-600';
        ikonBintang.style.fontVariationSettings = "'FILL' 1";
        ikonBintang.setAttribute('aria-hidden', 'true');
        ikonBintang.textContent = 'star';
        const nilaiRating = document.createElement('span');
        nilaiRating.textContent = Number(item.rating || 0).toFixed(1);
        const jumlahUlasan = document.createElement('span');
        jumlahUlasan.className = 'text-outline font-normal text-xs';
        jumlahUlasan.textContent = '(' + Number(item.jumlah_ulasan || 0).toLocaleString('id-ID') + ')';
        spanRating.appendChild(ikonBintang);
        spanRating.appendChild(nilaiRating);
        spanRating.appendChild(jumlahUlasan);

        barisMeta.appendChild(spanKota);
        barisMeta.appendChild(spanRating);
        bagianAtas.appendChild(barisMeta);

        const judul = document.createElement('h3');
        judul.className = apakahSorotanUtama
            ? 'font-headline-sm text-headline-sm text-on-surface mt-1.5'
            : 'font-headline-sm text-headline-sm text-on-surface mt-2 line-clamp-2';
        judul.textContent = String(item.nama || '');
        bagianAtas.appendChild(judul);

        if (item.deskripsi) {
            const deskripsi = document.createElement('p');
            deskripsi.className = apakahSorotanUtama
                ? 'font-body-md text-body-md text-on-surface-variant mt-2'
                : 'font-body-sm text-body-sm text-on-surface-variant mt-2 line-clamp-2';
            deskripsi.textContent = String(item.deskripsi);
            bagianAtas.appendChild(deskripsi);
        }

        const infoTambahan = document.createElement('div');
        infoTambahan.className = 'mt-3 space-y-1 text-outline font-body-sm text-body-sm';

        if (item.alamat) {
            const pAlamat = document.createElement('p');
            pAlamat.className = apakahSorotanUtama ? 'flex items-start gap-1.5' : 'truncate';
            if (apakahSorotanUtama) {
                const ikonAlamat = document.createElement('span');
                ikonAlamat.className = 'material-symbols-outlined text-sm text-primary shrink-0 mt-0.5';
                ikonAlamat.setAttribute('aria-hidden', 'true');
                ikonAlamat.textContent = 'location_on';
                const teksAlamat = document.createElement('span');
                teksAlamat.textContent = String(item.alamat);
                pAlamat.appendChild(ikonAlamat);
                pAlamat.appendChild(teksAlamat);
            } else {
                pAlamat.textContent = String(item.alamat);
            }
            infoTambahan.appendChild(pAlamat);
        }

        if (item.kontak) {
            const pKontak = document.createElement('p');
            pKontak.className = 'inline-flex items-center gap-1.5 tabular-nums';
            const ikonKontak = document.createElement('span');
            ikonKontak.className = 'material-symbols-outlined text-xs text-secondary shrink-0';
            ikonKontak.setAttribute('aria-hidden', 'true');
            ikonKontak.textContent = 'call';
            const teksKontak = document.createElement('span');
            teksKontak.textContent = String(item.kontak);
            pKontak.appendChild(ikonKontak);
            pKontak.appendChild(teksKontak);
            infoTambahan.appendChild(pKontak);
        }
        bagianAtas.appendChild(infoTambahan);

        // 3. Bagian Footer Harga & Tombol Aksi
        const bagianFooter = document.createElement('div');
        bagianFooter.className = apakahSorotanUtama
            ? 'pt-3 border-t border-surface-variant/40 flex flex-wrap items-center justify-between gap-3'
            : 'px-5 pb-5 pt-3 border-t border-surface-variant/40 flex items-center justify-between gap-2';

        const kolomHarga = document.createElement('div');
        kolomHarga.className = 'min-w-0';

        const labelTarif = document.createElement('span');
        labelTarif.className = 'font-label-caps text-label-caps text-outline uppercase block truncate';
        labelTarif.textContent = item.teks_harga_khusus
            ? String(item.label_tarif || 'Info Layanan')
            : 'Estimasi Tarif';

        const nilaiTarif = document.createElement('span');
        nilaiTarif.className = 'font-metric-price text-metric-price text-on-surface tabular-nums block truncate';
        if (item.teks_harga_khusus) {
            nilaiTarif.textContent = String(item.teks_harga_khusus);
        } else {
            const hargaAngka = Number(item.harga || 0);
            nilaiTarif.textContent = formatRupiahJs(hargaAngka);
            if (hargaAngka > 0 && item.satuan_harga) {
                const spanSatuan = document.createElement('span');
                spanSatuan.className = 'font-body-sm text-body-sm text-outline font-normal';
                spanSatuan.textContent = ' ' + String(item.satuan_harga);
                nilaiTarif.appendChild(spanSatuan);
            }
        }
        kolomHarga.appendChild(labelTarif);
        kolomHarga.appendChild(nilaiTarif);
        bagianFooter.appendChild(kolomHarga);

        const wadahAksi = document.createElement('div');
        wadahAksi.className = 'flex items-center gap-2 shrink-0';

        if (koordinatItem) {
            const tombolPeta = document.createElement('button');
            tombolPeta.type = 'button';
            tombolPeta.className = 'inline-flex items-center gap-1 px-2.5 py-2 rounded-lg border border-outline-variant/80 text-on-surface hover:border-primary hover:text-primary text-xs font-semibold transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary';
            tombolPeta.setAttribute('aria-label', 'Tunjukkan jalur rute ke ' + String(item.nama || 'lokasi') + ' di peta');

            const ikonPeta = document.createElement('span');
            ikonPeta.className = 'material-symbols-outlined text-sm text-primary';
            ikonPeta.setAttribute('aria-hidden', 'true');
            ikonPeta.textContent = 'directions';
            tombolPeta.appendChild(ikonPeta);

            const teksBtn = document.createElement('span');
            teksBtn.textContent = apakahSorotanUtama ? 'Lihat Jalur & Peta' : 'Jalur';
            tombolPeta.appendChild(teksBtn);

            tombolPeta.addEventListener('click', function (event) {
                event.stopPropagation();
                fokusPinDariKartu(kunciPin);
            });
            wadahAksi.appendChild(tombolPeta);
        }

        const urlEksternal = String(item.url_eksternal || '').trim();
        if (/^https?:\/\//i.test(urlEksternal)) {
            const tautan = document.createElement('a');
            tautan.href = urlEksternal;
            tautan.target = '_blank';
            tautan.rel = 'noopener noreferrer';
            tautan.className = apakahSorotanUtama
                ? 'inline-flex items-center gap-1.5 px-3.5 py-2 rounded-lg border border-primary text-primary hover:bg-primary hover:text-on-primary font-label-md text-label-md transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary'
                : 'w-9 h-9 rounded-lg border border-primary text-primary hover:bg-primary hover:text-on-primary flex items-center justify-center transition-colors shrink-0 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary';
            tautan.setAttribute('aria-label', 'Lihat layanan ' + String(item.nama || 'mitra'));
            tautan.addEventListener('click', function (event) {
                event.stopPropagation();
            });

            if (apakahSorotanUtama) {
                const teksLink = document.createElement('span');
                teksLink.textContent = 'Lihat Layanan';
                tautan.appendChild(teksLink);
            }
            const ikonLink = document.createElement('span');
            ikonLink.className = 'material-symbols-outlined text-sm';
            ikonLink.setAttribute('aria-hidden', 'true');
            ikonLink.textContent = 'open_in_new';
            tautan.appendChild(ikonLink);

            wadahAksi.appendChild(tautan);
        }

        if (wadahAksi.childElementCount > 0) {
            bagianFooter.appendChild(wadahAksi);
        }

        if (apakahSorotanUtama) {
            wadahIsi.appendChild(bagianAtas);
            wadahIsi.appendChild(bagianFooter);
            artikel.appendChild(wadahFoto);
            artikel.appendChild(wadahIsi);
        } else {
            const pembungkusAtas = document.createElement('div');
            pembungkusAtas.appendChild(wadahFoto);
            pembungkusAtas.appendChild(bagianAtas);
            artikel.appendChild(pembungkusAtas);
            artikel.appendChild(bagianFooter);
        }

        if (koordinatItem) {
            artikel.addEventListener('click', function () {
                fokusPinDariKartu(kunciPin);
            });
            kartuBerdasarkanKunci[kunciPin] = artikel;
        }

        return artikel;
    }

    function bangunFormCekTarifTransportasi(infoTransport) {
        const wadahForm = document.getElementById('wadah-form-cek-tarif-mitra');
        if (!wadahForm || !infoTransport || !Array.isArray(infoTransport.daftar_lokasi) || infoTransport.daftar_lokasi.length === 0) {
            return;
        }

        wadahForm.replaceChildren();
        const daftarLokasi = infoTransport.daftar_lokasi;
        const idAsalDefault = Number(infoTransport.id_asal_default || 0);
        const idTujuanDefault = Number(infoTransport.id_tujuan_default || 0);
        const namaTujuanTerdekat = String(infoTransport.nama_tujuan_terdekat || '');
        const jarakKeWisataKm = Number(infoTransport.jarak_ke_wisata_km || 0);

        const lokasiSumut = daftarLokasi.filter(function (l) {
            return Boolean(l.dalam_sumut);
        });
        const lokasiNasional = daftarLokasi.filter(function (l) {
            return !l.dalam_sumut;
        });

        const kotak = document.createElement('div');
        kotak.className = 'rounded-2xl border border-surface-variant/70 bg-surface-container-low p-4 sm:p-5';

        const header = document.createElement('div');
        header.className = 'mb-4';

        const judul = document.createElement('h3');
        judul.className = 'font-headline-sm text-headline-sm text-on-surface flex items-center gap-2';
        const ikonRute = document.createElement('span');
        ikonRute.className = 'material-symbols-outlined text-lg text-primary';
        ikonRute.setAttribute('aria-hidden', 'true');
        ikonRute.textContent = 'route';
        const teksJudul = document.createElement('span');
        teksJudul.textContent = 'Simulasi Cek Tarif & Jadwal Rute';
        judul.appendChild(ikonRute);
        judul.appendChild(teksJudul);
        header.appendChild(judul);

        if (namaTujuanTerdekat) {
            const subJudul = document.createElement('p');
            subJudul.className = 'font-body-sm text-body-sm text-on-surface-variant mt-1 tabular-nums';
            subJudul.textContent = 'Simpul terdekat dari wisata ini: ' + namaTujuanTerdekat + ' (sekitar ' + formatJarakKmJs(jarakKeWisataKm) + ')';
            header.appendChild(subJudul);
        }
        kotak.appendChild(header);

        function isiOpsiSelect(selectEl, nilaiDefault) {
            function tambahKelompok(judulGrup, daftar) {
                if (daftar.length === 0) {
                    return;
                }
                const grup = document.createElement('optgroup');
                grup.label = judulGrup;
                daftar.forEach(function (lok) {
                    const opt = document.createElement('option');
                    opt.value = String(lok.id);
                    opt.textContent = String(lok.nama_lokasi);
                    if (Number(lok.id) === nilaiDefault) {
                        opt.selected = true;
                    }
                    grup.appendChild(opt);
                });
                selectEl.appendChild(grup);
            }
            tambahKelompok('Sumatera Utara', lokasiSumut);
            tambahKelompok('Bandara & Kota Luar Sumut', lokasiNasional);
        }

        const form = document.createElement('form');
        form.id = 'form-cek-tarif-mitra';
        form.className = 'grid grid-cols-1 sm:grid-cols-12 gap-3 items-end';

        const kolomAsal = document.createElement('div');
        kolomAsal.className = 'sm:col-span-4';
        const labelAsal = document.createElement('label');
        labelAsal.htmlFor = 'input-asal-transport';
        labelAsal.className = 'block font-label-caps text-label-caps text-outline uppercase mb-1.5';
        labelAsal.textContent = 'Titik Berangkat';
        const selectAsal = document.createElement('select');
        selectAsal.id = 'input-asal-transport';
        selectAsal.name = 'id_asal';
        selectAsal.className = 'w-full rounded-xl border border-outline-variant/80 bg-surface-container-lowest px-3 py-2.5 text-sm text-on-surface focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/30';
        isiOpsiSelect(selectAsal, idAsalDefault);
        kolomAsal.appendChild(labelAsal);
        kolomAsal.appendChild(selectAsal);

        const kolomTujuan = document.createElement('div');
        kolomTujuan.className = 'sm:col-span-4';
        const labelTujuan = document.createElement('label');
        labelTujuan.htmlFor = 'input-tujuan-transport';
        labelTujuan.className = 'block font-label-caps text-label-caps text-outline uppercase mb-1.5';
        labelTujuan.textContent = 'Titik Tujuan';
        const selectTujuan = document.createElement('select');
        selectTujuan.id = 'input-tujuan-transport';
        selectTujuan.name = 'id_tujuan';
        selectTujuan.className = 'w-full rounded-xl border border-outline-variant/80 bg-surface-container-lowest px-3 py-2.5 text-sm text-on-surface focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/30';
        isiOpsiSelect(selectTujuan, idTujuanDefault);
        kolomTujuan.appendChild(labelTujuan);
        kolomTujuan.appendChild(selectTujuan);

        const kolomJam = document.createElement('div');
        kolomJam.className = 'sm:col-span-2';
        const labelJam = document.createElement('label');
        labelJam.htmlFor = 'input-jam-transport';
        labelJam.className = 'block font-label-caps text-label-caps text-outline uppercase mb-1.5';
        labelJam.textContent = 'Jam';
        const inputJam = document.createElement('input');
        inputJam.id = 'input-jam-transport';
        inputJam.type = 'time';
        inputJam.name = 'jam';
        inputJam.value = '08:30';
        inputJam.required = true;
        inputJam.className = 'w-full rounded-xl border border-outline-variant/80 bg-surface-container-lowest px-3 py-2.5 text-sm text-on-surface tabular-nums focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/30';
        kolomJam.appendChild(labelJam);
        kolomJam.appendChild(inputJam);

        const kolomTombol = document.createElement('div');
        kolomTombol.className = 'sm:col-span-2';
        const tombolSubmit = document.createElement('button');
        tombolSubmit.type = 'submit';
        tombolSubmit.id = 'tombol-cek-tarif-mitra';
        tombolSubmit.className = 'w-full inline-flex items-center justify-center gap-1.5 rounded-xl bg-primary px-4 py-2.5 text-sm font-semibold text-on-primary hover:bg-primary-container active:scale-[0.98] transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary disabled:opacity-60';
        const ikonCari = document.createElement('span');
        ikonCari.className = 'material-symbols-outlined text-base';
        ikonCari.setAttribute('aria-hidden', 'true');
        ikonCari.textContent = 'search';
        const teksTombol = document.createElement('span');
        teksTombol.textContent = 'Cek Tarif';
        tombolSubmit.appendChild(ikonCari);
        tombolSubmit.appendChild(teksTombol);
        kolomTombol.appendChild(tombolSubmit);

        form.appendChild(kolomAsal);
        form.appendChild(kolomTujuan);
        form.appendChild(kolomJam);
        form.appendChild(kolomTombol);
        kotak.appendChild(form);

        const wadahHasil = document.createElement('div');
        wadahHasil.id = 'hasil-cek-tarif-mitra';
        wadahHasil.className = 'hidden mt-4 pt-4 border-t border-surface-variant/60';
        wadahHasil.setAttribute('aria-live', 'polite');
        kotak.appendChild(wadahHasil);

        wadahForm.appendChild(kotak);

        function tampilkanStatusTarif(teks, apakahError) {
            wadahHasil.replaceChildren();
            wadahHasil.classList.remove('hidden');
            const p = document.createElement('p');
            p.className = apakahError
                ? 'rounded-xl border border-error/30 bg-error-container/60 px-4 py-3 text-sm text-on-error-container'
                : 'text-sm text-on-surface-variant';
            p.textContent = teks;
            wadahHasil.appendChild(p);
        }

        function renderHasilTarif(responJson) {
            wadahHasil.replaceChildren();
            wadahHasil.classList.remove('hidden');

            const data = responJson.data || {};
            const rute = data.rute || {};
            const asalNama = rute.asal && rute.asal.nama_lokasi ? rute.asal.nama_lokasi : '-';
            const tujuanNama = rute.tujuan && rute.tujuan.nama_lokasi ? rute.tujuan.nama_lokasi : '-';
            const jarakKm = typeof rute.jarak_km === 'number' ? rute.jarak_km : (rute.jarak_km || 0);
            const pilihan = Array.isArray(data.pilihan_transportasi) ? data.pilihan_transportasi : [];

            const ringkasan = document.createElement('div');
            ringkasan.className = 'flex flex-wrap items-center justify-between gap-2 mb-3 text-xs text-on-surface-variant';

            const infoRute = document.createElement('span');
            infoRute.className = 'font-medium text-on-surface';
            infoRute.textContent = asalNama + ' -> ' + tujuanNama + ' (' + jarakKm + ' km)';

            const infoLatensi = document.createElement('span');
            infoLatensi.className = 'tabular-nums';
            infoLatensi.textContent = pilihan.length + ' jadwal tersedia • ' + (responJson.waktu_respon_ms || 0) + ' ms';

            ringkasan.appendChild(infoRute);
            ringkasan.appendChild(infoLatensi);
            wadahHasil.appendChild(ringkasan);

            if (pilihan.length === 0) {
                const kosong = document.createElement('p');
                kosong.className = 'rounded-xl border border-surface-variant bg-surface-container-lowest px-4 py-3 text-sm text-on-surface-variant';
                kosong.textContent = 'Belum ada jadwal armada langsung pada rute dan jam keberangkatan tersebut. Coba rute antar-terminal/stasiun utama atau ubah jam berangkat.';
                wadahHasil.appendChild(kosong);
                return;
            }

            const daftarEl = document.createElement('ul');
            daftarEl.className = 'grid grid-cols-1 sm:grid-cols-2 gap-3';

            pilihan.forEach(function (opsi) {
                const itemEl = document.createElement('li');
                itemEl.className = 'rounded-xl border border-surface-variant/80 bg-surface-container-lowest px-4 py-3 flex items-center justify-between gap-3';

                const kolomKiri = document.createElement('div');
                kolomKiri.className = 'min-w-0';

                const namaArmada = document.createElement('p');
                namaArmada.className = 'text-sm font-semibold text-on-surface truncate';
                namaArmada.textContent = opsi.penyedia || 'Armada Mitra';

                const detailJadwal = document.createElement('p');
                detailJadwal.className = 'text-xs text-on-surface-variant mt-0.5 tabular-nums';
                detailJadwal.textContent = (opsi.jenis_transport || '-') + ' • Berlaku ' + (opsi.jam_berlaku || '-');

                kolomKiri.appendChild(namaArmada);
                kolomKiri.appendChild(detailJadwal);

                const hargaEl = document.createElement('span');
                hargaEl.className = 'text-sm font-bold text-primary shrink-0 tabular-nums';
                hargaEl.textContent = opsi.estimasi_tarif_format || '-';

                itemEl.appendChild(kolomKiri);
                itemEl.appendChild(hargaEl);
                daftarEl.appendChild(itemEl);
            });

            wadahHasil.appendChild(daftarEl);
        }

        form.addEventListener('submit', async function (event) {
            event.preventDefault();
            if (!urlProxyTarif) {
                return;
            }

            const idAsal = selectAsal.value;
            const idTujuan = selectTujuan.value;
            const jam = inputJam.value || '08:30';

            if (idAsal === idTujuan) {
                tampilkanStatusTarif('Titik berangkat dan titik tujuan tidak boleh sama.', true);
                return;
            }

            tombolSubmit.disabled = true;
            tampilkanStatusTarif('Memuat estimasi tarif dan jadwal perjalanan...', false);

            try {
                const parameter = new URLSearchParams({
                    id_asal: idAsal,
                    id_tujuan: idTujuan,
                    jam: jam,
                });
                const respon = await fetch(urlProxyTarif + '?' + parameter.toString(), {
                    headers: { Accept: 'application/json' },
                });
                const isiJson = await respon.json();

                if (!respon.ok || isiJson.status !== 'berhasil') {
                    tampilkanStatusTarif(isiJson.pesan || 'Gagal menghitung tarif rute transportasi.', true);
                    return;
                }

                renderHasilTarif(isiJson);
            } catch (kesalahan) {
                tampilkanStatusTarif('Koneksi ke proxy API transportasi terputus. Coba ulangi beberapa saat lagi.', true);
            } finally {
                tombolSubmit.disabled = false;
            }
        });
    }

    /**
     * Memperbarui pin & daftar terfilter untuk satu kategori mitra berdasarkan radius aktif.
     */
    function perbaruiDataMitraTunggal(kodeMitra, dataMitra, gagalMuat) {
        const jumlahEl = wadahMitra.querySelector('[data-jumlah-mitra="' + kodeMitra + '"]');
        const titikEl = wadahMitra.querySelector('[data-titik-mitra="' + kodeMitra + '"]');

        const daftarMentah = dataMitra && Array.isArray(dataMitra.daftar_item) ? dataMitra.daftar_item : [];
        const apakahLive = Boolean(dataMitra && dataMitra.sumber_data === 'api_mitra');

        // Hitung jarak otomatis memakai map.distance() dan validasi koordinat tiap item
        const daftarTerurut = daftarMentah
            .map(function (item) {
                const salinan = Object.assign({}, item);
                const koor = validasiKoordinatJs(salinan.latitude, salinan.longitude);
                if (!koor) {
                    salinan.latitude = null;
                    salinan.longitude = null;
                    salinan.koordinat_valid = false;
                    salinan.jarak_km = null;
                } else {
                    salinan.latitude = koor.lat;
                    salinan.longitude = koor.lng;
                    salinan.koordinat_valid = true;

                    if (koordinatDestinasi) {
                        salinan.jarak_km = hitungJarakKmJs(
                            koordinatDestinasi.lat,
                            koordinatDestinasi.lng,
                            koor.lat,
                            koor.lng
                        );
                    } else {
                        const jarakMentah = salinan.jarak_km;
                        const jarakValid = typeof jarakMentah !== 'boolean' &&
                            jarakMentah !== null &&
                            jarakMentah !== undefined &&
                            String(jarakMentah).trim() !== '' &&
                            Number.isFinite(Number(jarakMentah));
                        salinan.jarak_km = jarakValid ? Number(jarakMentah) : null;
                    }
                }
                return salinan;
            })
            .sort(function (a, b) {
                const jarakA = typeof a.jarak_km === 'number' ? a.jarak_km : 999999;
                const jarakB = typeof b.jarak_km === 'number' ? b.jarak_km : 999999;
                return jarakA - jarakB;
            });

        dataMentahPerMitra[kodeMitra] = {
            dataMitra: Object.assign({}, dataMitra, { daftar_item: daftarTerurut }),
            gagalMuat: Boolean(gagalMuat),
        };

        let daftarTampil = daftarTerurut;
        let jumlahDiLuarRadius = 0;

        if (koordinatDestinasi && typeof radiusAktifKm === 'number' && radiusAktifKm > 0) {
            daftarTampil = daftarTerurut.filter(function (item) {
                return typeof item.jarak_km === 'number' && item.jarak_km <= radiusAktifKm;
            });
            jumlahDiLuarRadius = daftarTerurut.length - daftarTampil.length;
        }

        daftarTampilPerMitra[kodeMitra] = daftarTampil;
        hasilPerMitra[kodeMitra] = {
            jumlahItem: daftarTampil.length,
            jumlahTotal: daftarTerurut.length,
            jumlahDiLuarRadius: jumlahDiLuarRadius,
            apakahLive: apakahLive,
            gagalMuat: Boolean(gagalMuat),
        };

        if (jumlahEl) {
            jumlahEl.textContent = '(' + daftarTampil.length + ')';
        }

        if (titikEl) {
            titikEl.classList.remove('animate-pulse', 'bg-outline-variant');
            titikEl.setAttribute('data-live-api', apakahLive ? 'true' : 'false');
            if (apakahLive) {
                titikEl.classList.add('bg-secondary');
            } else {
                titikEl.classList.add('bg-amber-500');
            }
        }

        if (kodeMitra === 'transportasi' && apakahLive && !formTarifSudahDibangun && dataMitra && dataMitra.data_transportasi) {
            bangunFormCekTarifTransportasi(dataMitra.data_transportasi);
            formTarifSudahDibangun = true;
        }

        // Bersihkan pin lama kategori ini sebelum membangun marker baru
        Object.keys(pinBerdasarkanKunci).forEach(function (kunci) {
            if (kunci.indexOf(kodeMitra + '_') === 0) {
                delete pinBerdasarkanKunci[kunci];
            }
        });

        const layerGrup = layerPerMitra[kodeMitra];
        if (layerGrup) {
            layerGrup.clearLayers();
        }

        daftarTampil.forEach(function (item, indeks) {
            const koorPin = validasiKoordinatJs(item.latitude, item.longitude);
            if (!koorPin || !layerGrup || typeof window.L === 'undefined') {
                return;
            }

            const kunciPin = kodeMitra + '_' + indeks;
            const marker = window.L.marker([koorPin.lat, koorPin.lng], {
                icon: buatIkonPinLeaflet(kodeMitra, false),
            }).addTo(layerGrup);

            const kontenPopup = buatKontenPopupMitra(kodeMitra, item, kunciPin);
            marker.bindPopup(kontenPopup.elemenKartu, {
                maxWidth: 300,
                minWidth: 256,
            });

            const entriPin = {
                kodeMitra: kodeMitra,
                marker: marker,
                item: item,
                koordinat: koorPin,
                jarakKm: typeof item.jarak_km === 'number' ? item.jarak_km : null,
                elemenInfoRute: kontenPopup.elemenInfoRute,
            };

            marker.on('click', function () {
                sorotKartu(kunciPin);
                tampilkanJalurKeMitra(kunciPin, entriPin, { sesuaikanKamera: false });
            });

            pinBerdasarkanKunci[kunciPin] = entriPin;
        });
    }

    /**
     * Merender gabungan kartu dari semua kategori yang sedang tercentang, diurutkan dari jarak terdekat.
     */
    function renderSemuaKartuTerpadu() {
        if (!wadahDaftarTerpaduEl) {
            return;
        }

        const wadahFormTarif = document.getElementById('wadah-form-cek-tarif-mitra');
        if (wadahFormTarif) {
            const tampilkanFormTarif = formTarifSudahDibangun && kategoriTerpilih.has('transportasi');
            wadahFormTarif.classList.toggle('hidden', !tampilkanFormTarif);
        }

        Object.keys(kartuBerdasarkanKunci).forEach(function (kunci) {
            delete kartuBerdasarkanKunci[kunci];
        });
        wadahDaftarTerpaduEl.replaceChildren();

        if (kategoriTerpilih.size === 0) {
            if (ringkasanRadiusEl) {
                ringkasanRadiusEl.textContent = '0 kategori dicentang';
            }
            if (infoStatusDaftarEl) {
                infoStatusDaftarEl.textContent = 'Tidak ada kategori mitra yang dicentang.';
            }

            const kotakKosongFilter = document.createElement('div');
            kotakKosongFilter.className = 'sm:col-span-2 rounded-2xl bg-surface-container-low border border-surface-variant/50 p-6 text-center';

            const ikonKosong = document.createElement('span');
            ikonKosong.className = 'material-symbols-outlined text-3xl text-outline';
            ikonKosong.setAttribute('aria-hidden', 'true');
            ikonKosong.textContent = 'check_box_outline_blank';

            const teksKosong = document.createElement('p');
            teksKosong.className = 'font-body-md text-body-md text-on-surface-variant mt-2';
            teksKosong.textContent = 'Centang minimal satu kategori mitra di atas untuk menampilkan pin di peta dan daftar layanan.';

            const tombolCentangSemua = document.createElement('button');
            tombolCentangSemua.type = 'button';
            tombolCentangSemua.className = 'mt-4 inline-flex items-center gap-1.5 px-4 py-2 rounded-lg bg-primary text-on-primary hover:bg-primary-container text-xs font-semibold transition-colors';
            tombolCentangSemua.textContent = 'Centang Semua Kategori';
            tombolCentangSemua.addEventListener('click', function () {
                Object.keys(metaPerKodeMitra).forEach(function (kode) {
                    kategoriTerpilih.add(kode);
                });
                perbaruiTampilanCheckbox();
                sinkronkanLayerPetaDenganFilter();
                renderSemuaKartuTerpadu();
                sesuaikanBatasPeta();
            });

            kotakKosongFilter.appendChild(ikonKosong);
            kotakKosongFilter.appendChild(teksKosong);
            kotakKosongFilter.appendChild(tombolCentangSemua);
            wadahDaftarTerpaduEl.appendChild(kotakKosongFilter);
            return;
        }

        const gabunganItem = [];
        let totalDiLuarRadius = 0;
        let totalPinPeta = 0;
        const daftarNamaOffline = [];

        daftarMitraMeta.forEach(function (meta) {
            const kodeMitra = String(meta.kode_mitra || '');
            if (!kategoriTerpilih.has(kodeMitra)) {
                return;
            }

            const ringkasanMitra = hasilPerMitra[kodeMitra];
            if (ringkasanMitra) {
                totalDiLuarRadius += Number(ringkasanMitra.jumlahDiLuarRadius || 0);
                if (ringkasanMitra.jumlahTotal === 0 && (ringkasanMitra.gagalMuat || !ringkasanMitra.apakahLive)) {
                    daftarNamaOffline.push(String(meta.nama_layanan || kodeMitra));
                }
            }

            const daftar = daftarTampilPerMitra[kodeMitra] || [];
            daftar.forEach(function (item, indeks) {
                if (validasiKoordinatJs(item.latitude, item.longitude)) {
                    totalPinPeta += 1;
                }
                gabunganItem.push({
                    kodeMitra: kodeMitra,
                    indeks: indeks,
                    namaLayanan: String(meta.nama_layanan || kodeMitra),
                    item: item,
                });
            });
        });

        // Urutkan seluruh gabungan kartu dari jarak terdekat ke destinasi wisata
        gabunganItem.sort(function (a, b) {
            const jarakA = typeof a.item.jarak_km === 'number' ? a.item.jarak_km : 999999;
            const jarakB = typeof b.item.jarak_km === 'number' ? b.item.jarak_km : 999999;
            if (jarakA !== jarakB) {
                return jarakA - jarakB;
            }
            return a.indeks - b.indeks;
        });

        const labelRadius = (typeof radiusAktifKm === 'number' && radiusAktifKm > 0)
            ? ('radius ' + radiusAktifKm + ' km')
            : 'semua wilayah';

        if (ringkasanRadiusEl) {
            ringkasanRadiusEl.textContent = totalPinPeta + ' pin mitra tampil (' + labelRadius + ')';
        }

        if (infoStatusDaftarEl) {
            infoStatusDaftarEl.replaceChildren();
            const spanRingkas = document.createElement('span');
            let teksRingkas = 'Menampilkan ' + gabunganItem.length + ' layanan dari ' +
                kategoriTerpilih.size + ' kategori tercentang (' + labelRadius + ', diurutkan terdekat).';
            if (daftarNamaOffline.length > 0) {
                teksRingkas += ' • Offline/kosong: ' + daftarNamaOffline.join(', ') + '.';
            }
            spanRingkas.textContent = teksRingkas;
            infoStatusDaftarEl.appendChild(spanRingkas);

            if (totalDiLuarRadius > 0 && typeof radiusAktifKm === 'number') {
                const tombolPerluas = document.createElement('button');
                tombolPerluas.type = 'button';
                tombolPerluas.className = 'text-xs font-semibold text-primary hover:underline shrink-0';
                tombolPerluas.textContent = '+' + totalDiLuarRadius + ' layanan di luar ' + radiusAktifKm + ' km (Tampilkan Semua)';
                tombolPerluas.addEventListener('click', function () {
                    terapkanPerubahanRadius('semua');
                });
                infoStatusDaftarEl.appendChild(tombolPerluas);
            }
        }

        if (gabunganItem.length === 0) {
            const kotakKosong = document.createElement('div');
            kotakKosong.className = 'sm:col-span-2 rounded-2xl bg-surface-container-low border border-surface-variant/50 p-6 text-center';

            const ikonKosong = document.createElement('span');
            ikonKosong.className = 'material-symbols-outlined text-3xl text-outline';
            ikonKosong.setAttribute('aria-hidden', 'true');
            ikonKosong.textContent = totalDiLuarRadius > 0 ? 'location_searching' : 'cloud_off';

            const teksKosong = document.createElement('p');
            teksKosong.className = 'font-body-md text-body-md text-on-surface-variant mt-2';

            if (totalDiLuarRadius > 0 && typeof radiusAktifKm === 'number') {
                teksKosong.textContent = 'Belum ada layanan mitra dalam radius ' + radiusAktifKm + ' km untuk kategori tercentang (' + totalDiLuarRadius + ' layanan tersedia di jarak lebih jauh).';

                const tombolSemuaWilayah = document.createElement('button');
                tombolSemuaWilayah.type = 'button';
                tombolSemuaWilayah.className = 'mt-4 inline-flex items-center gap-1.5 px-4 py-2 rounded-lg border border-primary text-primary hover:bg-primary hover:text-on-primary text-xs font-semibold transition-colors';
                const ikonWilayah = document.createElement('span');
                ikonWilayah.className = 'material-symbols-outlined text-sm';
                ikonWilayah.setAttribute('aria-hidden', 'true');
                ikonWilayah.textContent = 'public';
                const labelWilayah = document.createElement('span');
                labelWilayah.textContent = 'Tampilkan di Semua Wilayah';
                tombolSemuaWilayah.appendChild(ikonWilayah);
                tombolSemuaWilayah.appendChild(labelWilayah);
                tombolSemuaWilayah.addEventListener('click', function () {
                    terapkanPerubahanRadius('semua');
                });

                kotakKosong.appendChild(ikonKosong);
                kotakKosong.appendChild(teksKosong);
                kotakKosong.appendChild(tombolSemuaWilayah);
            } else {
                teksKosong.textContent = 'Belum ada layanan mitra tersedia untuk kategori tercentang di sekitar ' + kotaAktif + '.';
                kotakKosong.appendChild(ikonKosong);
                kotakKosong.appendChild(teksKosong);
            }

            wadahDaftarTerpaduEl.appendChild(kotakKosong);
            return;
        }

        gabunganItem.forEach(function (entri, posisi) {
            const kartuEl = buatKartuMitra(
                entri.kodeMitra,
                entri.indeks,
                entri.item,
                entri.namaLayanan,
                posisi === 0
            );
            wadahDaftarTerpaduEl.appendChild(kartuEl);
        });
    }

    function terapkanPerubahanRadius(nilaiMentah, pertahankanStatusPeta) {
        const teksNilai = String(nilaiMentah || 'semua');
        if (teksNilai === 'semua' || !koordinatDestinasi) {
            radiusAktifKm = null;
            if (pilihRadiusEl) {
                pilihRadiusEl.value = 'semua';
            }
        } else {
            const angkaRadius = Number(teksNilai);
            radiusAktifKm = Number.isFinite(angkaRadius) && angkaRadius > 0 ? angkaRadius : 25;
            if (pilihRadiusEl) {
                pilihRadiusEl.value = String(radiusAktifKm);
            }
        }

        if (!pertahankanStatusPeta && koordinatDestinasi) {
            sembunyikanStatusPeta();
        }

        perbaruiLingkaranRadiusPeta();

        Object.keys(dataMentahPerMitra).forEach(function (kodeMitra) {
            const arsip = dataMentahPerMitra[kodeMitra];
            if (arsip) {
                perbaruiDataMitraTunggal(kodeMitra, arsip.dataMitra, arsip.gagalMuat);
            }
        });

        if (kunciPinRuteAktif && !pinBerdasarkanKunci[kunciPinRuteAktif]) {
            hapusJalurAktif();
        }

        sinkronkanLayerPetaDenganFilter();
        renderSemuaKartuTerpadu();
        sesuaikanBatasPeta();
    }

    function sesuaikanRadiusOtomatisJikaKosong() {
        if (!koordinatDestinasi || typeof radiusAktifKm !== 'number') {
            return false;
        }

        let jumlahMasukRadiusAwal = 0;
        let jumlahTotalSemuaWilayah = 0;

        Object.keys(hasilPerMitra).forEach(function (kode) {
            const ringkasan = hasilPerMitra[kode];
            if (ringkasan) {
                jumlahMasukRadiusAwal += ringkasan.jumlahItem;
                jumlahTotalSemuaWilayah += ringkasan.jumlahTotal;
            }
        });

        if (jumlahMasukRadiusAwal > 0 || jumlahTotalSemuaWilayah === 0) {
            return false;
        }

        const kandidatRadius = [50, 100];
        for (let i = 0; i < kandidatRadius.length; i += 1) {
            const r = kandidatRadius[i];
            let adaDalamKandidat = false;

            Object.keys(dataMentahPerMitra).forEach(function (kode) {
                const daftar = dataMentahPerMitra[kode]?.dataMitra?.daftar_item || [];
                daftar.forEach(function (item) {
                    const koor = validasiKoordinatJs(item.latitude, item.longitude);
                    if (koor && hitungJarakKmJs(koordinatDestinasi.lat, koordinatDestinasi.lng, koor.lat, koor.lng) <= r) {
                        adaDalamKandidat = true;
                    }
                });
            });

            if (adaDalamKandidat) {
                tampilkanStatusPeta('Belum ada mitra dalam radius 25 km; radius otomatis disesuaikan ke ' + r + ' km.');
                terapkanPerubahanRadius(String(r), true);
                return true;
            }
        }

        tampilkanStatusPeta('Layanan mitra berada di luar 100 km dari titik wisata; menampilkan semua wilayah.');
        terapkanPerubahanRadius('semua', true);
        return true;
    }

    async function muatSemuaMitraSecaraParalel() {
        const parameterDasar = new URLSearchParams({
            kota: kotaAktif,
            nama: String(infoDestinasi.nama || ''),
            alamat: String(infoDestinasi.alamat || ''),
            batas: String(batasPerMitra),
        });
        if (koordinatDestinasi) {
            parameterDasar.set('lat', String(koordinatDestinasi.lat));
            parameterDasar.set('lng', String(koordinatDestinasi.lng));
        }

        // Jalankan fetch ke 4 endpoint proxy mitra secara paralel dengan Promise.allSettled()
        const daftarJanji = daftarMitraMeta.map(function (meta) {
            const kodeMitra = String(meta.kode_mitra || '');
            const urlEndpoint = urlProxyMitra + '/' + encodeURIComponent(kodeMitra) + '?' + parameterDasar.toString();

            return fetch(urlEndpoint, { headers: { Accept: 'application/json' } })
                .then(function (respon) {
                    if (!respon.ok) {
                        throw new Error('HTTP ' + respon.status);
                    }
                    return respon.json();
                })
                .then(function (isiJson) {
                    if (!isiJson || isiJson.status !== 'berhasil' || !isiJson.data) {
                        throw new Error('Payload tidak valid');
                    }
                    perbaruiDataMitraTunggal(kodeMitra, isiJson.data, false);
                    return { kodeMitra: kodeMitra, data: isiJson.data };
                })
                .catch(function (kesalahan) {
                    perbaruiDataMitraTunggal(kodeMitra, { nama_layanan: meta.nama_layanan, daftar_item: [] }, true);
                    throw kesalahan;
                });
        });

        await Promise.allSettled(daftarJanji);

        const sudahDisesuaikanOtomatis = sesuaikanRadiusOtomatisJikaKosong();
        if (!sudahDisesuaikanOtomatis) {
            sinkronkanLayerPetaDenganFilter();
            renderSemuaKartuTerpadu();
            sesuaikanBatasPeta();
        }
    }

    daftarCheckboxMitra.forEach(function (checkbox) {
        checkbox.addEventListener('change', function () {
            const kode = checkbox.getAttribute('data-filter-mitra');
            if (!kode) {
                return;
            }
            if (checkbox.checked) {
                kategoriTerpilih.add(kode);
            } else {
                kategoriTerpilih.delete(kode);
            }
            perbaruiTampilanCheckbox();
            sinkronkanLayerPetaDenganFilter();
            renderSemuaKartuTerpadu();
            sesuaikanBatasPeta();
        });
    });

    if (tombolPilihSemuaEl) {
        tombolPilihSemuaEl.addEventListener('click', function () {
            const semuaKode = Object.keys(metaPerKodeMitra);
            const semuaTercentang = kategoriTerpilih.size === semuaKode.length;
            kategoriTerpilih.clear();
            if (!semuaTercentang) {
                semuaKode.forEach(function (kode) {
                    kategoriTerpilih.add(kode);
                });
            }
            perbaruiTampilanCheckbox();
            sinkronkanLayerPetaDenganFilter();
            renderSemuaKartuTerpadu();
            sesuaikanBatasPeta();
        });
    }

    if (pilihRadiusEl) {
        pilihRadiusEl.addEventListener('change', function () {
            terapkanPerubahanRadius(pilihRadiusEl.value, false);
        });
    }
    if (tombolFokusDestinasi) {
        tombolFokusDestinasi.addEventListener('click', fokusKeDestinasiUtama);
    }

    perbaruiTampilanCheckbox();
    inisialisasiPetaLeaflet();
    muatSemuaMitraSecaraParalel();
})();
