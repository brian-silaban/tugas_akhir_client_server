import 'package:flutter/material.dart';
import '../inti/format_wisata.dart';
import '../inti/tema_jejaksumut.dart';

/// Lencana status reservasi tunggal (hanya hijau Aktif atau merah/abu Kadaluarsa).
class BadgeStatusReservasi extends StatelessWidget {
  final InfoStatusReservasi status;
  final bool ukuranKompak;

  const BadgeStatusReservasi({
    super.key,
    required this.status,
    this.ukuranKompak = false,
  });

  @override
  Widget build(BuildContext context) {
    final aktif = status.apakahAktif;
    final latar = aktif
        ? WarnaJejakSumut.aktifLatar
        : WarnaJejakSumut.kadaluarsaLatar;
    final teks = aktif
        ? WarnaJejakSumut.aktifTeks
        : WarnaJejakSumut.kadaluarsaTeks;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: ukuranKompak ? 8 : 10,
        vertical: ukuranKompak ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: teks.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            aktif ? Icons.check_circle_rounded : Icons.schedule_rounded,
            size: ukuranKompak ? 13 : 15,
            color: teks,
          ),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: TextStyle(
              fontSize: ukuranKompak ? 11 : 12,
              fontWeight: FontWeight.w700,
              color: teks,
            ),
          ),
        ],
      ),
    );
  }
}
