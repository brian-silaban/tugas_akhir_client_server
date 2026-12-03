import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../inti/format_wisata.dart';
import '../inti/konfigurasi_server.dart';
import '../inti/pengelola_sesi.dart';
import '../model/destinasi_model.dart';
import '../model/kabupaten_kota_model.dart';
import '../model/kategori_model.dart';
import '../model/pengguna_model.dart';
import '../model/reservasi_model.dart';
import '../model/ulasan_model.dart';
import 'pengecualian_api.dart';

/// Hasil daftar destinasi beserta informasi paginasinya.
class HasilDaftarDestinasi {
  final List<DestinasiModel> daftarDestinasi;
  final PaginasiModel paginasi;

  const HasilDaftarDestinasi({
    required this.daftarDestinasi,
    required this.paginasi,
  });
}

/// Hasil daftar ulasan beserta metrik rating rata-rata dan paginasinya.
class HasilDaftarUlasan {
  final List<UlasanModel> daftarUlasan;
  final PaginasiModel paginasi;
  final double rataRating;
  final int jumlahUlasan;

  const HasilDaftarUlasan({
    required this.daftarUlasan,
    required this.paginasi,
    required this.rataRating,
    required this.jumlahUlasan,
  });
}

/// Hasil daftar reservasi read-only untuk Admin beserta ringkasan status.
class HasilReservasiAdmin {
  final RingkasanReservasiModel ringkasan;
  final List<ReservasiAdminModel> daftarReservasi;
  final PaginasiModel paginasi;

  const HasilReservasiAdmin({
    required this.ringkasan,
    required this.daftarReservasi,
    required this.paginasi,
  });
}

/// Client HTTP resmi untuk berkomunikasi dengan Backend REST API JejakSumut (CodeIgniter 4 + PostgreSQL).
class LayananApiBackend {
  final KonfigurasiServer konfigurasi;
  final PengelolaSesi pengelolaSesi;
  final http.Client _klien;

  LayananApiBackend({
    required this.konfigurasi,
    required this.pengelolaSesi,
    http.Client? klien,
  }) : _klien = klien ?? http.Client();

  Uri _bangunUri(String jalur, [Map<String, String>? parameterQuery]) {
    final bersihJalur = jalur.startsWith('/') ? jalur : '/$jalur';
    final uriDasar = Uri.parse('${konfigurasi.urlApiBackend}$bersihJalur');
    if (parameterQuery == null || parameterQuery.isEmpty) {
      return uriDasar;
    }
    return uriDasar.replace(queryParameters: parameterQuery);
  }

  Future<Map<String, dynamic>> _kirimPermintaan({
    required String metode,
    required String jalur,
    Map<String, String>? query,
    Map<String, dynamic>? isiJson,
    bool perluAuth = false,
  }) async {
    final uri = _bangunUri(jalur, query);
    final header = <String, String>{
      'Accept': 'application/json',
    };
    if (isiJson != null) {
      header['Content-Type'] = 'application/json';
    }

    final token = pengelolaSesi.token;
    if (perluAuth && token != null && token.isNotEmpty) {
      header['Authorization'] = 'Bearer $token';
    }

    http.Response respon;
    try {
      const batasWaktu = Duration(seconds: 15);
      final isiTeks = isiJson != null ? jsonEncode(isiJson) : null;

      switch (metode.toUpperCase()) {
        case 'GET':
          respon = await _klien.get(uri, headers: header).timeout(batasWaktu);
          break;
        case 'POST':
          respon = await _klien
              .post(uri, headers: header, body: isiTeks)
              .timeout(batasWaktu);
          break;
        case 'PUT':
          respon = await _klien
              .put(uri, headers: header, body: isiTeks)
              .timeout(batasWaktu);
          break;
        case 'PATCH':
          respon = await _klien
              .patch(uri, headers: header, body: isiTeks)
              .timeout(batasWaktu);
          break;
        case 'DELETE':
          respon = await _klien
              .delete(uri, headers: header, body: isiTeks)
              .timeout(batasWaktu);
          break;
        default:
          throw const PengecualianApi(
            kodeStatus: 500,
            pesan: 'Metode HTTP tidak dikenali.',
          );
      }
    } on TimeoutException {
      throw const PengecualianApi(
        kodeStatus: 408,
        pesan: 'Koneksi ke server Backend habis waktu (timeout). Periksa jaringan Anda.',
      );
    } on SocketException {
      throw const PengecualianApi(
        kodeStatus: 503,
        pesan: 'Tidak dapat terhubung ke server Backend JejakSumut.',
      );
    } catch (kesalahan) {
      throw PengecualianApi(
        kodeStatus: 500,
        pesan: 'Terjadi gangguan jaringan: $kesalahan',
      );
    }

    Map<String, dynamic> dataJson = {};
    try {
      final hasilDecode = jsonDecode(respon.body);
      if (hasilDecode is Map<String, dynamic>) {
        dataJson = hasilDecode;
      }
    } catch (_) {
      dataJson = {};
    }

    if (respon.statusCode >= 200 && respon.statusCode < 300) {
      return dataJson;
    }

    if (respon.statusCode == 401 && perluAuth) {
      await pengelolaSesi.keluar();
    }

    final pesanServer = bersihkanTeks(dataJson['pesan'] ?? dataJson['message']);
    final detailValidasi = dataJson['data'] is Map<String, dynamic>
        ? dataJson['data'] as Map<String, dynamic>
        : (dataJson['errors'] is Map<String, dynamic>
            ? dataJson['errors'] as Map<String, dynamic>
            : null);

    throw PengecualianApi(
      kodeStatus: respon.statusCode,
      pesan: pesanServer.isNotEmpty
          ? pesanServer
          : 'Permintaan gagal dengan kode HTTP ${respon.statusCode}.',
      detailValidasi: detailValidasi,
    );
  }

