import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../inti/format_wisata.dart';
import '../inti/tema_jejaksumut.dart';
import '../komponen/badge_status_reservasi.dart';
import '../layanan/layanan_api_backend.dart';
import '../layanan/pengecualian_api.dart';
import '../model/reservasi_model.dart';

/// Halaman E-Pass Digital berbentuk boarding-pass dengan QR Code dan status Aktif/Kadaluarsa.
class HalamanEtiket extends StatefulWidget {
  final ReservasiModel? tiketAwal;
  final String kodeAtauId;
  final LayananApiBackend layananBackend;

  const HalamanEtiket({
    super.key,
    required this.kodeAtauId,
    required this.layananBackend,
    this.tiketAwal,
  });

  @override
  State<HalamanEtiket> createState() => _HalamanEtiketState();
}

class _HalamanEtiketState extends State<HalamanEtiket> {
  ReservasiModel? _tiket;
  bool _sedangMemuat = true;
  bool _sedangBatalkan = false;
  String? _pesanError;

  @override
  void initState() {
    super.initState();
    _tiket = widget.tiketAwal;
    _muatDetailEtiket();
  }

  Future<void> _muatDetailEtiket() async {
    setState(() {
      _sedangMemuat = _tiket == null;
      _pesanError = null;
    });

    try {
      final detail = await widget.layananBackend.ambilDetailPemesanan(
        widget.kodeAtauId,
      );
      if (mounted) {
        setState(() {
          _tiket = detail;
          _sedangMemuat = false;
        });
      }
    } catch (kesalahan) {
      if (mounted) {
        setState(() {
          if (_tiket == null) {
            _pesanError = kesalahan.toString();
          }
          _sedangMemuat = false;
        });
      }
    }
  }

  Future<void> _batalkanTiket() async {
    final tiket = _tiket;
    if (_sedangBatalkan || tiket == null || !tiket.apakahAktif) {
      return;
    }

    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (konteksDialog) {
        return AlertDialog(
          title: const Text('Batalkan Tiket Kunjungan?'),
          content: Text(
            'Tiket ${tiket.kodePemesanan} untuk ${tiket.namaDestinasi} akan dibatalkan dan dihapus dari daftar tiket aktif Anda.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(konteksDialog).pop(false),
              child: const Text('Kembali'),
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

    if (konfirmasi != true || !mounted) {
      return;
    }

    setState(() {
      _sedangBatalkan = true;
    });

    var berhasilBatalkan = false;
    try {
      final kodeCadangan = tiket.kodePemesanan.isNotEmpty
          ? tiket.kodePemesanan
          : widget.kodeAtauId;
      final pesan = await widget.layananBackend.batalkanPemesanan(
        tiket.id,
        kodePemesanan: kodeCadangan,
      );
      berhasilBatalkan = true;
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
      );
      Navigator.of(context).pop(true);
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
      if (!berhasilBatalkan && mounted) {
        setState(() {
          _sedangBatalkan = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('E-Pass Digital')),
      body: _sedangMemuat
          ? const Center(child: CircularProgressIndicator())
          : _pesanError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_pesanError!, textAlign: TextAlign.center),
                  ),
                )
              : _bangunKontenEtiket(_tiket!),
    );
  }

  Widget _bangunKontenEtiket(ReservasiModel tiket) {
    final status = tiket.statusTerhitung;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'E-PASS WISATA SUMUT',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                            color: WarnaJejakSumut.primerTeal,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tiket.namaDestinasi,
                          style: gayaJudulSerif(ukuran: 22),
                        ),
                      ],
                    ),
                  ),
                  BadgeStatusReservasi(status: status),
                ],
              ),
              if (tiket.namaKabupatenKota.isNotEmpty ||
                  tiket.kotaDestinasi.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  tiket.namaKabupatenKota.isNotEmpty
                      ? tiket.namaKabupatenKota
                      : tiket.kotaDestinasi,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: WarnaJejakSumut.teksSekunder,
                  ),
                ),
              ],
              const Divider(height: 28),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: WarnaJejakSumut.batasHalus),
                  ),
                  child: QrImageView(
                    data: tiket.kodePemesanan.isNotEmpty
                        ? tiket.kodePemesanan
                        : 'JEJAKSUMUT-${tiket.id}',
                    size: 185,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: WarnaJejakSumut.primerTeal,
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: WarnaJejakSumut.teksUtama,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    tiket.kodePemesanan,
                    style: gayaAngkaTabular(
                      ukuran: 18,
                      warna: WarnaJejakSumut.primerTeal,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Salin kode pemesanan',
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: tiket.kodePemesanan),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Kode E-Pass disalin ke clipboard.'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                  ),
                ],
              ),
              const Divider(height: 24),
              _barisDetail('Nama Pengunjung', tiket.namaPemesan),
              _barisDetail(
                'Tanggal Kunjungan',
                formatTanggalIndonesia(tiket.tanggalKunjungan),
              ),
              _barisDetail(
                'Jumlah Pengunjung',
                '${tiket.jumlahPengunjung} orang',
              ),
              _barisDetail('Total Biaya Tiket', formatRupiah(tiket.totalHarga)),
              if (tiket.alamatDestinasi.isNotEmpty)
                _barisDetail('Alamat Lokasi', tiket.alamatDestinasi),
              if (tiket.jamBukaDestinasi.isNotEmpty &&
                  tiket.jamTutupDestinasi.isNotEmpty)
                _barisDetail(
                  'Jam Operasional',
                  '${tiket.jamBukaDestinasi} – ${tiket.jamTutupDestinasi} WIB',
                ),
              const SizedBox(height: 18),
              if (status.apakahAktif)
                OutlinedButton.icon(
                  onPressed: _sedangBatalkan ? null : _batalkanTiket,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: WarnaJejakSumut.kadaluarsaTeks,
                    side: const BorderSide(
                      color: WarnaJejakSumut.kadaluarsaTeks,
                    ),
                  ),
                  icon: _sedangBatalkan
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cancel_outlined, size: 18),
                  label: const Text('Batalkan Tiket'),
                )
              else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: WarnaJejakSumut.kadaluarsaLatar,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Masa berlaku tiket ini telah melewati tanggal kunjungan (Kadaluarsa).',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: WarnaJejakSumut.kadaluarsaTeks,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _barisDetail(String label, String nilai) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: WarnaJejakSumut.teksMetadata,
              ),
            ),
          ),
          Expanded(
            child: Text(
              nilai,
              style: gayaAngkaTabular(
                ukuran: 13.5,
                tebal: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
