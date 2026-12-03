import 'package:flutter/material.dart';

import '../inti/konfigurasi_server.dart';
import '../inti/pengelola_sesi.dart';
import '../inti/tema_jejaksumut.dart';
import '../komponen/kartu_destinasi.dart';
import '../layanan/layanan_api_backend.dart';
import '../layanan/layanan_api_mitra.dart';
import '../model/destinasi_model.dart';
import 'halaman_detail_destinasi.dart';
import 'halaman_masuk.dart';

/// Halaman daftar destinasi wisata favorit milik Member.
class HalamanFavorit extends StatefulWidget {
  final LayananApiBackend layananBackend;
  final LayananApiMitra layananApiMitra;
  final KonfigurasiServer konfigurasiServer;
  final PengelolaSesi pengelolaSesi;

  const HalamanFavorit({
    super.key,
    required this.layananBackend,
    required this.layananApiMitra,
    required this.konfigurasiServer,
    required this.pengelolaSesi,
  });

  @override
  State<HalamanFavorit> createState() => _HalamanFavoritState();
}

class _HalamanFavoritState extends State<HalamanFavorit> {
  bool _sedangMemuat = false;
  String? _pesanError;
  List<DestinasiModel> _daftarFavorit = const [];

  @override
  void initState() {
    super.initState();
    widget.pengelolaSesi.addListener(_saatSesiBerubah);
    if (widget.pengelolaSesi.sudahMasuk) {
      _muatFavorit();
    }
  }

  @override
  void dispose() {
    widget.pengelolaSesi.removeListener(_saatSesiBerubah);
    super.dispose();
  }

  void _saatSesiBerubah() {
    if (!mounted) {
      return;
    }
    if (widget.pengelolaSesi.sudahMasuk) {
      _muatFavorit();
    } else {
      setState(() {
        _daftarFavorit = const [];
      });
    }
  }

  Future<void> _muatFavorit() async {
    final pengguna = widget.pengelolaSesi.pengguna;
    if (pengguna == null) {
      return;
    }

    setState(() {
      _sedangMemuat = true;
      _pesanError = null;
    });

    try {
      final daftar = await widget.layananBackend.ambilDaftarFavorit(
        pengguna.id,
      );
      if (mounted) {
        setState(() {
          _daftarFavorit = daftar;
          _sedangMemuat = false;
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _pesanError = err.toString();
          _sedangMemuat = false;
        });
      }
    }
  }

  Future<void> _hapusFavorit(DestinasiModel destinasi) async {
    final pengguna = widget.pengelolaSesi.pengguna;
    if (pengguna == null) {
      return;
    }

    try {
      await widget.layananBackend.ubahFavorit(pengguna.id, destinasi.id);
      if (mounted) {
        setState(() {
          _daftarFavorit = _daftarFavorit
              .where((d) => d.id != destinasi.id)
              .toList();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${destinasi.nama} dihapus dari favorit.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err.toString()),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.pengelolaSesi.sudahMasuk) {
      return Scaffold(
        appBar: AppBar(title: const Text('Favorit Saya')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.favorite_border_rounded,
                  size: 48,
                  color: WarnaJejakSumut.primerTeal,
                ),
                const SizedBox(height: 12),
                Text(
                  'Masuk untuk Melihat Favorit',
                  style: gayaJudulSerif(ukuran: 21),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Simpan destinasi wisata Sumatera Utara impian Anda agar mudah dibuka kapan saja.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: WarnaJejakSumut.teksSekunder),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => HalamanMasuk(
                          layananBackend: widget.layananBackend,
                          konfigurasiServer: widget.konfigurasiServer,
                          pengelolaSesi: widget.pengelolaSesi,
                        ),
                      ),
                    );
                  },
                  child: const Text('Masuk Akun'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Favorit Saya'),
        actions: [
          IconButton(
            onPressed: _muatFavorit,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _sedangMemuat
          ? const Center(child: CircularProgressIndicator())
          : _pesanError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_pesanError!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _muatFavorit,
                          child: const Text('Muat Ulang'),
                        ),
                      ],
                    ),
                  ),
                )
              : _daftarFavorit.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Anda belum menandai destinasi sebagai favorit.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: WarnaJejakSumut.teksMetadata),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _muatFavorit,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _daftarFavorit.length,
                        itemBuilder: (context, indeks) {
                          final destinasi = _daftarFavorit[indeks];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: KartuDestinasi(
                              destinasi: destinasi,
                              konfigurasiServer: widget.konfigurasiServer,
                              tampilkanTombolFavorit: true,
                              sudahDifavorit: true,
                              onUbahFavorit: () => _hapusFavorit(destinasi),
                              onKetuk: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => HalamanDetailDestinasi(
                                      slugAtauId: destinasi.slug.isNotEmpty
                                          ? destinasi.slug
                                          : '${destinasi.id}',
                                      destinasiAwal: destinasi,
                                      layananBackend: widget.layananBackend,
                                      layananApiMitra: widget.layananApiMitra,
                                      konfigurasiServer:
                                          widget.konfigurasiServer,
                                      pengelolaSesi: widget.pengelolaSesi,
                                    ),
                                  ),
                                );
                                _muatFavorit();
                              },
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
