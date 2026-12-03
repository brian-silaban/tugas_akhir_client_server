import 'package:flutter/material.dart';

import '../inti/tema_jejaksumut.dart';
import '../layanan/layanan_api_backend.dart';
import '../layanan/pengecualian_api.dart';

/// Halaman pendaftaran akun wisatawan baru JejakSumut.
class HalamanDaftar extends StatefulWidget {
  final LayananApiBackend layananBackend;

  const HalamanDaftar({
    super.key,
    required this.layananBackend,
  });

  @override
  State<HalamanDaftar> createState() => _HalamanDaftarState();
}

class _HalamanDaftarState extends State<HalamanDaftar> {
  final _kunciForm = GlobalKey<FormState>();
  final _kontrolNama = TextEditingController();
  final _kontrolEmail = TextEditingController();
  final _kontrolSandi = TextEditingController();
  final _kontrolKonfirmasi = TextEditingController();
  bool _sedangProses = false;
  String? _pesanError;

  @override
  void dispose() {
    _kontrolNama.dispose();
    _kontrolEmail.dispose();
    _kontrolSandi.dispose();
    _kontrolKonfirmasi.dispose();
    super.dispose();
  }

  Future<void> _prosesDaftar() async {
    if (!(_kunciForm.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _sedangProses = true;
      _pesanError = null;
    });

    try {
      final pesan = await widget.layananBackend.daftar(
        nama: _kontrolNama.text,
        email: _kontrolEmail.text,
        kataSandi: _kontrolSandi.text,
        konfirmasiKataSandi: _kontrolKonfirmasi.text,
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
      );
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
      appBar: AppBar(title: const Text('Daftar Akun Wisatawan')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _kunciForm,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Buat Akun JejakSumut',
                  style: gayaJudulSerif(ukuran: 24),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Daftar gratis untuk mulai memesan tiket wisata Sumatera Utara dan menulis ulasan.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: WarnaJejakSumut.teksSekunder,
                  ),
                ),
                const SizedBox(height: 20),
                if (_pesanError != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: WarnaJejakSumut.kadaluarsaLatar,
                      borderRadius: BorderRadius.circular(10),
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
                  controller: _kontrolNama,
                  decoration: const InputDecoration(
                    labelText: 'Nama Lengkap',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  validator: (nilai) {
                    if ((nilai ?? '').trim().length < 2) {
                      return 'Nama lengkap minimal 2 karakter.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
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
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Kata Sandi',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                  validator: (nilai) {
                    if ((nilai ?? '').length < 6) {
                      return 'Kata sandi minimal 6 karakter.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _kontrolKonfirmasi,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Konfirmasi Kata Sandi',
                    prefixIcon: Icon(Icons.lock_reset_rounded),
                  ),
                  validator: (nilai) {
                    if (nilai != _kontrolSandi.text) {
                      return 'Konfirmasi kata sandi tidak cocok.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: _sedangProses ? null : _prosesDaftar,
                  child: _sedangProses
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Daftar Akun'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