  /// Menguji apakah server Backend REST API dapat dijangkau dan merespons valid.
  Future<bool> cekKoneksiServer() async {
    try {
      final respon = await _kirimPermintaan(metode: 'GET', jalur: '/kategori');
      return respon['status'] == 'berhasil' || respon['data'] is List;
    } catch (_) {
      return false;
    }
  }

  /// Mengambil daftar kategori wisata Sumatera Utara.
  Future<List<KategoriModel>> ambilDaftarKategori() async {
    final respon = await _kirimPermintaan(metode: 'GET', jalur: '/kategori');
    final mentah = respon['data'];
    if (mentah is! List) {
      return [];
    }
    return mentah
        .whereType<Map<String, dynamic>>()
        .map(KategoriModel.dariJson)
        .toList();
  }

  /// Mengambil daftar kabupaten/kota Sumatera Utara beserta jumlah destinasinya.
  Future<List<KabupatenKotaModel>> ambilDaftarKabupatenKota() async {
    final respon = await _kirimPermintaan(
      metode: 'GET',
      jalur: '/kabupaten-kota',
    );
    final mentah = respon['data'];
    if (mentah is! List) {
      return [];
    }
    return mentah
        .whereType<Map<String, dynamic>>()
        .map(KabupatenKotaModel.dariJson)
        .toList();
  }

  /// Mengambil daftar destinasi wisata dengan filter, pencarian, pengurutan, dan paginasi.
  Future<HasilDaftarDestinasi> ambilDaftarDestinasi({
    String kataKunci = '',
    String slugKategori = '',
    String kodeKabupaten = '',
    int? hargaMaksimal,
    String urutan = '',
    String daftarSlug = '',
    int halaman = 1,
    int batas = 12,
  }) async {
    final query = <String, String>{
      'halaman': '$halaman',
      'batas': '$batas',
    };
    if (kataKunci.trim().isNotEmpty) {
      query['kata_kunci'] = kataKunci.trim();
    }
    if (slugKategori.trim().isNotEmpty) {
      query['kategori'] = slugKategori.trim();
    }
    if (kodeKabupaten.trim().isNotEmpty) {
      query['kode_kabupaten'] = kodeKabupaten.trim();
    }
    if (hargaMaksimal != null && hargaMaksimal >= 0) {
      query['harga_maksimal'] = '$hargaMaksimal';
    }
    if (urutan.trim().isNotEmpty) {
      query['urutan'] = urutan.trim();
    }
    if (daftarSlug.trim().isNotEmpty) {
      query['daftar_slug'] = daftarSlug.trim();
    }

    final respon = await _kirimPermintaan(
      metode: 'GET',
      jalur: '/destinasi',
      query: query,
    );

    final daftarMentah = respon['data'];
    final daftarDestinasi = daftarMentah is List
        ? daftarMentah
            .whereType<Map<String, dynamic>>()
            .map(DestinasiModel.dariJson)
            .toList()
        : <DestinasiModel>[];

    final paginasi = PaginasiModel.dariJson(
      respon['paginasi'] is Map<String, dynamic>
          ? respon['paginasi'] as Map<String, dynamic>
          : null,
    );

    return HasilDaftarDestinasi(
      daftarDestinasi: daftarDestinasi,
      paginasi: paginasi,
    );
  }

