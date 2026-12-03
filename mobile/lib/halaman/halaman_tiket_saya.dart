import 'package:flutter/material.dart';

import '../inti/format_wisata.dart';
import '../inti/konfigurasi_server.dart';
import '../inti/pengelola_sesi.dart';
import '../inti/tema_jejaksumut.dart';
import '../komponen/badge_status_reservasi.dart';
import '../layanan/layanan_api_backend.dart';
import '../layanan/pengecualian_api.dart';
import '../model/reservasi_model.dart';
import 'halaman_etiket.dart';
import 'halaman_masuk.dart';

/// Halaman daftar tiket wisata Member dengan status tunggal Aktif / Kadaluarsa.
class HalamanTiketSaya extends StatefulWidget {
  final LayananApiBackend layananBackend;
  final KonfigurasiServer konfigurasiServer;
  final PengelolaSesi pengelolaSesi;

  const HalamanTiketSaya({
    super.key,
    required this.layananBackend,
    required this.konfigurasiServer,
    required this.pengelolaSesi,
  });

  @override
  State<HalamanTiketSaya> createState() => _HalamanTiketSayaState();
}

class _HalamanTiketSayaState extends State<HalamanTiketSaya> {
  bool _sedangMemuat = false;
  int? _idSedangBatalkan;
  String? _pesanError;
  List<ReservasiModel> _daftarTiket = const [];

  @override
  void initState() {
    super.initState();
    widget.pengelolaSesi.addListener(_saatSesiBerubah);
    if (widget.pengelolaSesi.sudahMasuk) {
      _muatTiket();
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
      _muatTiket();
    } else {
      setState(() {
        _daftarTiket = const [];
      });
    }
  }

  Future<void> _muatTiket() async {
    final pengguna = widget.pengelolaSesi.pengguna;
    if (pengguna == null) {
      return;
    }

    setState(() {
      _sedangMemuat = true;
      _pesanError = null;
    });

    try {
      final daftar = await widget.layananBackend.ambilDaftarPemesananMember(
        pengguna.id,
      );
      if (mounted) {
        setState(() {
          _daftarTiket = daftar;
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

  Future<void> _konfirmasiBatalkan(ReservasiModel tiket) async {
    if (_idSedangBatalkan != null) {
      return;
    }

    final setuju = await showDialog<bool>(
      context: context,
      builder: (konteksDialog) {
        return AlertDialog(
          title: const Text('Batalkan Tiket?'),
          content: Text(
            'Anda yakin ingin membatalkan tiket ${tiket.kodePemesanan} untuk ${tiket.namaDestinasi}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(konteksDialog).pop(false),
              child: const Text('Tidak'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: WarnaJejakSumut.kadaluarsaTeks,
              ),
              onPressed: () => Navigator.of(konteksDialog).pop(true),
              child: const Text('Ya, Batalkan'),
            ),
          ],
        );
      },
    );

    if (setuju != true || !mounted) {
      return;
    }

    setState(() {
      _idSedangBatalkan = tiket.id;
    });

    try {
      final pesan = await widget.layananBackend.batalkanPemesanan(
        tiket.id,
        kodePemesanan: tiket.kodePemesanan,
      );
      if (mounted) {
        // Hapus langsung dari tampilan agar daftar segera sinkron sambil memuat ulang dari server
        setState(() {
          _daftarTiket = _daftarTiket
              .where((item) => item.id != tiket.id)
              .toList();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
        );
        _muatTiket();
      }
    } on PengecualianApi catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.pesan), behavior: SnackBarBehavior.floating),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal membatalkan tiket. Periksa koneksi lalu coba lagi.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _idSedangBatalkan = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.pengelolaSesi.sudahMasuk) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tiket Saya')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.confirmation_number_outlined,
                  size: 48,
                  color: WarnaJejakSumut.primerTeal,
                ),
                const SizedBox(height: 12),
                Text(
                  'Masuk untuk Melihat Tiket & E-Pass',
                  style: gayaJudulSerif(ukuran: 21),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Akses riwayat tiket wisata berbayar dan tampilkan QR E-Pass di loket masuk destinasi.',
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
        title: const Text('Tiket & E-Pass Saya'),
        actions: [
          IconButton(
            onPressed: _muatTiket,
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
                          onPressed: _muatTiket,
                          child: const Text('Muat Ulang'),
                        ),
                      ],
                    ),
                  ),
                )
              : _daftarTiket.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Belum ada tiket kunjungan yang dipesan.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: WarnaJejakSumut.teksMetadata),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _muatTiket,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _daftarTiket.length,
                        itemBuilder: (context, indeks) {
                          final tiket = _daftarTiket[indeks];
                          final status = tiket.statusTerhitung;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () async {
                                final berubah =
                                    await Navigator.of(context).push<bool>(
                                  MaterialPageRoute<bool>(
                                    builder: (_) => HalamanEtiket(
                                      kodeAtauId: tiket.kodePemesanan.isNotEmpty
                                          ? tiket.kodePemesanan
                                          : '${tiket.id}',
                                      tiketAwal: tiket,
                                      layananBackend: widget.layananBackend,
                                    ),
                                  ),
                                );
                                if (berubah == true) {
                                  _muatTiket();
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            tiket.kodePemesanan,
                                            style: gayaAngkaTabular(
                                              ukuran: 13.5,
                                              warna: WarnaJejakSumut.primerTeal,
                                            ),
                                          ),
                                        ),
                                        BadgeStatusReservasi(
                                          status: status,
                                          ukuranKompak: true,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      tiket.namaDestinasi,
                                      style: gayaJudulSerif(ukuran: 18),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Kunjungan: ${formatTanggalIndonesia(tiket.tanggalKunjungan)} · ${tiket.jumlahPengunjung} orang',
                                      style: gayaAngkaTabular(
                                        ukuran: 13,
                                        tebal: FontWeight.w500,
                                        warna: WarnaJejakSumut.teksSekunder,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            formatRupiah(tiket.totalHarga),
                                            style: gayaAngkaTabular(
                                              ukuran: 15,
                                              warna:
                                                  WarnaJejakSumut.aksenTerakota,
                                            ),
                                          ),
                                        ),
                                        const Text(
                                          'Lihat E-Pass',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                            color: WarnaJejakSumut.primerTeal,
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 15,
                                          color: WarnaJejakSumut.primerTeal,
                                        ),
                                      ],
                                    ),
                                    if (status.apakahAktif) ...[
                                      const SizedBox(height: 8),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: OutlinedButton.icon(
                                          onPressed: _idSedangBatalkan != null
                                              ? null
                                              : () =>
                                                    _konfirmasiBatalkan(tiket),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: WarnaJejakSumut
                                                .kadaluarsaTeks,
                                            side: const BorderSide(
                                              color: WarnaJejakSumut
                                                  .kadaluarsaTeks,
                                            ),
                                            minimumSize: const Size(44, 44),
                                          ),
                                          icon: _idSedangBatalkan == tiket.id
                                              ? const SizedBox(
                                                  width: 15,
                                                  height: 15,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                                )
                                              : const Icon(
                                                  Icons.cancel_outlined,
                                                  size: 17,
                                                ),
                                          label: const Text('Batalkan Tiket'),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
