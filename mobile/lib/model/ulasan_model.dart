import '../inti/format_wisata.dart';

/// Model ulasan pengunjung destinasi wisata dari endpoint `/ulasan` dan `/admin/ulasan`.
class UlasanModel {
  final int id;
  final int idPengguna;
  final String namaPengguna;
  final int rating;
  final String komentar;
  final String dibuatPada;
  final String namaDestinasi;
  final String slugDestinasi;

  const UlasanModel({
    required this.id,
    required this.idPengguna,
    required this.namaPengguna,
    required this.rating,
    required this.komentar,
    required this.dibuatPada,
    this.namaDestinasi = '',
    this.slugDestinasi = '',
  });

  factory UlasanModel.dariJson(Map<String, dynamic> json) {
    final namaUser = bersihkanTeks(json['nama_pengguna']);
    return UlasanModel(
      id: bacaIntAman(json['id']),
      idPengguna: bacaIntAman(json['id_pengguna']),
      namaPengguna: namaUser.isNotEmpty ? namaUser : 'Wisatawan',
      rating: bacaIntAman(json['rating'], bawaan: 5).clamp(1, 5),
      komentar: bersihkanTeks(json['komentar']),
      dibuatPada: bersihkanTeks(json['dibuat_pada']),
      namaDestinasi: bersihkanTeks(json['nama_destinasi']),
      slugDestinasi: bersihkanTeks(json['slug_destinasi']),
    );
  }
}
