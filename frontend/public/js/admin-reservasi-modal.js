/**
 * Pengelola Modal Detail Informasi Reservasi (Read-Only) pada Panel Admin JejakSumut.
 * Membuka dialog detail saat baris tabel diklik atau ditekan Enter/Spasi tanpa mengalihkan halaman.
 */
(function () {
    'use strict';

    var dialogModal = document.getElementById('modal-detail-reservasi');
    if (!dialogModal) {
        return;
    }

    var elemenStatus = dialogModal.querySelector('[data-detail-status]');

    function isiTeksKolom(namaKolom, nilai) {
        var target = dialogModal.querySelector('[data-detail-kolom="' + namaKolom + '"]');
        if (!target) {
            return;
        }
        var teks = String(nilai || '').trim();
        target.textContent = teks !== '' ? teks : '-';
    }

    function bukaModalDetail(barisEl) {
        var jsonMentah = barisEl.getAttribute('data-detail-reservasi') || '{}';
        var data = {};

        try {
            data = JSON.parse(jsonMentah);
        } catch (kesalahan) {
            return;
        }

        isiTeksKolom('kode', data.kode);
        isiTeksKolom('nama', data.nama);
        isiTeksKolom('kontak', data.kontak);
        isiTeksKolom('destinasi', data.destinasi);
        isiTeksKolom('kota', data.kota);
        isiTeksKolom('tanggal', data.tanggal);
        isiTeksKolom('jumlah', data.jumlah);
        isiTeksKolom('dibuat', data.dibuat);

        if (elemenStatus) {
            var kodeStatus = String(data.status_kode || 'aktif').toLowerCase();
            var labelStatus = String(data.status_label || (kodeStatus === 'kadaluarsa' ? 'Kadaluarsa' : 'Aktif'));
            elemenStatus.className = 'status ' + (kodeStatus === 'kadaluarsa' ? 'kadaluarsa' : 'aktif');
            elemenStatus.textContent = labelStatus;
        }

        if (typeof dialogModal.showModal === 'function') {
            dialogModal.showModal();
        } else {
            dialogModal.setAttribute('open', 'open');
        }
    }

    function tutupModalDetail() {
        if (typeof dialogModal.close === 'function') {
            dialogModal.close();
        } else {
            dialogModal.removeAttribute('open');
        }
    }

    document.addEventListener('click', function (event) {
        var tombolTutup = event.target.closest('[data-tutup-modal-reservasi]');
        if (tombolTutup) {
            tutupModalDetail();
            return;
        }

        if (event.target === dialogModal) {
            tutupModalDetail();
            return;
        }

        var baris = event.target.closest('[data-detail-reservasi]');
        if (baris) {
            bukaModalDetail(baris);
        }
    });

    document.addEventListener('keydown', function (event) {
        if (event.key !== 'Enter' && event.key !== ' ') {
            return;
        }

        var baris = event.target.closest('[data-detail-reservasi]');
        if (baris) {
            event.preventDefault();
            bukaModalDetail(baris);
        }
    });
})();