  /// Mengambil detail lengkap satu destinasi berdasarkan slug atau ID.
  Future<DestinasiModel> ambilDetailDestinasi(
    String slugAtauId, {
    int halamanUlasan = 1,
    int batasUlasan = 5,
  }) async {
    final respon = await _kirimPermintaan(
      metode: 'GET',
      jalur: '/destinasi/$slugAtauId',
      query: {
        'halaman_ulasan': '$halamanUlasan',
        'batas_ulasan': '$batasUlasan',
      },
    );

    final data = respon['data'];
    if (data is! Map<String, dynamic>) {
      throw const PengecualianApi(
        kodeStatus: 404,
        pesan: 'Data destinasi tidak ditemukan.',
      );
    }
    return DestinasiModel.dariJson(data);
  }

  /// Mengambil daftar ulasan untuk destinasi tertentu dengan paginasi.
  Future<HasilDaftarUlasan> ambilUlasanDestinasi(
    int idDestinasi, {
    int halaman = 1,
    int batas = 5,
  }) async {
    final respon = await _kirimPermintaan(
      metode: 'GET',
      jalur: '/ulasan',
      query: {
        'id_destinasi': '$idDestinasi',
        'halaman': '$halaman',
        'batas': '$batas',
      },
    );

    final mentah = respon['data'];
    final daftarUlasan = mentah is List
        ? mentah
            .whereType<Map<String, dynamic>>()
            .map(UlasanModel.dariJson)
            .toList()
        : <UlasanModel>[];

    return HasilDaftarUlasan(
      daftarUlasan: daftarUlasan,
      paginasi: PaginasiModel.dariJson(
        respon['paginasi'] is Map<String, dynamic>
            ? respon['paginasi'] as Map<String, dynamic>
            : null,
      ),
      rataRating: bacaDoubleAman(respon['rata_rating']),
      jumlahUlasan: bacaIntAman(respon['jumlah_ulasan']),
    );
  }

  /// Masuk sebagai Member atau Admin ke Backend REST API.
  Future<PenggunaModel> masuk({
    required String email,
    required String kataSandi,
  }) async {
    final respon = await _kirimPermintaan(
      metode: 'POST',
      jalur: '/auth/masuk',
      isiJson: {
        'email': email.trim(),
        'kata_sandi': kataSandi,
      },
    );

    final data = respon['data'] as Map<String, dynamic>? ?? {};
    final penggunaMap = data['pengguna'] as Map<String, dynamic>?;
    final token = bersihkanTeks(data['token']);

    if (penggunaMap == null || token.isEmpty) {
      throw const PengecualianApi(
        kodeStatus: 500,
        pesan: 'Respons login dari server tidak lengkap.',
      );
    }

    final pengguna = PenggunaModel.dariJson(penggunaMap);
    await pengelolaSesi.simpanSesi(token: token, pengguna: pengguna);
    return pengguna;
  }

  /// Mendaftar akun wisatawan baru lalu menyimpannya ke sesi bila token tersedia.
  Future<String> daftar({
    required String nama,
    required String email,
    required String kataSandi,
    required String konfirmasiKataSandi,
  }) async {
    final respon = await _kirimPermintaan(
      metode: 'POST',
      jalur: '/auth/daftar',
      isiJson: {
        'nama': nama.trim(),
        'email': email.trim(),
        'kata_sandi': kataSandi,
        'konfirmasi_kata_sandi': konfirmasiKataSandi,
      },
    );

    final data = respon['data'] as Map<String, dynamic>? ?? {};
    final penggunaMap = data['pengguna'] as Map<String, dynamic>?;
    final token = bersihkanTeks(data['token']);

    if (penggunaMap != null && token.isNotEmpty) {
      await pengelolaSesi.simpanSesi(
        token: token,
        pengguna: PenggunaModel.dariJson(penggunaMap),
      );
    }

    return bersihkanTeks(respon['pesan']).isNotEmpty
        ? bersihkanTeks(respon['pesan'])
        : 'Pendaftaran berhasil.';
  }

