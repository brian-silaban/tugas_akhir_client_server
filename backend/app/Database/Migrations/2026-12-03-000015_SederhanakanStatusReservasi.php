<?php

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

class SederhanakanStatusReservasi extends Migration
{
    public function up()
    {
        // 1. Lepas constraint lama agar data dapat dimigrasikan ke status 'aktif' / 'kadaluarsa'
        $this->db->query('ALTER TABLE pemesanan DROP CONSTRAINT IF EXISTS chk_pemesanan_status');

        // 2. Satu fungsi sumber kebenaran status reservasi otomatis berbasis tanggal WIB (Asia/Jakarta)
        $this->db->query(<<<'SQL'
            CREATE OR REPLACE FUNCTION fn_status_reservasi(p_tanggal_kunjungan DATE)
            RETURNS VARCHAR(20)
            LANGUAGE sql
            STABLE
            AS $$
                SELECT CASE
                    WHEN p_tanggal_kunjungan < (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Jakarta')::DATE THEN 'kadaluarsa'::VARCHAR(20)
                    ELSE 'aktif'::VARCHAR(20)
                END;
            $$
        SQL);

        // 3. Migrasikan seluruh data reservasi lama tanpa menghapus baris apa pun
        $this->db->query('UPDATE pemesanan SET status = fn_status_reservasi(tanggal_kunjungan)');

        // 4. Kunci status agar hanya menerima 'aktif' atau 'kadaluarsa' dengan default 'aktif'
        $this->db->query("
            ALTER TABLE pemesanan
                ALTER COLUMN status SET DEFAULT 'aktif',
                ADD CONSTRAINT chk_pemesanan_status CHECK (status IN ('aktif', 'kadaluarsa'))
        ");

        // 5. Hapus lalu buat ulang SQL View v_ringkasan_pemesanan agar kolom status dihitung konsisten dari tanggal kunjungan
        $this->db->query('DROP VIEW IF EXISTS v_ringkasan_pemesanan');
        $this->db->query("
            CREATE OR REPLACE VIEW v_ringkasan_pemesanan AS
            SELECT
                p.id,
                p.kode_pemesanan,
                p.id_pengguna,
                u.nama AS nama_pemesan,
                u.email AS email_pemesan,
                p.id_destinasi,
                d.nama AS nama_destinasi,
                d.slug AS slug_destinasi,
                d.kota AS kota_destinasi,
                kb.nama_kabupaten_kota,
                d.harga_tiket AS harga_satuan,
                p.tanggal_kunjungan,
                p.jumlah_pengunjung,
                p.total_harga,
                fn_status_reservasi(p.tanggal_kunjungan) AS status,
                p.dibuat_pada,
                p.diperbarui_pada
            FROM pemesanan p
            JOIN pengguna u ON u.id = p.id_pengguna
            JOIN destinasi d ON d.id = p.id_destinasi
            JOIN kabupaten_kota kb ON kb.kode_kabupaten = d.kode_kabupaten
        ");

        // 6. Hapus prosedur verifikasi lama dan ganti dengan prosedur pembatalan member (row lock FOR UPDATE)
        $this->db->query('DROP PROCEDURE IF EXISTS sp_verifikasi_pemesanan(INTEGER, VARCHAR)');
        $this->db->query(<<<'SQL'
            CREATE OR REPLACE PROCEDURE sp_batalkan_pemesanan_member(
                p_id_pemesanan INTEGER,
                p_id_pengguna INTEGER
            )
            LANGUAGE plpgsql
            SECURITY DEFINER
            SET search_path = public, pg_temp
            AS $$
            DECLARE
                v_id_pemilik INTEGER;
                v_tanggal_kunjungan DATE;
            BEGIN
                SELECT id_pengguna, tanggal_kunjungan
                INTO v_id_pemilik, v_tanggal_kunjungan
                FROM public.pemesanan
                WHERE id = p_id_pemesanan
                FOR UPDATE;

                IF NOT FOUND THEN
                    RAISE EXCEPTION 'Data reservasi dengan ID % tidak ditemukan.', p_id_pemesanan;
                END IF;

                IF v_id_pemilik <> p_id_pengguna THEN
                    RAISE EXCEPTION 'Anda tidak berhak membatalkan reservasi milik pengguna lain.';
                END IF;

                IF public.fn_status_reservasi(v_tanggal_kunjungan) <> 'aktif' THEN
                    RAISE EXCEPTION 'Reservasi sudah kadaluarsa karena melewati tanggal kunjungan dan tidak dapat dibatalkan.';
                END IF;

                DELETE FROM public.pemesanan
                WHERE id = p_id_pemesanan;
            END;
            $$
        SQL);

        $this->db->query('REVOKE EXECUTE ON PROCEDURE sp_batalkan_pemesanan_member(INTEGER, INTEGER) FROM PUBLIC');

        // 7. Berikan hak akses least-privilege ke role aplikasi bila tersedia
        $this->db->query(<<<'SQL'
            DO $$
            BEGIN
                IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'jejaksumut_app_publik') THEN
                    GRANT EXECUTE ON FUNCTION fn_status_reservasi(DATE) TO jejaksumut_app_publik;
                    GRANT SELECT ON v_ringkasan_pemesanan TO jejaksumut_app_publik;
                    GRANT EXECUTE ON PROCEDURE sp_batalkan_pemesanan_member(INTEGER, INTEGER) TO jejaksumut_app_publik;
                END IF;

                IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'jejaksumut_app_admin') THEN
                    GRANT EXECUTE ON FUNCTION fn_status_reservasi(DATE) TO jejaksumut_app_admin;
                    GRANT SELECT ON v_ringkasan_pemesanan TO jejaksumut_app_admin;
                END IF;
            END $$;
        SQL);
    }

    public function down()
    {
        $this->db->query('DROP PROCEDURE IF EXISTS sp_batalkan_pemesanan_member(INTEGER, INTEGER)');

        $this->db->query('ALTER TABLE pemesanan DROP CONSTRAINT IF EXISTS chk_pemesanan_status');
        $this->db->query("
            UPDATE pemesanan
            SET status = 'menunggu'
            WHERE status IN ('aktif', 'kadaluarsa')
        ");
        $this->db->query("
            ALTER TABLE pemesanan
                ALTER COLUMN status SET DEFAULT 'menunggu',
                ADD CONSTRAINT chk_pemesanan_status CHECK (status IN ('menunggu', 'lunas', 'dibatalkan'))
        ");

        $this->db->query('DROP VIEW IF EXISTS v_ringkasan_pemesanan');
        $this->db->query("
            CREATE OR REPLACE VIEW v_ringkasan_pemesanan AS
            SELECT
                p.id,
                p.kode_pemesanan,
                p.id_pengguna,
                u.nama AS nama_pemesan,
                u.email AS email_pemesan,
                p.id_destinasi,
                d.nama AS nama_destinasi,
                d.slug AS slug_destinasi,
                d.kota AS kota_destinasi,
                kb.nama_kabupaten_kota,
                d.harga_tiket AS harga_satuan,
                p.tanggal_kunjungan,
                p.jumlah_pengunjung,
                p.total_harga,
                p.status,
                p.dibuat_pada,
                p.diperbarui_pada
            FROM pemesanan p
            JOIN pengguna u ON u.id = p.id_pengguna
            JOIN destinasi d ON d.id = p.id_destinasi
            JOIN kabupaten_kota kb ON kb.kode_kabupaten = d.kode_kabupaten
        ");

        $this->db->query('DROP FUNCTION IF EXISTS fn_status_reservasi(DATE)');

        $this->db->query(<<<'SQL'
            CREATE OR REPLACE PROCEDURE sp_verifikasi_pemesanan(
                p_id_pemesanan INTEGER,
                p_status_baru VARCHAR(20)
            )
            LANGUAGE plpgsql
            AS $$
            DECLARE
                v_status_saat_ini VARCHAR(20);
            BEGIN
                IF p_status_baru NOT IN ('menunggu', 'lunas', 'dibatalkan') THEN
                    RAISE EXCEPTION 'Status pemesanan tidak valid: %. Gunakan menunggu, lunas, atau dibatalkan.', p_status_baru;
                END IF;

                SELECT status
                INTO v_status_saat_ini
                FROM pemesanan
                WHERE id = p_id_pemesanan
                FOR UPDATE;

                IF NOT FOUND THEN
                    RAISE EXCEPTION 'Data pemesanan dengan ID % tidak ditemukan.', p_id_pemesanan;
                END IF;

                IF v_status_saat_ini = 'dibatalkan' AND p_status_baru = 'lunas' THEN
                    RAISE EXCEPTION 'Pemesanan yang sudah dibatalkan tidak dapat diubah menjadi lunas.';
                END IF;

                IF v_status_saat_ini = 'lunas' AND p_status_baru = 'menunggu' THEN
                    RAISE EXCEPTION 'Pemesanan yang sudah lunas tidak dapat dikembalikan ke menunggu.';
                END IF;

                UPDATE pemesanan
                SET status = p_status_baru,
                    diperbarui_pada = CURRENT_TIMESTAMP
                WHERE id = p_id_pemesanan;
            END;
            $$
        SQL);
    }
}
