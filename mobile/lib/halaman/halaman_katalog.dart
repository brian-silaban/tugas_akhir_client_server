import 'dart:async';

import 'package:flutter/material.dart';

import '../inti/format_wisata.dart';
import '../inti/konfigurasi_server.dart';
import '../inti/pengelola_sesi.dart';
import '../inti/tema_jejaksumut.dart';
import '../komponen/kartu_destinasi.dart';
import '../layanan/layanan_api_backend.dart';
import '../layanan/layanan_api_mitra.dart';
import '../model/destinasi_model.dart';
import '../model/kabupaten_kota_model.dart';
import '../model/kategori_model.dart';
import 'halaman_detail_destinasi.dart';

/// Halaman katalog lengkap destinasi wisata dengan pencarian, filter berlapis, dan paginasi.
class HalamanKatalog extends StatefulWidget {
  final LayananApiBackend layananBackend;
  final LayananApiMitra layananApiMitra;
  final KonfigurasiServer konfigurasiServer;
  final PengelolaSesi pengelolaSesi;
  final String? kataKunciAwal;
  final String? slugKategoriAwal;

  const HalamanKatalog({
    super.key,
    required this.layananBackend,
    required this.layananApiMitra,
    required this.konfigurasiServer,
    required this.pengelolaSesi,
    this.kataKunciAwal,
    this.slugKategoriAwal,
  });

  @override
  State<HalamanKatalog> createState() => _HalamanKatalogState();
}

class _HalamanKatalogState extends State<HalamanKatalog> {
  final TextEditingController _kontrolCari = TextEditingController();
  Timer? _debounceTimer;

  bool _sedangMemuat = true;
  bool _sedangMuatLagi = false;
  String? _pesanError;

  List<KategoriModel> _daftarKategori = const [];
  List<KabupatenKotaModel> _daftarKabupaten = const [];
  List<DestinasiModel> _daftarDestinasi = const [];
  PaginasiModel _paginasi = const PaginasiModel(
    halamanSekarang: 1,
    batasPerHalaman: 12,
    totalData: 0,
    totalHalaman: 1,
  );

  String _slugKategori = '';
  String _kodeKabupaten = '';
  int? _hargaMaksimal;
  String _urutan = 'terbaru';

  @override
  void initState() {
    super.initState();
    _kontrolCari.text = widget.kataKunciAwal ?? '';
    _slugKategori = widget.slugKategoriAwal ?? '';
    _muatMasterDanKatalog();
  }

  @override
  void didUpdateWidget(covariant HalamanKatalog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.kataKunciAwal != oldWidget.kataKunciAwal ||
        widget.slugKategoriAwal != oldWidget.slugKategoriAwal) {
      if (widget.kataKunciAwal != null) {
        _kontrolCari.text = widget.kataKunciAwal!;
      }
      if (widget.slugKategoriAwal != null) {
        _slugKategori = widget.slugKategoriAwal!;
      }
      _muatKatalog(halaman: 1);
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _kontrolCari.dispose();
    super.dispose();
  }

  Future<void> _muatMasterDanKatalog() async {
    try {
      final master = await Future.wait<dynamic>([
        widget.layananBackend.ambilDaftarKategori(),
        widget.layananBackend.ambilDaftarKabupatenKota(),
      ]);
      if (mounted) {
        setState(() {
          _daftarKategori = master[0] as List<KategoriModel>;
          _daftarKabupaten = master[1] as List<KabupatenKotaModel>;
        });
      }
    } catch (_) {
      // Abaikan jika master filter sementara gagal
    }
    await _muatKatalog(halaman: 1);
  }

