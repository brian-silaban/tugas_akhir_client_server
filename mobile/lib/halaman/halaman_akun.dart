import 'package:flutter/material.dart';

import '../inti/konfigurasi_server.dart';
import '../inti/pengelola_sesi.dart';
import '../inti/tema_jejaksumut.dart';
import '../layanan/layanan_api_backend.dart';
import '../layanan/pengecualian_api.dart';
import 'halaman_daftar.dart';
import 'halaman_masuk.dart';

/// Halaman profil akun, ganti kata sandi, peralihan Mode Admin, dan pengaturan URL server API.
class HalamanAkun extends StatelessWidget {
  final KonfigurasiServer konfigurasiServer;
  final PengelolaSesi pengelolaSesi;
  final LayananApiBackend layananBackend;
  final bool modeAdminAktif;
  final ValueChanged<bool> onUbahModeAdmin;

  const HalamanAkun({
    super.key,
    required this.konfigurasiServer,
    required this.pengelolaSesi,
    required this.layananBackend,
    required this.modeAdminAktif,
    required this.onUbahModeAdmin,
  });

  @override
  Widget build(BuildContext context) {
    final pengguna = pengelolaSesi.pengguna;

    return Scaffold(
      appBar: AppBar(title: const Text('Akun & Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!pengelolaSesi.sudahMasuk || pengguna == null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Masuk ke Akun JejakSumut',
                      style: gayaJudulSerif(ukuran: 21),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Masuk untuk mengelola favorit wisata, tiket masuk berbayar, ulasan, atau mengakses Panel Pengelola Admin.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: WarnaJejakSumut.teksSekunder,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => HalamanMasuk(
                                    layananBackend: layananBackend,
                                    konfigurasiServer: konfigurasiServer,
                                    pengelolaSesi: pengelolaSesi,
                                  ),
                                ),
                              );
                            },
                            child: const Text('Masuk'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => HalamanDaftar(
                                    layananBackend: layananBackend,
                                  ),
                                ),
                              );
                            },
                            child: const Text('Daftar'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: WarnaJejakSumut.primerTeal,
                      child: Text(
                        pengguna.nama.isNotEmpty
                            ? pengguna.nama[0].toUpperCase()
                            : 'J',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pengguna.nama,
                            style: gayaJudulSerif(ukuran: 19),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            pengguna.email,
                            style: const TextStyle(
                              fontSize: 13,
                              color: WarnaJejakSumut.teksMetadata,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: pengelolaSesi.apakahAdmin
                                  ? WarnaJejakSumut.primerTeal.withValues(
                                      alpha: 0.12,
                                    )
                                  : WarnaJejakSumut.aktifLatar,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              pengelolaSesi.apakahAdmin
                                  ? 'Pengelola (Admin)'
                                  : 'Wisatawan (Member)',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: pengelolaSesi.apakahAdmin
                                    ? WarnaJejakSumut.primerTeal
                                    : WarnaJejakSumut.aktifTeks,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (pengelolaSesi.apakahAdmin)
              Card(
                child: SwitchListTile(
                  secondary: const Icon(
                    Icons.admin_panel_settings_rounded,
                    color: WarnaJejakSumut.primerTeal,
                  ),
                  title: const Text(
                    'Mode Panel Admin',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    modeAdminAktif
                        ? 'Aktif — mengelola dasbor, destinasi, reservasi, & ulasan'
                        : 'Nonaktif — menjelajah sebagai wisatawan',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  value: modeAdminAktif,
                  onChanged: onUbahModeAdmin,
                ),
              ),
            const SizedBox(height: 10),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.lock_reset_rounded,
                      color: WarnaJejakSumut.primerTeal,
                    ),
                    title: const Text(
                      'Ganti Kata Sandi',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _bukaDialogGantiSandi(context),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.logout_rounded,
                      color: WarnaJejakSumut.kadaluarsaTeks,
                    ),
                    title: const Text(
                      'Keluar dari Akun',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: WarnaJejakSumut.kadaluarsaTeks,
                      ),
                    ),
                    onTap: () async {
                      await pengelolaSesi.keluar();
                      onUbahModeAdmin(false);
                    },
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.dns_outlined,
                color: WarnaJejakSumut.primerTeal,
              ),
              title: const Text(
                'Pengaturan Server API & Mitra',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Backend: ${konfigurasiServer.urlApiBackend}\nProxy Mitra: ${konfigurasiServer.urlFrontendMitra}',
                style: const TextStyle(fontSize: 12),
              ),
              isThreeLine: true,
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _bukaDialogPengaturanServer(context),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _bukaDialogGantiSandi(BuildContext context) async {
    final kontrolLama = TextEditingController();
    final kontrolBaru = TextEditingController();
    final kontrolKonfirmasi = TextEditingController();
    String? pesanError;
    bool sedangSimpan = false;

    await showDialog<void>(
      context: context,
      builder: (konteksDialog) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Ganti Kata Sandi'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (pesanError != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          pesanError!,
                          style: const TextStyle(
                            color: WarnaJejakSumut.kadaluarsaTeks,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    TextField(
                      controller: kontrolLama,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Kata Sandi Lama',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: kontrolBaru,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Kata Sandi Baru (min. 6 karakter)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: kontrolKonfirmasi,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Konfirmasi Kata Sandi Baru',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: sedangSimpan
                      ? null
                      : () => Navigator.of(konteksDialog).pop(),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: sedangSimpan
                      ? null
                      : () async {
                          if (kontrolBaru.text.length < 6) {
                            setDialogState(() {
                              pesanError = 'Kata sandi baru minimal 6 karakter.';
                            });
                            return;
                          }
                          if (kontrolBaru.text != kontrolKonfirmasi.text) {
                            setDialogState(() {
                              pesanError = 'Konfirmasi kata sandi tidak sama.';
                            });
                            return;
                          }
                          setDialogState(() {
                            sedangSimpan = true;
                            pesanError = null;
                          });
                          try {
                            final pesan = await layananBackend.gantiSandi(
                              kataSandiLama: kontrolLama.text,
                              kataSandiBaru: kontrolBaru.text,
                              konfirmasiKataSandi: kontrolKonfirmasi.text,
                            );
                            if (context.mounted) {
                              Navigator.of(konteksDialog).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(pesan),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          } on PengecualianApi catch (err) {
                            setDialogState(() {
                              pesanError = err.pesan;
                              sedangSimpan = false;
                            });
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
  }

  Future<void> _bukaDialogPengaturanServer(BuildContext context) async {
    final kontrolBackend = TextEditingController(
      text: konfigurasiServer.urlApiBackend,
    );
    final kontrolFrontend = TextEditingController(
      text: konfigurasiServer.urlFrontendMitra,
    );
    String? statusTes;
    bool sedangTes = false;

    await showDialog<void>(
      context: context,
      builder: (konteksDialog) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Pengaturan Server API'),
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
                    Row(
                      children: [
                        TextButton(
                          onPressed: () {
                            kontrolBackend.text =
                                KonfigurasiServer.urlApiBackendBawaan;
                            kontrolFrontend.text =
                                KonfigurasiServer.urlFrontendMitraBawaan;
                          },
                          child: const Text('Default Cloud'),
                        ),
                        const Spacer(),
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
                  onPressed: () => Navigator.of(konteksDialog).pop(),
                  child: const Text('Tutup'),
                ),
                FilledButton(
                  onPressed: () async {
                    await konfigurasiServer.simpanKonfigurasi(
                      urlBackend: kontrolBackend.text,
                      urlFrontend: kontrolFrontend.text,
                    );
                    if (context.mounted) {
                      Navigator.of(konteksDialog).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Konfigurasi server API disimpan.'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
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
  }
}
