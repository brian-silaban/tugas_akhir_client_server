import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../inti/format_wisata.dart';
import '../inti/konfigurasi_server.dart';
import '../model/mitra_model.dart';

/// Definisi kategori layanan dari 4 kelompok API mitra JejakSumut.
class InfoSumberMitra {
  final String kode;
  final String namaLayanan;

  const InfoSumberMitra(this.kode, this.namaLayanan);
}

const List<InfoSumberMitra> daftarSumberApiMitra = [
  InfoSumberMitra('transportasi', 'Layanan Transportasi'),
  InfoSumberMitra('kuliner', 'Kuliner & Rumah Makan'),
  InfoSumberMitra('penginapan', 'Penginapan & Hotel'),
  InfoSumberMitra('tur_guide', 'Penyedia Tur Guide'),
];

/// Layanan HTTP untuk mengambil data 4 API mitra secara paralel, menghitung rute OSRM,
/// mencari alamat (Nominatim), dan mengecek tarif transportasi via proxy Frontend.
class LayananApiMitra {
  final KonfigurasiServer konfigurasi;
  final http.Client _klien;

  LayananApiMitra({
    required this.konfigurasi,
    http.Client? klien,
  }) : _klien = klien ?? http.Client();

  /// Mengambil rekomendasi dari seluruh 4 API mitra secara paralel dengan isolasi error per API.
  Future<List<KelompokMitraModel>> ambilSemuaMitra({
    required String kota,
    required String namaDestinasi,
    required String alamat,
    required double lat,
    required double lng,
    int batas = 12,
  }) async {
    final daftarFuture = daftarSumberApiMitra.map((info) {
      return _ambilSatuMitraDenganRetry(
        info: info,
        kota: kota,
        namaDestinasi: namaDestinasi,
        alamat: alamat,
        lat: lat,
        lng: lng,
        batas: batas,
      );
    }).toList();

    return Future.wait(daftarFuture);
  }

  Future<KelompokMitraModel> _ambilSatuMitraDenganRetry({
    required InfoSumberMitra info,
    required String kota,
    required String namaDestinasi,
    required String alamat,
    required double lat,
    required double lng,
    required int batas,
  }) async {
    const maksPercobaan = 2;
    for (var percobaan = 1; percobaan <= maksPercobaan; percobaan++) {
      try {
        final uri = Uri.parse(
          '${konfigurasi.urlFrontendMitra}/mitra/rekomendasi/${info.kode}',
        ).replace(
          queryParameters: {
            'kota': kota,
            'nama': namaDestinasi,
            'alamat': alamat,
            'lat': lat.toStringAsFixed(6),
            'lng': lng.toStringAsFixed(6),
            'batas': '$batas',
          },
        );

        final respon = await _klien.get(
          uri,
          headers: const {'Accept': 'application/json'},
        ).timeout(const Duration(seconds: 10));

        if (respon.statusCode >= 500 && percobaan < maksPercobaan) {
          continue;
        }

        final jsonBody = jsonDecode(respon.body);
        if (jsonBody is! Map<String, dynamic>) {
          return KelompokMitraModel(
            kodeMitra: info.kode,
            namaLayanan: info.namaLayanan,
            terhubung: false,
            statusKode: respon.statusCode,
            pesanError: 'Format respons ${info.namaLayanan} tidak valid.',
            daftarItem: const [],
          );
        }

        final data = jsonBody['data'] is Map<String, dynamic>
            ? jsonBody['data'] as Map<String, dynamic>
            : jsonBody;

        final namaLayanan = bersihkanTeks(data['nama_layanan']).isNotEmpty
            ? bersihkanTeks(data['nama_layanan'])
            : info.namaLayanan;
        final terhubung = data['terhubung'] == true || respon.statusCode == 200;
        final statusKode = bacaIntAman(
          data['status_kode'],
          bawaan: respon.statusCode,
        );
        final pesanError = bersihkanTeks(
          data['pesan_error'] ?? jsonBody['pesan'],
        );

        final mentahItem = data['item'] ?? data['daftar_item'] ?? data['data'];
        final daftarNormal = <MitraItemModel>[];

        if (mentahItem is List) {
          for (var i = 0; i < mentahItem.length; i++) {
            final baris = mentahItem[i];
            if (baris is! Map<String, dynamic>) {
              continue;
            }
            final item = MitraItemModel.dariJson(
              json: baris,
              kodeMitra: info.kode,
              namaLayananDefault: namaLayanan,
              indeksUrut: i,
            );
            if (item != null) {
              daftarNormal.add(item);
            }
          }
        }

        if (!terhubung && daftarNormal.isEmpty) {
          return KelompokMitraModel(
            kodeMitra: info.kode,
            namaLayanan: namaLayanan,
            terhubung: false,
            statusKode: statusKode,
            pesanError: pesanError.isNotEmpty
                ? pesanError
                : 'API $namaLayanan sementara tidak dapat dihubungi.',
            daftarItem: const [],
          );
        }

        return KelompokMitraModel(
          kodeMitra: info.kode,
          namaLayanan: namaLayanan,
          terhubung: terhubung,
          statusKode: statusKode,
          pesanError: pesanError,
          daftarItem: daftarNormal,
        );
      } on TimeoutException {
        if (percobaan < maksPercobaan) {
          continue;
        }
        return KelompokMitraModel(
          kodeMitra: info.kode,
          namaLayanan: info.namaLayanan,
          terhubung: false,
          statusKode: 408,
          pesanError: 'Koneksi ke ${info.namaLayanan} habis waktu (timeout).',
          daftarItem: const [],
        );
      } catch (kesalahan) {
        if (percobaan < maksPercobaan) {
          continue;
        }
        return KelompokMitraModel(
          kodeMitra: info.kode,
          namaLayanan: info.namaLayanan,
          terhubung: false,
          statusKode: 500,
          pesanError: 'Gagal memuat ${info.namaLayanan}: $kesalahan',
          daftarItem: const [],
        );
      }
    }

    return KelompokMitraModel(
      kodeMitra: info.kode,
      namaLayanan: info.namaLayanan,
      terhubung: false,
      statusKode: 500,
      pesanError: 'Layanan ${info.namaLayanan} tidak merespons.',
      daftarItem: const [],
    );
  }

