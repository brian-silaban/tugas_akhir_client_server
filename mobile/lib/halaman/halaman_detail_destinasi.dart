import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../inti/format_wisata.dart';
import '../inti/konfigurasi_server.dart';
import '../inti/pengelola_sesi.dart';
import '../inti/tema_jejaksumut.dart';
import '../komponen/gambar_destinasi.dart';
import '../komponen/peta_mitra_hybrid.dart';
import '../layanan/layanan_api_backend.dart';
import '../layanan/layanan_api_mitra.dart';
import '../layanan/pengecualian_api.dart';
import '../model/destinasi_model.dart';
import '../model/ulasan_model.dart';
import 'halaman_etiket.dart';
import 'halaman_masuk.dart';

/// Halaman detail lengkap destinasi wisata Sumatera Utara, pemesanan tiket berbayar,
/// peta mitra interaktif, serta ulasan pengunjung.
class HalamanDetailDestinasi extends StatefulWidget {
  final String slugAtauId;
  final DestinasiModel? destinasiAwal;
  final LayananApiBackend layananBackend;
  final LayananApiMitra layananApiMitra;
  final KonfigurasiServer konfigurasiServer;
  final PengelolaSesi pengelolaSesi;

  const HalamanDetailDestinasi({
    super.key,
    required this.slugAtauId,
    required this.layananBackend,
    required this.layananApiMitra,
    required this.konfigurasiServer,
    required this.pengelolaSesi,
    this.destinasiAwal,
  });

  @override
  State<HalamanDetailDestinasi> createState() => _HalamanDetailDestinasiState();
}

class _HalamanDetailDestinasiState extends State<HalamanDetailDestinasi> {
  DestinasiModel? _destinasi;
  bool _sedangMemuat = true;
  String? _pesanError;
  bool _difavorit = false;
  bool _sedangUbahFavorit = false;
  int _indeksGaleri = 0;

  // Pemesanan tiket berbayar
  late DateTime _tanggalKunjungan = _hariIniWib();
  int _jumlahPengunjung = 1;
  bool _sedangPesanTiket = false;
  String? _pesanErrorPemesanan;

  static DateTime _hariIniWib() {
    final wib = DateTime.now().toUtc().add(const Duration(hours: 7));
    return DateTime(wib.year, wib.month, wib.day);
  }

  // Ulasan
  List<UlasanModel> _daftarUlasan = const [];
  PaginasiModel? _paginasiUlasan;
  bool _sedangMuatUlasan = false;

  @override
  void initState() {
    super.initState();
    _destinasi = widget.destinasiAwal;
    _muatDetail();
  }

