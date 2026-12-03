/// Model pengguna terautentikasi dari endpoint `/auth/masuk` atau `/auth/daftar`.
class PenggunaModel {
  final int id;
  final String nama;
  final String email;
  final String peran;
  final String fotoProfil;

  const PenggunaModel({
    required this.id,
    required this.nama,
    required this.email,
    required this.peran,
    required this.fotoProfil,
  });

  factory PenggunaModel.dariJson(Map<String, dynamic> json) {
    return PenggunaModel(
      id: int.tryParse('${json['id'] ?? 0}') ?? 0,
      nama: (json['nama'] ?? '').toString().trim(),
      email: (json['email'] ?? '').toString().trim(),
      peran: (json['peran'] ?? 'member').toString().trim().toLowerCase(),
      fotoProfil: (json['foto_profil'] ?? '').toString().trim(),
    );
  }

  Map<String, dynamic> keJson() {
    return {
      'id': id,
      'nama': nama,
      'email': email,
      'peran': peran,
      'foto_profil': fotoProfil,
    };
  }
}
