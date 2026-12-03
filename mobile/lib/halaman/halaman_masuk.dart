import 'package:flutter/material.dart';

import '../inti/konfigurasi_server.dart';
import '../inti/pengelola_sesi.dart';
import '../inti/tema_jejaksumut.dart';
import '../layanan/layanan_api_backend.dart';
import '../layanan/pengecualian_api.dart';
import 'halaman_daftar.dart';

/// Halaman masuk akun JejakSumut (Member maupun Pengelola/Admin).
class HalamanMasuk extends StatefulWidget {
  final LayananApiBackend layananBackend;
  final KonfigurasiServer konfigurasiServer;
  final PengelolaSesi pengelolaSesi;

  const HalamanMasuk({
    super.key,
    required this.layananBackend,
    required this.konfigurasiServer,
    required this.pengelolaSesi,
  });

  @override
  State<HalamanMasuk> createState() => _HalamanMasukState();
}

class _HalamanMasukState extends State<HalamanMasuk> {
  final _kunciForm = GlobalKey<FormState>();
  final _kontrolEmail = TextEditingController();
  final _kontrolSandi = TextEditingController();
  bool _sembunyikanSandi = true;
  bool _sedangProses = false;
  String? _pesanError;

  @override
  void dispose() {
    _kontrolEmail.dispose();
    _kontrolSandi.dispose();
    super.dispose();
  }

  Future<void> _prosesMasuk() async {
    if (!(_kunciForm.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _sedangProses = true;
      _pesanError = null;
    });

    try {
      await widget.layananBackend.masuk(
        email: _kontrolEmail.text,
        kataSandi: _kontrolSandi.text,
      );
      if (!mounted) {
        return;
      }
      // Jika masuk sebagai Admin, tutup seluruh halaman pengguna umum dan langsung ke Panel Admin.
      if (widget.pengelolaSesi.apakahAdmin) {
        Navigator.of(context).popUntil((rute) => rute.isFirst);
        return;
      }
      Navigator.of(context).pop(true);
    } on PengecualianApi catch (kesalahan) {
      setState(() {
        _pesanError = kesalahan.pesan;
      });
    } finally {
      if (mounted) {
        setState(() {
          _sedangProses = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Masuk Akun')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _kunciForm,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Image.asset(
                    'assets/images/logo-jejaksumut.png',
                    height: 60,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.explore_rounded,
                      size: 56,
                      color: WarnaJejakSumut.primerTeal,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Selamat Datang di JejakSumut',
                  textAlign: TextAlign.center,
                  style: gayaJudulSerif(ukuran: 24),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Masuk untuk menyimpan destinasi favorit, memesan tiket berbayar, mengakses E-Pass, atau mengelola portal Admin.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: WarnaJejakSumut.teksSekunder,
                  ),
                ),
                const SizedBox(height: 22),
                if (_pesanError != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: WarnaJejakSumut.kadaluarsaLatar,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: WarnaJejakSumut.kadaluarsaTeks.withValues(
                          alpha: 0.3,
                        ),
                      ),
                    ),
                    child: Text(
                      _pesanError!,
                      style: const TextStyle(
                        color: WarnaJejakSumut.kadaluarsaTeks,
                        fontSize: 13,
                      ),
                    ),
                  ),
                TextFormField(
                  controller: _kontrolEmail,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Alamat Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (nilai) {
                    final teks = (nilai ?? '').trim();
                    if (teks.isEmpty || !teks.contains('@')) {
                      return 'Masukkan alamat email yang valid.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _kontrolSandi,
                  obscureText: _sembunyikanSandi,
                  decoration: InputDecoration(
                    labelText: 'Kata Sandi',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() {
                          _sembunyikanSandi = !_sembunyikanSandi;
                        });
                      },
                      icon: Icon(
                        _sembunyikanSandi
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (nilai) {
                    if ((nilai ?? '').isEmpty) {
                      return 'Kata sandi wajib diisi.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _sedangProses ? null : _prosesMasuk,
                  child: _sedangProses
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Masuk'),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Belum memiliki akun? ',
                      style: TextStyle(color: WarnaJejakSumut.teksSekunder),
                    ),
                    TextButton(
                      onPressed: () async {
                        final berhasil = await Navigator.of(context).push<bool>(
                          MaterialPageRoute<bool>(
                            builder: (_) => HalamanDaftar(
                              layananBackend: widget.layananBackend,
                            ),
                          ),
                        );
                        if (berhasil == true && context.mounted) {
                          Navigator.of(context).pop(true);
                        }
                      },
                      child: const Text('Daftar Sekarang'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Terhubung ke: ${widget.konfigurasiServer.urlApiBackend}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: WarnaJejakSumut.teksMetadata,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
