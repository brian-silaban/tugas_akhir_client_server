import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:jejaksumut_mobile/inti/konfigurasi_server.dart';
import 'package:jejaksumut_mobile/inti/pengelola_sesi.dart';
import 'package:jejaksumut_mobile/layanan/layanan_api_backend.dart';
import 'package:jejaksumut_mobile/model/pengguna_model.dart';

void main() {
  test(
    'gantiSandi memperbarui token sesi ketika backend mengembalikan token_baru',
    () async {
      SharedPreferences.setMockInitialValues({});

      final pengelolaSesi = PengelolaSesi();
      const penggunaAwal = PenggunaModel(
        id: 2,
        nama: 'Raka Wisatawan',
        email: 'raka@jejaksumut.id',
        peran: 'member',
        fotoProfil: '',
      );
      await pengelolaSesi.simpanSesi(
        token: 'token-lama-123',
        pengguna: penggunaAwal,
      );

      String? headerOtorisasiTerkirim;
      final klienPalsu = MockClient((permintaan) async {
        headerOtorisasiTerkirim = permintaan.headers['Authorization'];
        return http.Response(
          jsonEncode({
            'status': 'berhasil',
            'pesan': 'Kata sandi berhasil diperbarui.',
            'data': {
              'peran': 'member',
              'token_baru': 'token-baru-456',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final layananApi = LayananApiBackend(
        konfigurasi: KonfigurasiServer(),
        pengelolaSesi: pengelolaSesi,
        klien: klienPalsu,
      );

      final pesanHasil = await layananApi.gantiSandi(
        kataSandiLama: 'sandilama123',
        kataSandiBaru: 'sandibaru123',
        konfirmasiKataSandi: 'sandibaru123',
      );

      expect(headerOtorisasiTerkirim, 'Bearer token-lama-123');
      expect(pesanHasil, 'Kata sandi berhasil diperbarui.');
      expect(pengelolaSesi.token, 'token-baru-456');
      expect(pengelolaSesi.pengguna?.email, 'raka@jejaksumut.id');
    },
  );
}
