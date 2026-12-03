import 'package:flutter/material.dart';

import '../inti/konfigurasi_server.dart';
import '../inti/pengelola_sesi.dart';
import '../inti/tema_jejaksumut.dart';
import '../komponen/kartu_destinasi.dart';
import '../layanan/layanan_api_backend.dart';
import '../layanan/layanan_api_mitra.dart';
import '../model/destinasi_model.dart';
import '../model/kategori_model.dart';
import 'halaman_detail_destinasi.dart';

/// Halaman Beranda editorial JejakSumut dengan pencarian cepat, kategori, dan destinasi pilihan.
class HalamanBeranda extends StatefulWidget {
  final LayananApiBackend layananBackend;
  final LayananApiMitra layananApiMitra;
  final KonfigurasiServer konfigurasiServer;
  final PengelolaSesi pengelolaSesi;
  final void Function({String? kataKunci, String? slugKategori})
      onBukaKatalog;

  const HalamanBeranda({
    super.key,
    required this.layananBackend,
    required this.layananApiMitra,
    required this.konfigurasiServer,
    required this.pengelolaSesi,
    required this.onBukaKatalog,
  });

  @override
  State<HalamanBeranda> createState() => _HalamanBerandaState();
}

class _HalamanBerandaState extends State<HalamanBeranda> {
  final TextEditingController _kontrolCari = TextEditingController();
  bool _sedangMemuat = true;
  String? _pesanError;
  List<KategoriModel> _daftarKategori = const [];
  List<DestinasiModel> _destinasiPilihan = const [];
  List<DestinasiModel> _destinasiPopuler = const [];

  @override
  void initState() {
    super.initState();
    _muatDataBeranda();
  }

  @override
  void dispose() {
    _kontrolCari.dispose();
    super.dispose();
  }

  Future<void> _muatDataBeranda() async {
    setState(() {
      _sedangMemuat = true;
      _pesanError = null;
    });

    try {
      final hasil = await Future.wait<dynamic>([
        widget.layananBackend.ambilDaftarKategori(),
        widget.layananBackend.ambilDaftarDestinasi(
          urutan: 'rating_tertinggi',
          batas: 6,
          halaman: 1,
        ),
        widget.layananBackend.ambilDaftarDestinasi(
          urutan: 'ulasan_terbanyak',
          batas: 6,
          halaman: 1,
        ),
      ]);

      if (!mounted) {
        return;
      }

      setState(() {
        _daftarKategori = hasil[0] as List<KategoriModel>;
        _destinasiPilihan =
            (hasil[1] as HasilDaftarDestinasi).daftarDestinasi;
        _destinasiPopuler =
            (hasil[2] as HasilDaftarDestinasi).daftarDestinasi;
        _sedangMemuat = false;
      });
    } catch (kesalahan) {
      if (!mounted) {
        return;
      }
      setState(() {
        _pesanError = kesalahan.toString();
        _sedangMemuat = false;
      });
    }
  }

  void _bukaDetail(DestinasiModel destinasi) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HalamanDetailDestinasi(
          slugAtauId: destinasi.slug.isNotEmpty
              ? destinasi.slug
              : '${destinasi.id}',
          destinasiAwal: destinasi,
          layananBackend: widget.layananBackend,
          layananApiMitra: widget.layananApiMitra,
          konfigurasiServer: widget.konfigurasiServer,
          pengelolaSesi: widget.pengelolaSesi,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Image.asset(
              'assets/images/logo-jejaksumut.png',
              height: 30,
              errorBuilder: (_, _, _) => const Icon(
                Icons.explore_rounded,
                color: WarnaJejakSumut.primerTeal,
              ),
            ),
            const SizedBox(width: 10),
            Text('JejakSumut', style: gayaJudulSerif(ukuran: 21)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _muatDataBeranda,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _muatDataBeranda,
        color: WarnaJejakSumut.primerTeal,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Hero Editorial Hangat Sumatera Utara
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: WarnaJejakSumut.primerTeal,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'SUMATERA UTARA',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Jelajahi Danau Toba hingga Rimba Leuser',
                    style: gayaJudulSerif(
                      ukuran: 24,
                      warna: Colors.white,
                      tinggiBaris: 1.18,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Temukan destinasi alam, budaya, kuliner, dan layanan mitra resmi di 33 kabupaten/kota Sumatera Utara.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _kontrolCari,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (teks) =>
                              widget.onBukaKatalog(kataKunci: teks),
                          decoration: InputDecoration(
                            hintText: 'Cari Danau Toba, Berastagi, Nias...',
                            fillColor: Colors.white,
                            filled: true,
                            isDense: true,
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: WarnaJejakSumut.primerTeal,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => widget.onBukaKatalog(
                          kataKunci: _kontrolCari.text,
                        ),
                        child: const Text('Cari'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            if (_sedangMemuat)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_pesanError != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.cloud_off_rounded,
                        size: 38,
                        color: WarnaJejakSumut.teksMetadata,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _pesanError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13.5),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _muatDataBeranda,
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              // Chip Kategori Wisata
              if (_daftarKategori.isNotEmpty) ...[
                Text(
                  'Kategori Wisata',
                  style: gayaJudulSerif(ukuran: 19),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _daftarKategori.map((kat) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          avatar: const Icon(
                            Icons.landscape_outlined,
                            size: 16,
                            color: WarnaJejakSumut.primerTeal,
                          ),
                          label: Text(
                            kat.jumlahDestinasi > 0
                                ? '${kat.nama} (${kat.jumlahDestinasi})'
                                : kat.nama,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          backgroundColor: WarnaJejakSumut.permukaan,
                          side: const BorderSide(
                            color: WarnaJejakSumut.batasHalus,
                          ),
                          onPressed: () =>
                              widget.onBukaKatalog(slugKategori: kat.slug),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 22),
              ],

              // Destinasi Pilihan Rating Tertinggi
              if (_destinasiPilihan.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Destinasi Pilihan',
                        style: gayaJudulSerif(ukuran: 20),
                      ),
                    ),
                    TextButton(
                      onPressed: () => widget.onBukaKatalog(),
                      child: const Text('Lihat Semua'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ..._destinasiPilihan.take(4).map(
                  (destinasi) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: KartuDestinasi(
                      destinasi: destinasi,
                      konfigurasiServer: widget.konfigurasiServer,
                      onKetuk: () => _bukaDetail(destinasi),
                    ),
                  ),
                ),
              ],

              // Destinasi Populer Banyak Diulas
              if (_destinasiPopuler.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Populer di Sumatera Utara',
                  style: gayaJudulSerif(ukuran: 20),
                ),
                const SizedBox(height: 10),
                ..._destinasiPopuler.take(4).map(
                  (destinasi) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: KartuDestinasi(
                      destinasi: destinasi,
                      konfigurasiServer: widget.konfigurasiServer,
                      onKetuk: () => _bukaDetail(destinasi),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
