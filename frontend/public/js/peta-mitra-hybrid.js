/**
 * Peta Interaktif Hybrid (Leaflet.js) & Fetch Paralel 4 API Mitra (Promise.allSettled)
 *
 * Fitur utama:
 * 1. Mengambil data 4 kelompok mitra (Transportasi, Kuliner, Penginapan, Tur Guide) secara paralel
 *    melalui proxy CI4 memakai Promise.allSettled() sehingga kegagalan 1 mitra tidak mengganggu 3 lainnya.
 * 2. Memvalidasi seluruh koordinat masuk (numerik, rentang -90..90 / -180..180, bukan 0,0) sebelum
 *    dirender ke peta Leaflet agar peta tidak pernah error.
 * 3. Mode Hybrid: daftar kartu mitra di bawah peta terurut dari jarak terdekat (km) dan tersinkronisasi
 *    dua arah (klik kartu -> fokus & buka popup pin di peta; klik pin -> pindah tab & sorot kartu).
 *
 * Anggota 2 (Brian) — Integrasi Multi-API & Hybrid UI
 */
(function () {
    'use strict';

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
    const kotaAktif = String(konfigurasi.kota || 'Sumatera Utara');
    const batasPerMitra = Number(konfigurasi.batas || 3);
    const infoDestinasi = konfigurasi.destinasi || {};
    const daftarMitraMeta = Array.isArray(konfigurasi.daftar_mitra) ? konfigurasi.daftar_mitra : [];

    if (!urlProxyMitra || daftarMitraMeta.length === 0) {
        return;
    }

    const zoomMinimumMitra = 13;
    const warnaPerMitra = {
        destinasi: '#2d5a36',
        transportasi: '#70479a',
        kuliner: '#bf4a14',
        penginapan: '#26678e',
        tur_guide: '#f0c341',
    };

    const ikonPerMitra = {
        destinasi: 'location_on',
        transportasi: 'directions_bus',
        kuliner: 'restaurant',
        penginapan: 'hotel',
        tur_guide: 'hiking',
    };

    const daftarTombolTab = wadahMitra.querySelectorAll('[data-tab-mitra]');
    const daftarPanelTab = wadahMitra.querySelectorAll('[data-panel-mitra]');
    const statusPetaEl = document.getElementById('status-peta-hybrid');
    const kanvasPetaEl = document.getElementById('map');
    const petunjukZoom = document.getElementById('petunjuk-zoom-mitra');
    const pilihRadiusEl = document.getElementById('pilih-radius-mitra');
    const tombolFokusDestinasi = document.getElementById('tombol-fokus-destinasi');

    const kelasTabAktif = ['bg-primary', 'text-on-primary', 'shadow-sm'];
    const kelasTabNonAktif = ['bg-surface-container', 'text-on-surface-variant', 'hover:bg-surface-container-high', 'hover:text-on-surface'];

    const hasilPerMitra = {};
    const dataMentahPerMitra = {};
    const layerPerMitra = {};
    const pinBerdasarkanKunci = {};
    const kartuBerdasarkanKunci = {};
    let kodeTabAktif = daftarMitraMeta[0].kode_mitra || 'transportasi';
    let petaHybrid = null;
    let pinDestinasiUtama = null;
    let lingkaranRadius = null;
    let radiusAktifKm = 25;
    let formTarifSudahDibangun = false;

    /**
     * Memvalidasi koordinat GPS agar nilai kosong, NaN, atau di luar rentang bumi tidak merusak peta.
     */
    function validasiKoordinatJs(latMentah, lngMentah) {
        if (latMentah === null || latMentah === undefined || latMentah === '' ||
            lngMentah === null || lngMentah === undefined || lngMentah === '') {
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
        if (lat === 0 && lng === 0) {
            return null;
        }

        return { lat: lat, lng: lng };
    }

    /**
     * Leaflet mengembalikan jarak garis lurus dalam meter. Simpan presisi untuk filter radius.
     */
    function hitungJarakMitra(koordinatMitra, jarakCadangan) {
        if (petaHybrid && koordinatDestinasi) {
            return petaHybrid.distance(koordinatDestinasi, koordinatMitra) / 1000;
        }

        // Kartu tetap dapat memakai jarak dari API ketika peta tidak tersedia.
        if (typeof jarakCadangan !== 'number' && (typeof jarakCadangan !== 'string' || jarakCadangan.trim() === '')) {
            return null;
        }
        const angka = Number(jarakCadangan);
        return Number.isFinite(angka) && angka >= 0 ? angka : null;
    }

    function formatRupiahJs(angka) {
        const nilai = Number(angka || 0);
        if (!Number.isFinite(nilai) || nilai <= 0) {
            return 'Gratis';
        }
        return 'Rp ' + Math.round(nilai).toLocaleString('id-ID');
    }

    function formatJarakKmJs(jarakKm) {
        if (typeof jarakKm !== 'number' || !Number.isFinite(jarakKm) || jarakKm < 0) {
            return '';
        }
        return jarakKm.toLocaleString('id-ID', {
            minimumFractionDigits: 1,
            maximumFractionDigits: 1,
        }) + ' km';
    }

    function buatIkonPinLeaflet(kodeJenis, ukuranBesar) {
        if (typeof window.L === 'undefined') {
            return null;
        }
        const warna = warnaPerMitra[kodeJenis] || '#00545b';
        const namaIkon = ikonPerMitra[kodeJenis] || 'place';
        const dimensi = ukuranBesar ? 38 : 32;
        const ukuranIkon = ukuranBesar ? '19px' : '16px';

        const elemenPin = document.createElement('div');
        elemenPin.style.width = dimensi + 'px';
        elemenPin.style.height = dimensi + 'px';
        elemenPin.style.borderRadius = '9999px';
        elemenPin.style.backgroundColor = warna;
        elemenPin.style.border = '2.5px solid #ffffff';
        elemenPin.style.boxSizing = 'border-box';
        elemenPin.style.boxShadow = '0 1px 3px rgba(28,25,23,0.28), 0 3px 8px rgba(28,25,23,0.18)';
        elemenPin.style.display = 'flex';
        elemenPin.style.alignItems = 'center';
        elemenPin.style.justifyContent = 'center';
        elemenPin.style.color = kodeJenis === 'tur_guide' ? '#382c10' : '#ffffff';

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

    function buatKontenPopupDestinasi(nama, kota, koordinat) {
        const wadah = document.createElement('div');
        wadah.style.minWidth = '180px';

        const lencana = document.createElement('p');
        lencana.style.margin = '0 0 3px 0';
        lencana.style.fontSize = '10px';
        lencana.style.fontWeight = '700';
        lencana.style.textTransform = 'uppercase';
        lencana.style.color = warnaPerMitra.destinasi;
        lencana.textContent = 'Destinasi Utama';

        const judul = document.createElement('p');
        judul.style.margin = '0 0 4px 0';
        judul.style.fontSize = '13px';
        judul.style.fontWeight = '700';
        judul.style.color = '#1e1b19';
        judul.textContent = nama || 'Destinasi Wisata';

        const lokasi = document.createElement('p');
        lokasi.style.margin = '0';
        lokasi.style.fontSize = '11px';
        lokasi.style.color = '#3f494a';
        lokasi.textContent = (kota || 'Sumatera Utara') + ' (' + koordinat.lat.toFixed(4) + ', ' + koordinat.lng.toFixed(4) + ')';

        wadah.appendChild(lencana);
        wadah.appendChild(judul);
        wadah.appendChild(lokasi);
        return wadah;
    }

    function buatKontenPopupMitra(kodeMitra, item) {
        const wadah = document.createElement('div');
        wadah.style.minWidth = '200px';
        wadah.style.maxWidth = '240px';

        const label = document.createElement('p');
        label.style.margin = '0 0 3px 0';
        label.style.fontSize = '10px';
        label.style.fontWeight = '700';
        label.style.textTransform = 'uppercase';
        label.style.color = kodeMitra === 'tur_guide' ? '#765800' : warnaPerMitra[kodeMitra];
        const teksJarak = formatJarakKmJs(item.jarak_km);
        label.textContent = (item.sub_label || kodeMitra) + (teksJarak ? ' • ' + teksJarak : '');

        const judul = document.createElement('p');
        judul.style.margin = '0 0 4px 0';
        judul.style.fontSize = '13px';
        judul.style.fontWeight = '700';
        judul.style.color = '#1e1b19';
        judul.textContent = item.nama || 'Layanan Mitra';

        const alamat = document.createElement('p');
        alamat.style.margin = '0 0 6px 0';
        alamat.style.fontSize = '11px';
        alamat.style.color = '#3f494a';
        alamat.textContent = item.alamat || item.kota || '';

        const harga = document.createElement('p');
        harga.style.margin = '0';
        harga.style.fontSize = '12px';
        harga.style.fontWeight = '600';
        harga.style.color = '#00545b';
        if (item.teks_harga_khusus) {
            harga.textContent = String(item.teks_harga_khusus);
        } else {
            const nominal = Number(item.harga || 0);
            harga.textContent = nominal > 0
                ? formatRupiahJs(nominal) + ' ' + String(item.satuan_harga || '')
                : formatRupiahJs(0);
        }

        wadah.appendChild(label);
        wadah.appendChild(judul);
        wadah.appendChild(alamat);
        wadah.appendChild(harga);
        return wadah;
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

    /**
     * Menambahkan legenda warna kategori secara vertikal di sudut kiri bawah dalam kanvas peta.
     */
    function tambahkanLegendaDalamPeta() {
        if (!petaHybrid || typeof window.L === 'undefined') {
            return;
        }

        const kontrolLegenda = window.L.control({ position: 'bottomleft' });
        kontrolLegenda.onAdd = function () {
            const kotak = window.L.DomUtil.create('div', 'jejaksumut-legenda-peta');
            kotak.style.background = 'rgba(255, 248, 245, 0.94)';
            kotak.style.backdropFilter = 'blur(6px)';
            kotak.style.border = '1px solid rgba(191, 200, 202, 0.85)';
            kotak.style.borderRadius = '12px';
            kotak.style.padding = '8px 10px';
            kotak.style.boxShadow = '0 4px 12px rgba(28, 25, 23, 0.12)';
            kotak.style.display = 'flex';
            kotak.style.flexDirection = 'column';
            kotak.style.gap = '5px';
            kotak.style.minWidth = '118px';
            kotak.style.zIndex = '450';
            kotak.style.marginBottom = '10px';
            kotak.style.marginLeft = '10px';
            kotak.setAttribute('aria-label', 'Legenda warna pin peta');

            const daftarBarisLegenda = [
                { label: 'Destinasi', warna: warnaPerMitra.destinasi, tebal: true },
                { label: 'Transportasi', warna: warnaPerMitra.transportasi, tebal: false },
                { label: 'Kuliner', warna: warnaPerMitra.kuliner, tebal: false },
                { label: 'Penginapan', warna: warnaPerMitra.penginapan, tebal: false },
                { label: 'Tur Guide', warna: warnaPerMitra.tur_guide, tebal: false },
            ];

            daftarBarisLegenda.forEach(function (entri) {
                const baris = document.createElement('div');
                baris.style.display = 'flex';
                baris.style.alignItems = 'center';
                baris.style.gap = '7px';
                baris.style.fontSize = '11px';
                baris.style.lineHeight = '1.25';
                baris.style.color = '#1e1b19';
                baris.style.fontWeight = entri.tebal ? '700' : '500';

                const titik = document.createElement('span');
                titik.style.width = '10px';
                titik.style.height = '10px';
                titik.style.borderRadius = '9999px';
                titik.style.backgroundColor = entri.warna;
                titik.style.border = '1.5px solid #ffffff';
                titik.style.boxShadow = '0 0 0 1px rgba(0, 0, 0, 0.12)';
                titik.style.flexShrink = '0';
                titik.setAttribute('aria-hidden', 'true');

                const teks = document.createElement('span');
                teks.textContent = entri.label;

                baris.appendChild(titik);
                baris.appendChild(teks);
                kotak.appendChild(baris);
            });

            window.L.DomEvent.disableClickPropagation(kotak);
            window.L.DomEvent.disableScrollPropagation(kotak);
            return kotak;
        };

        kontrolLegenda.addTo(petaHybrid);
    }

    /**
     * Menggambar atau memperbarui lingkaran batas radius (km) di sekitar destinasi utama.
     */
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
            opacity: 0.6,
            dashArray: '6, 6',
            fillColor: '#00545b',
            fillOpacity: 0.06,
            interactive: false,
        }).addTo(petaHybrid);
    }

    /**
     * Memeriksa apakah target event berada di dalam elemen kontrol, legenda, atau popup peta.
     */
    function apakahDiDalamKontrolPeta(target) {
        if (!target || typeof target.closest !== 'function') {
            return false;
        }
        return Boolean(target.closest('.jejaksumut-legenda-peta, .leaflet-control, .leaflet-popup'));
    }

    /**
     * Memasang interaksi zoom lengkap ala Google Maps:
     * cubit 2 jari touchpad (ctrl+wheel), klik kanan 2x untuk zoom out, dan sinkronisasi ukuran kanvas.
     */
    function pasangInteraksiZoomGoogleMaps() {
        if (!kanvasPetaEl || !petaHybrid) {
            return;
        }

        // Tangkap pinch-to-zoom touchpad laptop (browser mengirim event wheel dengan ctrlKey = true)
        kanvasPetaEl.addEventListener('wheel', function (event) {
            if (!event.ctrlKey || !petaHybrid) {
                return;
            }
            if (apakahDiDalamKontrolPeta(event.target)) {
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

        // Klik kanan 2x cepat di area peta untuk memperkecil (zoom out) seperti Google Maps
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

        // Perbarui geometri peta setelah animasi masuk section selesai atau ukuran layar berubah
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

    function sesuaikanPinDenganZoom() {
        const tampil = petaHybrid.getZoom() >= zoomMinimumMitra;
        for (const lapisan of Object.values(layerPerMitra)) {
            if (tampil && !petaHybrid.hasLayer(lapisan)) {
                petaHybrid.addLayer(lapisan);
            } else if (!tampil && petaHybrid.hasLayer(lapisan)) {
                petaHybrid.removeLayer(lapisan);
            }
        }
        if (petunjukZoom) {
            petunjukZoom.hidden = tampil;
        }
    }

    function inisialisasiPetaLeaflet() {
        if (!kanvasPetaEl || typeof window.L === 'undefined') {
            tampilkanStatusPeta('Peta interaktif tidak dapat dimuat pada peramban saat ini.');
            return;
        }

        const pusatAwal = koordinatDestinasi ? [koordinatDestinasi.lat, koordinatDestinasi.lng] : [2.95, 98.95];
        const zoomAwal = koordinatDestinasi ? zoomMinimumMitra : 8;

        // Aktifkan interaksi zoom bebas (scroll, double-click, cubit/pinch, kotak drag, keyboard) seperti Google Maps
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
                title: infoDestinasi.nama || 'Destinasi wisata',
                zIndexOffset: 500,
            }).addTo(petaHybrid);

            pinDestinasiUtama.bindPopup(
                buatKontenPopupDestinasi(infoDestinasi.nama, infoDestinasi.kota, koordinatDestinasi)
            );
        } else {
            tampilkanStatusPeta('Koordinat GPS destinasi utama belum tersedia; menampilkan peta wilayah Sumatera Utara.');
        }

        daftarMitraMeta.forEach(function (meta) {
            const kode = String(meta.kode_mitra || '');
            if (kode) {
                layerPerMitra[kode] = window.L.layerGroup();
            }
        });

        petaHybrid.on('zoomend', sesuaikanPinDenganZoom);
        sesuaikanPinDenganZoom();
        tambahkanLegendaDalamPeta();
        perbaruiLingkaranRadiusPeta();
        pasangInteraksiZoomGoogleMaps();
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
            if (!entriPin || !entriPin.marker) {
                return;
            }
            if (entriPin.kodeMitra !== kodeTabAktif) {
                return;
            }
            const pos = entriPin.marker.getLatLng();
            daftarTitik.push([pos.lat, pos.lng]);
        });

        if (daftarTitik.length === 1) {
            if (lingkaranRadius) {
                petaHybrid.fitBounds(lingkaranRadius.getBounds(), { padding: [24, 24], maxZoom: 14, animate: false });
                return;
            }
            petaHybrid.setView(daftarTitik[0], zoomMinimumMitra, { animate: false });
            return;
        }

        if (daftarTitik.length > 1) {
            const batas = window.L.latLngBounds(daftarTitik);
            petaHybrid.fitBounds(batas, { padding: [36, 36], maxZoom: 15, animate: false });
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

        const koordinatPin = entriPin.marker.getLatLng();
        // Selesaikan perpindahan agar zoomend menampilkan pin sebelum popup dibuka.
        petaHybrid.setView(koordinatPin, 15, { animate: false });
        entriPin.marker.openPopup();
    }

    function aktifkanTabMitra(kodeDipilih, sesuaikanPeta) {
        kodeTabAktif = kodeDipilih;

        daftarTombolTab.forEach(function (tombol) {
            const kodeTombol = tombol.getAttribute('data-tab-mitra');
            const terpilih = (kodeTombol === kodeDipilih);

            tombol.setAttribute('aria-selected', terpilih ? 'true' : 'false');
            if (terpilih) {
                tombol.classList.remove(...kelasTabNonAktif);
                tombol.classList.add(...kelasTabAktif);
            } else {
                tombol.classList.remove(...kelasTabAktif);
                tombol.classList.add(...kelasTabNonAktif);
            }

            const titikStatus = tombol.querySelector('[data-titik-mitra]');
            if (titikStatus && titikStatus.getAttribute('data-live-api') === 'true') {
                titikStatus.classList.toggle('bg-emerald-300', terpilih);
                titikStatus.classList.toggle('bg-secondary', !terpilih);
            }
        });

        daftarPanelTab.forEach(function (panel) {
            const kodePanel = panel.getAttribute('data-panel-mitra');
            panel.classList.toggle('hidden', kodePanel !== kodeDipilih);
        });

        if (sesuaikanPeta) {
            sesuaikanBatasPeta();
        }
    }

    function buatKartuMitra(kodeMitra, indeks, item, namaLayanan) {
        const kunciPin = kodeMitra + '_' + indeks;
        const koordinatItem = validasiKoordinatJs(item.latitude, item.longitude);
        const apakahSorotanUtama = (indeks === 0);

        const artikel = document.createElement('article');
        if (apakahSorotanUtama) {
            artikel.className = 'sm:col-span-2 bg-surface-container-lowest rounded-2xl overflow-hidden border border-surface-variant/50 shadow-sm hover:shadow-md transition-all group grid grid-cols-1 sm:grid-cols-12';
        } else {
            artikel.className = 'bg-surface-container-lowest rounded-2xl overflow-hidden border border-surface-variant/50 shadow-sm hover:shadow-md transition-all group flex flex-col justify-between h-full';
        }

        if (koordinatItem) {
            artikel.classList.add('cursor-pointer');
            artikel.setAttribute('data-kunci-pin', kunciPin);
            artikel.setAttribute('title', 'Klik untuk melihat lokasi pada peta interaktif');
        }

        // 1. Bagian Gambar & Lencana Sub-label / Jarak
        const wadahFoto = document.createElement('div');
        wadahFoto.className = apakahSorotanUtama
            ? 'sm:col-span-5 relative aspect-[16/10] sm:aspect-auto sm:min-h-[220px] bg-surface-container overflow-hidden'
            : 'relative aspect-[16/10] w-full overflow-hidden bg-surface-container';

        const img = document.createElement('img');
        img.src = String(item.foto || '');
        img.alt = String(item.nama || 'Layanan Mitra Sumatera Utara');
        img.loading = 'lazy';
        img.className = 'w-full h-full object-cover group-hover:scale-105 transition-transform duration-500 ease-out';
        wadahFoto.appendChild(img);

        const lencanaSub = document.createElement('span');
        lencanaSub.className = 'absolute top-3 left-3 font-label-caps text-label-caps px-3 py-1 rounded-full bg-surface-container-lowest/95 backdrop-blur-sm text-primary font-bold shadow-sm';
        lencanaSub.textContent = String(item.sub_label || namaLayanan || kodeMitra);
        wadahFoto.appendChild(lencanaSub);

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

        // Baris Kota + Rating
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
            tombolPeta.className = 'inline-flex items-center gap-1 px-2.5 py-2 rounded-lg border border-outline-variant/80 text-on-surface hover:border-primary hover:text-primary text-xs font-medium transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary';
            tombolPeta.setAttribute('aria-label', 'Tunjukkan ' + String(item.nama || 'lokasi') + ' di peta');

            const ikonPeta = document.createElement('span');
            ikonPeta.className = 'material-symbols-outlined text-sm';
            ikonPeta.setAttribute('aria-hidden', 'true');
            ikonPeta.textContent = 'my_location';
            tombolPeta.appendChild(ikonPeta);

            if (apakahSorotanUtama) {
                const teksBtn = document.createElement('span');
                teksBtn.textContent = 'Lihat di Peta';
                tombolPeta.appendChild(teksBtn);
            }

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
        wadahForm.classList.remove('hidden');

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
     * Menerapkan perubahan filter radius (km) pada lingkaran peta, pin marker, dan daftar kartu mitra.
     */
    function terapkanPerubahanRadius(nilaiMentah) {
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

        perbaruiLingkaranRadiusPeta();

        Object.keys(dataMentahPerMitra).forEach(function (kodeMitra) {
            const arsip = dataMentahPerMitra[kodeMitra];
            if (arsip) {
                renderPanelMitra(kodeMitra, arsip.dataMitra, arsip.gagalMuat);
            }
        });

        sesuaikanBatasPeta();
    }

    function renderPanelMitra(kodeMitra, dataMitra, gagalMuat) {
        const wadahDaftar = wadahMitra.querySelector('[data-daftar-kartu-mitra="' + kodeMitra + '"]');
        const deskripsiEl = wadahMitra.querySelector('[data-deskripsi-mitra="' + kodeMitra + '"]');
        const jumlahEl = wadahMitra.querySelector('[data-jumlah-mitra="' + kodeMitra + '"]');
        const titikEl = wadahMitra.querySelector('[data-titik-mitra="' + kodeMitra + '"]');

        const daftarMentah = dataMitra && Array.isArray(dataMitra.daftar_item) ? dataMitra.daftar_item : [];
        const apakahLive = dataMitra && dataMitra.sumber_data === 'api_mitra';

        // Hitung & urutkan jarak terdekat sebagai pengaman ganda di sisi client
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

                    salinan.jarak_km = hitungJarakMitra(koor, salinan.jarak_km);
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

        // Terapkan filter radius jarak (km) dari titik destinasi utama
        let daftarTampil = daftarTerurut;
        let jumlahDiLuarRadius = 0;

        if (koordinatDestinasi && typeof radiusAktifKm === 'number' && radiusAktifKm > 0) {
            daftarTampil = daftarTerurut.filter(function (item) {
                return typeof item.jarak_km === 'number' && item.jarak_km <= radiusAktifKm;
            });
            jumlahDiLuarRadius = daftarTerurut.length - daftarTampil.length;
        }

        hasilPerMitra[kodeMitra] = {
            jumlahItem: daftarTampil.length,
            jumlahTotal: daftarTerurut.length,
            jumlahDiLuarRadius: jumlahDiLuarRadius,
            apakahLive: apakahLive,
            gagalMuat: gagalMuat,
        };

        if (jumlahEl) {
            jumlahEl.textContent = '(' + daftarTampil.length + ')';
        }

        if (titikEl) {
            titikEl.classList.remove('animate-pulse', 'bg-outline-variant');
            titikEl.setAttribute('data-live-api', apakahLive ? 'true' : 'false');
            if (apakahLive) {
                titikEl.classList.add(kodeMitra === kodeTabAktif ? 'bg-emerald-300' : 'bg-secondary');
            } else {
                titikEl.classList.add('bg-amber-500');
            }
        }

        if (deskripsiEl && dataMitra && dataMitra.deskripsi_singkat) {
            deskripsiEl.textContent = String(dataMitra.deskripsi_singkat);
        } else if (deskripsiEl && gagalMuat) {
            deskripsiEl.textContent = 'Layanan tidak dapat dihubungi saat ini; layanan mitra lainnya tetap dapat diakses.';
        }

        if (kodeMitra === 'transportasi' && apakahLive && !formTarifSudahDibangun && dataMitra && dataMitra.data_transportasi) {
            bangunFormCekTarifTransportasi(dataMitra.data_transportasi);
            formTarifSudahDibangun = true;
        }

        // Bersihkan pin & referensi kartu kategori ini sebelum render ulang sesuai radius
        Object.keys(pinBerdasarkanKunci).forEach(function (kunci) {
            if (kunci.indexOf(kodeMitra + '_') === 0) {
                delete pinBerdasarkanKunci[kunci];
            }
        });
        Object.keys(kartuBerdasarkanKunci).forEach(function (kunci) {
            if (kunci.indexOf(kodeMitra + '_') === 0) {
                delete kartuBerdasarkanKunci[kunci];
            }
        });

        const layerGrup = layerPerMitra[kodeMitra];
        if (layerGrup) {
            layerGrup.clearLayers();
        }

        if (!wadahDaftar) {
            return;
        }
        wadahDaftar.replaceChildren();

        const namaLayanan = dataMitra && dataMitra.nama_layanan ? dataMitra.nama_layanan : kodeMitra;

        if (daftarTampil.length === 0) {
            const kotakKosong = document.createElement('div');
            kotakKosong.className = 'sm:col-span-2 rounded-2xl bg-surface-container-low border border-surface-variant/50 p-6 text-center';

            const ikonKosong = document.createElement('span');
            ikonKosong.className = 'material-symbols-outlined text-3xl text-outline';
            ikonKosong.setAttribute('aria-hidden', 'true');
            ikonKosong.textContent = jumlahDiLuarRadius > 0 ? 'location_searching' : 'cloud_off';

            const teksKosong = document.createElement('p');
            teksKosong.className = 'font-body-md text-body-md text-on-surface-variant mt-2';

            if (jumlahDiLuarRadius > 0 && typeof radiusAktifKm === 'number') {
                teksKosong.textContent = 'Belum ada layanan ' + namaLayanan + ' dalam radius ' + radiusAktifKm + ' km dari lokasi ini (' + jumlahDiLuarRadius + ' layanan tersedia di luar radius).';

                const tombolSemuaWilayah = document.createElement('button');
                tombolSemuaWilayah.type = 'button';
                tombolSemuaWilayah.className = 'mt-4 inline-flex items-center gap-1.5 px-4 py-2 rounded-lg border border-primary text-primary hover:bg-primary hover:text-on-primary text-xs font-semibold transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary';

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
                teksKosong.textContent = 'Belum ada data layanan ' + namaLayanan + ' untuk wilayah ' + kotaAktif + '.';
                kotakKosong.appendChild(ikonKosong);
                kotakKosong.appendChild(teksKosong);
            }

            wadahDaftar.appendChild(kotakKosong);
            return;
        }

        daftarTampil.forEach(function (item, indeks) {
            const kartuEl = buatKartuMitra(kodeMitra, indeks, item, namaLayanan);
            wadahDaftar.appendChild(kartuEl);

            const koorPin = validasiKoordinatJs(item.latitude, item.longitude);
            if (koorPin && layerGrup && typeof window.L !== 'undefined') {
                const kunciPin = kodeMitra + '_' + indeks;
                const marker = window.L.marker([koorPin.lat, koorPin.lng], {
                    icon: buatIkonPinLeaflet(kodeMitra, false),
                    title: item.nama || namaLayanan,
                }).addTo(layerGrup);

                marker.bindPopup(buatKontenPopupMitra(kodeMitra, item));
                marker.on('click', function () {
                    aktifkanTabMitra(kodeMitra, false);
                    sorotKartu(kunciPin);
                });

                pinBerdasarkanKunci[kunciPin] = {
                    kodeMitra: kodeMitra,
                    marker: marker,
                    jarakKm: typeof item.jarak_km === 'number' ? item.jarak_km : null,
                };
            }
        });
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
                    renderPanelMitra(kodeMitra, isiJson.data, false);
                    return { kodeMitra: kodeMitra, data: isiJson.data };
                })
                .catch(function (kesalahan) {
                    renderPanelMitra(kodeMitra, { nama_layanan: meta.nama_layanan, daftar_item: [] }, true);
                    throw kesalahan;
                });
        });

        await Promise.allSettled(daftarJanji);

        // Jika tab awal ternyata kosong, aktifkan tab pertama yang memiliki item agar tampilan informatif
        if (!hasilPerMitra[kodeTabAktif] || hasilPerMitra[kodeTabAktif].jumlahItem === 0) {
            const tabTerisi = daftarMitraMeta.find(function (meta) {
                const hasil = hasilPerMitra[meta.kode_mitra];
                return hasil && hasil.jumlahItem > 0;
            });
            if (tabTerisi) {
                aktifkanTabMitra(tabTerisi.kode_mitra, false);
            }
        }

        sesuaikanBatasPeta();
    }

    daftarTombolTab.forEach(function (tombol) {
        tombol.addEventListener('click', function () {
            const kodeDipilih = tombol.getAttribute('data-tab-mitra');
            if (kodeDipilih) {
                aktifkanTabMitra(kodeDipilih, true);
            }
        });
    });

    if (pilihRadiusEl) {
        pilihRadiusEl.addEventListener('change', function () {
            terapkanPerubahanRadius(pilihRadiusEl.value);
        });
    }
    if (tombolFokusDestinasi) {
        tombolFokusDestinasi.addEventListener('click', fokusKeDestinasiUtama);
    }

    inisialisasiPetaLeaflet();
    muatSemuaMitraSecaraParalel();
})();