  Future<void> _muatKatalog({required int halaman}) async {
    setState(() {
      if (halaman == 1) {
        _sedangMemuat = true;
      } else {
        _sedangMuatLagi = true;
      }
      _pesanError = null;
    });

    try {
      final hasil = await widget.layananBackend.ambilDaftarDestinasi(
        kataKunci: _kontrolCari.text,
        slugKategori: _slugKategori,
        kodeKabupaten: _kodeKabupaten,
        hargaMaksimal: _hargaMaksimal,
        urutan: _urutan,
        halaman: halaman,
        batas: 12,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        if (halaman == 1) {
          _daftarDestinasi = hasil.daftarDestinasi;
        } else {
          _daftarDestinasi = [
            ..._daftarDestinasi,
            ...hasil.daftarDestinasi,
          ];
        }
        _paginasi = hasil.paginasi;
        _sedangMemuat = false;
        _sedangMuatLagi = false;
      });
    } catch (kesalahan) {
      if (!mounted) {
        return;
      }
      setState(() {
        _pesanError = kesalahan.toString();
        _sedangMemuat = false;
        _sedangMuatLagi = false;
      });
    }
  }

  void _resetSemuaFilter() {
    _kontrolCari.clear();
    setState(() {
      _slugKategori = '';
      _kodeKabupaten = '';
      _hargaMaksimal = null;
      _urutan = 'terbaru';
    });
    _muatKatalog(halaman: 1);
  }

  @override
  Widget build(BuildContext context) {
    final adaFilterAktif = _slugKategori.isNotEmpty ||
        _kodeKabupaten.isNotEmpty ||
        _hargaMaksimal != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Katalog Wisata Sumut'),
        actions: [
          IconButton(
            onPressed: _bukaBottomSheetFilter,
            icon: Icon(
              adaFilterAktif
                  ? Icons.filter_alt_rounded
                  : Icons.filter_alt_outlined,
              color: adaFilterAktif
                  ? WarnaJejakSumut.aksenTerakota
                  : WarnaJejakSumut.primerTeal,
            ),
            tooltip: 'Filter katalog',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: WarnaJejakSumut.permukaan,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _kontrolCari,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) {
                    _debounceTimer?.cancel();
                    _debounceTimer = Timer(
                      const Duration(milliseconds: 450),
                      () => _muatKatalog(halaman: 1),
                    );
                  },
                  onSubmitted: (_) => _muatKatalog(halaman: 1),
                  decoration: InputDecoration(
                    hintText: 'Cari nama destinasi, kota, atau alamat...',
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _kontrolCari.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _kontrolCari.clear();
                              _muatKatalog(halaman: 1);
                            },
                            icon: const Icon(Icons.clear_rounded, size: 18),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      '${_paginasi.totalData} destinasi ditemukan',
                      style: gayaAngkaTabular(
                        ukuran: 12.5,
                        tebal: FontWeight.w600,
                        warna: WarnaJejakSumut.teksSekunder,
                      ),
                    ),
                    const Spacer(),
                    if (adaFilterAktif)
                      TextButton(
                        onPressed: _resetSemuaFilter,
                        child: const Text('Reset Filter'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _sedangMemuat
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
                                onPressed: () => _muatKatalog(halaman: 1),
                                child: const Text('Muat Ulang'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _daftarDestinasi.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.search_off_rounded,
                                    size: 44,
                                    color: WarnaJejakSumut.teksMetadata,
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    'Tidak ada destinasi yang sesuai filter Anda.',
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton(
                                    onPressed: _resetSemuaFilter,
                                    child: const Text('Tampilkan Semua'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: () => _muatKatalog(halaman: 1),
                            child: ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _daftarDestinasi.length + 1,
                              itemBuilder: (context, indeks) {
                                if (indeks == _daftarDestinasi.length) {
                                  if (_paginasi.halamanSekarang >=
                                      _paginasi.totalHalaman) {
                                    return const SizedBox(height: 12);
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    child: OutlinedButton(
                                      onPressed: _sedangMuatLagi
                                          ? null
                                          : () => _muatKatalog(
                                                halaman:
                                                    _paginasi.halamanSekarang +
                                                    1,
                                              ),
                                      child: _sedangMuatLagi
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Text('Muat Lebih Banyak'),
                                    ),
                                  );
                                }

                                final destinasi = _daftarDestinasi[indeks];
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: KartuDestinasi(
                                    destinasi: destinasi,
                                    konfigurasiServer: widget.konfigurasiServer,
                                    onKetuk: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              HalamanDetailDestinasi(
                                            slugAtauId:
                                                destinasi.slug.isNotEmpty
                                                    ? destinasi.slug
                                                    : '${destinasi.id}',
                                            destinasiAwal: destinasi,
                                            layananBackend:
                                                widget.layananBackend,
                                            layananApiMitra:
                                                widget.layananApiMitra,
                                            konfigurasiServer:
                                                widget.konfigurasiServer,
                                            pengelolaSesi: widget.pengelolaSesi,
                                          ),
                                        ),
                                      );
                                    },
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

  Future<void> _bukaBottomSheetFilter() async {
    var katSementara = _slugKategori;
    var kabSementara = _kodeKabupaten;
    var hargaSementara = _hargaMaksimal;
    var urutSementara = _urutan;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: WarnaJejakSumut.permukaan,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (konteksSheet) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Filter & Urutkan Katalog',
                        style: gayaJudulSerif(ukuran: 20),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: katSementara,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Kategori Wisata',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Semua Kategori'),
                          ),
                          ..._daftarKategori.map(
                            (k) => DropdownMenuItem(
                              value: k.slug,
                              child: Text(k.nama),
                            ),
                          ),
                        ],
                        onChanged: (nilai) {
                          setSheetState(() {
                            katSementara = nilai ?? '';
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: kabSementara,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Kabupaten / Kota',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Seluruh Sumatera Utara'),
                          ),
                          ..._daftarKabupaten.map(
                            (d) => DropdownMenuItem(
                              value: d.kodeKabupaten,
                              child: Text(d.namaKabupatenKota),
                            ),
                          ),
                        ],
                        onChanged: (nilai) {
                          setSheetState(() {
                            kabSementara = nilai ?? '';
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int?>(
                        initialValue: hargaSementara,
                        decoration: const InputDecoration(
                          labelText: 'Batas Harga Tiket',
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Semua Harga'),
                          ),
                          const DropdownMenuItem<int?>(
                            value: 0,
                            child: Text('Gratis (Rp 0)'),
                          ),
                          DropdownMenuItem<int?>(
                            value: 25000,
                            child: Text('Maksimal ${formatRupiah(25000)}'),
                          ),
                          DropdownMenuItem<int?>(
                            value: 50000,
                            child: Text('Maksimal ${formatRupiah(50000)}'),
                          ),
                          DropdownMenuItem<int?>(
                            value: 100000,
                            child: Text('Maksimal ${formatRupiah(100000)}'),
                          ),
                        ],
                        onChanged: (nilai) {
                          setSheetState(() {
                            hargaSementara = nilai;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: urutSementara,
                        decoration: const InputDecoration(labelText: 'Urutkan'),
                        items: const [
                          DropdownMenuItem(
                            value: 'terbaru',
                            child: Text('Terbaru'),
                          ),
                          DropdownMenuItem(
                            value: 'rating_tertinggi',
                            child: Text('Rating Tertinggi'),
                          ),
                          DropdownMenuItem(
                            value: 'ulasan_terbanyak',
                            child: Text('Ulasan Terbanyak'),
                          ),
                          DropdownMenuItem(
                            value: 'termurah',
                            child: Text('Tiket Termurah'),
                          ),
                        ],
                        onChanged: (nilai) {
                          setSheetState(() {
                            urutSementara = nilai ?? 'terbaru';
                          });
                        },
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.of(konteksSheet).pop();
                                _resetSemuaFilter();
                              },
                              child: const Text('Reset'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                Navigator.of(konteksSheet).pop();
                                setState(() {
                                  _slugKategori = katSementara;
                                  _kodeKabupaten = kabSementara;
                                  _hargaMaksimal = hargaSementara;
                                  _urutan = urutSementara;
                                });
                                _muatKatalog(halaman: 1);
                              },
                              child: const Text('Terapkan'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