  /// Mengambil jalur rute jalan raya multi-moda + rute alternatif.
  /// Mencoba proxy Frontend `/mitra/rute` terlebih dahulu lalu fallback langsung ke OSRM publik.
  Future<HasilRuteModel> ambilRute({
    required double latAsal,
    required double lngAsal,
    required double latTujuan,
    required double lngTujuan,
    String moda = 'mobil',
  }) async {
    final modaAktif = ['mobil', 'motor', 'jalan_kaki'].contains(moda)
        ? moda
        : 'mobil';

    // 1. Coba proxy Frontend JejakSumut jika sudah tersedia di server target
    try {
      final uriProxy = Uri.parse('${konfigurasi.urlFrontendMitra}/mitra/rute')
          .replace(
        queryParameters: {
          'lat_asal': latAsal.toStringAsFixed(6),
          'lng_asal': lngAsal.toStringAsFixed(6),
          'lat_tujuan': latTujuan.toStringAsFixed(6),
          'lng_tujuan': lngTujuan.toStringAsFixed(6),
          'moda': modaAktif,
        },
      );

      final responProxy = await _klien
          .get(uriProxy, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 7));

      if (responProxy.statusCode == 200) {
        final jsonProxy = jsonDecode(responProxy.body);
        if (jsonProxy is Map<String, dynamic> &&
            jsonProxy['status'] == 'berhasil' &&
            jsonProxy['data'] is Map<String, dynamic>) {
          final parsed = _parseResponRuteProxy(
            jsonProxy['data'] as Map<String, dynamic>,
            modaAktif,
          );
          if (parsed != null) {
            return parsed;
          }
        }
      }
    } catch (_) {
      // Lanjutkan ke OSRM langsung apabila proxy mengembalikan 404 atau tidak tersedia
    }

