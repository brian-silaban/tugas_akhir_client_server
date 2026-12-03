<?php
/**
 * Komponen Modal Read-Only Detail Informasi Reservasi (Panel Admin).
 * Menampilkan data kunjungan tanpa nominal uang dan tanpa tombol aksi transaksi.
 */
?>
<dialog id="modal-detail-reservasi" class="modal-detail-reservasi" aria-labelledby="judul-modal-reservasi">
    <div class="modal-detail-kepala">
        <div>
            <p class="label-halaman">Informasi Reservasi (Hanya Baca)</p>
            <h2 id="judul-modal-reservasi">Detail Informasi Reservasi</h2>
        </div>
        <button type="button" class="tombol tombol-ghost tombol-kecil" data-tutup-modal-reservasi aria-label="Tutup detail reservasi">
            <span class="material-symbols-outlined" aria-hidden="true">close</span>
        </button>
    </div>

    <dl class="modal-detail-daftar">
        <div>
            <dt>Kode Reservasi</dt>
            <dd class="angka"><strong data-detail-kolom="kode">-</strong></dd>
        </div>
        <div>
            <dt>Status</dt>
            <dd><span class="status" data-detail-status>-</span></dd>
        </div>
        <div>
            <dt>Nama Pemesan</dt>
            <dd data-detail-kolom="nama">-</dd>
        </div>
        <div>
            <dt>Kontak (Email)</dt>
            <dd data-detail-kolom="kontak">-</dd>
        </div>
        <div>
            <dt>Destinasi / Layanan</dt>
            <dd data-detail-kolom="destinasi">-</dd>
        </div>
        <div>
            <dt>Kabupaten / Kota</dt>
            <dd data-detail-kolom="kota">-</dd>
        </div>
        <div>
            <dt>Tanggal Kunjungan</dt>
            <dd class="angka" data-detail-kolom="tanggal">-</dd>
        </div>
        <div>
            <dt>Jumlah Pengunjung</dt>
            <dd class="angka" data-detail-kolom="jumlah">-</dd>
        </div>
        <div class="modal-detail-penuh">
            <dt>Tanggal Dibuat</dt>
            <dd class="angka" data-detail-kolom="dibuat">-</dd>
        </div>
    </dl>

    <div class="modal-detail-kaki">
        <button type="button" class="tombol tombol-teal" data-tutup-modal-reservasi>Tutup</button>
    </div>
</dialog>
