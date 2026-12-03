import 'dart:async';

import 'package:flutter/material.dart';

import '../../inti/format_wisata.dart';
import '../../inti/tema_jejaksumut.dart';
import '../../komponen/badge_status_reservasi.dart';
import '../../layanan/layanan_api_backend.dart';
import '../../model/destinasi_model.dart';
import '../../model/reservasi_model.dart';
import 'modal_detail_reservasi_admin.dart';

/// Halaman Data Reservasi read-only untuk Admin: ringkasan jumlah, pencarian,
/// filter Semua/Aktif/Kadaluarsa, pengurutan, tanpa nominal uang maupun tombol transaksi.
class HalamanReservasiAdmin extends StatefulWidget {
  final LayananApiBackend layananBackend;

  const HalamanReservasiAdmin({
    super.key,
    required this.layananBackend,
  });

  @override
  State<HalamanReservasiAdmin> createState() => _HalamanReservasiAdminState();
}

class _HalamanReservasiAdminState extends State<HalamanReservasiAdmin> {
  final TextEditingController _kontrolCari = TextEditingController();
  Timer? _debounce;

  bool _sedangMemuat = true;
  bool _sedangMuatLagi = false;
  String? _pesanError;

  String _filterStatus = ''; // '' = Semua | 'aktif' | 'kadaluarsa'
  String _urutan = 'dibuat_terbaru';

  RingkasanReservasiModel _ringkasan = const RingkasanReservasiModel(
    total: 0,
    aktif: 0,
    kadaluarsa: 0,
  );
  List<ReservasiAdminModel> _daftarReservasi = const [];
  PaginasiModel _paginasi = const PaginasiModel(
    halamanSekarang: 1,
    batasPerHalaman: 15,
    totalData: 0,
    totalHalaman: 1,
  );

  @override
  void initState() {
    super.initState();
    _muatReservasi(halaman: 1);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _kontrolCari.dispose();
    super.dispose();
  }

  Future<void> _muatReservasi({required int halaman}) async {
    setState(() {
      if (halaman == 1) {
        _sedangMemuat = true;
      } else {
        _sedangMuatLagi = true;
      }
      _pesanError = null;
    });

    try {
      final hasil = await widget.layananBackend.ambilDaftarReservasiAdmin(
        status: _filterStatus,
        cari: _kontrolCari.text,
        urut: _urutan,
        halaman: halaman,
        batas: 15,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _ringkasan = hasil.ringkasan;
        if (halaman == 1) {
          _daftarReservasi = hasil.daftarReservasi;
        } else {
          _daftarReservasi = [..._daftarReservasi, ...hasil.daftarReservasi];
        }
        _paginasi = hasil.paginasi;
        _sedangMemuat = false;
        _sedangMuatLagi = false;
      });
    } catch (err) {
      if (!mounted) {
        return;
      }
      setState(() {
        _pesanError = err.toString();
        _sedangMemuat = false;
        _sedangMuatLagi = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Data Reservasi'),
        actions: [
          IconButton(
            onPressed: () => _muatReservasi(halaman: 1),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: WarnaJejakSumut.permukaan,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Ringkasan Total / Aktif / Kadaluarsa (Tanpa nominal uang)
                Row(
                  children: [
                    _kartuHitungan(
                      'Total Reservasi',
                      _ringkasan.total,
                      WarnaJejakSumut.primerTeal,
                    ),
                    const SizedBox(width: 8),
                    _kartuHitungan(
                      'Aktif',
                      _ringkasan.aktif,
                      WarnaJejakSumut.aktifTeks,
                    ),
                    const SizedBox(width: 8),
                    _kartuHitungan(
                      'Kadaluarsa',
                      _ringkasan.kadaluarsa,
                      WarnaJejakSumut.kadaluarsaTeks,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _kontrolCari,
                  onChanged: (_) {
                    _debounce?.cancel();
                    _debounce = Timer(
                      const Duration(milliseconds: 450),
                      () => _muatReservasi(halaman: 1),
                    );
                  },
                  decoration: const InputDecoration(
                    hintText: 'Cari nama pemesan, destinasi, kode, atau email...',
                    isDense: true,
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _chipStatus('', 'Semua'),
                            const SizedBox(width: 6),
                            _chipStatus('aktif', 'Aktif'),
                            const SizedBox(width: 6),
                            _chipStatus('kadaluarsa', 'Kadaluarsa'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: _urutan,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(
                          value: 'dibuat_terbaru',
                          child: Text('Terbaru dibuat'),
                        ),
                        DropdownMenuItem(
                          value: 'tanggal_terbaru',
                          child: Text('Kunjungan terbaru'),
                        ),
                        DropdownMenuItem(
                          value: 'tanggal_terlama',
                          child: Text('Kunjungan terlama'),
                        ),
                        DropdownMenuItem(
                          value: 'nama_az',
                          child: Text('Nama A–Z'),
                        ),
                        DropdownMenuItem(
                          value: 'status',
                          child: Text('Status'),
                        ),
                      ],
                      onChanged: (nilai) {
                        if (nilai != null) {
                          setState(() {
                            _urutan = nilai;
                          });
                          _muatReservasi(halaman: 1);
                        }
                      },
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
                                onPressed: () => _muatReservasi(halaman: 1),
                                child: const Text('Muat Ulang'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _daftarReservasi.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'Tidak ada data reservasi yang cocok.',
                                style: TextStyle(
                                  color: WarnaJejakSumut.teksMetadata,
                                ),
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: () => _muatReservasi(halaman: 1),
                            child: ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _daftarReservasi.length + 1,
                              itemBuilder: (context, indeks) {
                                if (indeks == _daftarReservasi.length) {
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
                                          : () => _muatReservasi(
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

                                final item = _daftarReservasi[indeks];
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () =>
                                        tampilkanModalDetailReservasiAdmin(
                                      context,
                                      item,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item.namaPemesan,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 15,
                                                  ),
                                                ),
                                              ),
                                              BadgeStatusReservasi(
                                                status: item.statusTerhitung,
                                                ukuranKompak: true,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            item.namaDestinasi,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13.5,
                                              color: WarnaJejakSumut.primerTeal,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Kunjungan: ${formatTanggalIndonesia(item.tanggalKunjungan)} · ${item.jumlahPengunjung} orang',
                                            style: gayaAngkaTabular(
                                              ukuran: 12.5,
                                              tebal: FontWeight.w500,
                                              warna:
                                                  WarnaJejakSumut.teksSekunder,
                                            ),
                                          ),
                                          if (item.emailPemesan.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              item.emailPemesan,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: WarnaJejakSumut
                                                    .teksMetadata,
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
          ),
        ],
      ),
    );
  }

  Widget _kartuHitungan(String label, int jumlah, Color warna) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: WarnaJejakSumut.latarUtama,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: WarnaJejakSumut.batasHalus),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: WarnaJejakSumut.teksMetadata,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$jumlah',
              style: gayaAngkaTabular(ukuran: 18, warna: warna),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipStatus(String kode, String label) {
    final dipilih = _filterStatus == kode;
    return ChoiceChip(
      label: Text(label),
      selected: dipilih,
      onSelected: (_) {
        setState(() {
          _filterStatus = kode;
        });
        _muatReservasi(halaman: 1);
      },
    );
  }
}
