import 'package:flutter/material.dart';
import '../inti/tema_jejaksumut.dart';

/// Menampilkan gambar wisata/mitra dari jaringan dengan fallback lembut tanpa placeholder gradien norak.
class GambarDestinasi extends StatelessWidget {
  final String url;
  final double? lebar;
  final double? tinggi;
  final BoxFit fit;
  final BorderRadius? radiusSudut;
  final IconData ikonBawaan;

  const GambarDestinasi({
    super.key,
    required this.url,
    this.lebar,
    this.tinggi,
    this.fit = BoxFit.cover,
    this.radiusSudut,
    this.ikonBawaan = Icons.landscape_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final bersih = url.trim();
    Widget isi;

    if (bersih.isEmpty ||
        (!bersih.startsWith('http://') && !bersih.startsWith('https://'))) {
      isi = _fallbackWidget();
    } else {
      isi = Image.network(
        bersih,
        width: lebar,
        height: tinggi,
        fit: fit,
        errorBuilder: (_, _, _) => _fallbackWidget(),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) {
            return child;
          }
          return Container(
            width: lebar,
            height: tinggi,
            color: WarnaJejakSumut.permukaanLembut,
            child: const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        },
      );
    }

    if (radiusSudut != null) {
      return ClipRRect(borderRadius: radiusSudut!, child: isi);
    }
    return isi;
  }

  Widget _fallbackWidget() {
    return Container(
      width: lebar,
      height: tinggi,
      color: WarnaJejakSumut.permukaanLembut,
      child: Center(
        child: Icon(
          ikonBawaan,
          size: 36,
          color: WarnaJejakSumut.teksMetadata.withValues(alpha: 0.65),
        ),
      ),
    );
  }
}
