import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Menyimpan dan mengelola alamat server Backend REST API dan Frontend Proxy Mitra.
class KonfigurasiServer extends ChangeNotifier {
  static const String urlApiBackendBawaan =
      'https://api-jejaksumut.vulnera.web.id/api/v1';
  static const String urlFrontendMitraBawaan =
      'https://jejaksumut.vulnera.web.id';

  static const String _kunciUrlBackend = 'jejaksumut_url_api_backend';
  static const String _kunciUrlFrontend = 'jejaksumut_url_frontend_mitra';

  String _urlApiBackend = urlApiBackendBawaan;
  String _urlFrontendMitra = urlFrontendMitraBawaan;

  String get urlApiBackend => _urlApiBackend;
  String get urlFrontendMitra => _urlFrontendMitra;

  /// Memuat konfigurasi URL server dari penyimpanan lokal perangkat.
  Future<void> muatDariPenyimpanan() async {
    final preferensi = await SharedPreferences.getInstance();
    final backendTersimpan = preferensi.getString(_kunciUrlBackend);
    final frontendTersimpan = preferensi.getString(_kunciUrlFrontend);

    if (backendTersimpan != null && backendTersimpan.trim().isNotEmpty) {
      _urlApiBackend = normalisasiUrlBackend(backendTersimpan);
    }
    if (frontendTersimpan != null && frontendTersimpan.trim().isNotEmpty) {
      _urlFrontendMitra = normalisasiUrlDasar(frontendTersimpan);
    }
    notifyListeners();
  }

  /// Menyimpan pembaruan URL server Backend dan Frontend secara persisten.
  Future<void> simpanKonfigurasi({
    required String urlBackend,
    required String urlFrontend,
  }) async {
    _urlApiBackend = normalisasiUrlBackend(urlBackend);
    _urlFrontendMitra = normalisasiUrlDasar(urlFrontend);

    final preferensi = await SharedPreferences.getInstance();
    await preferensi.setString(_kunciUrlBackend, _urlApiBackend);
    await preferensi.setString(_kunciUrlFrontend, _urlFrontendMitra);
    notifyListeners();
  }

  /// Mengembalikan alamat server ke URL cloud produksi bawaan.
  Future<void> kembalikanBawaan() async {
    await simpanKonfigurasi(
      urlBackend: urlApiBackendBawaan,
      urlFrontend: urlFrontendMitraBawaan,
    );
  }

  /// Menghapus garis miring berlebih di akhir URL.
  static String normalisasiUrlDasar(String urlMentah) {
    var hasil = urlMentah.trim();
    while (hasil.endsWith('/')) {
      hasil = hasil.substring(0, hasil.length - 1);
    }
    if (hasil.isEmpty) {
      return urlFrontendMitraBawaan;
    }
    return hasil;
  }

  /// Memastikan URL Backend REST API berakhiran `/api/v1`.
  static String normalisasiUrlBackend(String urlMentah) {
    var hasil = urlMentah.trim();
    while (hasil.endsWith('/')) {
      hasil = hasil.substring(0, hasil.length - 1);
    }
    if (hasil.isEmpty) {
      return urlApiBackendBawaan;
    }
    if (!hasil.endsWith('/api/v1')) {
      hasil = '$hasil/api/v1';
    }
    return hasil;
  }

  /// Mengubah path foto relatif menjadi URL penuh yang dapat dimuat di Android.
  String selesaikanUrlFoto(String? urlMentah) {
    final bersih = (urlMentah ?? '').trim();
    if (bersih.isEmpty ||
        bersih.toLowerCase() == 'null' ||
        bersih.toLowerCase() == 'undefined') {
      return '';
    }
    if (bersih.startsWith('http://') || bersih.startsWith('https://')) {
      return bersih;
    }
    if (bersih.startsWith('/')) {
      return '$_urlFrontendMitra$bersih';
    }
    return '$_urlFrontendMitra/$bersih';
  }
}
