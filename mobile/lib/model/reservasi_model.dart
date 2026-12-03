import '../inti/format_wisata.dart';
import 'ulasan_model.dart';

/// Model tiket/reservasi untuk Member (Tiket Saya & E-Pass QR Code).
class ReservasiModel {
  final int id;
  final String kodePemesanan;
  final int idPengguna;
  final String namaPemesan;
  final String emailPemesan;
  final int idDestinasi;
  final String namaDestinasi;
  final String slugDestinasi;
  final String kotaDestinasi;
  final String namaKabupatenKota;
  final String alamatDestinasi;
  final String jamBukaDestinasi;
  final String jamTutupDestinasi;
  final int hargaSatuan;
  final String tanggalKunjungan;
  final int jumlahPengunjung;
  final int totalHarga;
  final String fotoDestinasi;
  final String dibuatPada;

  const ReservasiModel({
    required this.id,
    required this.kodePemesanan,
    required this.idPengguna,
    required this.namaPemesan,
    required this.emailPemesan,
    required this.idDestinasi,
    required this.namaDestinasi,
    required this.slugDestinasi,
    required this.kotaDestinasi,
    required this.namaKabupatenKota,
    required this.alamatDestinasi,
    required this.jamBukaDestinasi,
    required this.jamTutupDestinasi,
    required this.hargaSatuan,
    required this.tanggalKunjungan,
    required this.jumlahPengunjung,
    required this.totalHarga,
    required this.fotoDestinasi,
    required this.dibuatPada,
  });

  /// Status selalu dihitung tunggal dari tanggal kunjungan (Aktif / Kadaluarsa).
  InfoStatusReservasi get statusTerhitung =>
      tentukanStatusReservasi(tanggalKunjungan);

  bool get apakahAktif => statusTerhitung.apakahAktif;

  factory ReservasiModel.dariJson(Map<String, dynamic> json) {
    return ReservasiModel(
      id: bacaIntAman(json['id']),
      kodePemesanan: bersihkanTeks(json['kode_pemesanan']),
      idPengguna: bacaIntAman(json['id_pengguna']),
      namaPemesan: bersihkanTeks(json['nama_pemesan']),
      emailPemesan: bersihkanTeks(json['email_pemesan']),
      idDestinasi: bacaIntAman(json['id_destinasi']),
      namaDestinasi: bersihkanTeks(json['nama_destinasi']),
      slugDestinasi: bersihkanTeks(json['slug_destinasi']),
      kotaDestinasi: bersihkanTeks(json['kota_destinasi']),
      namaKabupatenKota: bersihkanTeks(json['nama_kabupaten_kota']),
      alamatDestinasi: bersihkanTeks(json['alamat_destinasi']),
      jamBukaDestinasi: bersihkanTeks(json['jam_buka_destinasi']),
      jamTutupDestinasi: bersihkanTeks(json['jam_tutup_destinasi']),
      hargaSatuan: bacaIntAman(json['harga_satuan']),
      tanggalKunjungan: bersihkanTeks(json['tanggal_kunjungan']),
      jumlahPengunjung: bacaIntAman(json['jumlah_pengunjung'], bawaan: 1),
      totalHarga: bacaIntAman(json['total_harga']),
      fotoDestinasi: bersihkanTeks(json['foto_destinasi']),
      dibuatPada: bersihkanTeks(json['dibuat_pada']),
    );
  }
}

/// Model data reservasi khusus Panel Admin (read-only informasi saja, tanpa nominal uang).
class ReservasiAdminModel {
  final int id;
  final String kodePemesanan;
  final String namaPemesan;
  final String emailPemesan;
  final String namaDestinasi;
  final String kotaDestinasi;
  final String tanggalKunjungan;
  final int jumlahPengunjung;
  final String dibuatPada;

  const ReservasiAdminModel({
    required this.id,
    required this.kodePemesanan,
    required this.namaPemesan,
    required this.emailPemesan,
    required this.namaDestinasi,
    required this.kotaDestinasi,
    required this.tanggalKunjungan,
    required this.jumlahPengunjung,
    required this.dibuatPada,
  });

  /// Status hanya boleh `Aktif` atau `Kadaluarsa` berdasarkan tanggal kunjungan.
  InfoStatusReservasi get statusTerhitung =>
      tentukanStatusReservasi(tanggalKunjungan);

  bool get apakahAktif => statusTerhitung.apakahAktif;

  factory ReservasiAdminModel.dariJson(Map<String, dynamic> json) {
    return ReservasiAdminModel(
      id: bacaIntAman(json['id']),
      kodePemesanan: bersihkanTeks(json['kode_pemesanan']),
      namaPemesan: bersihkanTeks(json['nama_pemesan']).isNotEmpty
          ? bersihkanTeks(json['nama_pemesan'])
          : 'Pengunjung',
      emailPemesan: bersihkanTeks(json['email_pemesan']),
      namaDestinasi: bersihkanTeks(json['nama_destinasi']),
      kotaDestinasi: bersihkanTeks(json['kota_destinasi']),
      tanggalKunjungan: bersihkanTeks(json['tanggal_kunjungan']),
      jumlahPengunjung: bacaIntAman(json['jumlah_pengunjung'], bawaan: 1),
      dibuatPada: bersihkanTeks(json['dibuat_pada']),
    );
  }
}

/// Ringkasan jumlah status reservasi untuk Admin (tanpa angka pendapatan/uang).
class RingkasanReservasiModel {
  final int total;
  final int aktif;
  final int kadaluarsa;

  const RingkasanReservasiModel({
    required this.total,
    required this.aktif,
    required this.kadaluarsa,
  });

  factory RingkasanReservasiModel.dariJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const RingkasanReservasiModel(total: 0, aktif: 0, kadaluarsa: 0);
    }
    final aktif = bacaIntAman(json['aktif']);
    final kadaluarsa = bacaIntAman(json['kadaluarsa']);
    final total = json['total'] != null
        ? bacaIntAman(json['total'])
        : (aktif + kadaluarsa);
    return RingkasanReservasiModel(
      total: total,
      aktif: aktif,
      kadaluarsa: kadaluarsa,
    );
  }
}

/// Statistik Dasbor Admin (3 KPI inti tanpa E-Pass Aktif dan tanpa nominal uang).
class StatistikAdminModel {
  final int jumlahDestinasi;
  final int jumlahPengguna;
  final RingkasanReservasiModel ringkasanReservasi;
  final List<UlasanModel> ulasanTerbaru;
  final List<ReservasiAdminModel> reservasiTerbaru;

  const StatistikAdminModel({
    required this.jumlahDestinasi,
    required this.jumlahPengguna,
    required this.ringkasanReservasi,
    required this.ulasanTerbaru,
    required this.reservasiTerbaru,
  });
}
