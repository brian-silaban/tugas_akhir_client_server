import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palet warna resmi JejakSumut (Warm Organic & Editorial Travel).
class WarnaJejakSumut {
  static const Color latarUtama = Color(0xFFFAF8F5);
  static const Color permukaan = Color(0xFFFFFFFF);
  static const Color permukaanLembut = Color(0xFFF3ECE4);
  static const Color batasHalus = Color(0xFFE5D7D0);

  static const Color primerTeal = Color(0xFF00545B);
  static const Color primerTealTerang = Color(0xFF0B6E77);
  static const Color sekunderHutan = Color(0xFF2D5A36);
  static const Color aksenTerakota = Color(0xFFB53801);
  static const Color amberRating = Color(0xFFD97706);

  static const Color teksUtama = Color(0xFF1C1917);
  static const Color teksSekunder = Color(0xFF44403C);
  static const Color teksMetadata = Color(0xFF78716C);

  static const Color aktifLatar = Color(0xFFECFDF5);
  static const Color aktifTeks = Color(0xFF065F46);
  static const Color kadaluarsaLatar = Color(0xFFFEF2F2);
  static const Color kadaluarsaTeks = Color(0xFF991B1B);
  static const Color peringatanLatar = Color(0xFFFFFBEB);
  static const Color peringatanTeks = Color(0xFF92400E);
}

/// Membuat tema Material 3 konsisten untuk seluruh aplikasi JejakSumut.
ThemeData buatTemaJejakSumut() {
  final skemaWarna = ColorScheme.fromSeed(
    seedColor: WarnaJejakSumut.primerTeal,
    primary: WarnaJejakSumut.primerTeal,
    secondary: WarnaJejakSumut.sekunderHutan,
    tertiary: WarnaJejakSumut.aksenTerakota,
    surface: WarnaJejakSumut.permukaan,
    brightness: Brightness.light,
  );

  final keluargaHurufBody = GoogleFonts.plusJakartaSans().fontFamily;
  final teksDasar = ThemeData.light().textTheme.apply(
    fontFamily: keluargaHurufBody,
    bodyColor: WarnaJejakSumut.teksUtama,
    displayColor: WarnaJejakSumut.teksUtama,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: skemaWarna,
    scaffoldBackgroundColor: WarnaJejakSumut.latarUtama,
    textTheme: teksDasar,
    appBarTheme: AppBarTheme(
      backgroundColor: WarnaJejakSumut.permukaan,
      foregroundColor: WarnaJejakSumut.teksUtama,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      centerTitle: false,
      titleTextStyle: GoogleFonts.playfairDisplay(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: WarnaJejakSumut.teksUtama,
      ),
      shape: const Border(
        bottom: BorderSide(color: WarnaJejakSumut.batasHalus, width: 1),
      ),
    ),
    cardTheme: CardThemeData(
      color: WarnaJejakSumut.permukaan,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: WarnaJejakSumut.batasHalus, width: 1),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: WarnaJejakSumut.aksenTerakota,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: WarnaJejakSumut.primerTeal,
        side: const BorderSide(color: WarnaJejakSumut.primerTeal, width: 1.2),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: WarnaJejakSumut.permukaan,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: WarnaJejakSumut.batasHalus),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: WarnaJejakSumut.batasHalus),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: WarnaJejakSumut.primerTeal,
          width: 1.6,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: WarnaJejakSumut.kadaluarsaTeks),
      ),
      labelStyle: const TextStyle(color: WarnaJejakSumut.teksSekunder),
      hintStyle: const TextStyle(color: WarnaJejakSumut.teksMetadata),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: WarnaJejakSumut.permukaan,
      indicatorColor: WarnaJejakSumut.primerTeal.withValues(alpha: 0.12),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final dipilih = states.contains(WidgetState.selected);
        return GoogleFonts.plusJakartaSans(
          fontSize: 11.5,
          fontWeight: dipilih ? FontWeight.w700 : FontWeight.w500,
          color: dipilih
              ? WarnaJejakSumut.primerTeal
              : WarnaJejakSumut.teksMetadata,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final dipilih = states.contains(WidgetState.selected);
        return IconThemeData(
          color: dipilih
              ? WarnaJejakSumut.primerTeal
              : WarnaJejakSumut.teksMetadata,
          size: 23,
        );
      }),
    ),
    dividerTheme: const DividerThemeData(
      color: WarnaJejakSumut.batasHalus,
      thickness: 1,
      space: 1,
    ),
  );
}

/// Gaya huruf serif editorial untuk judul halaman dan nama destinasi utama.
TextStyle gayaJudulSerif({
  double ukuran = 22,
  FontWeight tebal = FontWeight.w700,
  Color warna = WarnaJejakSumut.teksUtama,
  double tinggiBaris = 1.2,
}) {
  return GoogleFonts.playfairDisplay(
    fontSize: ukuran,
    fontWeight: tebal,
    color: warna,
    height: tinggiBaris,
  );
}

/// Gaya angka proporsional sejajar (tabular figures) untuk harga, rating, jarak, dan waktu.
TextStyle gayaAngkaTabular({
  double ukuran = 14,
  FontWeight tebal = FontWeight.w700,
  Color warna = WarnaJejakSumut.teksUtama,
}) {
  return GoogleFonts.plusJakartaSans(
    fontSize: ukuran,
    fontWeight: tebal,
    color: warna,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}
