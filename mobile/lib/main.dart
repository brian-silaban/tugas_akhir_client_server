import 'package:flutter/material.dart';

import 'halaman/halaman_utama.dart';
import 'inti/konfigurasi_server.dart';
import 'inti/pengelola_sesi.dart';
import 'inti/tema_jejaksumut.dart';

/// Titik masuk utama aplikasi mobile Android JejakSumut.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final konfigurasiServer = KonfigurasiServer();
  final pengelolaSesi = PengelolaSesi();

  await Future.wait([
    konfigurasiServer.muatDariPenyimpanan(),
    pengelolaSesi.muatSesi(),
  ]);

  runApp(
    AplikasiJejakSumut(
      konfigurasiServer: konfigurasiServer,
      pengelolaSesi: pengelolaSesi,
    ),
  );
}

class AplikasiJejakSumut extends StatelessWidget {
  final KonfigurasiServer konfigurasiServer;
  final PengelolaSesi pengelolaSesi;

  const AplikasiJejakSumut({
    super.key,
    required this.konfigurasiServer,
    required this.pengelolaSesi,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([konfigurasiServer, pengelolaSesi]),
      builder: (context, _) {
        return MaterialApp(
          title: 'JejakSumut',
          debugShowCheckedModeBanner: false,
          theme: buatTemaJejakSumut(),
          home: HalamanUtama(
            konfigurasiServer: konfigurasiServer,
            pengelolaSesi: pengelolaSesi,
          ),
        );
      },
    );
  }
}