  /// Mengganti kata sandi akun yang sedang masuk (atau memakai email bila di luar sesi).
  Future<String> gantiSandi({
    required String kataSandiLama,
    required String kataSandiBaru,
    required String konfirmasiKataSandi,
    String? email,
  }) async {
    final isi = <String, dynamic>{
      'kata_sandi_lama': kataSandiLama,
      'kata_sandi_baru': kataSandiBaru,
      'konfirmasi_kata_sandi': konfirmasiKataSandi,
    };
    if (email != null && email.trim().isNotEmpty) {
      isi['email'] = email.trim();
    }

    final respon = await _kirimPermintaan(
      metode: 'POST',
      jalur: '/auth/ganti-sandi',
      isiJson: isi,
      perluAuth: pengelolaSesi.sudahMasuk,
    );

    // Perbarui token sesi aktif agar token baru tetap dipakai setelah sandi berubah
    final data = respon['data'];
    if (pengelolaSesi.sudahMasuk &&
        pengelolaSesi.pengguna != null &&
        data is Map<String, dynamic>) {
      final tokenBaru = bersihkanTeks(data['token_baru']);
      if (tokenBaru.isNotEmpty) {
        await pengelolaSesi.simpanSesi(
          token: tokenBaru,
          pengguna: pengelolaSesi.pengguna!,
        );
      }
    }

    return bersihkanTeks(respon['pesan']).isNotEmpty
        ? bersihkanTeks(respon['pesan'])
        : 'Kata sandi berhasil diperbarui.';
  }

  /// Mengambil daftar destinasi favorit pengguna yang sedang masuk.
  Future<List<DestinasiModel>> ambilDaftarFavorit(int idPengguna) async {
    final respon = await _kirimPermintaan(
      metode: 'GET',
      jalur: '/favorit',
      query: {'id_pengguna': '$idPengguna'},
      perluAuth: true,
    );

    final mentah = respon['data'];
    if (mentah is! List) {
      return [];
    }
    return mentah
        .whereType<Map<String, dynamic>>()
        .map(DestinasiModel.dariJson)
        .toList();
  }

  /// Mengecek apakah satu destinasi sudah berada dalam daftar favorit pengguna.
  Future<bool> cekStatusFavorit(int idPengguna, int idDestinasi) async {
    final respon = await _kirimPermintaan(
      metode: 'GET',
      jalur: '/favorit',
      query: {
        'id_pengguna': '$idPengguna',
        'id_destinasi': '$idDestinasi',
      },
      perluAuth: true,
    );
    return respon['difavorit'] == true;
  }

  /// Menambah atau menghapus destinasi dari favorit pengguna.
  Future<bool> ubahFavorit(int idPengguna, int idDestinasi) async {
    final respon = await _kirimPermintaan(
      metode: 'POST',
      jalur: '/favorit/ubah',
      isiJson: {
        'id_pengguna': idPengguna,
        'id_destinasi': idDestinasi,
      },
      perluAuth: true,
    );
    return respon['difavorit'] == true;
  }

  /// Mengambil daftar tiket/pemesanan milik Member.
  Future<List<ReservasiModel>> ambilDaftarPemesananMember(int idPengguna) async {
    final respon = await _kirimPermintaan(
      metode: 'GET',
      jalur: '/pemesanan',
      query: {'id_pengguna': '$idPengguna'},
      perluAuth: true,
    );

    final mentah = respon['data'];
    if (mentah is! List) {
      return [];
    }
    return mentah
        .whereType<Map<String, dynamic>>()
        .map(ReservasiModel.dariJson)
        .toList();
  }

  /// Mengambil detail satu E-Pass digital berdasarkan ID atau kode pemesanan.
  Future<ReservasiModel> ambilDetailPemesanan(String kodeAtauId) async {
    final respon = await _kirimPermintaan(
      metode: 'GET',
      jalur: '/pemesanan/$kodeAtauId',
      perluAuth: true,
    );

    final data = respon['data'];
    if (data is! Map<String, dynamic>) {
      throw const PengecualianApi(
        kodeStatus: 404,
        pesan: 'Data E-Pass pemesanan tidak ditemukan.',
      );
    }
    return ReservasiModel.dariJson(data);
  }

