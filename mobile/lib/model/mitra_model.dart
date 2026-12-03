import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../inti/format_wisata.dart';

/// Skema seragam untuk setiap item layanan mitra dari 4 kelompok API mitra.
class MitraItemModel {
  final String kunciGabungan;
  final String id;
  final String nama;
  final String sumber;
  final String namaLayanan;
  final double lat;
  final double lng;
  final String alamat;
  final String kota;
  final String telepon;
  final String jamOperasional;
  final double rating;
  final int jumlahUlasan;
  final List<String> daftarLayanan;
  final String foto;
  final String statusBuka;
  final String catatan;
  final String harga;
  final double? jarakKm;

  const MitraItemModel({
    required this.kunciGabungan,
    required this.id,
    required this.nama,
    required this.sumber,
    required this.namaLayanan,
    required this.lat,
    required this.lng,
    required this.alamat,
    required this.kota,
    required this.telepon,
    required this.jamOperasional,
    required this.rating,
    required this.jumlahUlasan,
    required this.daftarLayanan,
    required this.foto,
    required this.statusBuka,
    required this.catatan,
    required this.harga,
    this.jarakKm,
  });

  LatLng get titik => LatLng(lat, lng);

  bool get apakahSedangBuka {
    final rendah = statusBuka.toLowerCase();
    return rendah.contains('buka') && !rendah.contains('tutup');
  }

  /// Normalisasi respons item dari API mitra manapun ke skema tunggal JejakSumut.
  /// Mengembalikan null apabila koordinat tidak valid dan mencatat log penyebabnya.
  static MitraItemModel? dariJson({
    required Map<String, dynamic> json,
    required String kodeMitra,
    required String namaLayananDefault,
    required int indeksUrut,
  }) {
    final idMentah = bersihkanTeks(json['id'] ?? json['kode'] ?? '${indeksUrut + 1}');
    final nama = bersihkanTeks(
      json['nama'] ?? json['name'] ?? json['title'] ?? 'Mitra $namaLayananDefault',
    );
    final sumber = bersihkanTeks(json['sumber']).isNotEmpty
        ? bersihkanTeks(json['sumber'])
        : kodeMitra;

    final koordinat = validasiKoordinat(
      json['lat'] ?? json['latitude'] ?? json['garis_lintang'],
      json['lng'] ?? json['lon'] ?? json['longitude'] ?? json['garis_bujur'],
    );
    if (koordinat == null) {
      debugPrint(
        '[JejakSumut Mitra] Koordinat tidak valid untuk "$nama" '
        '(sumber: $sumber, lat: ${json['lat'] ?? json['latitude']}, '
        'lng: ${json['lng'] ?? json['lon'] ?? json['longitude']})',
      );
      return null;
    }

    final layananList = <String>[];
    final mentahLayanan = json['layanan'] ?? json['daftar_layanan'];
    if (mentahLayanan is List) {
      for (final item in mentahLayanan) {
        final teks = bersihkanTeks(item);
        if (teks.isNotEmpty) {
          layananList.add(teks);
        }
      }
    } else {
      final teksTunggal = bersihkanTeks(mentahLayanan);
      if (teksTunggal.isNotEmpty) {
        layananList.add(teksTunggal);
      }
    }

    var jam = bersihkanTeks(json['jam_operasional']);
    if (jam.isEmpty) {
      final jamBuka = bersihkanTeks(json['jam_buka']);
      final jamTutup = bersihkanTeks(json['jam_tutup']);
      if (jamBuka.isNotEmpty && jamTutup.isNotEmpty) {
        jam = '$jamBuka – $jamTutup';
      } else if (jamBuka.isNotEmpty) {
        jam = jamBuka;
      }
    }

    final statusMentah = bersihkanTeks(json['status_buka']);
    final jarakMentah = json['jarak_km'];

    return MitraItemModel(
      kunciGabungan: '${sumber}_$idMentah',
      id: idMentah,
      nama: nama,
      sumber: sumber,
      namaLayanan: bersihkanTeks(json['nama_layanan']).isNotEmpty
          ? bersihkanTeks(json['nama_layanan'])
          : namaLayananDefault,
      lat: koordinat.lat,
      lng: koordinat.lng,
      alamat: bersihkanTeks(json['alamat'] ?? json['address'] ?? json['lokasi']),
      kota: bersihkanTeks(json['kota'] ?? json['wilayah']),
      telepon: bersihkanTeks(json['telepon'] ?? json['no_telp'] ?? json['phone']),
      jamOperasional: jam,
      rating: bacaDoubleAman(json['rating']),
      jumlahUlasan: bacaIntAman(json['jumlah_ulasan'] ?? json['ulasan']),
      daftarLayanan: layananList,
      foto: bersihkanTeks(json['foto'] ?? json['foto_url'] ?? json['gambar'] ?? json['logo']),
      statusBuka: statusMentah,
      catatan: bersihkanTeks(json['catatan'] ?? json['deskripsi']),
      harga: bersihkanTeks(json['harga'] ?? json['tarif']),
      jarakKm: jarakMentah != null ? bacaDoubleAman(jarakMentah) : null,
    );
  }

