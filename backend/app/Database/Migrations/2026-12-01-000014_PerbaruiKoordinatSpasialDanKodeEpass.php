<?php

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

class PerbaruiKoordinatSpasialDanKodeEpass extends Migration
{
    public function up()
    {
        // 1. Backfill defensif jika ada koordinat NULL atau (0, 0) dengan titik pusat Sumatera Utara
        $this->db->query("
            UPDATE destinasi
            SET garis_lintang = 3.5952,
                garis_bujur = 98.6722
            WHERE garis_lintang IS NULL
               OR garis_bujur IS NULL
               OR (garis_lintang = 0 AND garis_bujur = 0)
        ");

        // 2. Hapus sementara view v_wisata_lengkap karena bergantung pada tipe kolom koordinat
        $this->db->query('DROP VIEW IF EXISTS v_wisata_lengkap');

        // 3. Ubah tipe kolom koordinat menjadi DOUBLE PRECISION NOT NULL
        $this->db->query("
            ALTER TABLE destinasi
                ALTER COLUMN garis_lintang TYPE DOUBLE PRECISION USING garis_lintang::DOUBLE PRECISION,
                ALTER COLUMN garis_bujur TYPE DOUBLE PRECISION USING garis_bujur::DOUBLE PRECISION,
                ALTER COLUMN garis_lintang SET NOT NULL,
                ALTER COLUMN garis_bujur SET NOT NULL
        ");

        // 4. Tambahkan CHECK constraints koordinat secara idempoten
        $this->db->query(<<<'SQL'
            DO $$
            BEGIN
                IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'chk_destinasi_garis_lintang') THEN
                    ALTER TABLE destinasi
                        ADD CONSTRAINT chk_destinasi_garis_lintang CHECK (garis_lintang BETWEEN -90 AND 90);
                END IF;

                IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'chk_destinasi_garis_bujur') THEN
                    ALTER TABLE destinasi
                        ADD CONSTRAINT chk_destinasi_garis_bujur CHECK (garis_bujur BETWEEN -180 AND 180);
                END IF;

                IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'chk_destinasi_koordinat_non_nol') THEN
                    ALTER TABLE destinasi
                        ADD CONSTRAINT chk_destinasi_koordinat_non_nol CHECK (NOT (garis_lintang = 0 AND garis_bujur = 0));
                END IF;
            END $$;
        SQL);

        // 5. Buat ulang view v_wisata_lengkap beserta hak akses role least-privilege
        $this->buatUlangViewWisataLengkap();

        // 6. Tambahkan indeks penunjang spasial dan kueri kuota harian E-Pass
        $this->db->query('CREATE INDEX IF NOT EXISTS destinasi_koordinat ON destinasi (garis_lintang, garis_bujur)');
        $this->db->query('CREATE INDEX IF NOT EXISTS pemesanan_pengguna_kuota_harian ON pemesanan (id_pengguna, dibuat_pada DESC, status, tanggal_kunjungan)');

        // 7. Perbarui Stored Function fn_buat_kode_pemesanan menjadi generator kode acak anti-IDOR (JSM-XXXXX-XXXX)
        $this->db->query(<<<'SQL'
            CREATE OR REPLACE FUNCTION fn_buat_kode_pemesanan(p_tanggal DATE DEFAULT CURRENT_DATE)
            RETURNS VARCHAR(40)
            LANGUAGE plpgsql
            AS $$
            DECLARE
                v_alfabet CONSTANT TEXT := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
                v_indeks_byte CONSTANT INTEGER[] := ARRAY[0, 1, 2, 3, 4, 5, 7, 9, 10];
                v_bytes BYTEA;
                v_karakter TEXT;
                v_kode VARCHAR(40);
                v_percobaan INTEGER := 0;
                v_idx INTEGER;
            BEGIN
                LOOP
                    v_percobaan := v_percobaan + 1;
                    v_bytes := decode(replace(gen_random_uuid()::TEXT, '-', ''), 'hex');
                    v_karakter := '';

                    FOREACH v_idx IN ARRAY v_indeks_byte
                    LOOP
                        v_karakter := v_karakter || substr(v_alfabet, (get_byte(v_bytes, v_idx) % 32) + 1, 1);
                    END LOOP;

                    v_kode := 'JSM-' || substr(v_karakter, 1, 5) || '-' || substr(v_karakter, 6, 4);

                    IF NOT EXISTS (SELECT 1 FROM pemesanan WHERE kode_pemesanan = v_kode) THEN
                        RETURN v_kode;
                    END IF;

                    IF v_percobaan >= 20 THEN
                        RAISE EXCEPTION 'Gagal menghasilkan kode pemesanan acak yang unik setelah % percobaan.', v_percobaan;
                    END IF;
                END LOOP;
            END;
            $$
        SQL);

