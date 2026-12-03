import '../inti/format_wisata.dart';

/// Model kategori wisata Sumatera Utara dari endpoint `/kategori`.
class KategoriModel {
  final int id;
  final String nama;
  final String slug;
  final String deskripsi;
  final int jumlahDestinasi;

  const KategoriModel({
    required this.id,
    required this.nama,
    required this.slug,
    required this.deskripsi,
    required this.jumlahDestinasi,
  });

  factory KategoriModel.dariJson(Map<String, dynamic> json) {
    return KategoriModel(
      id: bacaIntAman(json['id']),
      nama: bersihkanTeks(json['nama']),
      slug: bersihkanTeks(json['slug']),
      deskripsi: bersihkanTeks(json['deskripsi']),
      jumlahDestinasi: bacaIntAman(json['jumlah_destinasi']),
    );
  }
}