  /// Membuat pemesanan tiket baru (hanya untuk destinasi berbayar).
  Future<ReservasiModel> buatPemesanan({
    required int idPengguna,
    required int idDestinasi,
    required String tanggalKunjungan,
    required int jumlahPengunjung,
  }) async {
    final respon = await _kirimPermintaan(
      metode: 'POST',
      jalur: '/pemesanan',
      isiJson: {
        'id_pengguna': idPengguna,
        'id_destinasi': idDestinasi,
        'tanggal_kunjungan': tanggalKunjungan,
        'jumlah_pengunjung': jumlahPengunjung,
      },
      perluAuth: true,
    );

    final data = respon['data'];
    if (data is! Map<String, dynamic>) {
      throw const PengecualianApi(
        kodeStatus: 500,
        pesan: 'Respons pemesanan tiket tidak valid.',
      );
    }
    return ReservasiModel.dariJson(data);
  }

  /// Membatalkan tiket aktif milik Member menggunakan ID atau kode pemesanan.
  Future<String> batalkanPemesanan(
    int idPemesanan, {
    String? kodePemesanan,
  }) async {
    final kodeBersih = (kodePemesanan ?? '').trim();
    final String referensi;
    if (idPemesanan > 0) {
      referensi = '$idPemesanan';
    } else if (kodeBersih.isNotEmpty) {
      referensi = kodeBersih;
    } else {
      throw const PengecualianApi(
        kodeStatus: 400,
        pesan: 'Referensi tiket tidak valid untuk dibatalkan.',
      );
    }

    final isiPermintaan = <String, dynamic>{};
    final penggunaAktif = pengelolaSesi.pengguna;
    if (penggunaAktif != null && penggunaAktif.id > 0) {
      isiPermintaan['id_pengguna'] = penggunaAktif.id;
    }

    final respon = await _kirimPermintaan(
      metode: 'PATCH',
      jalur: '/pemesanan/$referensi/batal',
      isiJson: isiPermintaan,
      perluAuth: true,
    );
    return bersihkanTeks(respon['pesan']).isNotEmpty
        ? bersihkanTeks(respon['pesan'])
        : 'Pemesanan tiket berhasil dibatalkan.';
  }

  /// Mengirim ulasan baru oleh Member yang sudah masuk.
  Future<String> kirimUlasan({
    required int idPengguna,
    required int idDestinasi,
    required int rating,
    required String komentar,
  }) async {
    final respon = await _kirimPermintaan(
      metode: 'POST',
      jalur: '/ulasan',
      isiJson: {
        'id_pengguna': idPengguna,
        'id_destinasi': idDestinasi,
        'rating': rating,
        'komentar': komentar.trim(),
      },
      perluAuth: true,
    );
    return bersihkanTeks(respon['pesan']).isNotEmpty
        ? bersihkanTeks(respon['pesan'])
        : 'Ulasan berhasil dikirim.';
  }

