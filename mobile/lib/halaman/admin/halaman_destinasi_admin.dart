import 'package:flutter/material.dart';

import '../../inti/format_wisata.dart';
import '../../inti/konfigurasi_server.dart';
import '../../inti/tema_jejaksumut.dart';
import '../../komponen/gambar_destinasi.dart';
import '../../layanan/layanan_api_backend.dart';
import '../../layanan/pengecualian_api.dart';
import '../../model/destinasi_model.dart';
import 'halaman_form_destinasi_admin.dart';

/// Halaman Kelola Destinasi CRUD untuk Pengelola (Admin).
class HalamanDestinasiAdmin extends StatefulWidget {
  final LayananApiBackend layananBackend;
  final KonfigurasiServer konfigurasiServer;

  const HalamanDestinasiAdmin({
    super.key,
    required this.layananBackend,
    required this.konfigurasiServer,
  });

  @override
  State<HalamanDestinasiAdmin> createState() => _HalamanDestinasiAdminState();
}

class _HalamanDestinasiAdminState extends State<HalamanDestinasiAdmin> {
  final TextEditingController _kontrolCari = TextEditingController();
  bool _sedangMemuat = true;
  String? _pesanError;
  List<DestinasiModel> _daftarDestinasi = const [];
  PaginasiModel _paginasi = const PaginasiModel(
    halamanSekarang: 1,
    batasPerHalaman: 20,
    totalData: 0,
    totalHalaman: 1,
  );

  @override
  void initState() {
    super.initState();
    _muatDestinasi(halaman: 1);
  }

  @override
  void dispose() {
    _kontrolCari.dispose();
    super.dispose();
  }

  Future<void> _muatDestinasi({required int halaman}) async {
    setState(() {
      if (halaman == 1) {
        _sedangMemuat = true;
      }
      _pesanError = null;
    });

    try {
      final hasil = await widget.layananBackend.ambilDaftarDestinasi(
        kataKunci: _kontrolCari.text,
        halaman: halaman,
        batas: 20,
      );
      if (mounted) {
        setState(() {
          if (halaman == 1) {
            _daftarDestinasi = hasil.daftarDestinasi;
          } else {
            _daftarDestinasi = [..._daftarDestinasi, ...hasil.daftarDestinasi];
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

  Future<void> _bukaFormulir({int? idDestinasiEdit}) async {
    final tersimpan = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => HalamanFormDestinasiAdmin(
          layananBackend: widget.layananBackend,
          idDestinasi: idDestinasiEdit,
        ),
      ),
    );
    if (tersimpan == true) {
      _muatDestinasi(halaman: 1);
    }
  }

  Future<void> _konfirmasiHapus(DestinasiModel destinasi) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (konteksDialog) {
        return AlertDialog(
          title: const Text('Hapus Destinasi?'),
          content: Text(
            'Destinasi "${destinasi.nama}" akan dihapus permanen. Destinasi yang memiliki riwayat pemesanan tidak dapat dihapus.',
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
      final pesan = await widget.layananBackend.hapusDestinasiAdmin(
        destinasi.id,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
        );
        _muatDestinasi(halaman: 1);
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
        title: const Text('Kelola Destinasi'),
        actions: [
          IconButton(
            onPressed: () => _muatDestinasi(halaman: 1),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _bukaFormulir(),
        backgroundColor: WarnaJejakSumut.aksenTerakota,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _kontrolCari,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _muatDestinasi(halaman: 1),
                    decoration: const InputDecoration(
                      hintText: 'Cari destinasi untuk diedit...',
                      isDense: true,
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => _muatDestinasi(halaman: 1),
                  child: const Text('Cari'),
                ),
              ],
            ),
          ),
          Expanded(
            child: _sedangMemuat
                ? const Center(child: CircularProgressIndicator())
                : _pesanError != null
                    ? Center(child: Text(_pesanError!))
                    : RefreshIndicator(
                        onRefresh: () => _muatDestinasi(halaman: 1),
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 84),
                          itemCount: _daftarDestinasi.length + 1,
                          itemBuilder: (context, indeks) {
                            if (indeks == _daftarDestinasi.length) {
                              if (_paginasi.halamanSekarang >=
                                  _paginasi.totalHalaman) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: OutlinedButton(
                                  onPressed: () => _muatDestinasi(
                                    halaman: _paginasi.halamanSekarang + 1,
                                  ),
                                  child: const Text('Muat Lebih Banyak'),
                                ),
                              );
                            }

                            final d = _daftarDestinasi[indeks];
                            final foto = widget.konfigurasiServer
                                .selesaikanUrlFoto(d.fotoUtama);

                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                contentPadding: const EdgeInsets.all(10),
                                leading: GambarDestinasi(
                                  url: foto,
                                  lebar: 62,
                                  tinggi: 62,
                                  radiusSudut: BorderRadius.circular(10),
                                ),
                                title: Text(
                                  d.nama,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${d.wilayahTampil} · ${formatRupiah(d.hargaTiket)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: gayaAngkaTabular(
                                    ukuran: 12.5,
                                    tebal: FontWeight.w500,
                                    warna: WarnaJejakSumut.teksSekunder,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Edit',
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        color: WarnaJejakSumut.primerTeal,
                                      ),
                                      onPressed: () =>
                                          _bukaFormulir(idDestinasiEdit: d.id),
                                    ),
                                    IconButton(
                                      tooltip: 'Hapus',
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: WarnaJejakSumut.kadaluarsaTeks,
                                      ),
                                      onPressed: () => _konfirmasiHapus(d),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