  Future<void> _muatDetail() async {
    setState(() {
      _sedangMemuat = _destinasi == null;
      _pesanError = null;
    });

    try {
      final detail = await widget.layananBackend.ambilDetailDestinasi(
        widget.slugAtauId,
        halamanUlasan: 1,
        batasUlasan: 5,
      );

      bool statusFav = false;
      if (widget.pengelolaSesi.apakahMember &&
          widget.pengelolaSesi.pengguna != null) {
        try {
          statusFav = await widget.layananBackend.cekStatusFavorit(
            widget.pengelolaSesi.pengguna!.id,
            detail.id,
          );
        } catch (_) {
          statusFav = false;
        }
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _destinasi = detail;
        _daftarUlasan = detail.ulasanTerbaru;
        _paginasiUlasan = detail.paginasiUlasan;
        _difavorit = statusFav;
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

  Future<void> _muatUlasanBerikutnya() async {
    final destinasi = _destinasi;
    final paginasi = _paginasiUlasan;
    if (destinasi == null ||
        paginasi == null ||
        paginasi.halamanSekarang >= paginasi.totalHalaman) {
      return;
    }

    setState(() {
      _sedangMuatUlasan = true;
    });

    try {
      final hasil = await widget.layananBackend.ambilUlasanDestinasi(
        destinasi.id,
        halaman: paginasi.halamanSekarang + 1,
        batas: 5,
      );
      if (mounted) {
        setState(() {
          _daftarUlasan = [..._daftarUlasan, ...hasil.daftarUlasan];
          _paginasiUlasan = hasil.paginasi;
        });
      }
    } catch (err) {
      _tampilkanSnackBar(err.toString());
    } finally {
      if (mounted) {
        setState(() {
          _sedangMuatUlasan = false;
        });
      }
    }
  }

  Future<void> _ubahFavorit() async {
    final destinasi = _destinasi;
    if (destinasi == null) {
      return;
    }
    if (!widget.pengelolaSesi.sudahMasuk ||
        widget.pengelolaSesi.pengguna == null) {
      final masukBerhasil = await _mintaMasuk();
      if (!masukBerhasil) {
        return;
      }
    }

    setState(() {
      _sedangUbahFavorit = true;
    });

    try {
      final hasil = await widget.layananBackend.ubahFavorit(
        widget.pengelolaSesi.pengguna!.id,
        destinasi.id,
      );
      if (mounted) {
        setState(() {
          _difavorit = hasil;
        });
        _tampilkanSnackBar(
          hasil
              ? 'Destinasi disimpan ke daftar Favorit Anda.'
              : 'Destinasi dihapus dari daftar Favorit.',
        );
      }
    } on PengecualianApi catch (err) {
      if (mounted) {
        setState(() {
          _pesanErrorPemesanan = err.pesan;
        });
      }
      _tampilkanSnackBar(err.pesan);
    } finally {
      if (mounted) {
        setState(() {
          _sedangUbahFavorit = false;
        });
      }
    }
  }

  Future<bool> _mintaMasuk() async {
    final hasil = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => HalamanMasuk(
          layananBackend: widget.layananBackend,
          konfigurasiServer: widget.konfigurasiServer,
          pengelolaSesi: widget.pengelolaSesi,
        ),
      ),
    );
    return hasil == true;
  }

  Future<void> _prosesPesanTiket() async {
    final destinasi = _destinasi;
    if (destinasi == null || destinasi.apakahGratis) {
      return;
    }

    if (!widget.pengelolaSesi.sudahMasuk ||
        widget.pengelolaSesi.pengguna == null) {
      final masukBerhasil = await _mintaMasuk();
      if (!masukBerhasil || !mounted) {
        return;
      }
    }

    setState(() {
      _sedangPesanTiket = true;
      _pesanErrorPemesanan = null;
    });

    try {
      final tanggalFormat =
          '${_tanggalKunjungan.year.toString().padLeft(4, '0')}-'
          '${_tanggalKunjungan.month.toString().padLeft(2, '0')}-'
          '${_tanggalKunjungan.day.toString().padLeft(2, '0')}';

      final reservasi = await widget.layananBackend.buatPemesanan(
        idPengguna: widget.pengelolaSesi.pengguna!.id,
        idDestinasi: destinasi.id,
        tanggalKunjungan: tanggalFormat,
        jumlahPengunjung: _jumlahPengunjung,
      );

      if (!mounted) {
        return;
      }

      _tampilkanSnackBar('Pemesanan berhasil! Membuka E-Pass digital Anda.');
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HalamanEtiket(
            kodeAtauId: reservasi.kodePemesanan.isNotEmpty
                ? reservasi.kodePemesanan
                : '${reservasi.id}',
            tiketAwal: reservasi,
            layananBackend: widget.layananBackend,
          ),
        ),
      );
    } on PengecualianApi catch (err) {
      if (mounted) {
        setState(() {
          _pesanErrorPemesanan = err.pesan;
        });
      }
      _tampilkanSnackBar(err.pesan);
    } finally {
      if (mounted) {
        setState(() {
          _sedangPesanTiket = false;
        });
      }
    }
  }

  Future<void> _bukaDialogTulisUlasan() async {
    final destinasi = _destinasi;
    if (destinasi == null) {
      return;
    }

    if (!widget.pengelolaSesi.sudahMasuk ||
        widget.pengelolaSesi.pengguna == null) {
      final masukBerhasil = await _mintaMasuk();
      if (!masukBerhasil || !mounted) {
        return;
      }
    }

    int ratingPilihan = 5;
    final kontrolKomentar = TextEditingController();
    String? pesanValidasi;
    bool sedangKirim = false;

    await showDialog<void>(
      context: context,
      builder: (konteksDialog) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text('Tulis Ulasan untuk ${destinasi.nama}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Berikan Penilaian Bintang',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (indeks) {
                        final nilai = indeks + 1;
                        return IconButton(
                          onPressed: () {
                            setDialogState(() {
                              ratingPilihan = nilai;
                            });
                          },
                          icon: Icon(
                            nilai <= ratingPilihan
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            color: WarnaJejakSumut.amberRating,
                            size: 32,
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: kontrolKomentar,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Ceritakan pengalaman Anda',
                        hintText: 'Minimal 10 karakter...',
                      ),
                    ),
                    if (pesanValidasi != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        pesanValidasi!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: WarnaJejakSumut.kadaluarsaTeks,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: sedangKirim
                      ? null
                      : () => Navigator.of(konteksDialog).pop(),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: sedangKirim
                      ? null
                      : () async {
                          if (kontrolKomentar.text.trim().length < 10) {
                            setDialogState(() {
                              pesanValidasi =
                                  'Komentar minimal terdiri dari 10 karakter.';
                            });
                            return;
                          }
                          setDialogState(() {
                            sedangKirim = true;
                            pesanValidasi = null;
                          });
                          try {
                            final pesan = await widget.layananBackend
                                .kirimUlasan(
                              idPengguna: widget.pengelolaSesi.pengguna!.id,
                              idDestinasi: destinasi.id,
                              rating: ratingPilihan,
                              komentar: kontrolKomentar.text,
                            );
                            if (context.mounted) {
                              Navigator.of(konteksDialog).pop();
                              _tampilkanSnackBar(pesan);
                              _muatDetail();
                            }
                          } on PengecualianApi catch (err) {
                            setDialogState(() {
                              pesanValidasi = err.pesan;
                              sedangKirim = false;
                            });
                          }
                        },
                  child: const Text('Kirim Ulasan'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _tampilkanSnackBar(String pesan) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_sedangMemuat) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail Destinasi')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_pesanError != null && _destinasi == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail Destinasi')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_pesanError!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _muatDetail,
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final destinasi = _destinasi!;
    final semuaFoto = <String>[
      if (destinasi.fotoUtama.isNotEmpty)
        widget.konfigurasiServer.selesaikanUrlFoto(destinasi.fotoUtama),
      ...destinasi.galeri
          .map((g) => widget.konfigurasiServer.selesaikanUrlFoto(g.urlFoto))
          .where((u) => u.isNotEmpty),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          destinasi.nama,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            onPressed: _sedangUbahFavorit ? null : _ubahFavorit,
            icon: Icon(
              _difavorit
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: _difavorit
                  ? WarnaJejakSumut.aksenTerakota
                  : WarnaJejakSumut.teksUtama,
            ),
            tooltip: _difavorit ? 'Hapus dari Favorit' : 'Simpan ke Favorit',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _muatDetail,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            // Galeri Foto dengan Scrim Overlay
            SizedBox(
              height: 250,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (semuaFoto.isEmpty)
                    const GambarDestinasi(url: '')
                  else
                    PageView.builder(
                      itemCount: semuaFoto.length,
                      onPageChanged: (indeks) {
                        setState(() {
                          _indeksGaleri = indeks;
                        });
                      },
                      itemBuilder: (_, indeks) => GambarDestinasi(
                        url: semuaFoto[indeks],
                        fit: BoxFit.cover,
                      ),
                    ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.05),
                              Colors.black.withValues(alpha: 0.65),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (destinasi.kategori.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: WarnaJejakSumut.primerTeal,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              destinasi.kategori,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        Text(
                          destinasi.nama,
                          style: gayaJudulSerif(
                            ukuran: 23,
                            warna: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              size: 15,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '${destinasi.wilayahTampil}, ${destinasi.provinsi}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            if (semuaFoto.length > 1)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${_indeksGaleri + 1}/${semuaFoto.length}',
                                  style: gayaAngkaTabular(
                                    ukuran: 11.5,
                                    warna: Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Metrik Singkat (Rating + Harga Tiket)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: WarnaJejakSumut.amberRating,
                            size: 24,
                          ),
                          const SizedBox(width: 6),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                destinasi.rataRating > 0
                                    ? '${destinasi.rataRating.toStringAsFixed(1)} / 5.0'
                                    : 'Belum ada rating',
                                style: gayaAngkaTabular(ukuran: 15),
                              ),
                              Text(
                                '${destinasi.jumlahUlasan} ulasan',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: WarnaJejakSumut.teksMetadata,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'Tiket Masuk',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: WarnaJejakSumut.teksMetadata,
                                ),
                              ),
                              Text(
                                formatRupiah(destinasi.hargaTiket),
                                style: gayaAngkaTabular(
                                  ukuran: 16,
                                  warna: destinasi.apakahGratis
                                      ? WarnaJejakSumut.aktifTeks
                                      : WarnaJejakSumut.aksenTerakota,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Deskripsi Naratif
                  if (destinasi.deskripsi.isNotEmpty) ...[
                    Text('Tentang Destinasi', style: gayaJudulSerif(ukuran: 20)),
                    const SizedBox(height: 8),
                    Text(
                      destinasi.deskripsi,
                      style: const TextStyle(
                        fontSize: 14.5,
                        height: 1.55,
                        color: WarnaJejakSumut.teksSekunder,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Informasi Operasional & Kontak
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Informasi Kunjungan',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (destinasi.jamOperasional.isNotEmpty)
                            _barisInfo(
                              Icons.schedule_rounded,
                              'Jam Buka',
                              destinasi.jamOperasional,
                            ),
                          if (destinasi.alamat.isNotEmpty)
                            _barisInfo(
                              Icons.location_on_outlined,
                              'Alamat',
                              destinasi.alamat,
                            ),
                          if (destinasi.pengelola.isNotEmpty)
                            _barisInfo(
                              Icons.account_balance_outlined,
                              'Pengelola',
                              destinasi.pengelola,
                            ),
                          if (destinasi.noTelp.isNotEmpty ||
                              destinasi.kontak.isNotEmpty)
                            _barisInfo(
                              Icons.phone_outlined,
                              'Kontak',
                              destinasi.noTelp.isNotEmpty
                                  ? destinasi.noTelp
                                  : destinasi.kontak,
                            ),
                          if (destinasi.punyaKoordinat) ...[
                            const SizedBox(height: 6),
                            OutlinedButton.icon(
                              onPressed: () {
                                final uri = Uri.parse(
                                  'https://www.google.com/maps/search/?api=1&query=${destinasi.latitude},${destinasi.longitude}',
                                );
                                launchUrl(
                                  uri,
                                  mode: LaunchMode.externalApplication,
                                );
                              },
                              icon: const Icon(Icons.map_outlined, size: 18),
                              label: const Text('Buka Lokasi di Google Maps'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // Fasilitas
                  if (destinasi.daftarFasilitas.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text('Fasilitas Tersedia', style: gayaJudulSerif(ukuran: 19)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: destinasi.daftarFasilitas
                          .map(
                            (f) => Chip(
                              avatar: const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 16,
                                color: WarnaJejakSumut.sekunderHutan,
                              ),
                              label: Text(f),
                              backgroundColor: WarnaJejakSumut.permukaan,
                            ),
                          )
                          .toList(),
                    ),
                  ],

                  const SizedBox(height: 18),

                  // Kartu Pemesanan Tiket (HANYA MUNCUL BILA DESTINASI BERBAYAR)
                  if (!destinasi.apakahGratis)
                    _bangunKartuPemesanan(destinasi)
                  else
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: WarnaJejakSumut.aktifLatar,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: WarnaJejakSumut.aktifTeks.withValues(
                            alpha: 0.25,
                          ),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.confirmation_number_outlined,
                            color: WarnaJejakSumut.aktifTeks,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Tiket Masuk Gratis — Anda dapat langsung berkunjung ke lokasi tanpa melakukan reservasi.',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: WarnaJejakSumut.aktifTeks,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 22),

                  // Peta Interaktif Mitra & Cek Tarif Transportasi
                  PetaMitraHybrid(
                    destinasi: destinasi,
                    layananApiMitra: widget.layananApiMitra,
                    konfigurasiServer: widget.konfigurasiServer,
                  ),

                  const SizedBox(height: 24),

                  // Bagian Ulasan Pengunjung
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Ulasan Pengunjung (${destinasi.jumlahUlasan})',
                          style: gayaJudulSerif(ukuran: 20),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _bukaDialogTulisUlasan,
                        icon: const Icon(Icons.rate_review_outlined, size: 18),
                        label: const Text('Tulis Ulasan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_daftarUlasan.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Belum ada ulasan untuk destinasi ini. Jadilah pengunjung pertama yang berbagi pengalaman.',
                          style: TextStyle(color: WarnaJejakSumut.teksMetadata),
                        ),
                      ),
                    )
                  else ...[
                    ..._daftarUlasan.map(
                      (u) => Card(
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
                                      u.namaPengguna,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Row(
                                    children: List.generate(
                                      5,
                                      (i) => Icon(
                                        i < u.rating
                                            ? Icons.star_rounded
                                            : Icons.star_border_rounded,
                                        size: 16,
                                        color: WarnaJejakSumut.amberRating,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (u.dibuatPada.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  formatTanggalWaktuIndonesia(u.dibuatPada),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: WarnaJejakSumut.teksMetadata,
                                  ),
                                ),
                              ],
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
                      ),
                    ),
                    if (_paginasiUlasan != null &&
                        _paginasiUlasan!.halamanSekarang <
                            _paginasiUlasan!.totalHalaman)
                      Center(
                        child: OutlinedButton(
                          onPressed:
                              _sedangMuatUlasan ? null : _muatUlasanBerikutnya,
                          child: _sedangMuatUlasan
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Muat Ulasan Lainnya'),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _barisInfo(IconData ikon, String label, String nilai) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 17, color: WarnaJejakSumut.primerTeal),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  fontSize: 13.5,
                  color: WarnaJejakSumut.teksSekunder,
                ),
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: WarnaJejakSumut.teksUtama,
                    ),
                  ),
                  TextSpan(text: nilai),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bangunKartuPemesanan(DestinasiModel destinasi) {
    final totalHarga = destinasi.hargaTiket * _jumlahPengunjung;
    final teksTanggal =
        '${_tanggalKunjungan.year.toString().padLeft(4, '0')}-'
        '${_tanggalKunjungan.month.toString().padLeft(2, '0')}-'
        '${_tanggalKunjungan.day.toString().padLeft(2, '0')}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pesan Tiket Kunjungan', style: gayaJudulSerif(ukuran: 19)),
            const SizedBox(height: 4),
            Text(
              'Harga tiket ${formatRupiah(destinasi.hargaTiket)} per pengunjung',
              style: const TextStyle(
                fontSize: 13,
                color: WarnaJejakSumut.teksSekunder,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final awalWib = _hariIniWib();
                      final dipilih = await showDatePicker(
                        context: context,
                        initialDate: _tanggalKunjungan.isBefore(awalWib)
                            ? awalWib
                            : _tanggalKunjungan,
                        firstDate: awalWib,
                        lastDate: awalWib.add(const Duration(days: 365)),
                      );
                      if (dipilih != null) {
                        setState(() {
                          _tanggalKunjungan = dipilih;
                          _pesanErrorPemesanan = null;
                        });
                      }
                    },
                    icon: const Icon(Icons.calendar_today_outlined, size: 17),
                    label: Text(formatTanggalIndonesia(teksTanggal)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Text(
                  'Jumlah Pengunjung:',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                IconButton(
                  onPressed: _jumlahPengunjung > 1
                      ? () => setState(() => _jumlahPengunjung--)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                ),
                Text(
                  '$_jumlahPengunjung',
                  style: gayaAngkaTabular(ukuran: 16),
                ),
                IconButton(
                  onPressed: _jumlahPengunjung < 20
                      ? () => setState(() => _jumlahPengunjung++)
                      : null,
                  icon: const Icon(Icons.add_circle_outline_rounded),
                ),
              ],
            ),
            const Divider(height: 16),
            Row(
              children: [
                const Text(
                  'Total Estimasi',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Text(
                  formatRupiah(totalHarga),
                  style: gayaAngkaTabular(
                    ukuran: 18,
                    warna: WarnaJejakSumut.aksenTerakota,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_pesanErrorPemesanan != null &&
                _pesanErrorPemesanan!.isNotEmpty) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: WarnaJejakSumut.kadaluarsaLatar,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: WarnaJejakSumut.kadaluarsaTeks.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 18,
                      color: WarnaJejakSumut.kadaluarsaTeks,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _pesanErrorPemesanan!,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: WarnaJejakSumut.kadaluarsaTeks,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            FilledButton.icon(
              onPressed: _sedangPesanTiket ? null : _prosesPesanTiket,
              icon: _sedangPesanTiket
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.confirmation_number_outlined, size: 18),
              label: const Text('Pesan & Terbitkan E-Pass'),
            ),
          ],
        ),
      ),
    );
  }
}