  MitraItemModel salinDenganJarak(double jarakBaruKm) {
    return MitraItemModel(
      kunciGabungan: kunciGabungan,
      id: id,
      nama: nama,
      sumber: sumber,
      namaLayanan: namaLayanan,
      lat: lat,
      lng: lng,
      alamat: alamat,
      kota: kota,
      telepon: telepon,
      jamOperasional: jamOperasional,
      rating: rating,
      jumlahUlasan: jumlahUlasan,
      daftarLayanan: daftarLayanan,
      foto: foto,
      statusBuka: statusBuka,
      catatan: catatan,
      harga: harga,
      jarakKm: jarakBaruKm,
    );
  }
}

/// Hasil pembacaan satu kategori layanan API mitra (terisolasi dari API lain).
class KelompokMitraModel {
  final String kodeMitra;
  final String namaLayanan;
  final bool terhubung;
  final int statusKode;
  final String pesanError;
  final List<MitraItemModel> daftarItem;

  const KelompokMitraModel({
    required this.kodeMitra,
    required this.namaLayanan,
    required this.terhubung,
    required this.statusKode,
    required this.pesanError,
    required this.daftarItem,
  });
}

/// Satu opsi jalur rute antara titik pusat dan mitra.
class OpsiRuteModel {
  final int indeks;
  final String label;
  final double jarakKm;
  final int durasiMenit;
  final List<LatLng> koordinat;

  const OpsiRuteModel({
    required this.indeks,
    required this.label,
    required this.jarakKm,
    required this.durasiMenit,
    required this.koordinat,
  });
}

/// Hasil perhitungan rute multi-moda dan alternatif.
class HasilRuteModel {
  final String moda;
  final String sumberRute;
  final String? pesanPeringatan;
  final List<OpsiRuteModel> daftarRute;

  const HasilRuteModel({
    required this.moda,
    required this.sumberRute,
    required this.pesanPeringatan,
    required this.daftarRute,
  });
}

/// Hasil pencarian alamat / lokasi untuk menentukan titik pusat peta.
class HasilCariAlamatModel {
  final String nama;
  final double lat;
  final double lng;

  const HasilCariAlamatModel({
    required this.nama,
    required this.lat,
    required this.lng,
  });
}

/// Simpul lokasi transportasi (bandara, stasiun, terminal) dari mitra Transportasi.
class LokasiTransportasiModel {
  final int id;
  final String nama;
  final String tipe;
  final String kota;

  const LokasiTransportasiModel({
    required this.id,
    required this.nama,
    required this.tipe,
    required this.kota,
  });

  factory LokasiTransportasiModel.dariJson(Map<String, dynamic> json) {
    return LokasiTransportasiModel(
      id: bacaIntAman(json['id'] ?? json['id_lokasi']),
      nama: bersihkanTeks(json['nama'] ?? json['nama_lokasi']),
      tipe: bersihkanTeks(json['tipe'] ?? json['jenis']),
      kota: bersihkanTeks(json['kota'] ?? json['wilayah']),
    );
  }
}

/// Pilihan rute dan tarif transportasi antar-simpul.
class OpsiTarifTransportasiModel {
  final String namaLayanan;
  final String moda;
  final String jamBerangkat;
  final String durasi;
  final String tarif;
  final String keterangan;

  const OpsiTarifTransportasiModel({
    required this.namaLayanan,
    required this.moda,
    required this.jamBerangkat,
    required this.durasi,
    required this.tarif,
    required this.keterangan,
  });

