import 'dart:math' as math;

/// Status reservasi tunggal JejakSumut: hanya Aktif atau Kadaluarsa.
class InfoStatusReservasi {
  final String kode;
  final String label;
  final bool apakahAktif;

  const InfoStatusReservasi({
    required this.kode,
    required this.label,
    required this.apakahAktif,
  });
}

/// Menentukan status reservasi secara konsisten berdasarkan tanggal kunjungan (WIB).
/// Aktif apabila tanggal kunjungan >= tanggal hari ini di zona WIB; selain itu Kadaluarsa.
InfoStatusReservasi tentukanStatusReservasi(
  String? tanggalKunjungan, {
  DateTime? waktuSekarangWib,
}) {
  final wibSekarang =
      waktuSekarangWib ?? DateTime.now().toUtc().add(const Duration(hours: 7));
  final hariIniTeks =
      '${wibSekarang.year.toString().padLeft(4, '0')}-'
      '${wibSekarang.month.toString().padLeft(2, '0')}-'
      '${wibSekarang.day.toString().padLeft(2, '0')}';

  final mentah = (tanggalKunjungan ?? '').trim();
  final tanggalBersih = mentah.length >= 10 ? mentah.substring(0, 10) : mentah;
  final cocokTanggal = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(tanggalBersih);

  if (!cocokTanggal) {
    return const InfoStatusReservasi(
      kode: 'kadaluarsa',
      label: 'Kadaluarsa',
      apakahAktif: false,
    );
  }

  final masihBerlaku = tanggalBersih.compareTo(hariIniTeks) >= 0;
  if (masihBerlaku) {
    return const InfoStatusReservasi(
      kode: 'aktif',
      label: 'Aktif',
      apakahAktif: true,
    );
  }

  return const InfoStatusReservasi(
    kode: 'kadaluarsa',
    label: 'Kadaluarsa',
    apakahAktif: false,
  );
}

/// Memformat angka nominal harga tiket ke format Rupiah Indonesia.
String formatRupiah(num? harga) {
  final nilai = (harga ?? 0).round();
  if (nilai <= 0) {
    return 'Gratis';
  }
  final teksAngka = nilai.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < teksAngka.length; i++) {
    final sisaDariKanan = teksAngka.length - i;
    if (i > 0 && sisaDariKanan % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(teksAngka[i]);
  }
  return 'Rp $buffer';
}

