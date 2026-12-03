import 'package:flutter_test/flutter_test.dart';
import 'package:jejaksumut_mobile/inti/format_wisata.dart';
import 'package:jejaksumut_mobile/model/mitra_model.dart';
import 'package:jejaksumut_mobile/model/reservasi_model.dart';

void main() {
  group('Logika Status Reservasi (Aktif / Kadaluarsa)', () {
    final patokanWib = DateTime(2026, 12, 3, 14, 0);

    test('Tanggal hari ini berstatus Aktif', () {
      final status = tentukanStatusReservasi(
        '2026-12-03',
        waktuSekarangWib: patokanWib,
      );
      expect(status.kode, 'aktif');
      expect(status.label, 'Aktif');
      expect(status.apakahAktif, isTrue);
    });

    test('Tanggal masa depan berstatus Aktif', () {
      final status = tentukanStatusReservasi(
        '2026-12-10',
        waktuSekarangWib: patokanWib,
      );
      expect(status.kode, 'aktif');
      expect(status.apakahAktif, isTrue);
    });

    test('Tanggal yang sudah lewat berstatus Kadaluarsa', () {
      final status = tentukanStatusReservasi(
        '2026-12-02',
        waktuSekarangWib: patokanWib,
      );
      expect(status.kode, 'kadaluarsa');
      expect(status.label, 'Kadaluarsa');
      expect(status.apakahAktif, isFalse);
    });
  });

  group('Format Rupiah & Haversine', () {
    test('formatRupiah menampilkan Gratis untuk 0 atau negatif', () {
      expect(formatRupiah(0), 'Gratis');
      expect(formatRupiah(-5000), 'Gratis');
      expect(formatRupiah(25000), 'Rp 25.000');
      expect(formatRupiah(1500000), 'Rp 1.500.000');
    });

    test('hitungJarakHaversineKm Medan ke Parapat berkisar 100-140 km', () {
      final jarak = hitungJarakHaversineKm(3.5952, 98.6722, 2.6687, 98.9347);
      expect(jarak, greaterThan(100));
      expect(jarak, lessThan(140));
    });
  });

  group('Validasi & Koreksi Koordinat Sumut', () {
    test('Menolak koordinat (0, 0) dan non-angka', () {
      expect(validasiKoordinat(0, 0), isNull);
      expect(validasiKoordinat('abc', '98.67'), isNull);
      expect(validasiKoordinat(95, 98.67), isNull);
    });

    test('Otomatis menukar lat/lng Sumut yang terbalik', () {
      final hasil = validasiKoordinat('98.6722', '3.5952');
      expect(hasil, isNotNull);
      expect(hasil!.ditukar, isTrue);
      expect(hasil.lat, closeTo(3.5952, 0.0001));
      expect(hasil.lng, closeTo(98.6722, 0.0001));
    });
  });

  group('Normalisasi Model Mitra & Reservasi Admin', () {
    test('MitraItemModel menghasilkan kunci gabungan sumber + id', () {
      final item = MitraItemModel.dariJson(
        json: {
          'id': 42,
          'nama': 'Rumah Makan Khas Karo',
          'latitude': '3.5952',
          'longitude': '98.6722',
          'no_telp': '08123456789',
          'jam_buka': '08:00 - 21:00',
          'status_buka': 'Buka',
          'layanan': ['Kuliner Tradisional', 'Parkir Luas'],
        },
        kodeMitra: 'kuliner',
        namaLayananDefault: 'Kuliner & Rumah Makan',
        indeksUrut: 0,
      );

      expect(item, isNotNull);
      expect(item!.kunciGabungan, 'kuliner_42');
      expect(item.telepon, '08123456789');
      expect(item.jamOperasional, '08:00 - 21:00');
      expect(item.apakahSedangBuka, isTrue);
      expect(item.daftarLayanan.length, 2);
    });

    test('ReservasiAdminModel membaca data read-only dan menghitung status tunggal', () {
      final besok = DateTime.now().toUtc().add(const Duration(hours: 7, days: 2));
      final teksBesok =
          '${besok.year.toString().padLeft(4, '0')}-'
          '${besok.month.toString().padLeft(2, '0')}-'
          '${besok.day.toString().padLeft(2, '0')}';

      final reservasi = ReservasiAdminModel.dariJson({
        'id': 7,
        'kode_pemesanan': 'JS-2026-0007',
        'nama_pemesan': 'Budi Santoso',
        'email_pemesan': 'budi@example.com',
        'nama_destinasi': 'Air Terjun Sipiso-piso',
        'tanggal_kunjungan': teksBesok,
        'jumlah_pengunjung': 3,
      });

      expect(reservasi.statusTerhitung.kode, 'aktif');
      expect(reservasi.statusTerhitung.label, 'Aktif');
      expect(reservasi.jumlahPengunjung, 3);
    });

    test('HasilCekTarifModel memetakan rute objek lokasi dan opsi penyedia API mitra', () {
      final hasil = HasilCekTarifModel.dariJson({
        'rute': {
          'asal': {
            'id': 64,
            'nama_lokasi': 'Asahan - Stasiun Hengelo (HL)',
            'latitude': 2.8639,
            'longitude': 99.6053,
          },
          'tujuan': {
            'id': 62,
            'nama_lokasi': 'Asahan - Stasiun Kisaran (KIS)',
            'latitude': 2.9839,
            'longitude': 99.6225,
          },
          'jarak_km': 13.48,
          'jam_berangkat': '08:30',
        },
        'total_jadwal_tersedia': 1,
        'pilihan_transportasi': [
          {
            'id_jadwal': 44,
            'penyedia': 'PT Kereta Api Indonesia (Persero)',
            'jenis_transport': 'Kereta Api',
            'jam_berlaku': '07:30 - 22:00',
            'tarif_per_km': 750,
            'estimasi_tarif': 10100,
            'estimasi_tarif_format': 'Rp 10.100',
          },
        ],
      });

      expect(
        hasil.namaRute,
        'Asahan - Stasiun Hengelo (HL) → Asahan - Stasiun Kisaran (KIS)',
      );
      expect(hasil.namaRute.contains('{id:'), isFalse);
      expect(hasil.jarak, '13.48 km');
      expect(hasil.daftarPilihan.length, 1);
      expect(
        hasil.daftarPilihan.first.namaLayanan,
        'PT Kereta Api Indonesia (Persero)',
      );
      expect(hasil.daftarPilihan.first.moda, 'Kereta Api');
      expect(hasil.daftarPilihan.first.jamBerangkat, '07:30 - 22:00');
      expect(hasil.daftarPilihan.first.tarif, 'Rp 10.100');
    });
  });
}