  /// Mengambil statistik dasbor Admin (3 KPI inti tanpa E-Pass Aktif dan tanpa nominal uang).
  Future<StatistikAdminModel> ambilStatistikAdmin() async {
    final respon = await _kirimPermintaan(
      metode: 'GET',
      jalur: '/admin/statistik',
      perluAuth: true,
    );

    final data = respon['data'] is Map<String, dynamic>
        ? respon['data'] as Map<String, dynamic>
        : <String, dynamic>{};

    final ulasanMentah = data['ulasan_terbaru'];
    final ulasanTerbaru = ulasanMentah is List
        ? ulasanMentah
            .whereType<Map<String, dynamic>>()
            .map(UlasanModel.dariJson)
            .toList()
        : <UlasanModel>[];

    RingkasanReservasiModel ringkasan;
    if (data['ringkasan_reservasi'] is Map<String, dynamic>) {
      ringkasan = RingkasanReservasiModel.dariJson(
        data['ringkasan_reservasi'] as Map<String, dynamic>,
      );
    } else {
      // Fallback bila server cloud masih mengembalikan jumlah_pemesanan lama
      ringkasan = RingkasanReservasiModel(
        total: bacaIntAman(data['total_reservasi'] ?? data['jumlah_pemesanan']),
        aktif: bacaIntAman(data['pemesanan_aktif']),
        kadaluarsa: bacaIntAman(data['pemesanan_kadaluarsa']),
      );
    }

    // Ambil 5 data reservasi terbaru sebagai ringkasan read-only di dasbor
    var daftarReservasiTerbaru = <ReservasiAdminModel>[];
    try {
      final hasilReservasi = await ambilDaftarReservasiAdmin(
        batas: 5,
        halaman: 1,
      );
      daftarReservasiTerbaru = hasilReservasi.daftarReservasi;
      if (ringkasan.total == 0 && hasilReservasi.ringkasan.total > 0) {
        ringkasan = hasilReservasi.ringkasan;
      }
    } catch (_) {
      // Abaikan bila daftar reservasi tidak sempat dimuat bersamaan
    }

    return StatistikAdminModel(
      jumlahDestinasi: bacaIntAman(data['jumlah_destinasi']),
      jumlahPengguna: bacaIntAman(data['jumlah_pengguna']),
      ringkasanReservasi: ringkasan,
      ulasanTerbaru: ulasanTerbaru,
      reservasiTerbaru: daftarReservasiTerbaru,
    );
  }

  /// Mengambil daftar data reservasi read-only untuk Admin dengan pencarian, filter, dan pengurutan.
  Future<HasilReservasiAdmin> ambilDaftarReservasiAdmin({
    String status = '',
    String cari = '',
    String urut = 'terbaru',
    int halaman = 1,
    int batas = 15,
  }) async {
    final query = <String, String>{
      'halaman': '$halaman',
      'batas': '$batas',
      'urut': urut,
    };
    if (status.isNotEmpty) {
      query['status'] = status;
    }
    if (cari.trim().isNotEmpty) {
      query['cari'] = cari.trim();
    }

    final respon = await _kirimPermintaan(
      metode: 'GET',
      jalur: '/admin/pemesanan',
      query: query,
      perluAuth: true,
    );

    final dataMentah = respon['data'];
    List<ReservasiAdminModel> daftar = [];
    RingkasanReservasiModel? ringkasan;
    PaginasiModel? paginasi;

    if (dataMentah is Map<String, dynamic>) {
      final daftarMentah = dataMentah['daftar'] ?? dataMentah['data'];
      if (daftarMentah is List) {
        daftar = daftarMentah
            .whereType<Map<String, dynamic>>()
            .map(ReservasiAdminModel.dariJson)
            .toList();
      }
      if (dataMentah['ringkasan'] is Map<String, dynamic>) {
        ringkasan = RingkasanReservasiModel.dariJson(
          dataMentah['ringkasan'] as Map<String, dynamic>,
        );
      }
      if (dataMentah['paginasi'] is Map<String, dynamic>) {
        paginasi = PaginasiModel.dariJson(
          dataMentah['paginasi'] as Map<String, dynamic>,
        );
      }
    } else if (dataMentah is List) {
      // Fallback jika server mengembalikan list langsung di field data
      daftar = dataMentah
          .whereType<Map<String, dynamic>>()
          .map(ReservasiAdminModel.dariJson)
          .toList();
    }

    if (ringkasan == null) {
      final aktif = daftar.where((item) => item.apakahAktif).length;
      final kadaluarsa = daftar.length - aktif;
      ringkasan = RingkasanReservasiModel(
        total: daftar.length,
        aktif: aktif,
        kadaluarsa: kadaluarsa,
      );
    }

    paginasi ??= PaginasiModel.dariJson(
      respon['paginasi'] is Map<String, dynamic>
          ? respon['paginasi'] as Map<String, dynamic>
          : null,
    );

    // Pastikan filter client tetap konsisten memakai aturan Aktif/Kadaluarsa tunggal
    if (status == 'aktif') {
      daftar = daftar.where((item) => item.apakahAktif).toList();
    } else if (status == 'kadaluarsa') {
      daftar = daftar.where((item) => !item.apakahAktif).toList();
    }

    return HasilReservasiAdmin(
      ringkasan: ringkasan,
      daftarReservasi: daftar,
      paginasi: paginasi,
    );
  }