const List<String> _daftarNamaBulan = [
  '',
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

const List<String> _daftarNamaBulanSingkat = [
  '',
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Memformat tanggal ISO `YYYY-MM-DD` menjadi `12 Desember 2026`.
String formatTanggalIndonesia(String? tanggalIso) {
  final mentah = (tanggalIso ?? '').trim();
  if (mentah.isEmpty) {
    return '';
  }
  final cocok = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(mentah);
  if (cocok == null) {
    return mentah;
  }
  final tahun = cocok.group(1)!;
  final bulan = int.tryParse(cocok.group(2)!) ?? 0;
  final hari = int.tryParse(cocok.group(3)!) ?? 0;
  if (bulan < 1 || bulan > 12 || hari < 1 || hari > 31) {
    return mentah;
  }
  return '$hari ${_daftarNamaBulan[bulan]} $tahun';
}

/// Memformat tanggal & waktu ISO menjadi `12 Des 2026, 14:30 WIB`.
String formatTanggalWaktuIndonesia(String? tanggalIso) {
  final mentah = (tanggalIso ?? '').trim();
  if (mentah.isEmpty) {
    return '';
  }
  final parsed = DateTime.tryParse(mentah);
  if (parsed == null) {
    return formatTanggalIndonesia(mentah);
  }
  final lokal = parsed.isUtc ? parsed.add(const Duration(hours: 7)) : parsed;
  final jam = lokal.hour.toString().padLeft(2, '0');
  final menit = lokal.minute.toString().padLeft(2, '0');
  return '${lokal.day} ${_daftarNamaBulanSingkat[lokal.month]} ${lokal.year}, $jam:$menit WIB';
}

/// Menghitung jarak dua titik koordinat geografis menggunakan rumus Haversine (dalam km).
double hitungJarakHaversineKm(
  double latAsal,
  double lngAsal,
  double latTujuan,
  double lngTujuan,
) {
  const double radiusBumiKm = 6371.0;
  final selisihLat = _keRadian(latTujuan - latAsal);
  final selisihLng = _keRadian(lngTujuan - lngAsal);

  final komponen = math.sin(selisihLat / 2) * math.sin(selisihLat / 2) +
      math.cos(_keRadian(latAsal)) *
          math.cos(_keRadian(latTujuan)) *
          math.sin(selisihLng / 2) *
          math.sin(selisihLng / 2);

  final sudut = 2 * math.atan2(math.sqrt(komponen), math.sqrt(1 - komponen));
  final jarak = radiusBumiKm * sudut;
  return double.parse(jarak.toStringAsFixed(2));
}

double _keRadian(double derajat) => derajat * (math.pi / 180.0);

/// Hasil validasi koordinat termasuk deteksi apakah latitude & longitude tertukar.
class KoordinatTervalidasi {
  final double lat;
  final double lng;
  final bool ditukar;

  const KoordinatTervalidasi({
    required this.lat,
    required this.lng,
    this.ditukar = false,
  });
}

/// Memvalidasi koordinat dan mengoreksi koordinat wilayah Sumatera Utara yang tertukar.
KoordinatTervalidasi? validasiKoordinat(
  dynamic latMentah,
  dynamic lngMentah,
) {
  var lat = _ubahKeDouble(latMentah);
  var lng = _ubahKeDouble(lngMentah);
  if (lat == null || lng == null) {
    return null;
  }

  var ditukar = false;
  // Deteksi kasus umum di Sumut saat lintang (~-1..6) dan bujur (~95..105) tertukar
  if (lat >= 90.0 && lat <= 110.0 && lng >= -10.0 && lng <= 10.0) {
    final sementara = lat;
    lat = lng;
    lng = sementara;
    ditukar = true;
  }

  if (lat < -90.0 || lat > 90.0 || lng < -180.0 || lng > 180.0) {
    return null;
  }
  if (lat == 0.0 && lng == 0.0) {
    return null;
  }

  return KoordinatTervalidasi(lat: lat, lng: lng, ditukar: ditukar);
}

double? _ubahKeDouble(dynamic nilai) {
  if (nilai == null) {
    return null;
  }
  if (nilai is num) {
    final hasil = nilai.toDouble();
    return hasil.isFinite ? hasil : null;
  }
  final teks = nilai.toString().trim().replaceAll(',', '.');
  if (teks.isEmpty) {
    return null;
  }
  final hasil = double.tryParse(teks);
  if (hasil == null || !hasil.isFinite) {
    return null;
  }
  return hasil;
}

/// Mengubah nomor telepon lokal Indonesia menjadi format angka WhatsApp `628...`.
String normalisasiNomorWhatsApp(String? telepon) {
  var digit = (telepon ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  if (digit.isEmpty) {
    return '';
  }
  if (digit.startsWith('0')) {
    digit = '62${digit.substring(1)}';
  }
  return digit;
}

/// Membersihkan teks dari nilai placeholder tidak bermakna seperti `undefined`, `null`, atau `-`.
String bersihkanTeks(dynamic nilai) {
  if (nilai == null) {
    return '';
  }
  final teks = nilai.toString().trim();
  final kecil = teks.toLowerCase();
  if (teks.isEmpty ||
      kecil == 'null' ||
      kecil == 'undefined' ||
      kecil == '-' ||
      kecil == 'n/a') {
    return '';
  }
  return teks;
}

/// Mengubah string menjadi double secara aman dengan nilai bawaan.
double bacaDoubleAman(dynamic nilai, {double bawaan = 0.0}) {
  return _ubahKeDouble(nilai) ?? bawaan;
}

/// Mengubah string/num menjadi int secara aman dengan nilai bawaan.
int bacaIntAman(dynamic nilai, {int bawaan = 0}) {
  if (nilai is int) {
    return nilai;
  }
  if (nilai is num) {
    return nilai.round();
  }
  final teks = (nilai ?? '').toString().trim();
  return int.tryParse(teks) ?? double.tryParse(teks)?.round() ?? bawaan;
}
