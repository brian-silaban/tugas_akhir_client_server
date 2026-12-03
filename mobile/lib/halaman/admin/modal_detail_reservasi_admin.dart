import 'package:flutter/material.dart';

import '../../inti/format_wisata.dart';
import '../../inti/tema_jejaksumut.dart';
import '../../komponen/badge_status_reservasi.dart';
import '../../model/reservasi_model.dart';

/// Menampilkan modal rincian informasi reservasi (read-only untuk Admin, tanpa nominal uang maupun aksi transaksi).
Future<void> tampilkanModalDetailReservasiAdmin(
  BuildContext context,
  ReservasiAdminModel item,
) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: WarnaJejakSumut.permukaan,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (konteksSheet) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: WarnaJejakSumut.batasHalus,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'RINCIAN DATA RESERVASI',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: WarnaJejakSumut.primerTeal,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.kodePemesanan.isNotEmpty
                              ? item.kodePemesanan
                              : '#${item.id}',
                          style: gayaAngkaTabular(
                            ukuran: 18,
                            warna: WarnaJejakSumut.teksUtama,
                          ),
                        ),
                      ],
                    ),
                  ),
                  BadgeStatusReservasi(status: item.statusTerhitung),
                ],
              ),
              const Divider(height: 22),
              _barisInfo('Nama Pemesan', item.namaPemesan),
              if (item.emailPemesan.isNotEmpty)
                _barisInfo('Kontak / Email', item.emailPemesan),
              _barisInfo('Destinasi / Layanan', item.namaDestinasi),
              if (item.kotaDestinasi.isNotEmpty)
                _barisInfo('Wilayah', item.kotaDestinasi),
              _barisInfo(
                'Tanggal Kunjungan',
                formatTanggalIndonesia(item.tanggalKunjungan),
              ),
              _barisInfo('Jumlah Orang', '${item.jumlahPengunjung} orang'),
              if (item.dibuatPada.isNotEmpty)
                _barisInfo(
                  'Tanggal Dibuat',
                  formatTanggalWaktuIndonesia(item.dibuatPada),
                ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => Navigator.of(konteksSheet).pop(),
                child: const Text('Tutup'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Widget _barisInfo(String label, String nilai) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 136,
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
