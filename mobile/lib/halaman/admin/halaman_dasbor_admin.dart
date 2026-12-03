import 'package:flutter/material.dart';

import '../../inti/format_wisata.dart';
import '../../inti/konfigurasi_server.dart';
import '../../inti/tema_jejaksumut.dart';
import '../../komponen/badge_status_reservasi.dart';
import '../../layanan/layanan_api_backend.dart';
import '../../model/reservasi_model.dart';
import 'dialog_pengaturan_server_admin.dart';
import 'modal_detail_reservasi_admin.dart';

/// Halaman Dasbor Admin (3 kartu KPI tanpa E-Pass Aktif dan tanpa nominal uang).
class HalamanDasborAdmin extends StatefulWidget {
  final LayananApiBackend layananBackend;
  final KonfigurasiServer konfigurasiServer;
  final VoidCallback onBukaKelolaDestinasi;
  final VoidCallback onBukaDataReservasi;
  final VoidCallback onBukaModerasiUlasan;

  const HalamanDasborAdmin({
    super.key,
    required this.layananBackend,
    required this.konfigurasiServer,
    required this.onBukaKelolaDestinasi,
    required this.onBukaDataReservasi,
    required this.onBukaModerasiUlasan,
  });

  @override
  State<HalamanDasborAdmin> createState() => _HalamanDasborAdminState();
}

class _HalamanDasborAdminState extends State<HalamanDasborAdmin> {
  bool _sedangMemuat = true;
  String? _pesanError;
  StatistikAdminModel? _statistik;

  @override
  void initState() {
    super.initState();
    _muatStatistik();
  }

  Future<void> _muatStatistik() async {
    setState(() {
      _sedangMemuat = true;
      _pesanError = null;
    });

    try {
      final hasil = await widget.layananBackend.ambilStatistikAdmin();
      if (mounted) {
        setState(() {
          _statistik = hasil;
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

  Future<void> _bukaPengaturanServer() async {
    final tersimpan = await tampilkanDialogPengaturanServerAdmin(
      context: context,
      konfigurasiServer: widget.konfigurasiServer,
      layananBackend: widget.layananBackend,
    );
    if (tersimpan && mounted) {
      _muatStatistik();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dasbor Pengelola'),
        actions: [
          IconButton(
            onPressed: _bukaPengaturanServer,
            icon: const Icon(Icons.dns_outlined),
            tooltip: 'Pengaturan Server API & Mitra',
          ),
          IconButton(
            onPressed: _muatStatistik,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang dasbor',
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
                          onPressed: _muatStatistik,
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _muatStatistik,
                  child: _bangunKontenDasbor(_statistik!),
                ),
    );
  }

  Widget _bangunKontenDasbor(StatistikAdminModel data) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 3 Kartu KPI Inti (Tanpa E-Pass Aktif & Tanpa Nominal Uang)
        Card(
          color: WarnaJejakSumut.primerTeal,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.onBukaDataReservasi,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'DATA RESERVASI KUNJUNGAN',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${data.ringkasanReservasi.total}',
                          style: gayaAngkaTabular(
                            ukuran: 30,
                            warna: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${data.ringkasanReservasi.aktif} Aktif · ${data.ringkasanReservasi.kadaluarsa} Kadaluarsa',
                          style: gayaAngkaTabular(
                            ukuran: 13,
                            tebal: FontWeight.w600,
                            warna: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.confirmation_number_outlined,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: widget.onBukaKelolaDestinasi,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'DESTINASI WISATA',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: WarnaJejakSumut.teksMetadata,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${data.jumlahDestinasi}',
                          style: gayaAngkaTabular(
                            ukuran: 26,
                            warna: WarnaJejakSumut.primerTeal,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Kelola katalog →',
                          style: TextStyle(
                            fontSize: 12,
                            color: WarnaJejakSumut.teksSekunder,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PENGGUNA TERDAFTAR',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: WarnaJejakSumut.teksMetadata,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${data.jumlahPengguna}',
                        style: gayaAngkaTabular(
                          ukuran: 26,
                          warna: WarnaJejakSumut.sekunderHutan,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Member & Pengelola',
                        style: TextStyle(
                          fontSize: 12,
                          color: WarnaJejakSumut.teksSekunder,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Data Reservasi Terbaru (Read-Only, klik hanya buka detail informasi)
        Row(
          children: [
            Expanded(
              child: Text(
                'Data Reservasi Terbaru',
                style: gayaJudulSerif(ukuran: 19),
              ),
            ),
            TextButton(
              onPressed: widget.onBukaDataReservasi,
              child: const Text('Lihat Semua'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (data.reservasiTerbaru.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Belum ada data reservasi terbaru.',
                style: TextStyle(color: WarnaJejakSumut.teksMetadata),
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: data.reservasiTerbaru.asMap().entries.map((entri) {
                final item = entri.value;
                return Column(
                  children: [
                    ListTile(
                      onTap: () =>
                          tampilkanModalDetailReservasiAdmin(context, item),
                      title: Text(
                        item.namaPemesan,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        '${item.namaDestinasi} · ${formatTanggalIndonesia(item.tanggalKunjungan)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      trailing: BadgeStatusReservasi(
                        status: item.statusTerhitung,
                        ukuranKompak: true,
                      ),
                    ),
                    if (entri.key < data.reservasiTerbaru.length - 1)
                      const Divider(height: 1),
                  ],
                );
              }).toList(),
            ),
          ),

        const SizedBox(height: 20),

        // Ulasan Terbaru
        Row(
          children: [
            Expanded(
              child: Text(
                'Ulasan Pengunjung Terbaru',
                style: gayaJudulSerif(ukuran: 19),
              ),
            ),
            TextButton(
              onPressed: widget.onBukaModerasiUlasan,
              child: const Text('Moderasi'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (data.ulasanTerbaru.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Belum ada ulasan terbaru.',
                style: TextStyle(color: WarnaJejakSumut.teksMetadata),
              ),
            ),
          )
        else
          ...data.ulasanTerbaru.take(4).map(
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
                                u.namaDestinasi.isNotEmpty
                                    ? '${u.namaPengguna} · ${u.namaDestinasi}'
                                    : u.namaPengguna,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 16,
                                  color: WarnaJejakSumut.amberRating,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  '${u.rating}',
                                  style: gayaAngkaTabular(ukuran: 13),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          u.komentar,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: WarnaJejakSumut.teksSekunder,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ],
    );
  }
}