  /// Mengambil daftar seluruh ulasan untuk modul moderasi Admin.
  Future<HasilDaftarUlasan> ambilDaftarUlasanAdmin({int halaman = 1}) async {
    final respon = await _kirimPermintaan(
      metode: 'GET',
      jalur: '/admin/ulasan',
      query: {'halaman': '$halaman'},
      perluAuth: true,
    );

    final data = respon['data'];
    List<dynamic> daftarMentah = [];
    Map<String, dynamic>? paginasiMap =
        respon['paginasi'] is Map<String, dynamic>
            ? respon['paginasi'] as Map<String, dynamic>
            : null;

    if (data is List) {
      daftarMentah = data;
    } else if (data is Map<String, dynamic>) {
      if (data['daftar'] is List) {
        daftarMentah = data['daftar'] as List;
      } else if (data['data'] is List) {
        daftarMentah = data['data'] as List;
      }
      if (data['paginasi'] is Map<String, dynamic>) {
        paginasiMap = data['paginasi'] as Map<String, dynamic>;
      }
    }

    final daftarUlasan = daftarMentah
        .whereType<Map<String, dynamic>>()
        .map(UlasanModel.dariJson)
        .toList();

    return HasilDaftarUlasan(
      daftarUlasan: daftarUlasan,
      paginasi: PaginasiModel.dariJson(paginasiMap),
      rataRating: 0,
      jumlahUlasan: daftarUlasan.length,
    );
  }

  /// Menghapus ulasan tertentu oleh Admin.
  Future<String> hapusUlasanAdmin(int idUlasan) async {
    final respon = await _kirimPermintaan(
      metode: 'DELETE',
      jalur: '/ulasan/$idUlasan',
      perluAuth: true,
    );
    return bersihkanTeks(respon['pesan']).isNotEmpty
        ? bersihkanTeks(respon['pesan'])
        : 'Ulasan berhasil dihapus.';
  }

  /// Mengambil data detail destinasi + `versi_data` untuk formulir edit Admin.
  Future<DestinasiAdminFormModel> ambilDetailDestinasiAdmin(
    int idDestinasi,
  ) async {
    final respon = await _kirimPermintaan(
      metode: 'GET',
      jalur: '/admin/destinasi/$idDestinasi',
      perluAuth: true,
    );
    final data = respon['data'];
    if (data is! Map<String, dynamic>) {
      throw const PengecualianApi(
        kodeStatus: 404,
        pesan: 'Data formulir destinasi tidak ditemukan.',
      );
    }
    return DestinasiAdminFormModel.dariJson(data);
  }

  /// Menambahkan destinasi wisata baru oleh Admin.
  Future<String> tambahDestinasiAdmin(Map<String, dynamic> payload) async {
    final respon = await _kirimPermintaan(
      metode: 'POST',
      jalur: '/destinasi',
      isiJson: payload,
      perluAuth: true,
    );
    return bersihkanTeks(respon['pesan']).isNotEmpty
        ? bersihkanTeks(respon['pesan'])
        : 'Destinasi berhasil ditambahkan.';
  }

  /// Memperbarui data destinasi wisata dengan proteksi `versi_data` (Optimistic Locking).
  Future<String> ubahDestinasiAdmin(
    int idDestinasi,
    Map<String, dynamic> payload,
  ) async {
    final respon = await _kirimPermintaan(
      metode: 'PUT',
      jalur: '/destinasi/$idDestinasi',
      isiJson: payload,
      perluAuth: true,
    );
    return bersihkanTeks(respon['pesan']).isNotEmpty
        ? bersihkanTeks(respon['pesan'])
        : 'Destinasi berhasil diperbarui.';
  }

  /// Menghapus destinasi wisata oleh Admin (ditolak 409 jika punya riwayat pemesanan).
  Future<String> hapusDestinasiAdmin(int idDestinasi) async {
    final respon = await _kirimPermintaan(
      metode: 'DELETE',
      jalur: '/destinasi/$idDestinasi',
      perluAuth: true,
    );
    return bersihkanTeks(respon['pesan']).isNotEmpty
        ? bersihkanTeks(respon['pesan'])
        : 'Destinasi berhasil dihapus.';
  }
}
