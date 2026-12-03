import 'package:flutter/material.dart';

import '../inti/konfigurasi_server.dart';
import '../inti/pengelola_sesi.dart';
import '../layanan/layanan_api_backend.dart';
import '../layanan/layanan_api_mitra.dart';
import 'admin/halaman_dasbor_admin.dart';
import 'admin/halaman_destinasi_admin.dart';
import 'admin/halaman_reservasi_admin.dart';
import 'admin/halaman_ulasan_admin.dart';
import 'halaman_akun.dart';
import 'halaman_beranda.dart';
import 'halaman_favorit.dart';
import 'halaman_katalog.dart';
import 'halaman_tiket_saya.dart';

/// Kerangka navigasi utama JejakSumut dengan pemisahan penuh antara dasbor Wisatawan dan Panel Admin.
class HalamanUtama extends StatefulWidget {
  final KonfigurasiServer konfigurasiServer;
  final PengelolaSesi pengelolaSesi;

  const HalamanUtama({
    super.key,
    required this.konfigurasiServer,
    required this.pengelolaSesi,
  });

  @override
  State<HalamanUtama> createState() => _HalamanUtamaState();
}

class _HalamanUtamaState extends State<HalamanUtama> {
  late final LayananApiBackend _layananBackend;
  late final LayananApiMitra _layananApiMitra;

  int _indeksTab = 0;
  late bool _apakahAdminSebelumnya;
  String? _kataKunciKatalog;
  String? _slugKategoriKatalog;

  @override
  void initState() {
    super.initState();
    _apakahAdminSebelumnya = widget.pengelolaSesi.apakahAdmin;
    _layananBackend = LayananApiBackend(
      konfigurasi: widget.konfigurasiServer,
      pengelolaSesi: widget.pengelolaSesi,
    );
    _layananApiMitra = LayananApiMitra(konfigurasi: widget.konfigurasiServer);
    widget.pengelolaSesi.addListener(_saatSesiBerubah);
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
    final adminSekarang = widget.pengelolaSesi.apakahAdmin;
    setState(() {
      // Arahkan langsung ke tab awal setiap kali peran sesi berubah (masuk/keluar Admin).
      if (adminSekarang != _apakahAdminSebelumnya) {
        _apakahAdminSebelumnya = adminSekarang;
        _indeksTab = 0;
      }
      if (_indeksTab > 4) {
        _indeksTab = 0;
      }
    });
  }

  void _bukaKatalogDenganFilter({String? kataKunci, String? slugKategori}) {
    // Akun Admin tidak diperbolehkan membuka halaman katalog/dasbor pengguna umum.
    if (widget.pengelolaSesi.apakahAdmin) {
      return;
    }
    setState(() {
      _kataKunciKatalog = kataKunci;
      _slugKategoriKatalog = slugKategori;
      _indeksTab = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Akun Admin selalu terkunci di Panel Admin dan tidak dapat membuka dasbor pengguna umum.
    final tampilPanelAdmin = widget.pengelolaSesi.apakahAdmin;

    final daftarHalaman = tampilPanelAdmin
        ? <Widget>[
            HalamanDasborAdmin(
              layananBackend: _layananBackend,
              konfigurasiServer: widget.konfigurasiServer,
              onBukaKelolaDestinasi: () => setState(() => _indeksTab = 1),
              onBukaDataReservasi: () => setState(() => _indeksTab = 2),
              onBukaModerasiUlasan: () => setState(() => _indeksTab = 3),
            ),
            HalamanDestinasiAdmin(
              layananBackend: _layananBackend,
              konfigurasiServer: widget.konfigurasiServer,
            ),
            HalamanReservasiAdmin(layananBackend: _layananBackend),
            HalamanUlasanAdmin(layananBackend: _layananBackend),
            HalamanAkun(
              konfigurasiServer: widget.konfigurasiServer,
              pengelolaSesi: widget.pengelolaSesi,
              layananBackend: _layananBackend,
            ),
          ]
        : <Widget>[
            HalamanBeranda(
              layananBackend: _layananBackend,
              layananApiMitra: _layananApiMitra,
              konfigurasiServer: widget.konfigurasiServer,
              pengelolaSesi: widget.pengelolaSesi,
              onBukaKatalog: _bukaKatalogDenganFilter,
            ),
            HalamanKatalog(
              layananBackend: _layananBackend,
              layananApiMitra: _layananApiMitra,
              konfigurasiServer: widget.konfigurasiServer,
              pengelolaSesi: widget.pengelolaSesi,
              kataKunciAwal: _kataKunciKatalog,
              slugKategoriAwal: _slugKategoriKatalog,
            ),
            HalamanFavorit(
              layananBackend: _layananBackend,
              layananApiMitra: _layananApiMitra,
              konfigurasiServer: widget.konfigurasiServer,
              pengelolaSesi: widget.pengelolaSesi,
            ),
            HalamanTiketSaya(
              layananBackend: _layananBackend,
              konfigurasiServer: widget.konfigurasiServer,
              pengelolaSesi: widget.pengelolaSesi,
            ),
            HalamanAkun(
              konfigurasiServer: widget.konfigurasiServer,
              pengelolaSesi: widget.pengelolaSesi,
              layananBackend: _layananBackend,
            ),
          ];

    final tujuanNavigasi = tampilPanelAdmin
        ? const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard_rounded),
              label: 'Dasbor',
            ),
            NavigationDestination(
              icon: Icon(Icons.landscape_outlined),
              selectedIcon: Icon(Icons.landscape_rounded),
              label: 'Destinasi',
            ),
            NavigationDestination(
              icon: Icon(Icons.confirmation_number_outlined),
              selectedIcon: Icon(Icons.confirmation_number_rounded),
              label: 'Reservasi',
            ),
            NavigationDestination(
              icon: Icon(Icons.rate_review_outlined),
              selectedIcon: Icon(Icons.rate_review_rounded),
              label: 'Ulasan',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Akun',
            ),
          ]
        : const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore_rounded),
              label: 'Katalog',
            ),
            NavigationDestination(
              icon: Icon(Icons.favorite_border_rounded),
              selectedIcon: Icon(Icons.favorite_rounded),
              label: 'Favorit',
            ),
            NavigationDestination(
              icon: Icon(Icons.confirmation_number_outlined),
              selectedIcon: Icon(Icons.confirmation_number_rounded),
              label: 'Tiket',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Akun',
            ),
          ];

    return Scaffold(
      body: daftarHalaman[_indeksTab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indeksTab,
        onDestinationSelected: (indeks) {
          setState(() {
            _indeksTab = indeks;
          });
        },
        destinations: tujuanNavigasi,
      ),
    );
  }
}
