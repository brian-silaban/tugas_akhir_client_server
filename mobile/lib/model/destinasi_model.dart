import '../inti/format_wisata.dart';
import 'ulasan_model.dart';

/// Informasi paginasi standar dari REST API Backend JejakSumut.
class PaginasiModel {
  final int halamanSekarang;
  final int batasPerHalaman;
  final int totalData;
  final int totalHalaman;

  const PaginasiModel({
    required this.halamanSekarang,
    required this.batasPerHalaman,
    required this.totalData,
    required this.totalHalaman,
  });

  factory PaginasiModel.dariJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const PaginasiModel(
        halamanSekarang: 1,
        batasPerHalaman: 12,
        totalData: 0,
        totalHalaman: 1,
      );
    }
    return PaginasiModel(
      halamanSekarang: bacaIntAman(
        json['halaman_sekarang'] ?? json['halaman'],
        bawaan: 1,
      ),
      batasPerHalaman: bacaIntAman(
        json['batas_per_halaman'] ?? json['batas'],
        bawaan: 12,
      ),
      totalData: bacaIntAman(json['total_data']),
      totalHalaman: mathMaxSatu(bacaIntAman(json['total_halaman'], bawaan: 1)),
    );
  }

  static int mathMaxSatu(int nilai) => nilai < 1 ? 1 : nilai;
}

/// Foto galeri destinasi wisata.
class GaleriFotoModel {
  final String urlFoto;
  final String keterangan;

  const GaleriFotoModel({
    required this.urlFoto,
    required this.keterangan,
  });

  factory GaleriFotoModel.dariJson(Map<String, dynamic> json) {
    return GaleriFotoModel(
      urlFoto: bersihkanTeks(json['url_foto'] ?? json['url']),
      keterangan: bersihkanTeks(json['keterangan']),
    );
  }
}

/// Model destinasi wisata Sumatera Utara untuk katalog dan halaman detail.
class DestinasiModel {
  final int id;
  final String nama;
  final String slug;
  final String kategori;
  final String slugKategori;
  final String subKategori;
  final String kodeKabupaten;
  final String namaKabupatenKota;
  final String kota;
  final String provinsi;
  final String alamat;
  final double latitude;
  final double longitude;
  final int hargaTiket;
  final String labelHargaTiket;
  final String keteranganTiket;
  final String jamOperasional;
  final String jamBuka;
  final String jamTutup;
  final String deskripsi;
  final String kontak;
  final String noTelp;
  final String email;
  final String websiteSosial;
  final String pengelola;
  final List<String> daftarFasilitas;
  final double rataRating;
  final int jumlahUlasan;
  final String fotoUtama;
  final List<GaleriFotoModel> galeri;
  final List<UlasanModel> ulasanTerbaru;
  final PaginasiModel? paginasiUlasan;
  final double? jarakKm;

  const DestinasiModel({
    required this.id,
    required this.nama,
    required this.slug,
    required this.kategori,
    required this.slugKategori,
    required this.subKategori,
    required this.kodeKabupaten,
    required this.namaKabupatenKota,
    required this.kota,
    required this.provinsi,
    required this.alamat,
    required this.latitude,
    required this.longitude,
    required this.hargaTiket,
    required this.labelHargaTiket,
    required this.keteranganTiket,
    required this.jamOperasional,
    required this.jamBuka,
    required this.jamTutup,
    required this.deskripsi,
    required this.kontak,
    required this.noTelp,
    required this.email,
    required this.websiteSosial,
    required this.pengelola,
    required this.daftarFasilitas,
    required this.rataRating,
    required this.jumlahUlasan,
    required this.fotoUtama,
    required this.galeri,
    required this.ulasanTerbaru,
    this.paginasiUlasan,
    this.jarakKm,
  });

  bool get apakahGratis => hargaTiket <= 0;
  bool get punyaKoordinat => latitude != 0.0 && longitude != 0.0;

  String get wilayahTampil {
    if (namaKabupatenKota.isNotEmpty) {
      return namaKabupatenKota;
    }
    if (kota.isNotEmpty) {
      return kota;
    }
    return 'Sumatera Utara';
  }