        $this->db->query(<<<'SQL'
            DO $$
            BEGIN
                IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'jejaksumut_app_publik') THEN
                    GRANT EXECUTE ON FUNCTION fn_buat_kode_pemesanan(DATE) TO jejaksumut_app_publik;
                END IF;
            END $$;
        SQL);
    }

    public function down()
    {
        // Kembalikan generator kode pemesanan ke versi sequential semula
        $this->db->query(<<<'SQL'
            CREATE OR REPLACE FUNCTION fn_buat_kode_pemesanan(p_tanggal DATE DEFAULT CURRENT_DATE)
            RETURNS VARCHAR(40)
            LANGUAGE plpgsql
            AS $$
            DECLARE
                v_prefix VARCHAR(20);
                v_urutan INTEGER;
            BEGIN
                PERFORM pg_advisory_xact_lock(hashtext('kode_pemesanan_' || TO_CHAR(p_tanggal, 'YYYYMMDD')));

                v_prefix := 'JSM-' || TO_CHAR(p_tanggal, 'YYYYMMDD') || '-';

                SELECT COALESCE(
                    MAX(CAST(SPLIT_PART(kode_pemesanan, '-', 3) AS INTEGER)),
                    0
                ) + 1
                INTO v_urutan
                FROM pemesanan
                WHERE kode_pemesanan ~ ('^JSM-' || TO_CHAR(p_tanggal, 'YYYYMMDD') || '-[0-9]+$');

                RETURN v_prefix || LPAD(v_urutan::TEXT, 3, '0');
            END;
            $$
        SQL);

        $this->db->query(<<<'SQL'
            DO $$
            BEGIN
                IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'jejaksumut_app_publik') THEN
                    GRANT EXECUTE ON FUNCTION fn_buat_kode_pemesanan(DATE) TO jejaksumut_app_publik;
                END IF;
            END $$;
        SQL);

        $this->db->query('DROP INDEX IF EXISTS pemesanan_pengguna_kuota_harian');
        $this->db->query('DROP INDEX IF EXISTS destinasi_koordinat');

        $this->db->query('ALTER TABLE destinasi DROP CONSTRAINT IF EXISTS chk_destinasi_koordinat_non_nol');
        $this->db->query('ALTER TABLE destinasi DROP CONSTRAINT IF EXISTS chk_destinasi_garis_bujur');
        $this->db->query('ALTER TABLE destinasi DROP CONSTRAINT IF EXISTS chk_destinasi_garis_lintang');

        $this->db->query('DROP VIEW IF EXISTS v_wisata_lengkap');

        $this->db->query("
            ALTER TABLE destinasi
                ALTER COLUMN garis_lintang DROP NOT NULL,
                ALTER COLUMN garis_bujur DROP NOT NULL,
                ALTER COLUMN garis_lintang TYPE NUMERIC(10, 7) USING ROUND(garis_lintang::NUMERIC, 7),
                ALTER COLUMN garis_bujur TYPE NUMERIC(10, 7) USING ROUND(garis_bujur::NUMERIC, 7)
        ");

        $this->buatUlangViewWisataLengkap();
    }

    /**
     * Membuat ulang SQL View v_wisata_lengkap serta memulihkan hak akses SELECT role least-privilege.
     */
    private function buatUlangViewWisataLengkap(): void
    {
        $this->db->query("
            CREATE OR REPLACE VIEW v_wisata_lengkap AS
            SELECT
                d.id,
                d.kode_kabupaten,
                kb.nama_kabupaten_kota,
                kb.jenis_daerah,
                d.nama,
                d.slug,
                kt.nama AS kategori_utama,
                d.sub_kategori,
                d.klasifikasi_status,
                d.alamat,
                d.deskripsi,
                d.harga_tiket,
                d.label_harga_tiket,
                d.keterangan_tiket,
                d.fasilitas,
                d.pengelola,
                d.no_telp,
                d.email,
                d.website_sosial,
                d.garis_lintang,
                d.garis_bujur,
                d.foto_utama,
                d.rata_rating,
                d.jumlah_ulasan,
                d.sumber_data,
                d.sumber_url
            FROM destinasi d
            JOIN kabupaten_kota kb ON d.kode_kabupaten = kb.kode_kabupaten
            JOIN kategori kt ON d.id_kategori = kt.id
        ");

        $this->db->query(<<<'SQL'
            DO $$
            DECLARE
                v_nama_role TEXT;
            BEGIN
                FOREACH v_nama_role IN ARRAY ARRAY['jejaksumut_app_publik', 'jejaksumut_app_admin', 'jejaksumut_mitra_readonly']
                LOOP
                    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_nama_role) THEN
                        EXECUTE format('GRANT SELECT ON v_wisata_lengkap TO %I', v_nama_role);
                    END IF;
                END LOOP;
            END $$;
        SQL);
    }
}
