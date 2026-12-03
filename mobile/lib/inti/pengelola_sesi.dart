import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../model/pengguna_model.dart';

/// Mengelola token Bearer dan data profil pengguna yang sedang masuk.
class PengelolaSesi extends ChangeNotifier {
  static const String _kunciToken = 'jejaksumut_token_auth';
  static const String _kunciPengguna = 'jejaksumut_profil_pengguna';

  String? _token;
  PenggunaModel? _pengguna;

  String? get token => _token;
  PenggunaModel? get pengguna => _pengguna;

  bool get sudahMasuk =>
      _token != null && _token!.isNotEmpty && _pengguna != null;

  bool get apakahAdmin =>
      sudahMasuk && _pengguna!.peran.toLowerCase() == 'admin';

  bool get apakahMember =>
      sudahMasuk && _pengguna!.peran.toLowerCase() != 'admin';

  /// Memuat sesi login tersimpan saat aplikasi dibuka.
  Future<void> muatSesi() async {
    final preferensi = await SharedPreferences.getInstance();
    final tokenTersimpan = preferensi.getString(_kunciToken);
    final jsonPengguna = preferensi.getString(_kunciPengguna);

    if (tokenTersimpan != null &&
        tokenTersimpan.isNotEmpty &&
        jsonPengguna != null &&
        jsonPengguna.isNotEmpty) {
      try {
        final peta = jsonDecode(jsonPengguna);
        if (peta is Map<String, dynamic>) {
          _token = tokenTersimpan;
          _pengguna = PenggunaModel.dariJson(peta);
        }
      } catch (_) {
        _token = null;
        _pengguna = null;
      }
    }
    notifyListeners();
  }

  /// Menyimpan token dan data profil pengguna setelah masuk atau mendaftar.
  Future<void> simpanSesi({
    required String token,
    required PenggunaModel pengguna,
  }) async {
    _token = token;
    _pengguna = pengguna;

    final preferensi = await SharedPreferences.getInstance();
    await preferensi.setString(_kunciToken, token);
    await preferensi.setString(_kunciPengguna, jsonEncode(pengguna.keJson()));
    notifyListeners();
  }

  /// Menghapus seluruh sesi autentikasi saat keluar atau token ditolak server (401).
  Future<void> keluar() async {
    _token = null;
    _pengguna = null;

    final preferensi = await SharedPreferences.getInstance();
    await preferensi.remove(_kunciToken);
    await preferensi.remove(_kunciPengguna);
    notifyListeners();
  }
}
