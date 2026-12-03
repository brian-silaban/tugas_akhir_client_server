/**
 * Peta Interaktif Hybrid (Leaflet.js), Marker Clustering, Radius Google Maps Style,
 * Checkbox Per Item (Indeterminate), Multi-Moda Rute & Kartu Informatif Mitra
 *
 * Fitur utama:
 * 1. Pengambilan 4 API mitra secara paralel via Promise.allSettled() dengan isolasi error per API.
 * 2. Tidak ada pembatas zoom (< 13); seluruh pin tampil di semua level zoom dengan Marker Clustering.
 * 3. Titik pusat dinamis (Destinasi, Lokasi Saya, Pencarian Alamat, Pin Geser) + slider radius 1-50 km real-time.
 * 4. Pemisahan 3 state: checked (checkbox per item & "Pilih semua" indeterminate), selected/focused, dan hover.
 * 5. Rute OSRM multi-moda (Mobil, Motor, Jalan Kaki) + rute alternatif + peringatan eksplisit bila jalur gagal.
 * 6. Kartu popup & daftar informatif (status buka/tutup, jam operasional, layanan, telepon, WA, rute, detail).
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

    const ikonPerMitra = {
        destinasi: 'location_on',
        transportasi: 'directions_bus',
        kuliner: 'restaurant',
        penginapan: 'hotel',
        tur_guide: 'hiking',
    };

    const daftarModaRute = [
        { kode: 'mobil', label: 'Mobil', ikon: 'directions_car', maps: 'driving' },
        { kode: 'motor', label: 'Motor', ikon: 'two_wheeler', maps: 'two-wheeler' },
        { kode: 'jalan_kaki', label: 'Jalan Kaki', ikon: 'directions_walk', maps: 'walking' },
    ];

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
            return '';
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

    function estimasiMenitDariJarak(jarakKm, moda) {
        if (typeof jarakKm !== 'number' || !Number.isFinite(jarakKm) || jarakKm <= 0) {
            return null;
        }
        let kecepatanKmh = 36;
        if (moda === 'motor') {
            kecepatanKmh = 42;
        } else if (moda === 'jalan_kaki') {
            kecepatanKmh = 4.8;
        }
        return Math.max(1, Math.round((jarakKm / kecepatanKmh) * 60));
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

    function ekstrakNomorTeleponJs(dataMitra) {
        const daftarKandidat = [
            dataMitra.telepon,
            dataMitra.no_telp,
            dataMitra.no_hp,
            dataMitra.whatsapp,
            dataMitra.no_wa,
            dataMitra.phone,
            dataMitra.kontak,
        ];

        for (let i = 0; i < daftarKandidat.length; i += 1) {
            const teks = String(daftarKandidat[i] || '').trim();
            if (!teks) {
                continue;
            }
            const hasilCocok = teks.match(/(?:\+?62|0)[\s.-]*(?:8|\d{2,3})[\d\s.-]{5,14}/);
            if (hasilCocok) {
                const teksBersih = hasilCocok[0].replace(/\s+/g, ' ').trim();
                const tautanTel = teksBersih.replace(/[^\d+]/g, '');
                if (tautanTel.length >= 7) {
                    return { tampilan: teksBersih, tautan: tautanTel };
                }
            }
        }
        return null;
    }

    function formatNomorWhatsApp(dataMitra) {
        const daftarKandidat = [
            dataMitra.whatsapp,
            dataMitra.no_wa,
            dataMitra.telepon,
            dataMitra.no_telp,
            dataMitra.no_hp,
            dataMitra.kontak,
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

    function validasiKoordinatJs(latMentah, lngMentah) {
        if (latMentah === null || latMentah === undefined || typeof latMentah === 'boolean' ||
            lngMentah === null || lngMentah === undefined || typeof lngMentah === 'boolean') {
            return null;
        }

        let teksLat = String(latMentah).trim();
        let teksLng = String(lngMentah).trim();
        if (teksLat === '' || teksLng === '') {
            return null;
        }

        if (/^-?\d+,\d+$/.test(teksLat)) {
            teksLat = teksLat.replace(',', '.');
        }
        if (/^-?\d+,\d+$/.test(teksLng)) {
            teksLng = teksLng.replace(',', '.');
        }

        let lat = Number(teksLat);
        let lng = Number(teksLng);

        if (!Number.isFinite(lat) || !Number.isFinite(lng)) {
            return null;
        }

        // Perbaiki otomatis bila lat & lng tertukar (contoh: lat=98.67, lng=3.59)
        if (Math.abs(lat) > 90 && Math.abs(lat) <= 180 && Math.abs(lng) <= 90) {
            const sementara = lat;
            lat = lng;
            lng = sementara;
        }

        if (lat < -90 || lat > 90 || lng < -180 || lng > 180) {
            return null;
        }
        if (lat === 0 || lng === 0) {
            return null;
        }

        return { lat: lat, lng: lng };
    }

    // =========================================================================
    // INISIALISASI KOMPONEN & REFERENSI ELEMEN DOM
    // =========================================================================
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
    const urlProxyCariAlamat = String(konfigurasi.url_proxy_cari_alamat || '');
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

    // Elemen kontrol peta & radius
    const formCariAlamatEl = document.getElementById('form-cari-alamat-pusat');
    const inputCariAlamatEl = document.getElementById('input-cari-alamat-pusat');
    const hasilCariAlamatEl = document.getElementById('hasil-cari-alamat-pusat');
    const tombolLokasiSayaEl = document.getElementById('tombol-lokasi-saya');
    const tombolGeserPusatEl = document.getElementById('tombol-geser-pusat');
    const tombolFokusDestinasiEl = document.getElementById('tombol-fokus-destinasi');
    const sliderRadiusEl = document.getElementById('slider-radius-mitra');
    const nilaiRadiusEl = document.getElementById('nilai-radius-mitra');
    const cekSemuaWilayahEl = document.getElementById('cek-semua-wilayah');
    const labelPusatAktifEl = document.getElementById('label-pusat-aktif');
    const ringkasanRadiusEl = document.getElementById('ringkasan-radius-peta');
    const kanvasPetaEl = document.getElementById('kanvas-peta-hybrid');
    const infoJalurPetaEl = document.getElementById('info-jalur-peta');
    const statusPetaEl = document.getElementById('status-peta-hybrid');

    // Elemen filter kategori & panel daftar mitra
    const daftarCheckboxKategori = wadahMitra.querySelectorAll('[data-filter-mitra]');
    const daftarKotakKategori = wadahMitra.querySelectorAll('[data-kotak-mitra]');
    const tombolPilihSemuaKategoriEl = document.getElementById('tombol-pilih-semua-mitra');
    const inputCariPanelEl = document.getElementById('cari-mitra-panel');
    const filterRatingEl = document.getElementById('filter-rating-mitra');
    const filterBukaSekarangEl = document.getElementById('filter-buka-sekarang');
    const cekPilihSemuaItemEl = document.getElementById('cek-pilih-semua-mitra');
    const infoPilihanMitraEl = document.getElementById('info-pilihan-mitra');
    const tombolHapusSemuaPilihanEl = document.getElementById('tombol-hapus-semua-pilihan');
    const infoStatusDaftarEl = document.getElementById('info-status-daftar-mitra');
    const wadahDaftarTerpaduEl = document.getElementById('daftar-kartu-mitra-terpadu');

    // =========================================================================
    // STATE APLIKASI (3 STATE TERPISAH: CHECKED, SELECTED/FOCUSED, HOVER)
    // =========================================================================
    const koordinatDestinasi = validasiKoordinatJs(infoDestinasi.lat, infoDestinasi.lng);

    let titikPusatAktif = koordinatDestinasi
        ? {
            lat: koordinatDestinasi.lat,
            lng: koordinatDestinasi.lng,
            mode: 'destinasi',
            label: String(infoDestinasi.nama || kotaAktif),
        }
        : {
            lat: 3.5952,
            lng: 98.6722,
            mode: 'default',
            label: 'Pusat Kota Medan',
        };

    let radiusAktifKm = 25;
    let modeSemuaWilayah = !koordinatDestinasi;
    let modeGeserPusatAktif = false;

    const kategoriTerpilih = new Set(Object.keys(metaPerKodeMitra));
    let kataKunciCari = '';
    let ratingMinimal = 0;
    let hanyaBukaSekarang = false;

    const statusApiPerMitra = {};
    let daftarSemuaMitra = [];
    const mitraBerdasarkanId = {};

    // 3 state terpisah: checked (tampil di peta), selected/focused, hover
    const idTercentang = new Set();
    let idTerpilih = null;
    let idHover = null;

    // Referensi marker & kartu untuk sinkronisasi hover/klik/klaster
    const markerBerdasarkanId = {};
    const klasterBerdasarkanId = {};
    const elemenPopupRuteBerdasarkanId = {};
    const kartuBerdasarkanId = {};

    // Referensi Leaflet
    let petaHybrid = null;
    let pinDestinasiUtama = null;
    let pinPusatPencarian = null;
    let lingkaranRadius = null;
    let layerPinMitra = null;
    let layerJalurAktif = null;

    // State Rute
    let idMitraRuteAktif = null;
    let modaRuteAktif = 'mobil';
    let indeksAlternatifAktif = 0;
    let dataRuteAktif = null;
    const cacheRuteJs = {};
    let formTarifSudahDibangun = false;
    let timerFitRadius = null;

    // =========================================================================
    // PERHITUNGAN JARAK & UTILITAS URL GOOGLE MAPS
    // =========================================================================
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
        const infoModa = daftarModaRute.find(function (m) {
            return m.kode === modaRuteAktif;
        }) || daftarModaRute[0];

        if (titikPusatAktif) {
            const asal = titikPusatAktif.lat + ',' + titikPusatAktif.lng;
            return 'https://www.google.com/maps/dir/?api=1&origin=' + encodeURIComponent(asal) +
                '&destination=' + encodeURIComponent(tujuan) +
                '&travelmode=' + encodeURIComponent(infoModa.maps);
        }
        return 'https://www.google.com/maps?q=' + encodeURIComponent(tujuan);
    }

    // =========================================================================
    // KONTROL STATUS PETA, IKON PIN, & POPUP INFORMATIF
    // =========================================================================
    function tampilkanStatusPeta(teks, apakahPeringatan) {
        if (!statusPetaEl) {
            return;
        }
        statusPetaEl.replaceChildren();
        statusPetaEl.className = apakahPeringatan
            ? 'mt-2.5 rounded-lg border border-amber-300 bg-amber-50 px-3 py-2 text-xs text-amber-900 flex items-center gap-2'
            : 'mt-2.5 text-xs text-on-surface-variant flex items-center gap-1.5';

        const ikon = document.createElement('span');
        ikon.className = 'material-symbols-outlined text-sm shrink-0 ' + (apakahPeringatan ? 'text-amber-700' : 'text-primary');
        ikon.setAttribute('aria-hidden', 'true');
        ikon.textContent = apakahPeringatan ? 'warning' : 'info';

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

    function buatIkonPinLeaflet(kodeJenis, opsi) {
        if (typeof window.L === 'undefined') {
            return null;
        }
        const infoPin = konfigurasiKategoriPin[kodeJenis] || konfigurasiKategoriPin.kuliner;
        const namaIkon = ikonPerMitra[kodeJenis] || 'place';
        const apakahBesar = Boolean(opsi && opsi.besar);
        const apakahTerpilih = Boolean(opsi && opsi.terpilih);
        const apakahHover = Boolean(opsi && opsi.hover);
        const dimensi = apakahBesar ? 38 : (apakahTerpilih ? 36 : 32);
        const ukuranIkon = apakahBesar ? '19px' : '16px';

        const elemenPin = document.createElement('div');
        elemenPin.className = 'pin-jejaksumut-lingkaran';
        if (apakahTerpilih) {
            elemenPin.classList.add('pin-jejaksumut-terpilih');
        }
        if (apakahHover) {
            elemenPin.classList.add('pin-jejaksumut-hover');
        }
        elemenPin.style.width = dimensi + 'px';
        elemenPin.style.height = dimensi + 'px';
        elemenPin.style.backgroundColor = infoPin.warna;
        elemenPin.style.color = infoPin.warnaTeks;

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

    function buatIkonKlasterLeaflet(jumlahAnggota, apakahHover) {
        if (typeof window.L === 'undefined') {
            return null;
        }
        const dimensi = jumlahAnggota >= 10 ? 42 : 38;
        const wadah = document.createElement('div');
        wadah.className = 'pin-klaster-jejaksumut' + (apakahHover ? ' pin-klaster-hover' : '');
        wadah.style.width = dimensi + 'px';
        wadah.style.height = dimensi + 'px';
        wadah.textContent = String(jumlahAnggota);

        return window.L.divIcon({
            html: wadah,
            className: 'pin-klaster-pembungkus',
            iconSize: [dimensi, dimensi],
            iconAnchor: [dimensi / 2, dimensi / 2],
        });
    }

    function buatIkonPusatPencarian() {
        if (typeof window.L === 'undefined') {
            return null;
        }
        const wadah = document.createElement('div');
        wadah.className = 'pin-pusat-pencarian';

        const ikon = document.createElement('span');
        ikon.className = 'material-symbols-outlined text-[18px] leading-none';
        ikon.textContent = 'my_location';
        wadah.appendChild(ikon);

        return window.L.divIcon({
            html: wadah,
            className: 'pin-pusat-pembungkus',
            iconSize: [36, 36],
            iconAnchor: [18, 18],
        });
    }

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
        lencana.style.backgroundColor = konfigurasiKategoriPin.destinasi.warna;
        lencana.style.color = konfigurasiKategoriPin.destinasi.warnaTeks;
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
        if (teksJam && teksJam !== '-') {
            metaDaftar.appendChild(buatBarisMetaPopup('schedule', teksJam).baris);
        }
        const teksAlamat = String(dataDestinasi.alamat || dataDestinasi.kota || 'Sumatera Utara').trim();
        if (teksAlamat) {
            metaDaftar.appendChild(
                buatBarisMetaPopup('location_on', teksAlamat + ' (' + koordinat.lat.toFixed(4) + ', ' + koordinat.lng.toFixed(4) + ')').baris
            );
        }
        isi.appendChild(metaDaftar);

        const tombolMaps = document.createElement('a');
        tombolMaps.href = 'https://www.google.com/maps?q=' + koordinat.lat + ',' + koordinat.lng;
        tombolMaps.target = '_blank';
        tombolMaps.rel = 'noopener noreferrer';
        tombolMaps.className = 'popup-mitra-tombol-sekunder';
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
     * Membangun kartu popup informatif untuk 1 mitra.
     * Setiap field kosong/null disembunyikan sepenuhnya (tidak menampilkan "undefined" atau "-").
     */
    function buatKontenPopupMitra(entriMitra) {
        const dataMitra = entriMitra.item;
        const kodeMitra = entriMitra.kodeMitra;
        const infoPin = konfigurasiKategoriPin[kodeMitra] || konfigurasiKategoriPin.kuliner;

        const kartu = document.createElement('div');
        kartu.className = 'popup-mitra-kartu';

        // 1. Foto / logo mitra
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

        // 2. Baris header: kategori + jarak + rating
        const barisHeader = document.createElement('div');
        barisHeader.className = 'popup-mitra-header-baris';

        const lencana = document.createElement('span');
        lencana.className = 'popup-mitra-badge';
        lencana.style.backgroundColor = infoPin.warna;
        lencana.style.color = infoPin.warnaTeks;
        const teksJarak = formatJarakKmJs(entriMitra.jarakKm);
        lencana.textContent = teksJarak ? (infoPin.label + ' · ' + teksJarak) : infoPin.label;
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
            const jumlahUlasan = Number(dataMitra.jumlah_ulasan || 0);
            nilaiRating.textContent = jumlahUlasan > 0
                ? ratingAngka.toFixed(1) + ' (' + jumlahUlasan.toLocaleString('id-ID') + ')'
                : ratingAngka.toFixed(1);
            ratingEl.appendChild(bintang);
            ratingEl.appendChild(nilaiRating);
            barisHeader.appendChild(ratingEl);
        }
        wadahIsi.appendChild(barisHeader);

        // 3. Judul mitra
        const judulLokasi = document.createElement('h3');
        judulLokasi.className = 'popup-mitra-judul';
        judulLokasi.textContent = String(dataMitra.nama || 'Layanan Mitra');
        wadahIsi.appendChild(judulLokasi);

        // 4. Status buka/tutup + jam operasional (hanya jika tersedia)
        const jamOperasional = String(dataMitra.jam_operasional || '').trim();
        const punyaStatusBuka = typeof dataMitra.status_buka === 'boolean';
        if (punyaStatusBuka || (jamOperasional && jamOperasional !== '-')) {
            const barisStatusJam = document.createElement('div');
            barisStatusJam.className = 'popup-mitra-status-baris';

            if (punyaStatusBuka) {
                const pillStatus = document.createElement('span');
                pillStatus.className = dataMitra.status_buka
                    ? 'popup-mitra-status-buka'
                    : 'popup-mitra-status-tutup';
                pillStatus.textContent = dataMitra.status_buka ? 'Buka' : 'Tutup';
                barisStatusJam.appendChild(pillStatus);
            }
            if (jamOperasional && jamOperasional !== '-') {
                const teksJam = document.createElement('span');
                teksJam.className = 'popup-mitra-jam-teks';
                teksJam.textContent = jamOperasional;
                barisStatusJam.appendChild(teksJam);
            }
            wadahIsi.appendChild(barisStatusJam);
        }

        // 5. Harga / tarif (hanya jika bernilai positif atau ada teks tarif valid)
        const teksHargaKhusus = String(dataMitra.teks_harga_khusus || '').trim();
        const hargaAngka = Number(dataMitra.harga || 0);
        if (teksHargaKhusus && teksHargaKhusus !== '-') {
            const tarifEl = document.createElement('p');
            tarifEl.className = 'popup-mitra-harga';
            tarifEl.textContent = teksHargaKhusus;
            wadahIsi.appendChild(tarifEl);
        } else if (hargaAngka > 0) {
            const tarifEl = document.createElement('p');
            tarifEl.className = 'popup-mitra-harga';
            const satuan = String(dataMitra.satuan_harga || '').trim();
            tarifEl.textContent = formatRupiahJs(hargaAngka) + (satuan ? ' ' + satuan : '');
            wadahIsi.appendChild(tarifEl);
        }

        // 6. Metadata terstruktur: alamat, waktu tempuh, telepon
        const daftarMeta = document.createElement('div');
        daftarMeta.className = 'popup-mitra-meta-daftar';

        const teksAlamat = String(dataMitra.alamat || '').trim();
        if (teksAlamat && teksAlamat !== '-') {
            const labelLokasi = teksJarak ? (teksAlamat + ' (' + teksJarak + ')') : teksAlamat;
            daftarMeta.appendChild(buatBarisMetaPopup('location_on', labelLokasi).baris);
        } else if (teksJarak) {
            daftarMeta.appendChild(buatBarisMetaPopup('location_on', teksJarak + ' dari titik pusat').baris);
        }

        // Estimasi waktu tempuh (update live saat rute OSRM dimuat)
        let teksTempuhAwal = '';
        if (idMitraRuteAktif === entriMitra.id && dataRuteAktif && Array.isArray(dataRuteAktif.daftar_rute)) {
            const ruteDipilih = dataRuteAktif.daftar_rute[indeksAlternatifAktif] || dataRuteAktif;
            const jarakRute = formatJarakKmJs(ruteDipilih.jarak_km);
            const durasiRute = formatDurasiMenitJs(ruteDipilih.durasi_menit);
            if (jarakRute || durasiRute) {
                teksTempuhAwal = 'Rute ' + [jarakRute, durasiRute].filter(Boolean).join(' · ');
            }
        } else {
            const menitEst = estimasiMenitDariJarak(entriMitra.jarakKm, modaRuteAktif);
            if (menitEst) {
                teksTempuhAwal = 'Estimasi tempuh ' + formatDurasiMenitJs(menitEst);
            }
        }

        let elemenInfoRute = null;
        if (teksTempuhAwal) {
            const barisRute = buatBarisMetaPopup('directions', teksTempuhAwal);
            barisRute.teksEl.setAttribute('data-info-rute-popup', entriMitra.id);
            daftarMeta.appendChild(barisRute.baris);
            elemenInfoRute = barisRute.teksEl;
        }

        if (entriMitra.nomorTelepon) {
            daftarMeta.appendChild(buatBarisMetaPopup('call', entriMitra.nomorTelepon.tampilan).baris);
        } else {
            const kontakUmum = String(dataMitra.kontak || '').trim();
            if (kontakUmum && kontakUmum !== '-') {
                daftarMeta.appendChild(buatBarisMetaPopup('info', kontakUmum).baris);
            }
        }

        if (daftarMeta.childElementCount > 0) {
            wadahIsi.appendChild(daftarMeta);
        }

        // 7. Daftar layanan (chip ringkas, maks 3)
        const daftarLayanan = Array.isArray(dataMitra.layanan)
            ? dataMitra.layanan.filter(function (l) { return String(l || '').trim() !== ''; })
            : [];
        if (daftarLayanan.length > 0) {
            const wadahLayanan = document.createElement('div');
            wadahLayanan.className = 'popup-mitra-layanan-grup';
            daftarLayanan.slice(0, 3).forEach(function (namaLayanan) {
                const chip = document.createElement('span');
                chip.className = 'popup-mitra-layanan-chip';
                chip.textContent = String(namaLayanan).trim();
                wadahLayanan.appendChild(chip);
            });
            wadahIsi.appendChild(wadahLayanan);
        }

        // 8. Deskripsi singkat
        const teksDeskripsi = String(dataMitra.deskripsi || '').trim();
        if (teksDeskripsi && teksDeskripsi !== '-') {
            const deskripsiSingkat = document.createElement('p');
            deskripsiSingkat.className = 'popup-mitra-deskripsi';
            deskripsiSingkat.textContent = teksDeskripsi;
            wadahIsi.appendChild(deskripsiSingkat);
        }

        // 9. Tombol aksi: 1 tombol Primary ("Rute") + tombol Secondary ("Telepon" / "WhatsApp" / "Lihat detail")
        const wadahAksi = document.createElement('div');
        wadahAksi.className = 'popup-mitra-aksi-grup';

        const tombolRute = document.createElement('button');
        tombolRute.type = 'button';
        tombolRute.className = 'popup-mitra-tombol-primer';
        const ikonRute = document.createElement('span');
        ikonRute.className = 'material-symbols-outlined text-[15px]';
        ikonRute.setAttribute('aria-hidden', 'true');
        ikonRute.textContent = 'directions';
        const labelRute = document.createElement('span');
        labelRute.textContent = 'Rute';
        tombolRute.appendChild(ikonRute);
        tombolRute.appendChild(labelRute);
        tombolRute.addEventListener('click', function () {
            sorotKartu(entriMitra.id);
            tampilkanJalurKeMitra(entriMitra.id, { sesuaikanKamera: true });
        });
        wadahAksi.appendChild(tombolRute);

        if (entriMitra.nomorTelepon) {
            const tombolTelp = document.createElement('a');
            tombolTelp.href = 'tel:' + entriMitra.nomorTelepon.tautan;
            tombolTelp.className = 'popup-mitra-tombol-rute';
            const ikonTelp = document.createElement('span');
            ikonTelp.className = 'material-symbols-outlined text-[15px]';
            ikonTelp.setAttribute('aria-hidden', 'true');
            ikonTelp.textContent = 'call';
            const labelTelp = document.createElement('span');
            labelTelp.textContent = 'Telepon';
            tombolTelp.appendChild(ikonTelp);
            tombolTelp.appendChild(labelTelp);
            wadahAksi.appendChild(tombolTelp);
        }

        if (entriMitra.nomorWa) {
            const tombolWa = document.createElement('a');
            tombolWa.href = 'https://wa.me/' + entriMitra.nomorWa;
            tombolWa.target = '_blank';
            tombolWa.rel = 'noopener noreferrer';
            tombolWa.className = 'popup-mitra-tombol-rute';
            tombolWa.appendChild(buatIkonSvgWhatsApp());
            const labelWa = document.createElement('span');
            labelWa.textContent = 'WhatsApp';
            tombolWa.appendChild(labelWa);
            wadahAksi.appendChild(tombolWa);
        }

        const urlEksternal = String(dataMitra.url_eksternal || '').trim();
        if (/^https?:\/\//i.test(urlEksternal)) {
            const tombolDetail = document.createElement('a');
            tombolDetail.href = urlEksternal;
            tombolDetail.target = '_blank';
            tombolDetail.rel = 'noopener noreferrer';
            tombolDetail.className = 'popup-mitra-tombol-rute';
            const ikonDetail = document.createElement('span');
            ikonDetail.className = 'material-symbols-outlined text-[15px]';
            ikonDetail.setAttribute('aria-hidden', 'true');
            ikonDetail.textContent = 'open_in_new';
            const labelDetail = document.createElement('span');
            labelDetail.textContent = 'Lihat detail';
            tombolDetail.appendChild(ikonDetail);
            tombolDetail.appendChild(labelDetail);
            wadahAksi.appendChild(tombolDetail);
        } else {
            const tombolDetail = document.createElement('button');
            tombolDetail.type = 'button';
            tombolDetail.className = 'popup-mitra-tombol-rute';
            const ikonDetail = document.createElement('span');
            ikonDetail.className = 'material-symbols-outlined text-[15px]';
            ikonDetail.setAttribute('aria-hidden', 'true');
            ikonDetail.textContent = 'info';
            const labelDetail = document.createElement('span');
            labelDetail.textContent = 'Lihat detail';
            tombolDetail.appendChild(ikonDetail);
            tombolDetail.appendChild(labelDetail);
            tombolDetail.addEventListener('click', function () {
                sorotKartu(entriMitra.id);
                const kartuTarget = kartuBerdasarkanId[entriMitra.id];
                if (kartuTarget) {
                    kartuTarget.scrollIntoView({ behavior: 'smooth', block: 'center' });
                }
            });
            wadahAksi.appendChild(tombolDetail);
        }

        wadahIsi.appendChild(wadahAksi);
        kartu.appendChild(wadahIsi);

        return {
            elemenKartu: kartu,
            elemenInfoRute: elemenInfoRute,
        };
    }

    // =========================================================================
    // INISIALISASI PETA LEAFLET, LEGENDA, & LINGKARAN RADIUS
    // =========================================================================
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
                { label: 'Wisata', warna: konfigurasiKategoriPin.destinasi.warna },
                { label: 'Kuliner', warna: konfigurasiKategoriPin.kuliner.warna },
                { label: 'Penginapan', warna: konfigurasiKategoriPin.penginapan.warna },
                { label: 'Transportasi', warna: konfigurasiKategoriPin.transportasi.warna },
                { label: 'Tour Guide', warna: konfigurasiKategoriPin.tur_guide.warna },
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

        if (modeSemuaWilayah || !titikPusatAktif || typeof radiusAktifKm !== 'number' || radiusAktifKm <= 0) {
            return;
        }

        lingkaranRadius = window.L.circle([titikPusatAktif.lat, titikPusatAktif.lng], {
            radius: radiusAktifKm * 1000,
            color: '#00545b',
            weight: 1.75,
            opacity: 0.65,
            dashArray: '6, 6',
            fillColor: '#00545b',
            fillOpacity: 0.06,
            interactive: false,
        }).addTo(petaHybrid);
    }

    function perbaruiPinPusatPencarian(tampilkan) {
        if (!petaHybrid || typeof window.L === 'undefined') {
            return;
        }

        if (!tampilkan || !titikPusatAktif) {
            if (pinPusatPencarian) {
                petaHybrid.removeLayer(pinPusatPencarian);
                pinPusatPencarian = null;
            }
            return;
        }

        if (!pinPusatPencarian) {
            pinPusatPencarian = window.L.marker([titikPusatAktif.lat, titikPusatAktif.lng], {
                icon: buatIkonPusatPencarian(),
                draggable: true,
                zIndexOffset: 650,
            }).addTo(petaHybrid);

            pinPusatPencarian.bindTooltip('Pin Pusat Radius (geser untuk memindahkan)', {
                direction: 'top',
                offset: [0, -16],
            });

            pinPusatPencarian.on('drag', function (event) {
                const posisi = event.target.getLatLng();
                if (lingkaranRadius) {
                    lingkaranRadius.setLatLng(posisi);
                }
            });

            pinPusatPencarian.on('dragend', function (event) {
                const posisi = event.target.getLatLng();
                ubahTitikPusat(posisi.lat, posisi.lng, 'geser', 'Pin Pusat Pilihan (' + posisi.lat.toFixed(4) + ', ' + posisi.lng.toFixed(4) + ')', true);
            });
        } else {
            pinPusatPencarian.setLatLng([titikPusatAktif.lat, titikPusatAktif.lng]);
            if (!petaHybrid.hasLayer(pinPusatPencarian)) {
                pinPusatPencarian.addTo(petaHybrid);
            }
        }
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

    function inisialisasiPetaLeaflet() {
        if (!kanvasPetaEl || typeof window.L === 'undefined') {
            tampilkanStatusPeta('Peta interaktif tidak dapat dimuat pada peramban saat ini.', true);
            return;
        }

        const pusatAwal = [titikPusatAktif.lat, titikPusatAktif.lng];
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

        window.L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
            maxZoom: 19,
            attribution: '&copy; OpenStreetMap contributors',
        }).addTo(petaHybrid);

        if (koordinatDestinasi) {
            pinDestinasiUtama = window.L.marker([koordinatDestinasi.lat, koordinatDestinasi.lng], {
                icon: buatIkonPinLeaflet('destinasi', { besar: true }),
                zIndexOffset: 500,
            }).addTo(petaHybrid);

            pinDestinasiUtama.bindPopup(
                buatKontenPopupDestinasi(infoDestinasi, koordinatDestinasi),
                { maxWidth: 300, minWidth: 256 }
            );
        } else {
            tampilkanStatusPeta('Koordinat GPS destinasi utama belum tersedia; menampilkan peta wilayah Sumatera Utara.', false);
        }

        layerPinMitra = window.L.layerGroup().addTo(petaHybrid);

        // Hitung ulang pengelompokan klaster saat zoom berubah (TANPA menyembunyikan pin!)
        petaHybrid.on('zoomend', function () {
            renderLayerPinPeta();
        });

        tambahkanLegendaDalamPeta();
        perbaruiLingkaranRadiusPeta();
        pasangInteraksiZoomGoogleMaps();
    }

    // =========================================================================
    // MARKER CLUSTERING & RENDER PIN PETA (TANPA BATAS ZOOM)
    // =========================================================================
    function buatKlasterSpasial(daftarEntriPin) {
        if (!petaHybrid || daftarEntriPin.length === 0) {
            return [];
        }

        const zoomSekarang = petaHybrid.getZoom();
        // Di zoom jauh, kelompokkan pin yang berdekatan secara piksel menjadi klaster berangka
        let ambangPiksel = 0;
        if (zoomSekarang < 15) {
            ambangPiksel = 44;
        } else if (zoomSekarang < 17) {
            ambangPiksel = 18;
        }

        if (ambangPiksel === 0) {
            return daftarEntriPin.map(function (entri) {
                return [entri];
            });
        }

        const titikLayar = daftarEntriPin.map(function (entri) {
            return {
                entri: entri,
                piksel: petaHybrid.latLngToContainerPoint([entri.koordinat.lat, entri.koordinat.lng]),
            };
        });

        const sudahMasuk = new Array(titikLayar.length).fill(false);
        const daftarKlaster = [];

        for (let i = 0; i < titikLayar.length; i += 1) {
            if (sudahMasuk[i]) {
                continue;
            }
            sudahMasuk[i] = true;
            const grup = [titikLayar[i].entri];

            for (let j = i + 1; j < titikLayar.length; j += 1) {
                if (sudahMasuk[j]) {
                    continue;
                }
                const dx = titikLayar[i].piksel.x - titikLayar[j].piksel.x;
                const dy = titikLayar[i].piksel.y - titikLayar[j].piksel.y;
                if (Math.hypot(dx, dy) <= ambangPiksel) {
                    sudahMasuk[j] = true;
                    grup.push(titikLayar[j].entri);
                }
            }
            daftarKlaster.push(grup);
        }

        return daftarKlaster;
    }

    function hitungOffsetTumpuk(grup) {
        if (grup.length <= 1) {
            return grup.map(function (entri) {
                return [entri.koordinat.lat, entri.koordinat.lng];
            });
        }

        // Jika beberapa pin berada pada koordinat yang hampir sama pada zoom tinggi, sebarkan sedikit melingkar
        const sudutLangkah = (2 * Math.PI) / grup.length;
        return grup.map(function (entri, idx) {
            const adaKembar = grup.some(function (lain, j) {
                return j !== idx &&
                    Math.abs(lain.koordinat.lat - entri.koordinat.lat) < 0.00015 &&
                    Math.abs(lain.koordinat.lng - entri.koordinat.lng) < 0.00015;
            });
            if (!adaKembar) {
                return [entri.koordinat.lat, entri.koordinat.lng];
            }
            const radiusDeg = 0.00016;
            return [
                entri.koordinat.lat + (radiusDeg * Math.sin(sudutLangkah * idx)),
                entri.koordinat.lng + (radiusDeg * Math.cos(sudutLangkah * idx)),
            ];
        });
    }

    function terapkanHoverMitra(idTarget) {
        idHover = idTarget || null;

        Object.keys(kartuBerdasarkanId).forEach(function (id) {
            const kartu = kartuBerdasarkanId[id];
            if (kartu) {
                kartu.classList.toggle('kartu-mitra-hover', id === idHover);
            }
        });

        Object.keys(markerBerdasarkanId).forEach(function (id) {
            const marker = markerBerdasarkanId[id];
            const el = marker ? marker.getElement() : null;
            if (el) {
                const lingkaran = el.querySelector('.pin-jejaksumut-lingkaran');
                if (lingkaran) {
                    lingkaran.classList.toggle('pin-jejaksumut-hover', id === idHover);
                }
            }
        });

        Object.keys(klasterBerdasarkanId).forEach(function (id) {
            const markerKlaster = klasterBerdasarkanId[id];
            const el = markerKlaster ? markerKlaster.getElement() : null;
            if (el) {
                const badge = el.querySelector('.pin-klaster-jejaksumut');
                if (badge) {
                    const daftarIds = markerKlaster._jejaksumutIds || [];
                    badge.classList.toggle('pin-klaster-hover', Boolean(idHover && daftarIds.indexOf(idHover) !== -1));
                }
            }
        });
    }

    function sorotKartu(idTarget) {
        idTerpilih = idTarget || null;

        Object.keys(kartuBerdasarkanId).forEach(function (id) {
            const kartu = kartuBerdasarkanId[id];
            if (!kartu) {
                return;
            }
            const aktif = (id === idTerpilih);
            kartu.classList.toggle('ring-2', aktif);
            kartu.classList.toggle('ring-primary', aktif);
            kartu.classList.toggle('shadow-md', aktif);
        });

        Object.keys(markerBerdasarkanId).forEach(function (id) {
            const marker = markerBerdasarkanId[id];
            const el = marker ? marker.getElement() : null;
            if (el) {
                const lingkaran = el.querySelector('.pin-jejaksumut-lingkaran');
                if (lingkaran) {
                    lingkaran.classList.toggle('pin-jejaksumut-terpilih', id === idTerpilih);
                }
            }
        });
    }

    function renderLayerPinPeta() {
        if (!petaHybrid || !layerPinMitra || typeof window.L === 'undefined') {
            return;
        }

        layerPinMitra.clearLayers();
        Object.keys(markerBerdasarkanId).forEach(function (k) { delete markerBerdasarkanId[k]; });
        Object.keys(klasterBerdasarkanId).forEach(function (k) { delete klasterBerdasarkanId[k]; });
        Object.keys(elemenPopupRuteBerdasarkanId).forEach(function (k) { delete elemenPopupRuteBerdasarkanId[k]; });

        const daftarTerfilter = ambilDaftarMitraTerfilter();
        const pinTercentangValid = daftarTerfilter.filter(function (entri) {
            return entri.koordinat !== null && idTercentang.has(entri.id);
        });

        const daftarKlaster = buatKlasterSpasial(pinTercentangValid);

        daftarKlaster.forEach(function (grup) {
            if (grup.length === 1) {
                const entri = grup[0];
                const marker = window.L.marker([entri.koordinat.lat, entri.koordinat.lng], {
                    icon: buatIkonPinLeaflet(entri.kodeMitra, {
                        terpilih: entri.id === idTerpilih,
                        hover: entri.id === idHover,
                    }),
                });

                const kontenPopup = buatKontenPopupMitra(entri);
                marker.bindPopup(kontenPopup.elemenKartu, {
                    maxWidth: 300,
                    minWidth: 256,
                });

                if (kontenPopup.elemenInfoRute) {
                    elemenPopupRuteBerdasarkanId[entri.id] = kontenPopup.elemenInfoRute;
                }

                marker.on('click', function () {
                    sorotKartu(entri.id);
                });
                marker.on('mouseover', function () {
                    terapkanHoverMitra(entri.id);
                });
                marker.on('mouseout', function () {
                    if (idHover === entri.id) {
                        terapkanHoverMitra(null);
                    }
                });

                marker.addTo(layerPinMitra);
                markerBerdasarkanId[entri.id] = marker;

                if (entri.id === idTerpilih && !marker.isPopupOpen()) {
                    // Jangan paksa buka ulang saat user hanya sedang menggeser peta
                }
                return;
            }

            // Bangun marker klaster untuk 2+ pin yang rapat
            let rataLat = 0;
            let rataLng = 0;
            const grupIds = [];
            grup.forEach(function (entri) {
                rataLat += entri.koordinat.lat;
                rataLng += entri.koordinat.lng;
                grupIds.push(entri.id);
            });
            rataLat /= grup.length;
            rataLng /= grup.length;

            const apakahKlasterHover = Boolean(idHover && grupIds.indexOf(idHover) !== -1);
            const markerKlaster = window.L.marker([rataLat, rataLng], {
                icon: buatIkonKlasterLeaflet(grup.length, apakahKlasterHover),
                zIndexOffset: 250,
            });
            markerKlaster._jejaksumutIds = grupIds;

            markerKlaster.bindTooltip(grup.length + ' mitra — klik untuk memperbesar', {
                direction: 'top',
                offset: [0, -18],
            });

            markerKlaster.on('click', function () {
                const batas = window.L.latLngBounds(
                    grup.map(function (entri) {
                        return [entri.koordinat.lat, entri.koordinat.lng];
                    })
                );
                const bentangLat = Math.abs(batas.getNorth() - batas.getSouth());
                const bentangLng = Math.abs(batas.getEast() - batas.getWest());

                if (bentangLat < 0.00025 && bentangLng < 0.00025) {
                    const zoomTujuan = Math.min(18, Math.max(petaHybrid.getZoom() + 2, 17));
                    petaHybrid.setView([rataLat, rataLng], zoomTujuan);
                } else {
                    petaHybrid.fitBounds(batas, { padding: [54, 54], maxZoom: 17 });
                }
            });

            markerKlaster.addTo(layerPinMitra);
            grupIds.forEach(function (idAnggota) {
                klasterBerdasarkanId[idAnggota] = markerKlaster;
            });
        });

        // Jika ada titik persis kembar saat tidak terklaster di zoom >= 17, beri sedikit jarak sebar visual
        if (petaHybrid.getZoom() >= 17 && pinTercentangValid.length > 1) {
            const koordinatSebar = hitungOffsetTumpuk(pinTercentangValid);
            pinTercentangValid.forEach(function (entri, idx) {
                const marker = markerBerdasarkanId[entri.id];
                if (marker) {
                    marker.setLatLng(koordinatSebar[idx]);
                }
            });
        }
    }

    // =========================================================================
    // RUTE MULTI-MODA & ALTERNATIF (OSRM PROXY)
    // =========================================================================
    function hapusJalurAktif() {
        idMitraRuteAktif = null;
        dataRuteAktif = null;
        indeksAlternatifAktif = 0;

        if (layerJalurAktif && petaHybrid) {
            petaHybrid.removeLayer(layerJalurAktif);
        }
        layerJalurAktif = null;

        if (infoJalurPetaEl) {
            infoJalurPetaEl.replaceChildren();
            infoJalurPetaEl.classList.add('hidden');
        }
    }

    function renderBilahInfoJalur(entriMitra, payloadRute, sedangMemuat) {
        if (!infoJalurPetaEl || !entriMitra) {
            return;
        }

        infoJalurPetaEl.replaceChildren();
        infoJalurPetaEl.classList.remove('hidden');

        // Baris atas: judul rute + ringkasan jarak/waktu + aksi Google Maps & Hapus Rute
        const barisAtas = document.createElement('div');
        barisAtas.className = 'flex flex-wrap items-center justify-between gap-2.5';

        const kolomInfo = document.createElement('div');
        kolomInfo.className = 'flex items-center gap-2.5 min-w-0';

        const titikWarna = document.createElement('span');
        titikWarna.className = 'w-3 h-3 rounded-full shrink-0 border border-white shadow-xs';
        titikWarna.style.backgroundColor = (konfigurasiKategoriPin[entriMitra.kodeMitra] || konfigurasiKategoriPin.kuliner).warna;
        titikWarna.setAttribute('aria-hidden', 'true');

        const teksWrap = document.createElement('div');
        teksWrap.className = 'min-w-0';

        const judulRute = document.createElement('p');
        judulRute.className = 'text-xs font-bold text-on-surface truncate';
        judulRute.textContent = 'Rute ke ' + String(entriMitra.item.nama || 'Mitra') + ' (dari ' + titikPusatAktif.label + ')';

        const subRute = document.createElement('p');
        subRute.className = 'text-xs text-on-surface-variant tabular-nums';

        if (sedangMemuat) {
            subRute.textContent = 'Menghitung jalur terbaik...';
        } else if (payloadRute) {
            const daftarRute = Array.isArray(payloadRute.daftar_rute) && payloadRute.daftar_rute.length > 0
                ? payloadRute.daftar_rute
                : [payloadRute];
            const ruteDipilih = daftarRute[indeksAlternatifAktif] || daftarRute[0];
            const infoModa = daftarModaRute.find(function (m) { return m.kode === modaRuteAktif; }) || daftarModaRute[0];
            const bagian = [
                formatJarakKmJs(ruteDipilih.jarak_km),
                formatDurasiMenitJs(ruteDipilih.durasi_menit),
                'Moda ' + infoModa.label,
            ].filter(Boolean);
            subRute.textContent = bagian.join(' · ') + (payloadRute.sumber_rute === 'jalan_raya' ? ' (Jalur Jalan Raya)' : '');
        }

        teksWrap.appendChild(judulRute);
        teksWrap.appendChild(subRute);
        kolomInfo.appendChild(titikWarna);
        kolomInfo.appendChild(teksWrap);

        const kolomAksi = document.createElement('div');
        kolomAksi.className = 'flex flex-wrap items-center gap-2 shrink-0';

        const urlMaps = buatUrlGoogleMapsRute(entriMitra.koordinat);
        if (urlMaps) {
            const tautanMaps = document.createElement('a');
            tautanMaps.href = urlMaps;
            tautanMaps.target = '_blank';
            tautanMaps.rel = 'noopener noreferrer';
            tautanMaps.className = 'inline-flex items-center gap-1 px-2.5 py-1.5 rounded-lg border border-primary/40 bg-white text-primary hover:bg-primary hover:text-on-primary text-xs font-semibold transition-colors';
            const ikonNav = document.createElement('span');
            ikonNav.className = 'material-symbols-outlined text-sm';
            ikonNav.setAttribute('aria-hidden', 'true');
            ikonNav.textContent = 'open_in_new';
            const teksNav = document.createElement('span');
            teksNav.textContent = 'Buka di Google Maps';
            tautanMaps.appendChild(ikonNav);
            tautanMaps.appendChild(teksNav);
            kolomAksi.appendChild(tautanMaps);
        }

        const tombolHapus = document.createElement('button');
        tombolHapus.type = 'button';
        tombolHapus.id = 'tombol-tutup-jalur';
        tombolHapus.className = 'inline-flex items-center gap-1 px-2.5 py-1.5 rounded-lg border border-outline-variant/80 bg-white hover:bg-surface-container text-xs font-medium text-on-surface transition-colors';
        const ikonTutup = document.createElement('span');
        ikonTutup.className = 'material-symbols-outlined text-sm';
        ikonTutup.setAttribute('aria-hidden', 'true');
        ikonTutup.textContent = 'close';
        const teksTutup = document.createElement('span');
        teksTutup.textContent = 'Hapus Rute';
        tombolHapus.appendChild(ikonTutup);
        tombolHapus.appendChild(teksTutup);
        tombolHapus.addEventListener('click', hapusJalurAktif);
        kolomAksi.appendChild(tombolHapus);

        barisAtas.appendChild(kolomInfo);
        barisAtas.appendChild(kolomAksi);
        infoJalurPetaEl.appendChild(barisAtas);

        // Baris bawah: pemilih moda transportasi + rute alternatif
        const barisOpsi = document.createElement('div');
        barisOpsi.className = 'mt-2.5 pt-2.5 border-t border-primary/15 flex flex-wrap items-center justify-between gap-2';

        const grupModa = document.createElement('div');
        grupModa.className = 'flex flex-wrap items-center gap-1.5';
        grupModa.setAttribute('role', 'group');
        grupModa.setAttribute('aria-label', 'Pilihan moda transportasi rute');

        daftarModaRute.forEach(function (moda) {
            const aktif = (moda.kode === modaRuteAktif);
            const btn = document.createElement('button');
            btn.type = 'button';
            btn.setAttribute('aria-pressed', aktif ? 'true' : 'false');
            btn.className = aktif ? 'tombol-moda-rute tombol-moda-rute-aktif' : 'tombol-moda-rute';

            const ikon = document.createElement('span');
            ikon.className = 'material-symbols-outlined text-[14px]';
            ikon.setAttribute('aria-hidden', 'true');
            ikon.textContent = moda.ikon;
            const teks = document.createElement('span');
            teks.textContent = moda.label;

            btn.appendChild(ikon);
            btn.appendChild(teks);
            btn.addEventListener('click', function () {
                if (modaRuteAktif === moda.kode) {
                    return;
                }
                modaRuteAktif = moda.kode;
                indeksAlternatifAktif = 0;
                tampilkanJalurKeMitra(entriMitra.id, { sesuaikanKamera: false });
            });
            grupModa.appendChild(btn);
        });
        barisOpsi.appendChild(grupModa);

        const daftarAlternatif = (payloadRute && Array.isArray(payloadRute.daftar_rute)) ? payloadRute.daftar_rute : [];
        if (daftarAlternatif.length > 1) {
            const grupAlt = document.createElement('div');
            grupAlt.className = 'flex flex-wrap items-center gap-1.5';

            daftarAlternatif.forEach(function (ruteAlt, idx) {
                const aktif = (idx === indeksAlternatifAktif);
                const btnAlt = document.createElement('button');
                btnAlt.type = 'button';
                btnAlt.className = aktif
                    ? 'tombol-alternatif-rute tombol-alternatif-rute-aktif tabular-nums'
                    : 'tombol-alternatif-rute tabular-nums';
                btnAlt.textContent = String(ruteAlt.label || ('Rute ' + (idx + 1))) +
                    ' (' + formatJarakKmJs(ruteAlt.jarak_km) + ' · ' + formatDurasiMenitJs(ruteAlt.durasi_menit) + ')';
                btnAlt.addEventListener('click', function () {
                    indeksAlternatifAktif = idx;
                    gambarPolylineJalur(entriMitra, payloadRute, false);
                });
                grupAlt.appendChild(btnAlt);
            });
            barisOpsi.appendChild(grupAlt);
        }

        infoJalurPetaEl.appendChild(barisOpsi);

        // Pesan peringatan jelas bila jalur tidak tersedia / kuota habis / layanan sibuk
        if (payloadRute && payloadRute.pesan_peringatan) {
            const kotakPeringatan = document.createElement('p');
            kotakPeringatan.className = 'mt-2.5 rounded-lg border border-amber-300 bg-amber-50 px-3 py-2 text-xs text-amber-900 flex items-center gap-1.5';
            const ikonWarn = document.createElement('span');
            ikonWarn.className = 'material-symbols-outlined text-sm text-amber-700 shrink-0';
            ikonWarn.setAttribute('aria-hidden', 'true');
            ikonWarn.textContent = 'warning';
            const teksWarn = document.createElement('span');
            teksWarn.textContent = String(payloadRute.pesan_peringatan);
            kotakPeringatan.appendChild(ikonWarn);
            kotakPeringatan.appendChild(teksWarn);
            infoJalurPetaEl.appendChild(kotakPeringatan);
        }
    }

    function gambarPolylineJalur(entriMitra, payloadRute, sesuaikanKamera) {
        if (!petaHybrid || typeof window.L === 'undefined' || !payloadRute) {
            return;
        }

        const daftarRute = (Array.isArray(payloadRute.daftar_rute) && payloadRute.daftar_rute.length > 0)
            ? payloadRute.daftar_rute
            : [payloadRute];

        if (indeksAlternatifAktif >= daftarRute.length) {
            indeksAlternatifAktif = 0;
        }

        const ruteUtama = daftarRute[indeksAlternatifAktif];
        if (!ruteUtama || !Array.isArray(ruteUtama.koordinat) || ruteUtama.koordinat.length < 2) {
            return;
        }

        if (layerJalurAktif) {
            petaHybrid.removeLayer(layerJalurAktif);
        }

        const daftarLayerJalur = [];
        const apakahJalanRaya = payloadRute.sumber_rute === 'jalan_raya';
        const warnaJalur = (konfigurasiKategoriPin[entriMitra.kodeMitra] || konfigurasiKategoriPin.kuliner).warna;

        // Gambar rute alternatif yang sedang tidak dipilih sebagai garis abu-abu pudar yang bisa diklik
        daftarRute.forEach(function (ruteAlt, idx) {
            if (idx === indeksAlternatifAktif || !Array.isArray(ruteAlt.koordinat) || ruteAlt.koordinat.length < 2) {
                return;
            }
            const garisAlt = window.L.polyline(ruteAlt.koordinat, {
                color: '#64748b',
                weight: 4,
                opacity: 0.55,
                dashArray: '6, 6',
                lineCap: 'round',
                lineJoin: 'round',
            });
            garisAlt.bindTooltip(
                String(ruteAlt.label || 'Alternatif') + ': ' + formatJarakKmJs(ruteAlt.jarak_km) + ' · ' + formatDurasiMenitJs(ruteAlt.durasi_menit),
                { sticky: true }
            );
            garisAlt.on('click', function () {
                indeksAlternatifAktif = idx;
                gambarPolylineJalur(entriMitra, payloadRute, false);
            });
            daftarLayerJalur.push(garisAlt);
        });

        // Gambar rute terpilih dengan casing putih agar tetap terbaca kontras di atas peta OSM
        const garisCasing = window.L.polyline(ruteUtama.koordinat, {
            color: '#ffffff',
            weight: 7,
            opacity: 0.95,
            lineCap: 'round',
            lineJoin: 'round',
            interactive: false,
        });

        const garisInti = window.L.polyline(ruteUtama.koordinat, {
            color: warnaJalur,
            weight: 4.5,
            opacity: 0.95,
            dashArray: apakahJalanRaya ? null : '8, 7',
            lineCap: 'round',
            lineJoin: 'round',
            interactive: false,
        });

        daftarLayerJalur.push(garisCasing, garisInti);
        layerJalurAktif = window.L.layerGroup(daftarLayerJalur).addTo(petaHybrid);

        const bagianInfo = [
            formatJarakKmJs(ruteUtama.jarak_km),
            formatDurasiMenitJs(ruteUtama.durasi_menit),
        ].filter(Boolean);
        const ringkasRute = bagianInfo.length > 0 ? bagianInfo.join(' · ') : 'Jalur tersedia';

        const elPopup = elemenPopupRuteBerdasarkanId[entriMitra.id];
        if (elPopup) {
            elPopup.textContent = (apakahJalanRaya ? 'Rute jalan: ' : 'Estimasi garis lurus: ') + ringkasRute;
        }

        renderBilahInfoJalur(entriMitra, payloadRute, false);

        if (sesuaikanKamera) {
            const batasRute = garisInti.getBounds();
            if (batasRute && batasRute.isValid()) {
                petaHybrid.fitBounds(batasRute, { padding: [52, 52], maxZoom: 15 });
            }
        }
    }

    async function tampilkanJalurKeMitra(idMitra, opsi) {
        const sesuaikanKamera = Boolean(opsi && opsi.sesuaikanKamera);
        const entriMitra = mitraBerdasarkanId[idMitra];
        if (!petaHybrid || !entriMitra || !entriMitra.koordinat || !titikPusatAktif) {
            return;
        }

        // Pastikan hanya 1 rute aktif pada satu waktu
        idMitraRuteAktif = idMitra;

        // Pastikan pin mitra tujuan ikut tercentang agar ujung jalur terlihat jelas di peta
        if (!idTercentang.has(idMitra)) {
            idTercentang.add(idMitra);
            renderLayerPinPeta();
            sinkronkanCheckboxDaftar();
        }

        const kunciCache = [
            titikPusatAktif.lat.toFixed(4),
            titikPusatAktif.lng.toFixed(4),
            entriMitra.koordinat.lat.toFixed(4),
            entriMitra.koordinat.lng.toFixed(4),
            modaRuteAktif,
        ].join('|');

        if (cacheRuteJs[kunciCache]) {
            dataRuteAktif = cacheRuteJs[kunciCache];
            gambarPolylineJalur(entriMitra, dataRuteAktif, sesuaikanKamera);
            return;
        }

        const pratinjau = {
            moda: modaRuteAktif,
            sumber_rute: 'pratinjau',
            pesan_peringatan: null,
            jarak_km: entriMitra.jarakKm,
            durasi_menit: estimasiMenitDariJarak(entriMitra.jarakKm, modaRuteAktif),
            koordinat: [
                [titikPusatAktif.lat, titikPusatAktif.lng],
                [entriMitra.koordinat.lat, entriMitra.koordinat.lng],
            ],
            daftar_rute: [
                {
                    indeks: 0,
                    label: 'Memuat Rute',
                    jarak_km: entriMitra.jarakKm,
                    durasi_menit: estimasiMenitDariJarak(entriMitra.jarakKm, modaRuteAktif),
                    koordinat: [
                        [titikPusatAktif.lat, titikPusatAktif.lng],
                        [entriMitra.koordinat.lat, entriMitra.koordinat.lng],
                    ],
                },
            ],
        };
        dataRuteAktif = pratinjau;
        gambarPolylineJalur(entriMitra, pratinjau, sesuaikanKamera);
        renderBilahInfoJalur(entriMitra, pratinjau, true);

        if (!urlProxyRute) {
            return;
        }

        try {
            const param = new URLSearchParams({
                lat_asal: String(titikPusatAktif.lat),
                lng_asal: String(titikPusatAktif.lng),
                lat_tujuan: String(entriMitra.koordinat.lat),
                lng_tujuan: String(entriMitra.koordinat.lng),
                moda: modaRuteAktif,
            });
            const respon = await fetch(urlProxyRute + '?' + param.toString(), {
                headers: { Accept: 'application/json' },
            });
            const isiJson = await respon.json();

            if (idMitraRuteAktif !== idMitra) {
                return;
            }

            if (!respon.ok || isiJson.status !== 'berhasil' || !isiJson.data) {
                const payloadGagal = Object.assign({}, pratinjau, {
                    sumber_rute: 'gagal_layanan',
                    pesan_peringatan: (isiJson && isiJson.pesan)
                        ? String(isiJson.pesan)
                        : 'Gagal mengambil jalur rute dari server. Menampilkan estimasi garis lurus.',
                });
                dataRuteAktif = payloadGagal;
                gambarPolylineJalur(entriMitra, payloadGagal, false);
                return;
            }

            cacheRuteJs[kunciCache] = isiJson.data;
            dataRuteAktif = isiJson.data;
            gambarPolylineJalur(entriMitra, isiJson.data, sesuaikanKamera);
        } catch (kesalahan) {
            if (idMitraRuteAktif !== idMitra) {
                return;
            }
            const payloadPutus = Object.assign({}, pratinjau, {
                sumber_rute: 'gagal_layanan',
                pesan_peringatan: 'Koneksi ke layanan rute terputus. Menampilkan estimasi garis lurus sementara.',
            });
            dataRuteAktif = payloadPutus;
            gambarPolylineJalur(entriMitra, payloadPutus, false);
        }
    }

    // =========================================================================
    // FILTER RADIUS, PENCARIAN PANEL, & SINKRONISASI 3 STATE
    // =========================================================================
    function hitungUlangSemuaJarakDariPusat() {
        daftarSemuaMitra.forEach(function (entri) {
            if (entri.koordinat && titikPusatAktif) {
                entri.jarakKm = hitungJarakKmJs(
                    titikPusatAktif.lat,
                    titikPusatAktif.lng,
                    entri.koordinat.lat,
                    entri.koordinat.lng
                );
            } else {
                entri.jarakKm = null;
            }
        });

        daftarSemuaMitra.sort(function (a, b) {
            const jarakA = typeof a.jarakKm === 'number' ? a.jarakKm : 999999;
            const jarakB = typeof b.jarakKm === 'number' ? b.jarakKm : 999999;
            if (jarakA !== jarakB) {
                return jarakA - jarakB;
            }
            return String(a.item.nama || '').localeCompare(String(b.item.nama || ''));
        });
    }

    function ambilDaftarMitraDalamRadius() {
        if (modeSemuaWilayah || !titikPusatAktif || typeof radiusAktifKm !== 'number' || radiusAktifKm <= 0) {
            return daftarSemuaMitra.slice();
        }
        return daftarSemuaMitra.filter(function (entri) {
            return typeof entri.jarakKm === 'number' && entri.jarakKm <= radiusAktifKm;
        });
    }

    function ambilDaftarMitraTerfilter() {
        const dalamRadius = ambilDaftarMitraDalamRadius();
        const kueri = kataKunciCari.trim().toLowerCase();

        return dalamRadius.filter(function (entri) {
            if (!kategoriTerpilih.has(entri.kodeMitra)) {
                return false;
            }

            if (ratingMinimal > 0 && Number(entri.item.rating || 0) < ratingMinimal) {
                return false;
            }

            if (hanyaBukaSekarang && entri.item.status_buka !== true) {
                return false;
            }

            if (kueri !== '') {
                const teksLayanan = Array.isArray(entri.item.layanan) ? entri.item.layanan.join(' ') : '';
                const gabungan = [
                    entri.item.nama,
                    entri.item.alamat,
                    entri.item.kota,
                    entri.item.sub_label,
                    teksLayanan,
                    entri.namaLayanan,
                ].join(' ').toLowerCase();
                if (gabungan.indexOf(kueri) === -1) {
                    return false;
                }
            }

            return true;
        });
    }

    function centangSemuaMitraDalamRadius() {
        idTercentang.clear();
        ambilDaftarMitraDalamRadius().forEach(function (entri) {
            if (entri.koordinat) {
                idTercentang.add(entri.id);
            }
        });
    }

    function perbaruiHitunganKategori() {
        const dalamRadius = ambilDaftarMitraDalamRadius();
        const hitungPerKode = {};
        Object.keys(metaPerKodeMitra).forEach(function (kode) {
            hitungPerKode[kode] = 0;
        });

        dalamRadius.forEach(function (entri) {
            if (Object.prototype.hasOwnProperty.call(hitungPerKode, entri.kodeMitra)) {
                hitungPerKode[entri.kodeMitra] += 1;
            }
        });

        Object.keys(hitungPerKode).forEach(function (kode) {
            const jumlahEl = wadahMitra.querySelector('[data-jumlah-mitra="' + kode + '"]');
            if (jumlahEl) {
                jumlahEl.textContent = '(' + hitungPerKode[kode] + ')';
            }
        });
    }

    function perbaruiRingkasanHasilPeta() {
        const daftarTerfilter = ambilDaftarMitraTerfilter();
        const jumlahTercentangTampil = daftarTerfilter.filter(function (entri) {
            return entri.koordinat !== null && idTercentang.has(entri.id);
        }).length;

        if (ringkasanRadiusEl) {
            if (modeSemuaWilayah) {
                ringkasanRadiusEl.textContent = daftarTerfilter.length + ' mitra tampil (semua wilayah)';
            } else {
                ringkasanRadiusEl.textContent = daftarTerfilter.length + ' mitra dalam radius ' + radiusAktifKm + ' km';
            }
        }

        if (infoPilihanMitraEl) {
            infoPilihanMitraEl.textContent = jumlahTercentangTampil + ' / ' + daftarTerfilter.length + ' mitra tampil di peta';
        }
    }

    function sinkronkanCheckboxDaftar() {
        const daftarTerfilter = ambilDaftarMitraTerfilter();
        const daftarBerkoor = daftarTerfilter.filter(function (entri) {
            return entri.koordinat !== null;
        });

        let jumlahTercentang = 0;
        daftarBerkoor.forEach(function (entri) {
            if (idTercentang.has(entri.id)) {
                jumlahTercentang += 1;
            }
        });

        if (cekPilihSemuaItemEl) {
            const semuaTercentang = daftarBerkoor.length > 0 && jumlahTercentang === daftarBerkoor.length;
            const sebagianTercentang = jumlahTercentang > 0 && jumlahTercentang < daftarBerkoor.length;
            cekPilihSemuaItemEl.checked = semuaTercentang;
            cekPilihSemuaItemEl.indeterminate = sebagianTercentang;
            cekPilihSemuaItemEl.disabled = daftarBerkoor.length === 0;
        }

        const semuaCheckboxKartu = wadahMitra.querySelectorAll('[data-cek-item-mitra]');
        semuaCheckboxKartu.forEach(function (cb) {
            const idItem = cb.getAttribute('data-cek-item-mitra');
            cb.checked = Boolean(idItem && idTercentang.has(idItem));
        });

        perbaruiRingkasanHasilPeta();
    }

    function perbaruiTampilanCheckboxKategori() {
        daftarCheckboxKategori.forEach(function (checkbox) {
            const kode = checkbox.getAttribute('data-filter-mitra');
            checkbox.checked = Boolean(kode && kategoriTerpilih.has(kode));
        });

        daftarKotakKategori.forEach(function (kotak) {
            const kode = kotak.getAttribute('data-kotak-mitra');
            const aktif = Boolean(kode && kategoriTerpilih.has(kode));
            kotak.classList.toggle('filter-mitra-kotak-aktif', aktif);
        });

        if (tombolPilihSemuaKategoriEl) {
            const semuaTercentang = kategoriTerpilih.size === Object.keys(metaPerKodeMitra).length;
            tombolPilihSemuaKategoriEl.textContent = semuaTercentang ? 'Hapus Semua' : 'Pilih Semua';
        }
    }

    function sesuaikanBatasPeta() {
        if (!petaHybrid || typeof window.L === 'undefined') {
            return;
        }

        if (!modeSemuaWilayah && lingkaranRadius) {
            petaHybrid.fitBounds(lingkaranRadius.getBounds(), { padding: [32, 32], maxZoom: 15 });
            return;
        }

        const daftarTitik = [];
        if (titikPusatAktif) {
            daftarTitik.push([titikPusatAktif.lat, titikPusatAktif.lng]);
        }

        const daftarTerfilter = ambilDaftarMitraTerfilter();
        daftarTerfilter.forEach(function (entri) {
            if (entri.koordinat && idTercentang.has(entri.id)) {
                daftarTitik.push([entri.koordinat.lat, entri.koordinat.lng]);
            }
        });

        if (daftarTitik.length === 1) {
            petaHybrid.setView(daftarTitik[0], 13);
        } else if (daftarTitik.length > 1) {
            const batas = window.L.latLngBounds(daftarTitik);
            petaHybrid.fitBounds(batas, { padding: [36, 36], maxZoom: 14 });
        }
    }

    function fokusPinDariDaftar(idMitra) {
        const entri = mitraBerdasarkanId[idMitra];
        sorotKartu(idMitra);

        if (!entri || !entri.koordinat || !petaHybrid) {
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

        // Pastikan hanya mitra ini yang dicentang jika belum tercentang (tidak memunculkan mitra lain)
        if (!idTercentang.has(idMitra)) {
            idTercentang.add(idMitra);
            sinkronkanCheckboxDaftar();
        }

        const zoomSaatIni = petaHybrid.getZoom();
        const targetZoom = zoomSaatIni < 17 ? 17 : zoomSaatIni;
        petaHybrid.setView([entri.koordinat.lat, entri.koordinat.lng], targetZoom, { animate: true });

        renderLayerPinPeta();
        window.setTimeout(function () {
            const markerTarget = markerBerdasarkanId[idMitra];
            if (markerTarget) {
                markerTarget.openPopup();
            }
        }, 280);
    }

    // =========================================================================
    // KARTU DAFTAR MITRA (DENGAN CHECKBOX INDIVIDUAL & INFO LENGKAP)
    // =========================================================================
    function buatKartuMitra(entri, apakahSorotanUtama) {
        const item = entri.item;
        const infoPin = konfigurasiKategoriPin[entri.kodeMitra] || konfigurasiKategoriPin.kuliner;

        const artikel = document.createElement('article');
        if (apakahSorotanUtama) {
            artikel.className = 'sm:col-span-2 bg-surface-container-lowest rounded-2xl overflow-hidden border border-surface-variant/50 shadow-sm hover:shadow-md transition-all group grid grid-cols-1 sm:grid-cols-12';
        } else {
            artikel.className = 'bg-surface-container-lowest rounded-2xl overflow-hidden border border-surface-variant/50 shadow-sm hover:shadow-md transition-all group flex flex-col justify-between h-full';
        }

        if (entri.id === idTerpilih) {
            artikel.classList.add('ring-2', 'ring-primary', 'shadow-md');
        }
        artikel.setAttribute('data-id-mitra', entri.id);

        // 1. Foto & Badge
        const wadahFoto = document.createElement('div');
        wadahFoto.className = apakahSorotanUtama
            ? 'sm:col-span-5 relative aspect-[16/10] sm:aspect-auto sm:min-h-[220px] bg-surface-container overflow-hidden'
            : 'relative aspect-[16/10] w-full overflow-hidden bg-surface-container';

        const img = document.createElement('img');
        img.src = String(item.foto_url || item.foto || infoPin.fotoCadangan);
        img.alt = String(item.nama || 'Layanan Mitra Sumatera Utara');
        img.loading = 'lazy';
        img.className = 'w-full h-full object-cover group-hover:scale-105 transition-transform duration-500 ease-out';
        img.addEventListener('error', function () {
            img.src = infoPin.fotoCadangan;
        });
        wadahFoto.appendChild(img);

        const wadahBadgeAtas = document.createElement('div');
        wadahBadgeAtas.className = 'absolute top-3 left-3 right-3 flex flex-wrap items-center justify-between gap-1.5';

        const grupBadgeKiri = document.createElement('div');
        grupBadgeKiri.className = 'flex flex-wrap items-center gap-1.5';

        const lencanaKategori = document.createElement('span');
        lencanaKategori.className = 'px-2.5 py-1 rounded-full text-[11px] font-bold shadow-sm';
        lencanaKategori.style.backgroundColor = infoPin.warna;
        lencanaKategori.style.color = infoPin.warnaTeks;
        lencanaKategori.textContent = infoPin.label;
        grupBadgeKiri.appendChild(lencanaKategori);

        if (typeof item.status_buka === 'boolean') {
            const badgeBuka = document.createElement('span');
            badgeBuka.className = item.status_buka
                ? 'px-2 py-0.5 rounded-full bg-emerald-50/95 text-emerald-800 border border-emerald-200 text-[10.5px] font-bold shadow-xs'
                : 'px-2 py-0.5 rounded-full bg-red-50/95 text-red-800 border border-red-200 text-[10.5px] font-bold shadow-xs';
            badgeBuka.textContent = item.status_buka ? 'Buka' : 'Tutup';
            grupBadgeKiri.appendChild(badgeBuka);
        }

        wadahBadgeAtas.appendChild(grupBadgeKiri);

        // Checkbox tampilkan pin di peta per item mitra
        if (entri.koordinat) {
            const labelCek = document.createElement('label');
            labelCek.className = 'cek-item-mitra-label';
            labelCek.setAttribute('title', 'Centang untuk menampilkan atau menyembunyikan pin mitra ini di peta');
            labelCek.addEventListener('click', function (event) {
                event.stopPropagation();
            });

            const inputCek = document.createElement('input');
            inputCek.type = 'checkbox';
            inputCek.checked = idTercentang.has(entri.id);
            inputCek.setAttribute('data-cek-item-mitra', entri.id);
            inputCek.setAttribute('aria-label', 'Tampilkan ' + String(item.nama || 'mitra') + ' di peta');
            inputCek.className = 'w-4 h-4 rounded border-outline-variant text-primary focus:ring-primary cursor-pointer';
            inputCek.addEventListener('change', function (event) {
                event.stopPropagation();
                if (inputCek.checked) {
                    idTercentang.add(entri.id);
                } else {
                    idTercentang.delete(entri.id);
                    if (idMitraRuteAktif === entri.id) {
                        hapusJalurAktif();
                    }
                }
                renderLayerPinPeta();
                sinkronkanCheckboxDaftar();
            });

            const teksCek = document.createElement('span');
            teksCek.textContent = 'Peta';
            labelCek.appendChild(inputCek);
            labelCek.appendChild(teksCek);
            wadahBadgeAtas.appendChild(labelCek);
        }

        wadahFoto.appendChild(wadahBadgeAtas);

        const teksJarak = formatJarakKmJs(entri.jarakKm);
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

        barisMeta.appendChild(spanKota);

        const ratingAngka = Number(item.rating || 0);
        if (ratingAngka > 0) {
            const spanRating = document.createElement('span');
            spanRating.className = 'font-metric-rating text-metric-rating text-on-surface inline-flex items-center gap-0.5 shrink-0 tabular-nums';
            const ikonBintang = document.createElement('span');
            ikonBintang.className = 'material-symbols-outlined text-xs text-amber-600';
            ikonBintang.style.fontVariationSettings = "'FILL' 1";
            ikonBintang.setAttribute('aria-hidden', 'true');
            ikonBintang.textContent = 'star';
            const nilaiRating = document.createElement('span');
            nilaiRating.textContent = ratingAngka.toFixed(1);
            const jumlahUlasan = Number(item.jumlah_ulasan || 0);
            spanRating.appendChild(ikonBintang);
            spanRating.appendChild(nilaiRating);
            if (jumlahUlasan > 0) {
                const spanUlasan = document.createElement('span');
                spanUlasan.className = 'text-outline font-normal text-xs';
                spanUlasan.textContent = '(' + jumlahUlasan.toLocaleString('id-ID') + ')';
                spanRating.appendChild(spanUlasan);
            }
            barisMeta.appendChild(spanRating);
        }

        bagianAtas.appendChild(barisMeta);

        // Judul mitra (klik fokus ke pin & buka kartu)
        const judul = document.createElement('h3');
        judul.className = apakahSorotanUtama
            ? 'font-headline-sm text-headline-sm text-on-surface mt-1.5 hover:text-primary transition-colors'
            : 'font-headline-sm text-headline-sm text-on-surface mt-2 line-clamp-2 hover:text-primary transition-colors';
        if (entri.koordinat) {
            judul.classList.add('cursor-pointer');
        }
        judul.textContent = String(item.nama || '');
        bagianAtas.appendChild(judul);

        const teksDeskripsi = String(item.deskripsi || '').trim();
        if (teksDeskripsi && teksDeskripsi !== '-') {
            const deskripsi = document.createElement('p');
            deskripsi.className = apakahSorotanUtama
                ? 'font-body-md text-body-md text-on-surface-variant mt-2'
                : 'font-body-sm text-body-sm text-on-surface-variant mt-2 line-clamp-2';
            deskripsi.textContent = teksDeskripsi;
            bagianAtas.appendChild(deskripsi);
        }

        // Chip layanan (maks 3)
        const daftarLayanan = Array.isArray(item.layanan)
            ? item.layanan.filter(function (l) { return String(l || '').trim() !== ''; })
            : [];
        if (daftarLayanan.length > 0) {
            const wadahChip = document.createElement('div');
            wadahChip.className = 'mt-2.5 flex flex-wrap gap-1.5';
            daftarLayanan.slice(0, 3).forEach(function (namaLayanan) {
                const chip = document.createElement('span');
                chip.className = 'px-2 py-0.5 rounded-md bg-surface-container text-[11px] font-medium text-on-surface-variant';
                chip.textContent = String(namaLayanan).trim();
                wadahChip.appendChild(chip);
            });
            bagianAtas.appendChild(wadahChip);
        }

        const infoTambahan = document.createElement('div');
        infoTambahan.className = 'mt-3 space-y-1 text-outline font-body-sm text-body-sm';

        const teksAlamat = String(item.alamat || '').trim();
        if (teksAlamat && teksAlamat !== '-') {
            const pAlamat = document.createElement('p');
            pAlamat.className = 'flex items-start gap-1.5';
            const ikonAlamat = document.createElement('span');
            ikonAlamat.className = 'material-symbols-outlined text-xs text-primary shrink-0 mt-0.5';
            ikonAlamat.setAttribute('aria-hidden', 'true');
            ikonAlamat.textContent = 'location_on';
            const spanAlamat = document.createElement('span');
            spanAlamat.className = apakahSorotanUtama ? '' : 'line-clamp-1';
            spanAlamat.textContent = teksAlamat;
            pAlamat.appendChild(ikonAlamat);
            pAlamat.appendChild(spanAlamat);
            infoTambahan.appendChild(pAlamat);
        }

        const jamOperasional = String(item.jam_operasional || '').trim();
        if (jamOperasional && jamOperasional !== '-') {
            const pJam = document.createElement('p');
            pJam.className = 'inline-flex items-center gap-1.5 tabular-nums';
            const ikonJam = document.createElement('span');
            ikonJam.className = 'material-symbols-outlined text-xs text-primary shrink-0';
            ikonJam.setAttribute('aria-hidden', 'true');
            ikonJam.textContent = 'schedule';
            const spanJam = document.createElement('span');
            spanJam.textContent = jamOperasional;
            pJam.appendChild(ikonJam);
            pJam.appendChild(spanJam);
            infoTambahan.appendChild(pJam);
        }

        if (entri.nomorTelepon) {
            const pTelp = document.createElement('p');
            pTelp.className = 'inline-flex items-center gap-1.5 tabular-nums';
            const ikonTelp = document.createElement('span');
            ikonTelp.className = 'material-symbols-outlined text-xs text-secondary shrink-0';
            ikonTelp.setAttribute('aria-hidden', 'true');
            ikonTelp.textContent = 'call';
            const spanTelp = document.createElement('span');
            spanTelp.textContent = entri.nomorTelepon.tampilan;
            pTelp.appendChild(ikonTelp);
            pTelp.appendChild(spanTelp);
            infoTambahan.appendChild(pTelp);
        }

        if (infoTambahan.childElementCount > 0) {
            bagianAtas.appendChild(infoTambahan);
        }

        // 3. Footer Tarif & Tombol Aksi
        const bagianFooter = document.createElement('div');
        bagianFooter.className = apakahSorotanUtama
            ? 'pt-3 border-t border-surface-variant/40 flex flex-wrap items-center justify-between gap-3'
            : 'px-5 pb-5 pt-3 border-t border-surface-variant/40 flex items-center justify-between gap-2';

        const kolomHarga = document.createElement('div');
        kolomHarga.className = 'min-w-0';

        const teksHargaKhusus = String(item.teks_harga_khusus || '').trim();
        const hargaAngka = Number(item.harga || 0);
        if (teksHargaKhusus && teksHargaKhusus !== '-') {
            const labelTarif = document.createElement('span');
            labelTarif.className = 'font-label-caps text-label-caps text-outline uppercase block truncate';
            labelTarif.textContent = String(item.label_tarif || 'Info Layanan');
            const nilaiTarif = document.createElement('span');
            nilaiTarif.className = 'font-metric-price text-metric-price text-on-surface tabular-nums block truncate';
            nilaiTarif.textContent = teksHargaKhusus;
            kolomHarga.appendChild(labelTarif);
            kolomHarga.appendChild(nilaiTarif);
        } else if (hargaAngka > 0) {
            const labelTarif = document.createElement('span');
            labelTarif.className = 'font-label-caps text-label-caps text-outline uppercase block truncate';
            labelTarif.textContent = 'Estimasi Tarif';
            const nilaiTarif = document.createElement('span');
            nilaiTarif.className = 'font-metric-price text-metric-price text-on-surface tabular-nums block truncate';
            nilaiTarif.textContent = formatRupiahJs(hargaAngka);
            if (item.satuan_harga) {
                const spanSatuan = document.createElement('span');
                spanSatuan.className = 'font-body-sm text-body-sm text-outline font-normal';
                spanSatuan.textContent = ' ' + String(item.satuan_harga);
                nilaiTarif.appendChild(spanSatuan);
            }
            kolomHarga.appendChild(labelTarif);
            kolomHarga.appendChild(nilaiTarif);
        }
        bagianFooter.appendChild(kolomHarga);

        const wadahAksi = document.createElement('div');
        wadahAksi.className = 'flex flex-wrap items-center gap-1.5 shrink-0';

        if (entri.koordinat) {
            const tombolRute = document.createElement('button');
            tombolRute.type = 'button';
            tombolRute.className = 'inline-flex items-center gap-1 px-3 py-1.5 rounded-lg bg-primary text-on-primary hover:bg-primary-container text-xs font-semibold transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary';
            tombolRute.setAttribute('aria-label', 'Tampilkan rute menuju ' + String(item.nama || 'mitra'));

            const ikonRute = document.createElement('span');
            ikonRute.className = 'material-symbols-outlined text-sm';
            ikonRute.setAttribute('aria-hidden', 'true');
            ikonRute.textContent = 'directions';
            const teksRute = document.createElement('span');
            teksRute.textContent = 'Rute';
            tombolRute.appendChild(ikonRute);
            tombolRute.appendChild(teksRute);

            tombolRute.addEventListener('click', function (event) {
                event.stopPropagation();
                fokusPinDariDaftar(entri.id);
                tampilkanJalurKeMitra(entri.id, { sesuaikanKamera: true });
            });
            wadahAksi.appendChild(tombolRute);
        }

        if (entri.nomorTelepon) {
            const tombolTelp = document.createElement('a');
            tombolTelp.href = 'tel:' + entri.nomorTelepon.tautan;
            tombolTelp.className = 'w-8 h-8 rounded-lg border border-outline-variant/80 text-on-surface hover:border-primary hover:text-primary flex items-center justify-center transition-colors shrink-0 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary';
            tombolTelp.setAttribute('aria-label', 'Telepon ' + String(item.nama || 'mitra'));
            tombolTelp.setAttribute('title', 'Telepon ' + entri.nomorTelepon.tampilan);
            tombolTelp.addEventListener('click', function (event) { event.stopPropagation(); });
            const ikonTelp = document.createElement('span');
            ikonTelp.className = 'material-symbols-outlined text-sm';
            ikonTelp.setAttribute('aria-hidden', 'true');
            ikonTelp.textContent = 'call';
            tombolTelp.appendChild(ikonTelp);
            wadahAksi.appendChild(tombolTelp);
        }

        const urlEksternal = String(item.url_eksternal || '').trim();
        if (/^https?:\/\//i.test(urlEksternal)) {
            const tautan = document.createElement('a');
            tautan.href = urlEksternal;
            tautan.target = '_blank';
            tautan.rel = 'noopener noreferrer';
            tautan.className = 'inline-flex items-center gap-1 px-2.5 py-1.5 rounded-lg border border-primary/50 text-primary hover:bg-primary/10 text-xs font-semibold transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary';
            tautan.addEventListener('click', function (event) { event.stopPropagation(); });
            const teksLink = document.createElement('span');
            teksLink.textContent = 'Lihat detail';
            const ikonLink = document.createElement('span');
            ikonLink.className = 'material-symbols-outlined text-sm';
            ikonLink.setAttribute('aria-hidden', 'true');
            ikonLink.textContent = 'open_in_new';
            tautan.appendChild(teksLink);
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

        if (entri.koordinat) {
            // Mengklik nama mitra/kartu memfokuskan peta ke pin itu dan membuka card popup
            artikel.addEventListener('click', function () {
                fokusPinDariDaftar(entri.id);
            });
            artikel.addEventListener('mouseenter', function () {
                terapkanHoverMitra(entri.id);
            });
            artikel.addEventListener('mouseleave', function () {
                if (idHover === entri.id) {
                    terapkanHoverMitra(null);
                }
            });
            kartuBerdasarkanId[entri.id] = artikel;
        }

        return artikel;
    }

    function renderSemuaKartuTerpadu() {
        if (!wadahDaftarTerpaduEl) {
            return;
        }

        const wadahFormTarif = document.getElementById('wadah-form-cek-tarif-mitra');
        if (wadahFormTarif) {
            const tampilkanFormTarif = formTarifSudahDibangun && kategoriTerpilih.has('transportasi');
            wadahFormTarif.classList.toggle('hidden', !tampilkanFormTarif);
        }

        Object.keys(kartuBerdasarkanId).forEach(function (kunci) {
            delete kartuBerdasarkanId[kunci];
        });
        wadahDaftarTerpaduEl.replaceChildren();

        const daftarDalamRadius = ambilDaftarMitraDalamRadius();
        const daftarTerfilter = ambilDaftarMitraTerfilter();
        const jumlahDiLuarRadius = daftarSemuaMitra.length - daftarDalamRadius.length;

        // Kumpulkan peringatan API yang sedang gagal agar selalu jelas bagi pengguna
        const daftarPeringatanApi = [];
        Object.keys(statusApiPerMitra).forEach(function (kode) {
            const st = statusApiPerMitra[kode];
            if (st && st.gagalMuat) {
                daftarPeringatanApi.push(st.namaLayanan);
            }
        });

        if (infoStatusDaftarEl) {
            infoStatusDaftarEl.replaceChildren();

            const teksInfo = document.createElement('span');
            if (daftarPeringatanApi.length > 0) {
                teksInfo.textContent = 'Menampilkan ' + daftarTerfilter.length + ' mitra' +
                    (modeSemuaWilayah ? ' (semua wilayah).' : ' dalam radius ' + radiusAktifKm + ' km.') +
                    ' • Sebagian API mitra gagal dimuat (' + daftarPeringatanApi.join(', ') + '), data dari API lain tetap tampil.';
            } else {
                teksInfo.textContent = 'Menampilkan ' + daftarTerfilter.length + ' layanan mitra' +
                    (modeSemuaWilayah ? ' di semua wilayah Sumatera Utara.' : ' dalam radius ' + radiusAktifKm + ' km dari ' + titikPusatAktif.label + '.');
            }
            infoStatusDaftarEl.appendChild(teksInfo);

            if (!modeSemuaWilayah && jumlahDiLuarRadius > 0) {
                const tombolPerluas = document.createElement('button');
                tombolPerluas.type = 'button';
                tombolPerluas.className = 'text-xs font-semibold text-primary hover:underline shrink-0';
                tombolPerluas.textContent = '+' + jumlahDiLuarRadius + ' layanan di luar ' + radiusAktifKm + ' km (Tampilkan Semua)';
                tombolPerluas.addEventListener('click', function () {
                    terapkanModeSemuaWilayah(true, true);
                });
                infoStatusDaftarEl.appendChild(tombolPerluas);
            }
        }

        if (kategoriTerpilih.size === 0) {
            const kotakKosong = document.createElement('div');
            kotakKosong.className = 'sm:col-span-2 rounded-2xl bg-surface-container-low border border-surface-variant/50 p-6 text-center';
            const p = document.createElement('p');
            p.className = 'font-body-md text-body-md text-on-surface-variant';
            p.textContent = 'Centang minimal satu kategori layanan di atas untuk menampilkan daftar dan pin peta.';
            const btn = document.createElement('button');
            btn.type = 'button';
            btn.className = 'mt-3 inline-flex items-center gap-1.5 px-4 py-2 rounded-lg bg-primary text-on-primary text-xs font-semibold';
            btn.textContent = 'Centang Semua Kategori';
            btn.addEventListener('click', function () {
                Object.keys(metaPerKodeMitra).forEach(function (kode) { kategoriTerpilih.add(kode); });
                perbaruiTampilanCheckboxKategori();
                centangSemuaMitraDalamRadius();
                renderSemuaKartuTerpadu();
                renderLayerPinPeta();
                sesuaikanBatasPeta();
            });
            kotakKosong.appendChild(p);
            kotakKosong.appendChild(btn);
            wadahDaftarTerpaduEl.appendChild(kotakKosong);
            sinkronkanCheckboxDaftar();
            return;
        }

        if (daftarTerfilter.length === 0) {
            const kotakKosong = document.createElement('div');
            kotakKosong.className = 'sm:col-span-2 rounded-2xl bg-surface-container-low border border-surface-variant/50 p-6 text-center';
            const ikonKosong = document.createElement('span');
            ikonKosong.className = 'material-symbols-outlined text-3xl text-outline';
            ikonKosong.setAttribute('aria-hidden', 'true');
            ikonKosong.textContent = jumlahDiLuarRadius > 0 ? 'location_searching' : 'search_off';
            const pKosong = document.createElement('p');
            pKosong.className = 'font-body-md text-body-md text-on-surface-variant mt-2';
            pKosong.textContent = (!modeSemuaWilayah && jumlahDiLuarRadius > 0)
                ? 'Tidak ada layanan yang cocok dalam radius ' + radiusAktifKm + ' km (' + jumlahDiLuarRadius + ' layanan tersedia di luar radius).'
                : 'Tidak ada layanan mitra yang cocok dengan kata kunci atau filter yang dipilih.';
            kotakKosong.appendChild(ikonKosong);
            kotakKosong.appendChild(pKosong);

            if (!modeSemuaWilayah && jumlahDiLuarRadius > 0) {
                const btnSemua = document.createElement('button');
                btnSemua.type = 'button';
                btnSemua.className = 'mt-3 inline-flex items-center gap-1.5 px-4 py-2 rounded-lg border border-primary text-primary hover:bg-primary hover:text-on-primary text-xs font-semibold transition-colors';
                btnSemua.textContent = 'Tampilkan Semua Wilayah';
                btnSemua.addEventListener('click', function () {
                    terapkanModeSemuaWilayah(true, true);
                });
                kotakKosong.appendChild(btnSemua);
            }

            wadahDaftarTerpaduEl.appendChild(kotakKosong);
            sinkronkanCheckboxDaftar();
            return;
        }

        daftarTerfilter.forEach(function (entri, posisi) {
            wadahDaftarTerpaduEl.appendChild(buatKartuMitra(entri, posisi === 0));
        });

        sinkronkanCheckboxDaftar();
    }

    // =========================================================================
    // SIMULASI FORM CEK TARIF TRANSPORTASI
    // =========================================================================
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

        const lokasiSumut = daftarLokasi.filter(function (l) { return Boolean(l.dalam_sumut); });
        const lokasiNasional = daftarLokasi.filter(function (l) { return !l.dalam_sumut; });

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
            const asalNama = rute.asal && rute.asal.nama_lokasi ? rute.asal.nama_lokasi : '';
            const tujuanNama = rute.tujuan && rute.tujuan.nama_lokasi ? rute.tujuan.nama_lokasi : '';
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
                kosong.textContent = 'Belum ada jadwal armada langsung pada rute dan jam keberangkatan tersebut.';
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
                detailJadwal.textContent = [opsi.jenis_transport, opsi.jam_berlaku ? ('Berlaku ' + opsi.jam_berlaku) : ''].filter(Boolean).join(' • ');

                kolomKiri.appendChild(namaArmada);
                kolomKiri.appendChild(detailJadwal);

                const hargaEl = document.createElement('span');
                hargaEl.className = 'text-sm font-bold text-primary shrink-0 tabular-nums';
                hargaEl.textContent = opsi.estimasi_tarif_format || formatRupiahJs(opsi.estimasi_tarif || 0);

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
                const parameter = new URLSearchParams({ id_asal: idAsal, id_tujuan: idTujuan, jam: jam });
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

    // =========================================================================
    // KONTROL PUSAT RADIUS & SLIDER REAL-TIME
    // =========================================================================
    function perbaruiTampilanKontrolRadius() {
        if (sliderRadiusEl) {
            sliderRadiusEl.value = String(radiusAktifKm);
            sliderRadiusEl.disabled = modeSemuaWilayah;
        }
        if (nilaiRadiusEl) {
            nilaiRadiusEl.textContent = modeSemuaWilayah ? 'Semua' : (radiusAktifKm + ' km');
        }
        if (cekSemuaWilayahEl) {
            cekSemuaWilayahEl.checked = modeSemuaWilayah;
        }
        if (labelPusatAktifEl && titikPusatAktif) {
            labelPusatAktifEl.textContent = 'Pusat: ' + titikPusatAktif.label;
        }
    }

    function ubahTitikPusat(lat, lng, mode, label, tampilkanPinGeser) {
        const koorSah = validasiKoordinatJs(lat, lng);
        if (!koorSah) {
            return;
        }

        titikPusatAktif = {
            lat: koorSah.lat,
            lng: koorSah.lng,
            mode: mode,
            label: String(label || 'Lokasi Pilihan'),
        };

        modeGeserPusatAktif = Boolean(tampilkanPinGeser);
        if (tombolGeserPusatEl) {
            tombolGeserPusatEl.setAttribute('aria-pressed', modeGeserPusatAktif ? 'true' : 'false');
            tombolGeserPusatEl.classList.toggle('bg-primary', modeGeserPusatAktif);
            tombolGeserPusatEl.classList.toggle('text-on-primary', modeGeserPusatAktif);
            tombolGeserPusatEl.classList.toggle('bg-surface-container-lowest', !modeGeserPusatAktif);
            tombolGeserPusatEl.classList.toggle('text-on-surface', !modeGeserPusatAktif);
        }

        perbaruiPinPusatPencarian(modeGeserPusatAktif);
        perbaruiTampilanKontrolRadius();
        perbaruiLingkaranRadiusPeta();
        hitungUlangSemuaJarakDariPusat();
        centangSemuaMitraDalamRadius();
        perbaruiHitunganKategori();
        renderSemuaKartuTerpadu();
        renderLayerPinPeta();
        sesuaikanBatasPeta();

        if (idMitraRuteAktif && mitraBerdasarkanId[idMitraRuteAktif]) {
            tampilkanJalurKeMitra(idMitraRuteAktif, { sesuaikanKamera: false });
        }
    }

    function terapkanRadiusSlider(nilaiKm, sesuaikanKameraPeta, pertahankanStatusPeta) {
        const angka = Number(nilaiKm);
        radiusAktifKm = Number.isFinite(angka) ? Math.max(1, Math.min(50, Math.round(angka))) : 25;
        modeSemuaWilayah = false;

        if (!pertahankanStatusPeta) {
            sembunyikanStatusPeta();
        }

        perbaruiTampilanKontrolRadius();
        perbaruiLingkaranRadiusPeta();
        centangSemuaMitraDalamRadius();
        perbaruiHitunganKategori();
        renderSemuaKartuTerpadu();
        renderLayerPinPeta();

        if (idMitraRuteAktif && !idTercentang.has(idMitraRuteAktif)) {
            hapusJalurAktif();
        }

        if (sesuaikanKameraPeta) {
            sesuaikanBatasPeta();
        }
    }

    function terapkanModeSemuaWilayah(aktif, sesuaikanKameraPeta, pertahankanStatusPeta) {
        modeSemuaWilayah = Boolean(aktif);
        if (!pertahankanStatusPeta) {
            sembunyikanStatusPeta();
        }

        perbaruiTampilanKontrolRadius();
        perbaruiLingkaranRadiusPeta();
        centangSemuaMitraDalamRadius();
        perbaruiHitunganKategori();
        renderSemuaKartuTerpadu();
        renderLayerPinPeta();

        if (sesuaikanKameraPeta) {
            sesuaikanBatasPeta();
        }
    }

    function sesuaikanRadiusOtomatisJikaKosong() {
        if (modeSemuaWilayah || daftarSemuaMitra.length === 0) {
            return;
        }

        const masukAwal = ambilDaftarMitraDalamRadius();
        if (masukAwal.length > 0) {
            return;
        }

        let adaDalam50Km = false;
        for (let i = 0; i < daftarSemuaMitra.length; i += 1) {
            const j = daftarSemuaMitra[i].jarakKm;
            if (typeof j === 'number' && j <= 50) {
                adaDalam50Km = true;
                break;
            }
        }

        if (adaDalam50Km) {
            tampilkanStatusPeta('Belum ada mitra dalam radius 25 km; radius otomatis diperluas ke 50 km.', false);
            terapkanRadiusSlider(50, true, true);
        } else {
            tampilkanStatusPeta('Mitra terdekat berada di luar radius 50 km; menampilkan semua wilayah Sumatera Utara.', false);
            terapkanModeSemuaWilayah(true, true, true);
        }
    }

    // =========================================================================
    // PENGOLAHAN RESPON PARALEL DARI 4 PROXY API MITRA
    // =========================================================================
    function simpanDataMitraTunggal(kodeMitra, dataMitra, gagalMuat, pesanError) {
        const titikEl = wadahMitra.querySelector('[data-titik-mitra="' + kodeMitra + '"]');
        const apakahLive = Boolean(dataMitra && dataMitra.sumber_data === 'api_mitra');
        const daftarMentah = dataMitra && Array.isArray(dataMitra.daftar_item) ? dataMitra.daftar_item : [];
        const namaLayananDefault = (metaPerKodeMitra[kodeMitra] && metaPerKodeMitra[kodeMitra].nama_layanan) || kodeMitra;

        // Bersihkan entri lama untuk kodeMitra ini sebelum menyimpan hasil baru
        daftarSemuaMitra = daftarSemuaMitra.filter(function (entri) {
            if (entri.kodeMitra === kodeMitra) {
                delete mitraBerdasarkanId[entri.id];
                return false;
            }
            return true;
        });

        let jumlahValid = 0;
        let jumlahInvalid = 0;

        daftarMentah.forEach(function (itemMentah, indeks) {
            const item = Object.assign({}, itemMentah);
            const koor = validasiKoordinatJs(
                item.latitude !== undefined ? item.latitude : item.lat,
                item.longitude !== undefined ? item.longitude : item.lng
            );

            if (koor) {
                item.latitude = koor.lat;
                item.longitude = koor.lng;
                item.koordinat_valid = true;
                jumlahValid += 1;
            } else {
                item.latitude = null;
                item.longitude = null;
                item.koordinat_valid = false;
                jumlahInvalid += 1;
            }

            const idUnik = String(item.id || (kodeMitra + ':' + (indeks + 1)));
            const entri = {
                id: idUnik,
                kodeMitra: kodeMitra,
                namaLayanan: String(dataMitra.nama_layanan || namaLayananDefault),
                item: item,
                koordinat: koor,
                jarakKm: (koor && titikPusatAktif)
                    ? hitungJarakKmJs(titikPusatAktif.lat, titikPusatAktif.lng, koor.lat, koor.lng)
                    : null,
                nomorTelepon: ekstrakNomorTeleponJs(item),
                nomorWa: formatNomorWhatsApp(item),
            };

            daftarSemuaMitra.push(entri);
            mitraBerdasarkanId[idUnik] = entri;
        });

        statusApiPerMitra[kodeMitra] = {
            namaLayanan: String((dataMitra && dataMitra.nama_layanan) || namaLayananDefault),
            apakahLive: apakahLive,
            gagalMuat: Boolean(gagalMuat),
            jumlahTotal: daftarMentah.length,
            jumlahValid: jumlahValid,
            jumlahInvalid: jumlahInvalid,
            pesanError: pesanError || null,
        };

        if (titikEl) {
            titikEl.classList.remove('animate-pulse', 'bg-outline-variant');
            titikEl.setAttribute('data-live-api', apakahLive ? 'true' : 'false');
            titikEl.classList.remove('bg-secondary', 'bg-amber-500', 'bg-error');
            if (gagalMuat) {
                titikEl.classList.add('bg-error');
            } else if (apakahLive) {
                titikEl.classList.add('bg-secondary');
            } else {
                titikEl.classList.add('bg-amber-500');
            }
        }

        if (kodeMitra === 'transportasi' && apakahLive && !formTarifSudahDibangun && dataMitra && dataMitra.data_transportasi) {
            bangunFormCekTarifTransportasi(dataMitra.data_transportasi);
            formTarifSudahDibangun = true;
        }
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

        // Panggil seluruh API mitra paralel via Promise.allSettled() agar kegagalan 1 API tidak merusak API lain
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
                        throw new Error('Format respons tidak valid');
                    }
                    simpanDataMitraTunggal(kodeMitra, isiJson.data, false, null);
                    return { kodeMitra: kodeMitra, data: isiJson.data };
                })
                .catch(function (kesalahan) {
                    simpanDataMitraTunggal(
                        kodeMitra,
                        { nama_layanan: meta.nama_layanan, daftar_item: [] },
                        true,
                        kesalahan ? String(kesalahan.message || kesalahan) : 'Gagal memuat'
                    );
                    throw kesalahan;
                });
        });

        await Promise.allSettled(daftarJanji);

        hitungUlangSemuaJarakDariPusat();
        centangSemuaMitraDalamRadius();
        perbaruiHitunganKategori();

        const daftarGagal = Object.keys(statusApiPerMitra).filter(function (kode) {
            return statusApiPerMitra[kode].gagalMuat;
        });
        if (daftarGagal.length > 0) {
            const namaGagal = daftarGagal.map(function (kode) {
                return statusApiPerMitra[kode].namaLayanan;
            });
            tampilkanStatusPeta(
                'Peringatan: gagal terhubung ke ' + namaGagal.join(', ') + '. Layanan dari API mitra lain tetap ditampilkan.',
                true
            );
        }

        sesuaikanRadiusOtomatisJikaKosong();
        renderSemuaKartuTerpadu();
        renderLayerPinPeta();
        sesuaikanBatasPeta();
    }

    // =========================================================================
    // EVENT LISTENERS KONTROL INTERAKTIF
    // =========================================================================
    daftarCheckboxKategori.forEach(function (checkbox) {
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
            perbaruiTampilanCheckboxKategori();
            renderSemuaKartuTerpadu();
            renderLayerPinPeta();
        });
    });

    if (tombolPilihSemuaKategoriEl) {
        tombolPilihSemuaKategoriEl.addEventListener('click', function () {
            const semuaKode = Object.keys(metaPerKodeMitra);
            const semuaTercentang = kategoriTerpilih.size === semuaKode.length;
            kategoriTerpilih.clear();
            if (!semuaTercentang) {
                semuaKode.forEach(function (kode) {
                    kategoriTerpilih.add(kode);
                });
            }
            perbaruiTampilanCheckboxKategori();
            renderSemuaKartuTerpadu();
            renderLayerPinPeta();
        });
    }

    if (sliderRadiusEl) {
        sliderRadiusEl.addEventListener('input', function () {
            terapkanRadiusSlider(sliderRadiusEl.value, false, false);
            window.clearTimeout(timerFitRadius);
            timerFitRadius = window.setTimeout(function () {
                sesuaikanBatasPeta();
            }, 180);
        });
        sliderRadiusEl.addEventListener('change', function () {
            window.clearTimeout(timerFitRadius);
            terapkanRadiusSlider(sliderRadiusEl.value, true, false);
        });
    }

    if (cekSemuaWilayahEl) {
        cekSemuaWilayahEl.addEventListener('change', function () {
            terapkanModeSemuaWilayah(cekSemuaWilayahEl.checked, true, false);
        });
    }

    if (tombolFokusDestinasiEl) {
        tombolFokusDestinasiEl.addEventListener('click', function () {
            if (!koordinatDestinasi) {
                tampilkanStatusPeta('Koordinat destinasi utama belum tersedia.', true);
                return;
            }
            sembunyikanStatusPeta();
            ubahTitikPusat(
                koordinatDestinasi.lat,
                koordinatDestinasi.lng,
                'destinasi',
                String(infoDestinasi.nama || kotaAktif),
                false
            );
            if (pinDestinasiUtama) {
                pinDestinasiUtama.openPopup();
            }
        });
    }

    if (tombolGeserPusatEl) {
        tombolGeserPusatEl.addEventListener('click', function () {
            modeGeserPusatAktif = !modeGeserPusatAktif;
            tombolGeserPusatEl.setAttribute('aria-pressed', modeGeserPusatAktif ? 'true' : 'false');
            tombolGeserPusatEl.classList.toggle('bg-primary', modeGeserPusatAktif);
            tombolGeserPusatEl.classList.toggle('text-on-primary', modeGeserPusatAktif);
            tombolGeserPusatEl.classList.toggle('bg-surface-container-lowest', !modeGeserPusatAktif);
            tombolGeserPusatEl.classList.toggle('text-on-surface', !modeGeserPusatAktif);
            perbaruiPinPusatPencarian(modeGeserPusatAktif);

            if (modeGeserPusatAktif) {
                tampilkanStatusPeta('Geser pin pusat biru pada peta untuk memindahkan titik pusat radius pencarian.', false);
                if (petaHybrid && titikPusatAktif) {
                    petaHybrid.panTo([titikPusatAktif.lat, titikPusatAktif.lng]);
                }
            } else {
                sembunyikanStatusPeta();
            }
        });
    }

    if (tombolLokasiSayaEl) {
        tombolLokasiSayaEl.addEventListener('click', function () {
            if (!('geolocation' in navigator)) {
                tampilkanStatusPeta('Peramban Anda tidak mendukung fitur geolokasi.', true);
                return;
            }

            tombolLokasiSayaEl.disabled = true;
            tampilkanStatusPeta('Mengambil lokasi Anda saat ini...', false);

            navigator.geolocation.getCurrentPosition(
                function (posisi) {
                    tombolLokasiSayaEl.disabled = false;
                    sembunyikanStatusPeta();
                    ubahTitikPusat(
                        posisi.coords.latitude,
                        posisi.coords.longitude,
                        'lokasi_saya',
                        'Lokasi Saya Saat Ini',
                        true
                    );
                },
                function (errorGeo) {
                    tombolLokasiSayaEl.disabled = false;
                    let pesan = 'Gagal mengambil lokasi Anda saat ini.';
                    if (errorGeo && errorGeo.code === 1) {
                        pesan = 'Akses lokasi ditolak oleh peramban. Izinkan akses lokasi atau gunakan pencarian alamat / pin geser.';
                    } else if (errorGeo && errorGeo.code === 3) {
                        pesan = 'Waktu pencarian lokasi habis. Silakan coba lagi atau geser pin pusat di peta.';
                    }
                    tampilkanStatusPeta(pesan, true);
                },
                { enableHighAccuracy: true, timeout: 8000, maximumAge: 60000 }
            );
        });
    }

    function tutupDropdownAlamat() {
        if (hasilCariAlamatEl) {
            hasilCariAlamatEl.replaceChildren();
            hasilCariAlamatEl.classList.add('hidden');
        }
    }

    if (formCariAlamatEl && inputCariAlamatEl && hasilCariAlamatEl) {
        formCariAlamatEl.addEventListener('submit', async function (event) {
            event.preventDefault();
            const kataKunci = inputCariAlamatEl.value.trim();
            if (kataKunci.length < 2) {
                tampilkanStatusPeta('Masukkan minimal 2 huruf nama jalan atau lokasi di Sumatera Utara.', true);
                return;
            }
            if (!urlProxyCariAlamat) {
                return;
            }

            hasilCariAlamatEl.replaceChildren();
            hasilCariAlamatEl.classList.remove('hidden');
            const statusCari = document.createElement('p');
            statusCari.className = 'px-3 py-2.5 text-xs text-on-surface-variant';
            statusCari.textContent = 'Mencari alamat "' + kataKunci + '"...';
            hasilCariAlamatEl.appendChild(statusCari);

            try {
                const respon = await fetch(urlProxyCariAlamat + '?q=' + encodeURIComponent(kataKunci), {
                    headers: { Accept: 'application/json' },
                });
                const isiJson = await respon.json();
                hasilCariAlamatEl.replaceChildren();

                if (!respon.ok || isiJson.status !== 'berhasil') {
                    const pGagal = document.createElement('p');
                    pGagal.className = 'px-3 py-2.5 text-xs text-error';
                    pGagal.textContent = (isiJson && isiJson.pesan) ? String(isiJson.pesan) : 'Pencarian alamat gagal.';
                    hasilCariAlamatEl.appendChild(pGagal);
                    return;
                }

                const daftarHasil = Array.isArray(isiJson.data) ? isiJson.data : [];
                if (daftarHasil.length === 0) {
                    const pKosong = document.createElement('p');
                    pKosong.className = 'px-3 py-2.5 text-xs text-on-surface-variant';
                    pKosong.textContent = 'Alamat tidak ditemukan. Coba kata kunci kecamatan atau kota di Sumut.';
                    hasilCariAlamatEl.appendChild(pKosong);
                    return;
                }

                daftarHasil.forEach(function (lokasi) {
                    const btnItem = document.createElement('button');
                    btnItem.type = 'button';
                    btnItem.setAttribute('role', 'option');
                    btnItem.className = 'w-full text-left px-3 py-2.5 text-xs text-on-surface hover:bg-surface-container border-b last:border-b-0 border-surface-variant/40 flex items-start gap-2 transition-colors';

                    const ikonLokasi = document.createElement('span');
                    ikonLokasi.className = 'material-symbols-outlined text-sm text-primary shrink-0 mt-0.5';
                    ikonLokasi.setAttribute('aria-hidden', 'true');
                    ikonLokasi.textContent = 'place';

                    const teksLokasi = document.createElement('span');
                    teksLokasi.className = 'line-clamp-2';
                    teksLokasi.textContent = String(lokasi.nama || '');

                    btnItem.appendChild(ikonLokasi);
                    btnItem.appendChild(teksLokasi);
                    btnItem.addEventListener('click', function () {
                        tutupDropdownAlamat();
                        sembunyikanStatusPeta();
                        const labelPendek = String(lokasi.nama || kataKunci).split(',')[0].trim() || kataKunci;
                        inputCariAlamatEl.value = labelPendek;
                        ubahTitikPusat(lokasi.lat, lokasi.lng, 'alamat', labelPendek, true);
                    });
                    hasilCariAlamatEl.appendChild(btnItem);
                });
            } catch (kesalahan) {
                hasilCariAlamatEl.replaceChildren();
                const pErr = document.createElement('p');
                pErr.className = 'px-3 py-2.5 text-xs text-error';
                pErr.textContent = 'Koneksi pencarian alamat terputus. Coba ulangi beberapa saat lagi.';
                hasilCariAlamatEl.appendChild(pErr);
            }
        });

        document.addEventListener('click', function (event) {
            if (!formCariAlamatEl.contains(event.target)) {
                tutupDropdownAlamat();
            }
        });
    }

    if (inputCariPanelEl) {
        inputCariPanelEl.addEventListener('input', function () {
            kataKunciCari = inputCariPanelEl.value || '';
            renderSemuaKartuTerpadu();
            renderLayerPinPeta();
        });
    }

    if (filterRatingEl) {
        filterRatingEl.addEventListener('change', function () {
            ratingMinimal = Number(filterRatingEl.value || 0);
            renderSemuaKartuTerpadu();
            renderLayerPinPeta();
        });
    }

    if (filterBukaSekarangEl) {
        filterBukaSekarangEl.addEventListener('change', function () {
            hanyaBukaSekarang = Boolean(filterBukaSekarangEl.checked);
            renderSemuaKartuTerpadu();
            renderLayerPinPeta();
        });
    }

    if (cekPilihSemuaItemEl) {
        cekPilihSemuaItemEl.addEventListener('change', function () {
            const daftarTerfilter = ambilDaftarMitraTerfilter();
            if (cekPilihSemuaItemEl.checked) {
                daftarTerfilter.forEach(function (entri) {
                    if (entri.koordinat) {
                        idTercentang.add(entri.id);
                    }
                });
            } else {
                daftarTerfilter.forEach(function (entri) {
                    idTercentang.delete(entri.id);
                });
                if (idMitraRuteAktif && !idTercentang.has(idMitraRuteAktif)) {
                    hapusJalurAktif();
                }
            }
            renderLayerPinPeta();
            sinkronkanCheckboxDaftar();
        });
    }

    if (tombolHapusSemuaPilihanEl) {
        tombolHapusSemuaPilihanEl.addEventListener('click', function () {
            idTercentang.clear();
            hapusJalurAktif();
            renderLayerPinPeta();
            sinkronkanCheckboxDaftar();
        });
    }

    perbaruiTampilanKontrolRadius();
    perbaruiTampilanCheckboxKategori();
    inisialisasiPetaLeaflet();
    muatSemuaMitraSecaraParalel();
})();
