import 'package:flutter/material.dart';
import '../inti/format_wisata.dart';
import '../inti/konfigurasi_server.dart';
import '../inti/tema_jejaksumut.dart';
import '../model/destinasi_model.dart';
import 'gambar_destinasi.dart';

/// Kartu destinasi bergaya editorial dengan kepadatan informasi tinggi dan kontras terjaga.
class KartuDestinasi extends StatelessWidget {
  final DestinasiModel destinasi;
  final KonfigurasiServer konfigurasiServer;
  final VoidCallback onKetuk;
  final bool tampilkanTombolFavorit;
  final bool sudahDifavorit;
  final VoidCallback? onUbahFavorit;

  const KartuDestinasi({
    super.key,
    required this.destinasi,
    required this.konfigurasiServer,
    required this.onKetuk,
    this.tampilkanTombolFavorit = false,
    this.sudahDifavorit = false,
    this.onUbahFavorit,
  });

  @override
  Widget build(BuildContext context) {
    final urlFoto = konfigurasiServer.selesaikanUrlFoto(destinasi.fotoUtama);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onKetuk,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GambarDestinasi(url: urlFoto, fit: BoxFit.cover),
                  // Gradient scrim gelap di bagian bawah foto agar kontras badge terjamin
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.05),
                            Colors.black.withValues(alpha: 0.55),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (destinasi.kategori.isNotEmpty)
                    Positioned(
                      left: 12,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.68),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          destinasi.kategori,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  if (tampilkanTombolFavorit && onUbahFavorit != null)
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.92),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onUbahFavorit,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(
                              sudahDifavorit
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 20,
                              color: sudahDifavorit
                                  ? WarnaJejakSumut.aksenTerakota
                                  : WarnaJejakSumut.teksUtama,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    destinasi.nama,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: gayaJudulSerif(ukuran: 17.5, tinggiBaris: 1.25),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 15,
                        color: WarnaJejakSumut.primerTeal,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          destinasi.wilayahTampil,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: WarnaJejakSumut.teksSekunder,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 17,
                            color: WarnaJejakSumut.amberRating,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            destinasi.rataRating > 0
                                ? destinasi.rataRating.toStringAsFixed(1)
                                : 'Baru',
                            style: gayaAngkaTabular(
                              ukuran: 13,
                              tebal: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '(${destinasi.jumlahUlasan})',
                            style: gayaAngkaTabular(
                              ukuran: 12.5,
                              tebal: FontWeight.w500,
                              warna: WarnaJejakSumut.teksMetadata,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: destinasi.apakahGratis
                              ? WarnaJejakSumut.aktifLatar
                              : WarnaJejakSumut.permukaanLembut,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          formatRupiah(destinasi.hargaTiket),
                          style: gayaAngkaTabular(
                            ukuran: 12.5,
                            tebal: FontWeight.w700,
                            warna: destinasi.apakahGratis
                                ? WarnaJejakSumut.aktifTeks
                                : WarnaJejakSumut.primerTeal,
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
    );
  }
}