  factory DestinasiModel.dariJson(Map<String, dynamic> json) {
    final petaKoordinat = json['koordinat'] is Map<String, dynamic>
        ? json['koordinat'] as Map<String, dynamic>
        : null;
    final koordinatValid = validasiKoordinat(
      json['latitude'] ?? petaKoordinat?['garis_lintang'] ?? json['garis_lintang'],
      json['longitude'] ?? petaKoordinat?['garis_bujur'] ?? json['garis_bujur'],
    );

    final mentahFasilitas = json['daftar_fasilitas'] ?? json['fasilitas_relasi'];
    final daftarFasilitas = <String>[];
    if (mentahFasilitas is List) {
      for (final item in mentahFasilitas) {
        if (item is String && bersihkanTeks(item).isNotEmpty) {
          daftarFasilitas.add(item.trim());
        } else if (item is Map<String, dynamic>) {
          final namaFasilitas = bersihkanTeks(item['nama_fasilitas'] ?? item['nama']);
          if (namaFasilitas.isNotEmpty) {
            daftarFasilitas.add(namaFasilitas);
          }
        }
      }
    }

    final galeri = <GaleriFotoModel>[];
    if (json['galeri'] is List) {
      for (final g in json['galeri'] as List) {
        if (g is Map<String, dynamic>) {
          final modelGaleri = GaleriFotoModel.dariJson(g);
          if (modelGaleri.urlFoto.isNotEmpty) {
            galeri.add(modelGaleri);
          }
        }
      }
    }

    final ulasanTerbaru = <UlasanModel>[];
    if (json['ulasan_terbaru'] is List) {
      for (final u in json['ulasan_terbaru'] as List) {
        if (u is Map<String, dynamic>) {
          ulasanTerbaru.add(UlasanModel.dariJson(u));
        }
      }
    }

    final harga = bacaIntAman(json['harga_tiket']);
    final jamBuka = bersihkanTeks(json['jam_buka']);
    final jamTutup = bersihkanTeks(json['jam_tutup']);
    var jamOperasional = bersihkanTeks(json['jam_operasional']);
    if (jamOperasional.isEmpty && jamBuka.isNotEmpty && jamTutup.isNotEmpty) {
      jamOperasional = '$jamBuka – $jamTutup WIB';
    }

    return DestinasiModel(
      id: bacaIntAman(json['id']),
      nama: bersihkanTeks(json['nama']),
      slug: bersihkanTeks(json['slug']),
      kategori: bersihkanTeks(json['kategori']),
      slugKategori: bersihkanTeks(json['slug_kategori']),
      subKategori: bersihkanTeks(json['sub_kategori']),
      kodeKabupaten: bersihkanTeks(json['kode_kabupaten']),
      namaKabupatenKota: bersihkanTeks(json['nama_kabupaten_kota']),
      kota: bersihkanTeks(json['kota']),
      provinsi: bersihkanTeks(json['provinsi']).isNotEmpty
          ? bersihkanTeks(json['provinsi'])
          : 'Sumatera Utara',
      alamat: bersihkanTeks(json['alamat']),
      latitude: koordinatValid?.lat ?? 0.0,
      longitude: koordinatValid?.lng ?? 0.0,
      hargaTiket: harga,
      labelHargaTiket: bersihkanTeks(json['label_harga_tiket']).isNotEmpty
          ? bersihkanTeks(json['label_harga_tiket'])
          : formatRupiah(harga),
      keteranganTiket: bersihkanTeks(json['keterangan_tiket']),
      jamOperasional: jamOperasional,
      jamBuka: jamBuka,
      jamTutup: jamTutup,
      deskripsi: bersihkanTeks(json['deskripsi']),
      kontak: bersihkanTeks(json['kontak']),
      noTelp: bersihkanTeks(json['no_telp']),
      email: bersihkanTeks(json['email']),
      websiteSosial: bersihkanTeks(json['website_sosial']),
      pengelola: bersihkanTeks(json['pengelola']),
      daftarFasilitas: daftarFasilitas,
      rataRating: bacaDoubleAman(json['rata_rating']),
      jumlahUlasan: bacaIntAman(json['jumlah_ulasan']),
      fotoUtama: bersihkanTeks(json['foto_url'] ?? json['foto_utama']),
      galeri: galeri,
      ulasanTerbaru: ulasanTerbaru,
      paginasiUlasan: json['paginasi_ulasan'] is Map<String, dynamic>
          ? PaginasiModel.dariJson(
              json['paginasi_ulasan'] as Map<String, dynamic>,
            )
          : null,
      jarakKm: json['jarak_km'] != null
          ? bacaDoubleAman(json['jarak_km'])
          : null,
    );
  }
}

/// Model isian formulir destinasi untuk Admin beserta `versi_data` (Optimistic Locking).
class DestinasiAdminFormModel {
  final int id;
  final String nama;
  final String slug;
  final int idKategori;
  final String kodeKabupaten;
  final String subKategori;
  final int hargaTiket;
  final String deskripsi;
  final String alamat;
  final String fotoUtama;
  final String jamBuka;
  final String jamTutup;
  final double garisLintang;
  final double garisBujur;
  final String versiData;

  const DestinasiAdminFormModel({
    required this.id,
    required this.nama,
    required this.slug,
    required this.idKategori,
    required this.kodeKabupaten,
    required this.subKategori,
    required this.hargaTiket,
    required this.deskripsi,
    required this.alamat,
    required this.fotoUtama,
    required this.jamBuka,
    required this.jamTutup,
    required this.garisLintang,
    required this.garisBujur,
    required this.versiData,
  });

  factory DestinasiAdminFormModel.dariJson(Map<String, dynamic> json) {
    return DestinasiAdminFormModel(
      id: bacaIntAman(json['id']),
      nama: bersihkanTeks(json['nama']),
      slug: bersihkanTeks(json['slug']),
      idKategori: bacaIntAman(json['id_kategori']),
      kodeKabupaten: bersihkanTeks(json['kode_kabupaten']),
      subKategori: bersihkanTeks(json['sub_kategori']),
      hargaTiket: bacaIntAman(json['harga_tiket']),
      deskripsi: bersihkanTeks(json['deskripsi']),
      alamat: bersihkanTeks(json['alamat']),
      fotoUtama: bersihkanTeks(json['foto_utama']),
      jamBuka: bersihkanTeks(json['jam_buka']),
      jamTutup: bersihkanTeks(json['jam_tutup']),
      garisLintang: bacaDoubleAman(json['garis_lintang']),
      garisBujur: bacaDoubleAman(json['garis_bujur']),
      versiData: bersihkanTeks(json['versi_data']),
    );
  }
}