  factory OpsiTarifTransportasiModel.dariJson(Map<String, dynamic> json) {
    final tarifMentah = json['estimasi_tarif_format'] ??
        json['tarif_terformat'] ??
        json['estimasi_tarif'] ??
        json['tarif'] ??
        json['harga'];
    String tarifTeks = bersihkanTeks(tarifMentah);
    if (tarifMentah is num) {
      tarifTeks = formatRupiah(tarifMentah);
    } else if (int.tryParse(tarifTeks) != null) {
      tarifTeks = formatRupiah(int.parse(tarifTeks));
    } else if (double.tryParse(tarifTeks) != null) {
      tarifTeks = formatRupiah(double.parse(tarifTeks));
    }

    final namaPenyedia = bersihkanTeks(
      json['penyedia'] ??
          json['nama_layanan'] ??
          json['operator'] ??
          json['nama_armada'],
    );

    return OpsiTarifTransportasiModel(
      namaLayanan: namaPenyedia.isNotEmpty ? namaPenyedia : 'Angkutan Wisata',
      moda: bersihkanTeks(
        json['jenis_transport'] ??
            json['moda'] ??
            json['jenis_kendaraan'] ??
            json['jenis'],
      ),
      jamBerangkat: bersihkanTeks(
        json['jam_berlaku'] ??
            json['jam_berangkat'] ??
            json['jadwal'] ??
            json['waktu'],
      ),
      durasi: bersihkanTeks(json['estimasi_durasi'] ?? json['durasi']),
      tarif: tarifTeks,
      keterangan: bersihkanTeks(json['keterangan'] ?? json['catatan']),
    );
  }
}

/// Hasil pengecekan tarif transportasi dari mitra Transportasi.
class HasilCekTarifModel {
  final String namaRute;
  final String jarak;
  final List<OpsiTarifTransportasiModel> daftarPilihan;

  const HasilCekTarifModel({
    required this.namaRute,
    required this.jarak,
    required this.daftarPilihan,
  });

  /// Mengambil nama lokasi yang rapi baik dari objek `{id, nama_lokasi, ...}` maupun string langsung.
  static String ekstrakNamaSimpul(dynamic nilai) {
    if (nilai is Map) {
      return bersihkanTeks(
        nilai['nama_lokasi'] ?? nilai['nama'] ?? nilai['label'],
      );
    }
    return bersihkanTeks(nilai);
  }

  /// Memetakan payload `data` dari endpoint `/mitra/transportasi/tarif`.
  factory HasilCekTarifModel.dariJson(Map<String, dynamic> data) {
    final infoRute = data['rute'] is Map<String, dynamic>
        ? data['rute'] as Map<String, dynamic>
        : <String, dynamic>{};

    final namaRuteLangsung = bersihkanTeks(infoRute['nama_rute']);
    final namaAsal = ekstrakNamaSimpul(infoRute['asal']);
    final namaTujuan = ekstrakNamaSimpul(infoRute['tujuan']);

    String namaRute = namaRuteLangsung;
    if (namaRute.isEmpty && namaAsal.isNotEmpty && namaTujuan.isNotEmpty) {
      namaRute = '$namaAsal → $namaTujuan';
    } else if (namaRute.isEmpty && namaAsal.isNotEmpty) {
      namaRute = namaAsal;
    } else if (namaRute.isEmpty && namaTujuan.isNotEmpty) {
      namaRute = namaTujuan;
    }

    final jarakMentah = bersihkanTeks(
      infoRute['jarak'] ?? infoRute['jarak_km'],
    );
    String jarakTerformat = '';
    if (jarakMentah.isNotEmpty) {
      jarakTerformat = jarakMentah.toLowerCase().contains('km')
          ? jarakMentah
          : '$jarakMentah km';
    }

    final pilihanMentah = data['pilihan_transportasi'];
    final daftarPilihan = pilihanMentah is List
        ? pilihanMentah
            .whereType<Map<String, dynamic>>()
            .map(OpsiTarifTransportasiModel.dariJson)
            .toList()
        : <OpsiTarifTransportasiModel>[];

    return HasilCekTarifModel(
      namaRute: namaRute,
      jarak: jarakTerformat,
      daftarPilihan: daftarPilihan,
    );
  }
}