    // 2. Fallback langsung ke OSRM publik (khusus mobile Android tanpa batasan CORS/CSP)
    return _ambilRuteLangsungOsrm(
      latAsal: latAsal,
      lngAsal: lngAsal,
      latTujuan: latTujuan,
      lngTujuan: lngTujuan,
      moda: modaAktif,
    );
  }

  HasilRuteModel? _parseResponRuteProxy(
    Map<String, dynamic> data,
    String modaAktif,
  ) {
    final daftarRute = <OpsiRuteModel>[];
    final mentahDaftar = data['daftar_rute'];

    if (mentahDaftar is List) {
      for (var i = 0; i < mentahDaftar.length; i++) {
        final r = mentahDaftar[i];
        if (r is! Map<String, dynamic>) {
          continue;
        }
        final koordinat = _ubahListKeLatLng(r['koordinat']);
        if (koordinat.length < 2) {
          continue;
        }
        daftarRute.add(
          OpsiRuteModel(
            indeks: i,
            label: bersihkanTeks(r['label']).isNotEmpty
                ? bersihkanTeks(r['label'])
                : (i == 0 ? 'Rute Utama' : 'Alternatif $i'),
            jarakKm: bacaDoubleAman(r['jarak_km']),
            durasiMenit: math.max(1, bacaIntAman(r['durasi_menit'], bawaan: 1)),
            koordinat: koordinat,
          ),
        );
      }
    }

    if (daftarRute.isEmpty) {
      final koordinatUtama = _ubahListKeLatLng(data['koordinat']);
      if (koordinatUtama.length < 2) {
        return null;
      }
      daftarRute.add(
        OpsiRuteModel(
          indeks: 0,
          label: 'Rute Utama',
          jarakKm: bacaDoubleAman(data['jarak_km']),
          durasiMenit: math.max(1, bacaIntAman(data['durasi_menit'], bawaan: 1)),
          koordinat: koordinatUtama,
        ),
      );
    }

    final pesanPeringatan = bersihkanTeks(data['pesan_peringatan']);
    return HasilRuteModel(
      moda: bersihkanTeks(data['moda']).isNotEmpty
          ? bersihkanTeks(data['moda'])
          : modaAktif,
      sumberRute: bersihkanTeks(data['sumber_rute']).isNotEmpty
          ? bersihkanTeks(data['sumber_rute'])
          : 'jalan_raya',
      pesanPeringatan: pesanPeringatan.isNotEmpty ? pesanPeringatan : null,
      daftarRute: daftarRute,
    );
  }

  Future<HasilRuteModel> _ambilRuteLangsungOsrm({
    required double latAsal,
    required double lngAsal,
    required double latTujuan,
    required double lngTujuan,
    required String moda,
  }) async {
    final profil = moda == 'jalan_kaki' ? 'foot' : 'driving';
    final uriOsrm = Uri.parse(
      'https://router.project-osrm.org/route/v1/$profil/'
      '${lngAsal.toStringAsFixed(6)},${latAsal.toStringAsFixed(6)};'
      '${lngTujuan.toStringAsFixed(6)},${latTujuan.toStringAsFixed(6)}'
      '?overview=full&geometries=geojson&alternatives=true&steps=false',
    );

    String sumberGagal = 'gagal_layanan';
    String pesanPeringatan =
        'Server rute jalan raya sedang sibuk. Menampilkan estimasi garis lurus sementara.';

    try {
      final respon = await _klien.get(
        uriOsrm,
        headers: const {
          'Accept': 'application/json',
          'User-Agent': 'JejakSumutMobile/1.0 (Pendidikan Client-Server)',
        },
      ).timeout(const Duration(seconds: 7));

      if (respon.statusCode == 200) {
        final jsonOsrm = jsonDecode(respon.body);
        if (jsonOsrm is Map<String, dynamic> && jsonOsrm['code'] == 'Ok') {
          final routes = jsonOsrm['routes'];
          final daftarRute = <OpsiRuteModel>[];

          if (routes is List) {
            for (final ruteMentah in routes.take(3)) {
              if (ruteMentah is! Map<String, dynamic>) {
                continue;
              }
              final geometri = ruteMentah['geometry'];
              final koordinatMentah =
                  geometri is Map<String, dynamic> ? geometri['coordinates'] : null;
              if (koordinatMentah is! List) {
                continue;
              }

              final titik = <LatLng>[];
              for (final pasangan in koordinatMentah) {
                if (pasangan is List && pasangan.length >= 2) {
                  titik.add(
                    LatLng(
                      bacaDoubleAman(pasangan[1]),
                      bacaDoubleAman(pasangan[0]),
                    ),
                  );
                }
              }
              if (titik.length < 2) {
                continue;
              }

              final jarakKm = double.parse(
                (bacaDoubleAman(ruteMentah['distance']) / 1000.0)
                    .toStringAsFixed(2),
              );
              final durasiMenit = _hitungDurasiMenitModa(
                moda,
                jarakKm,
                bacaDoubleAman(ruteMentah['duration']),
              );

              final indeks = daftarRute.length;
              daftarRute.add(
                OpsiRuteModel(
                  indeks: indeks,
                  label: indeks == 0 ? 'Rute Utama' : 'Alternatif $indeks',
                  jarakKm: jarakKm,
                  durasiMenit: durasiMenit,
                  koordinat: titik,
                ),
              );
            }
          }

          if (daftarRute.isNotEmpty) {
            return HasilRuteModel(
              moda: moda,
              sumberRute: 'jalan_raya',
              pesanPeringatan: null,
              daftarRute: daftarRute,
            );
          }
        }
      } else if (respon.statusCode == 429) {
        sumberGagal = 'kuota_habis';
        pesanPeringatan =
            'Kuota permintaan rute sementara penuh. Menampilkan estimasi garis lurus; gunakan Google Maps untuk navigasi.';
      } else if (respon.statusCode == 400) {
        sumberGagal = 'tidak_tersedia';
        pesanPeringatan =
            'Jalur darat langsung tidak ditemukan (kemungkinan dipisahkan perairan atau di luar jalan).';
      }
    } catch (_) {
      // Gunakan estimasi garis lurus di bawah
    }

    final jarakLurusKm = hitungJarakHaversineKm(
      latAsal,
      lngAsal,
      latTujuan,
      lngTujuan,
    );
    final durasiLurus = _hitungDurasiMenitModa(moda, jarakLurusKm, 0);

    return HasilRuteModel(
      moda: moda,
      sumberRute: sumberGagal,
      pesanPeringatan: pesanPeringatan,
      daftarRute: [
        OpsiRuteModel(
          indeks: 0,
          label: 'Estimasi Garis Lurus',
          jarakKm: jarakLurusKm,
          durasiMenit: durasiLurus,
          koordinat: [LatLng(latAsal, lngAsal), LatLng(latTujuan, lngTujuan)],
        ),
      ],
    );
  }

  int _hitungDurasiMenitModa(
    String moda,
    double jarakKm,
    double durasiOsrmDetik,
  ) {
    if (moda == 'jalan_kaki') {
      if (durasiOsrmDetik > 0 && jarakKm > 0) {
        final kecepatanKmh = jarakKm / (durasiOsrmDetik / 3600.0);
        if (kecepatanKmh <= 8.0) {
          return math.max(1, (durasiOsrmDetik / 60.0).round());
        }
      }
      return math.max(1, ((jarakKm / 4.8) * 60.0).round());
    }
    if (moda == 'motor') {
      if (durasiOsrmDetik > 0) {
        return math.max(1, ((durasiOsrmDetik * 0.85) / 60.0).round());
      }
      return math.max(1, ((jarakKm / 45.0) * 60.0).round());
    }
    if (durasiOsrmDetik > 0) {
      return math.max(1, (durasiOsrmDetik / 60.0).round());
    }
    return math.max(1, ((jarakKm / 40.0) * 60.0).round());
  }

  List<LatLng> _ubahListKeLatLng(dynamic mentah) {
    if (mentah is! List) {
      return const [];
    }
    final hasil = <LatLng>[];
    for (final pasang in mentah) {
      if (pasang is List && pasang.length >= 2) {
        final k = validasiKoordinat(pasang[0], pasang[1]);
        if (k != null) {
          hasil.add(LatLng(k.lat, k.lng));
        }
      }
    }
    return hasil;
  }

  /// Mencari koordinat alamat di Sumatera Utara melalui proxy atau langsung Nominatim.
  Future<List<HasilCariAlamatModel>> cariAlamat(String kataKunci) async {
    final bersih = kataKunci.trim();
    if (bersih.length < 2) {
      return const [];
    }

    // 1. Coba proxy Frontend terlebih dahulu
    try {
      final uriProxy = Uri.parse(
        '${konfigurasi.urlFrontendMitra}/mitra/cari-alamat',
      ).replace(queryParameters: {'q': bersih});
      final respon = await _klien
          .get(uriProxy, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 6));

      if (respon.statusCode == 200) {
        final jsonBody = jsonDecode(respon.body);
        if (jsonBody is Map<String, dynamic> && jsonBody['data'] is List) {
          final hasilProxy = _parseHasilAlamat(jsonBody['data'] as List);
          if (hasilProxy.isNotEmpty) {
            return hasilProxy;
          }
        }
      }
    } catch (_) {
      // Fallback langsung ke Nominatim
    }

    // 2. Fallback langsung ke Nominatim OpenStreetMap
    final uriNominatim = Uri.parse('https://nominatim.openstreetmap.org/search')
        .replace(
      queryParameters: {
        'q': bersih,
        'format': 'json',
        'limit': '5',
        'addressdetails': '1',
        'countrycodes': 'id',
        'viewbox': '97.0,4.5,100.5,0.2',
      },
    );

    final responNominatim = await _klien.get(
      uriNominatim,
      headers: const {
        'Accept': 'application/json',
        'Accept-Language': 'id-ID,id;q=0.9',
        'User-Agent': 'JejakSumutMobile/1.0 (Pendidikan Client-Server)',
      },
    ).timeout(const Duration(seconds: 8));

    if (responNominatim.statusCode != 200) {
      return const [];
    }

    final decoded = jsonDecode(responNominatim.body);
    if (decoded is! List) {
      return const [];
    }
    return _parseHasilAlamat(decoded);
  }

  List<HasilCariAlamatModel> _parseHasilAlamat(List<dynamic> daftar) {
    final hasil = <HasilCariAlamatModel>[];
    for (final item in daftar) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      final koordinat = validasiKoordinat(
        item['lat'],
        item['lng'] ?? item['lon'],
      );
      final nama = bersihkanTeks(item['nama'] ?? item['display_name']);
      if (koordinat != null && nama.isNotEmpty) {
        hasil.add(
          HasilCariAlamatModel(
            nama: nama,
            lat: koordinat.lat,
            lng: koordinat.lng,
          ),
        );
      }
    }
    return hasil;
  }

  /// Mengambil daftar simpul transportasi (bandara, stasiun, terminal) dari mitra Transportasi.
  Future<List<LokasiTransportasiModel>> ambilLokasiTransportasi() async {
    final uri = Uri.parse(
      '${konfigurasi.urlFrontendMitra}/mitra/transportasi/lokasi',
    );
    final respon = await _klien
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));

    final jsonBody = jsonDecode(respon.body);
    if (respon.statusCode != 200 ||
        jsonBody is! Map<String, dynamic> ||
        jsonBody['data'] is! List) {
      final pesan = jsonBody is Map<String, dynamic>
          ? bersihkanTeks(jsonBody['pesan'])
          : '';
      throw Exception(
        pesan.isNotEmpty
            ? pesan
            : 'Gagal memuat simpul transportasi dari mitra.',
      );
    }

    return (jsonBody['data'] as List)
        .whereType<Map<String, dynamic>>()
        .map(LokasiTransportasiModel.dariJson)
        .toList();
  }

  /// Mengambil simulasi estimasi tarif transportasi dari mitra Transportasi.
  Future<HasilCekTarifModel> cekTarifTransportasi({
    required int idAsal,
    required int idTujuan,
    required String jam,
  }) async {
    final uri = Uri.parse(
      '${konfigurasi.urlFrontendMitra}/mitra/transportasi/tarif',
    ).replace(
      queryParameters: {
        'id_asal': '$idAsal',
        'id_tujuan': '$idTujuan',
        'jam': jam,
      },
    );

    final respon = await _klien
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));

    final jsonBody = jsonDecode(respon.body);
    if (respon.statusCode != 200 || jsonBody is! Map<String, dynamic>) {
      final pesan = jsonBody is Map<String, dynamic>
          ? bersihkanTeks(jsonBody['pesan'])
          : '';
      throw Exception(
        pesan.isNotEmpty ? pesan : 'Gagal menghitung tarif transportasi.',
      );
    }

    final data = jsonBody['data'] is Map<String, dynamic>
        ? jsonBody['data'] as Map<String, dynamic>
        : <String, dynamic>{};

    final infoRute = data['rute'] is Map<String, dynamic>
        ? data['rute'] as Map<String, dynamic>
        : <String, dynamic>{};

    final namaRute = bersihkanTeks(
      infoRute['nama_rute'] ??
          '${bersihkanTeks(infoRute['asal'])} → ${bersihkanTeks(infoRute['tujuan'])}',
    );
    final jarak = bersihkanTeks(infoRute['jarak'] ?? infoRute['jarak_km']);

    final pilihanMentah = data['pilihan_transportasi'];
    final daftarPilihan = pilihanMentah is List
        ? pilihanMentah
            .whereType<Map<String, dynamic>>()
            .map(OpsiTarifTransportasiModel.dariJson)
            .toList()
        : <OpsiTarifTransportasiModel>[];

    return HasilCekTarifModel(
      namaRute: namaRute,
      jarak: jarak,
      daftarPilihan: daftarPilihan,
    );
  }
}
