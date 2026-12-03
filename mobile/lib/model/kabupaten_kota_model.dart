import '../inti/format_wisata.dart';

/// Model wilayah kabupaten/kota di Sumatera Utara dari endpoint `/kabupaten-kota`.
class KabupatenKotaModel {
  final String kodeKabupaten;
  final String namaKabupatenKota;
  final String jenisDaerah;
  final int jumlahDestinasi;

  const KabupatenKotaModel({
    required this.kodeKabupaten,
    required this.namaKabupatenKota,
    required this.jenisDaerah,
    required this.jumlahDestinasi,
  });

  factory KabupatenKotaModel.dariJson(Map<String, dynamic> json) {
    return KabupatenKotaModel(
      kodeKabupaten: bersihkanTeks(json['kode_kabupaten']),
      namaKabupatenKota: bersihkanTeks(json['nama_kabupaten_kota']),
      jenisDaerah: bersihkanTeks(json['jenis_daerah']),
      jumlahDestinasi: bacaIntAman(json['jumlah_destinasi']),
    );
  }
}
