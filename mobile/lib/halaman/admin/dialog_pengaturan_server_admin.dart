import 'package:flutter/material.dart';

import '../../inti/konfigurasi_server.dart';
import '../../inti/tema_jejaksumut.dart';
import '../../layanan/layanan_api_backend.dart';

/// Menampilkan dialog Pengaturan Server API & Mitra khusus untuk Panel Admin.
/// Mengembalikan `true` apabila konfigurasi server berhasil disimpan.
Future<bool> tampilkanDialogPengaturanServerAdmin({
  required BuildContext context,
  required KonfigurasiServer konfigurasiServer,
  required LayananApiBackend layananBackend,
}) async {
  final kontrolBackend = TextEditingController(
    text: konfigurasiServer.urlApiBackend,
  );
  final kontrolFrontend = TextEditingController(
    text: konfigurasiServer.urlFrontendMitra,
  );

  String? statusTes;
  bool sedangTes = false;
  bool konfigurasiDisimpan = false;

  try {
    final hasil = await showDialog<bool>(
      context: context,
      builder: (konteksDialog) {
        return StatefulBuilder(
          builder: (konteksState, setDialogState) {
            return AlertDialog(
              title: const Text('Pengaturan Server API & Mitra'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: kontrolBackend,
                      decoration: const InputDecoration(
                        labelText: 'URL Backend REST API',
                        hintText: 'https://api-jejaksumut.vulnera.web.id/api/v1',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: kontrolFrontend,
                      decoration: const InputDecoration(
                        labelText: 'URL Frontend / Proxy Mitra',
                        hintText: 'https://jejaksumut.vulnera.web.id',
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (statusTes != null)
                      Text(
                        statusTes!,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: statusTes!.startsWith('Terhubung')
                              ? WarnaJejakSumut.aktifTeks
                              : WarnaJejakSumut.kadaluarsaTeks,
                        ),
                      ),
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        TextButton(
                          onPressed: sedangTes
                              ? null
                              : () {
                                  kontrolBackend.text =
                                      KonfigurasiServer.urlApiBackendBawaan;
                                  kontrolFrontend.text =
                                      KonfigurasiServer.urlFrontendMitraBawaan;
                                },
                          child: const Text('Default Cloud'),
                        ),
                        OutlinedButton(
                          onPressed: sedangTes
                              ? null
                              : () async {
                                  setDialogState(() {
                                    sedangTes = true;
                                    statusTes = null;
                                  });
                                  await konfigurasiServer.simpanKonfigurasi(
                                    urlBackend: kontrolBackend.text,
                                    urlFrontend: kontrolFrontend.text,
                                  );
                                  final terhubung = await layananBackend
                                      .cekKoneksiServer();
                                  if (!konteksDialog.mounted) {
                                    return;
                                  }
                                  setDialogState(() {
                                    sedangTes = false;
                                    statusTes = terhubung
                                        ? 'Terhubung dengan baik ke server Backend.'
                                        : 'Gagal menghubungi server Backend.';
                                  });
                                },
                          child: sedangTes
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Tes Koneksi'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(konteksDialog).pop(false),
                  child: const Text('Tutup'),
                ),
                FilledButton(
                  onPressed: () async {
                    await konfigurasiServer.simpanKonfigurasi(
                      urlBackend: kontrolBackend.text,
                      urlFrontend: kontrolFrontend.text,
                    );
                    if (konteksDialog.mounted) {
                      Navigator.of(konteksDialog).pop(true);
                    }
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    konfigurasiDisimpan = hasil == true;
    if (konfigurasiDisimpan && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Konfigurasi server API & Mitra disimpan.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  } finally {
    kontrolBackend.dispose();
    kontrolFrontend.dispose();
  }

  return konfigurasiDisimpan;
}
