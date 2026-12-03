import 'package:flutter/material.dart';

import '../../inti/format_wisata.dart';
import '../../inti/tema_jejaksumut.dart';
import '../../layanan/layanan_api_backend.dart';
import '../../layanan/pengecualian_api.dart';
import '../../model/destinasi_model.dart';
import '../../model/ulasan_model.dart';

/// Halaman Moderasi Ulasan pengunjung untuk Admin.
class HalamanUlasanAdmin extends StatefulWidget {
  final LayananApiBackend layananBackend;

  const HalamanUlasanAdmin({
    super.key,
    required this.layananBackend,
  });

  @override
  State<HalamanUlasanAdmin> createState() => _HalamanUlasanAdminState();
}

class _HalamanUlasanAdminState extends State<HalamanUlasanAdmin> {
  bool _sedangMemuat = true;
  String? _pesanError;
  List<UlasanModel> _daftarUlasan = const [];
  PaginasiModel _paginasi = const PaginasiModel(
    halamanSekarang: 1,
    batasPerHalaman: 15,
    totalData: 0,
    totalHalaman: 1,
  );

  @override
  void initState() {
    super.initState();
    _muatUlasan(halaman: 1);
  }

  Future<void> _muatUlasan({required int halaman}) async {
    setState(() {
      if (halaman == 1) {
        _sedangMemuat = true;
      }
      _pesanError = null;
    });

    try {
      final hasil = await widget.layananBackend.ambilDaftarUlasanAdmin(
        halaman: halaman,
      );
      if (mounted) {
        setState(() {
          if (halaman == 1) {
            _daftarUlasan = hasil.daftarUlasan;
          } else {
            _daftarUlasan = [..._daftarUlasan, ...hasil.daftarUlasan];
          }
          _paginasi = hasil.paginasi;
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

  Future<void> _hapusUlasan(UlasanModel ulasan) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (konteksDialog) {
        return AlertDialog(
          title: const Text('Hapus Ulasan?'),
          content: Text(
            'Ulasan dari "${ulasan.namaPengguna}" akan dihapus permanen.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(konteksDialog).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(konteksDialog).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: WarnaJejakSumut.kadaluarsaTeks,
              ),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (setuju != true) {
      return;
    }

    try {
      final pesan = await widget.layananBackend.hapusUlasanAdmin(ulasan.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
        );
        _muatUlasan(halaman: 1);
      }
    } on PengecualianApi catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.pesan), behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Moderasi Ulasan'),
        actions: [
          IconButton(
            onPressed: () => _muatUlasan(halaman: 1),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _sedangMemuat
          ? const Center(child: CircularProgressIndicator())
          : _pesanError != null
              ? Center(child: Text(_pesanError!))
              : _daftarUlasan.isEmpty
                  ? const Center(
                      child: Text(
                        'Belum ada ulasan pengunjung untuk dimoderasi.',
                        style: TextStyle(color: WarnaJejakSumut.teksMetadata),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () => _muatUlasan(halaman: 1),
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _daftarUlasan.length + 1,
                        itemBuilder: (context, indeks) {
                          if (indeks == _daftarUlasan.length) {
                            if (_paginasi.halamanSekarang >=
                                _paginasi.totalHalaman) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: OutlinedButton(
                                onPressed: () => _muatUlasan(
                                  halaman: _paginasi.halamanSekarang + 1,
                                ),
                                child: const Text('Muat Lebih Banyak'),
                              ),
                            );
                          }

                          final u = _daftarUlasan[indeks];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          u.namaDestinasi.isNotEmpty
                                              ? '${u.namaPengguna} · ${u.namaDestinasi}'
                                              : u.namaPengguna,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Hapus ulasan',
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: WarnaJejakSumut.kadaluarsaTeks,
                                        ),
                                        onPressed: () => _hapusUlasan(u),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      ...List.generate(
                                        5,
                                        (i) => Icon(
                                          i < u.rating
                                              ? Icons.star_rounded
                                              : Icons.star_border_rounded,
                                          size: 15,
                                          color: WarnaJejakSumut.amberRating,
                                        ),
                                      ),
                                      if (u.dibuatPada.isNotEmpty) ...[
                                        const SizedBox(width: 8),
                                        Text(
                                          formatTanggalWaktuIndonesia(
                                            u.dibuatPada,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: WarnaJejakSumut.teksMetadata,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    u.komentar,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      color: WarnaJejakSumut.teksSekunder,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
