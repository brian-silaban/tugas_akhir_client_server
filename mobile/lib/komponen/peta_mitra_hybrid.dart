import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../inti/format_wisata.dart';
import '../inti/konfigurasi_server.dart';
import '../inti/tema_jejaksumut.dart';
import '../layanan/layanan_api_mitra.dart';
import '../model/destinasi_model.dart';
import '../model/mitra_model.dart';
import 'gambar_destinasi.dart';

/// Peta interaktif layanan mitra tanpa batasan zoom, lengkap dengan clustering,
/// radius layanan ala Google Maps, checkbox daftar mitra, rute OSRM multi-moda,
/// kartu preview informatif, dan simulasi cek tarif transportasi.
class PetaMitraHybrid extends StatefulWidget {
  final DestinasiModel destinasi;
  final LayananApiMitra layananApiMitra;
  final KonfigurasiServer konfigurasiServer;
  final bool modeLayarPenuh;

  const PetaMitraHybrid({
    super.key,
    required this.destinasi,
    required this.layananApiMitra,
    required this.konfigurasiServer,
    this.modeLayarPenuh = false,
  });

  @override
  State<PetaMitraHybrid> createState() => _PetaMitraHybridState();
}

class _KelompokKlaster {
  final List<MitraItemModel> anggota;

  _KelompokKlaster(this.anggota);

  LatLng get titikRata {
    double jumlahLat = 0;
    double jumlahLng = 0;
    for (final item in anggota) {
      jumlahLat += item.lat;
      jumlahLng += item.lng;
    }
    return LatLng(jumlahLat / anggota.length, jumlahLng / anggota.length);
  }
}

class _PetaMitraHybridState extends State<PetaMitraHybrid> {
  final MapController _kontrolPeta = MapController();
  final TextEditingController _kontrolCariMitra = TextEditingController();
  final TextEditingController _kontrolCariAlamat = TextEditingController();

  bool _sedangMemuatMitra = true;
  bool _sedangMemuatLokasiGps = false;
  bool _sedangMemuatRute = false;
  bool _sedangCariAlamat = false;
  bool _modeKetukGeserPusat = false;
  bool _petaSiap = false;

  late LatLng _titikPusat;
  String _modePusat = 'destinasi'; // destinasi | saya | alamat | manual
  String _labelPusat = 'Titik Destinasi';

  double _radiusKm = 15.0;
  bool _semuaWilayah = false;
  double _zoomSaatIni = 12.0;

  // Tiga state terpisah agar klik, centang, dan sorotan tidak bertabrakan
  final Set<String> _kunciTercentang = <String>{};
  String? _kunciTerpilih;
  String? _kunciSorotan;

  // Filter daftar mitra
  String _filterSumber = 'semua';
  String _kataCariMitra = '';
  bool _hanyaRatingTinggi = false;
  bool _hanyaBukaSekarang = false;

  // Data dari 4 API mitra
  List<KelompokMitraModel> _daftarKelompokApi = const [];
  List<MitraItemModel> _semuaMitraNormal = const [];
  List<MitraItemModel> _mitraDalamRadius = const [];
  List<MitraItemModel> _mitraTerfilter = const [];

  // Rute aktif (hanya 1 rute aktif pada satu waktu)
  HasilRuteModel? _hasilRuteAktif;
  int _indeksRuteAktif = 0;
  String _modaAktif = 'mobil';
  MitraItemModel? _mitraTujuanRute;

  // Hasil pencarian alamat Nominatim
  List<HasilCariAlamatModel> _hasilAlamat = const [];

  // Data Cek Tarif Transportasi
  bool _tarifSudahDimuat = false;
  bool _sedangMemuatSimpul = false;
  bool _sedangHitungTarif = false;
  String? _errorTarif;
  List<LokasiTransportasiModel> _daftarSimpul = const [];
  int? _idSimpulAsal;
  int? _idSimpulTujuan;
  String _jamBerangkat = '08:30';
  HasilCekTarifModel? _hasilTarif;

  @override
  void initState() {
    super.initState();
    _titikPusat = widget.destinasi.punyaKoordinat
        ? LatLng(widget.destinasi.latitude, widget.destinasi.longitude)
        : const LatLng(3.595196, 98.672226); // Medan fallback aman
    _labelPusat = widget.destinasi.nama.isNotEmpty
        ? widget.destinasi.nama
        : 'Lokasi Destinasi';
    _muatSemuaDataMitra();
  }

  @override
  void dispose() {
    _kontrolPeta.dispose();
    _kontrolCariMitra.dispose();
    _kontrolCariAlamat.dispose();
    super.dispose();
  }

  Future<void> _muatSemuaDataMitra() async {
    setState(() {
      _sedangMemuatMitra = true;
    });

    final kota = widget.destinasi.kota.isNotEmpty
        ? widget.destinasi.kota
        : widget.destinasi.wilayahTampil;

    final hasilKelompok = await widget.layananApiMitra.ambilSemuaMitra(
      kota: kota,
      namaDestinasi: widget.destinasi.nama,
      alamat: widget.destinasi.alamat,
      lat: _titikPusat.latitude,
      lng: _titikPusat.longitude,
      batas: 12,
    );

    final gabungan = <MitraItemModel>[];
    final kunciSudahAda = <String>{};
    for (final kelompok in hasilKelompok) {
      for (final item in kelompok.daftarItem) {
        if (kunciSudahAda.add(item.kunciGabungan)) {
          gabungan.add(item);
        }
      }
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _daftarKelompokApi = hasilKelompok;
      _semuaMitraNormal = gabungan;
      _sedangMemuatMitra = false;
    });

    _hitungMitraDalamRadius(centangSemuaDefault: true, sesuaikanPeta: true);
  }

  /// Menghitung ulang jarak Haversine dari titik pusat aktif dan menerapkan filter radius + panel.
  void _hitungMitraDalamRadius({
    required bool centangSemuaDefault,
    bool sesuaikanPeta = false,
  }) {
    final denganJarak = _semuaMitraNormal.map((item) {
      final jarak = hitungJarakHaversineKm(
        _titikPusat.latitude,
        _titikPusat.longitude,
        item.lat,
        item.lng,
      );
      return item.salinDenganJarak(jarak);
    }).toList();

    denganJarak.sort((a, b) {
      final ja = a.jarakKm ?? 9999;
      final jb = b.jarakKm ?? 9999;
      return ja.compareTo(jb);
    });

    final dalamRadius = _semuaWilayah
        ? denganJarak
        : denganJarak
              .where((item) => (item.jarakKm ?? 9999) <= _radiusKm)
              .toList();

    final kunciDefault = centangSemuaDefault
        ? dalamRadius.map((e) => e.kunciGabungan).toSet()
        : _kunciTercentang
              .where((k) => dalamRadius.any((m) => m.kunciGabungan == k))
              .toSet();

    setState(() {
      _mitraDalamRadius = dalamRadius;
      _kunciTercentang
        ..clear()
        ..addAll(kunciDefault);
    });

    _terapkanFilterPanel();

    if (sesuaikanPeta && _petaSiap) {
      _fitPetaKeRadius();
    }
  }

  void _terapkanFilterPanel() {
    final kata = _kataCariMitra.trim().toLowerCase();
    final hasil = _mitraDalamRadius.where((item) {
      if (_filterSumber != 'semua' && item.sumber != _filterSumber) {
        return false;
      }
      if (_hanyaRatingTinggi && item.rating < 4.0) {
        return false;
      }
      if (_hanyaBukaSekarang && !item.apakahSedangBuka) {
        return false;
      }
      if (kata.isNotEmpty) {
        final cocokNama = item.nama.toLowerCase().contains(kata);
        final cocokAlamat = item.alamat.toLowerCase().contains(kata);
        final cocokLayanan = item.daftarLayanan.any(
          (l) => l.toLowerCase().contains(kata),
        );
        if (!cocokNama && !cocokAlamat && !cocokLayanan) {
          return false;
        }
      }
      return true;
    }).toList();

    setState(() {
      _mitraTerfilter = hasil;
    });
  }

  void _fitPetaKeRadius() {
    if (!_petaSiap) {
      return;
    }

    if (_semuaWilayah) {
      if (_mitraDalamRadius.isEmpty) {
        _kontrolPeta.move(_titikPusat, 11.5);
        return;
      }
      final titikDaftar = <LatLng>[
        _titikPusat,
        ..._mitraDalamRadius.map((m) => m.titik),
      ];
      _kontrolPeta.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(titikDaftar),
          padding: const EdgeInsets.all(34),
        ),
      );
      return;
    }

    final deltaLat = _radiusKm / 111.32;
    final kosinusLat = math
        .cos(_titikPusat.latitude * math.pi / 180.0)
        .abs()
        .clamp(0.15, 1.0);
    final deltaLng = _radiusKm / (111.32 * kosinusLat);

    final bounds = LatLngBounds(
      LatLng(_titikPusat.latitude - deltaLat, _titikPusat.longitude - deltaLng),
      LatLng(_titikPusat.latitude + deltaLat, _titikPusat.longitude + deltaLng),
    );
    _kontrolPeta.fitCamera(
      CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(24)),
    );
  }

  Future<void> _gunakanLokasiSaya() async {
    setState(() {
      _sedangMemuatLokasiGps = true;
      _modeKetukGeserPusat = false;
    });

    try {
      final layananAktif = await Geolocator.isLocationServiceEnabled();
      if (!layananAktif) {
        _tampilkanPesan(
          'Layanan GPS perangkat tidak aktif. Aktifkan lokasi terlebih dahulu.',
        );
        return;
      }

      var izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) {
        izin = await Geolocator.requestPermission();
      }
      if (izin == LocationPermission.denied ||
          izin == LocationPermission.deniedForever) {
        _tampilkanPesan(
          'Izin lokasi ditolak. Izinkan akses lokasi pada pengaturan aplikasi.',
        );
        return;
      }

      final posisi = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _titikPusat = LatLng(posisi.latitude, posisi.longitude);
        _modePusat = 'saya';
        _labelPusat = 'Lokasi Saya Saat Ini';
      });
      _hapusRuteAktif();
      _hitungMitraDalamRadius(centangSemuaDefault: true, sesuaikanPeta: true);
    } catch (kesalahan) {
      _tampilkanPesan('Gagal membaca lokasi perangkat: $kesalahan');
    } finally {
      if (mounted) {
        setState(() {
          _sedangMemuatLokasiGps = false;
        });
      }
    }
  }

  void _kembaliKePusatDestinasi() {
    final titikDestinasi = widget.destinasi.punyaKoordinat
        ? LatLng(widget.destinasi.latitude, widget.destinasi.longitude)
        : const LatLng(3.595196, 98.672226);

    setState(() {
      _titikPusat = titikDestinasi;
      _modePusat = 'destinasi';
      _labelPusat = widget.destinasi.nama.isNotEmpty
          ? widget.destinasi.nama
          : 'Titik Destinasi';
      _modeKetukGeserPusat = false;
    });
    _hapusRuteAktif();
    _hitungMitraDalamRadius(centangSemuaDefault: true, sesuaikanPeta: true);
  }

  Future<void> _prosesCariAlamat() async {
    final kata = _kontrolCariAlamat.text.trim();
    if (kata.length < 2) {
      _tampilkanPesan('Masukkan minimal 2 karakter nama wilayah atau jalan.');
      return;
    }

    setState(() {
      _sedangCariAlamat = true;
    });

    try {
      final hasil = await widget.layananApiMitra.cariAlamat(kata);
      if (!mounted) {
        return;
      }
      setState(() {
        _hasilAlamat = hasil;
      });
      if (hasil.isEmpty) {
        _tampilkanPesan('Alamat "$kata" tidak ditemukan di peta.');
      }
    } catch (kesalahan) {
      _tampilkanPesan('Pencarian alamat gagal: $kesalahan');
    } finally {
      if (mounted) {
        setState(() {
          _sedangCariAlamat = false;
        });
      }
    }
  }

  void _pilihHasilAlamat(HasilCariAlamatModel alamat) {
    setState(() {
      _titikPusat = LatLng(alamat.lat, alamat.lng);
      _modePusat = 'alamat';
      _labelPusat = alamat.nama.split(',').first;
      _hasilAlamat = const [];
      _modeKetukGeserPusat = false;
    });
    _hapusRuteAktif();
    _hitungMitraDalamRadius(centangSemuaDefault: true, sesuaikanPeta: true);
  }

  void _fokusDanBukaKartuMitra(MitraItemModel mitra) {
    // Memastikan hanya pin itu sendiri yang tercentang jika belum dicentang,
    // TANPA memunculkan mitra lain.
    setState(() {
      _kunciTerpilih = mitra.kunciGabungan;
      _kunciTercentang.add(mitra.kunciGabungan);
    });

    if (_petaSiap) {
      final targetZoom = math.max(_zoomSaatIni, 14.2);
      _kontrolPeta.move(mitra.titik, targetZoom);
    }

    _tampilkanKartuDetailMitra(mitra);
  }

  Future<void> _hitungRuteKeMitra(
    MitraItemModel mitra, {
    String? modaBaru,
  }) async {
    final modaPakai = modaBaru ?? _modaAktif;
    setState(() {
      _sedangMemuatRute = true;
      _modaAktif = modaPakai;
      _mitraTujuanRute = mitra;
      _kunciTerpilih = mitra.kunciGabungan;
      _kunciTercentang.add(mitra.kunciGabungan);
    });

    final hasil = await widget.layananApiMitra.ambilRute(
      latAsal: _titikPusat.latitude,
      lngAsal: _titikPusat.longitude,
      latTujuan: mitra.lat,
      lngTujuan: mitra.lng,
      moda: modaPakai,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _hasilRuteAktif = hasil;
      _indeksRuteAktif = 0;
      _sedangMemuatRute = false;
    });

    if (_petaSiap && hasil.daftarRute.isNotEmpty) {
      final titikRute = hasil.daftarRute[0].koordinat;
      if (titikRute.length >= 2) {
        _kontrolPeta.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(titikRute),
            padding: const EdgeInsets.all(42),
          ),
        );
      }
    }
  }

  void _hapusRuteAktif() {
    setState(() {
      _hasilRuteAktif = null;
      _indeksRuteAktif = 0;
      _mitraTujuanRute = null;
    });
  }

  Future<void> _bukaGoogleMaps(MitraItemModel mitra) async {
    final travelMode = _modaAktif == 'jalan_kaki'
        ? 'walking'
        : (_modaAktif == 'motor' ? 'two-wheeler' : 'driving');
    final uri = Uri.parse('https://www.google.com/maps/dir/').replace(
      queryParameters: {
        'api': '1',
        'origin': '${_titikPusat.latitude},${_titikPusat.longitude}',
        'destination': '${mitra.lat},${mitra.lng}',
        'travelmode': travelMode,
      },
    );
    await _luncurkanTautanEksternal(uri);
  }

  Future<void> _luncurkanTautanEksternal(Uri uri) async {
    try {
      final berhasil = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!berhasil && mounted) {
        _tampilkanPesan('Tidak ada aplikasi yang dapat membuka tautan ini.');
      }
    } catch (_) {
      if (mounted) {
        _tampilkanPesan('Gagal membuka aplikasi eksternal.');
      }
    }
  }

  void _tampilkanPesan(String pesan) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _muatSimpulTransportasiJikaPerlu() async {
    if (_tarifSudahDimuat || _sedangMemuatSimpul) {
      return;
    }
    setState(() {
      _sedangMemuatSimpul = true;
      _errorTarif = null;
    });
    try {
      final daftar = await widget.layananApiMitra.ambilLokasiTransportasi();
      if (!mounted) {
        return;
      }
      setState(() {
        _daftarSimpul = daftar;
        _tarifSudahDimuat = true;
        if (daftar.isNotEmpty) {
          _idSimpulAsal = daftar.first.id;
          _idSimpulTujuan = daftar.length > 1 ? daftar[1].id : daftar.first.id;
        }
      });
    } catch (kesalahan) {
      if (mounted) {
        setState(() {
          _errorTarif = kesalahan.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _sedangMemuatSimpul = false;
        });
      }
    }
  }

  Future<void> _hitungTarifTransportasi() async {
    if (_idSimpulAsal == null || _idSimpulTujuan == null) {
      _tampilkanPesan('Pilih titik asal dan tujuan terlebih dahulu.');
      return;
    }
    if (_idSimpulAsal == _idSimpulTujuan) {
      _tampilkanPesan('Titik asal dan tujuan tidak boleh sama.');
      return;
    }

    setState(() {
      _sedangHitungTarif = true;
      _errorTarif = null;
    });

    try {
      final hasil = await widget.layananApiMitra.cekTarifTransportasi(
        idAsal: _idSimpulAsal!,
        idTujuan: _idSimpulTujuan!,
        jam: _jamBerangkat,
      );
      if (mounted) {
        setState(() {
          _hasilTarif = hasil;
        });
      }
    } catch (kesalahan) {
      if (mounted) {
        setState(() {
          _errorTarif = kesalahan.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _sedangHitungTarif = false;
        });
      }
    }
  }

  /// Mengelompokkan marker yang saling berdekatan di layar agar rapi di semua level zoom.
  List<_KelompokKlaster> _buatKlaster(List<MitraItemModel> pinTampil) {
    if (pinTampil.isEmpty) {
      return const [];
    }

    // Jika hanya 1 pin atau zoom sangat dekat, jangan digabungkan
    if (_zoomSaatIni >= 16.0 || pinTampil.length <= 1) {
      return pinTampil.map((m) => _KelompokKlaster([m])).toList();
    }

    final ukuranDunia = 256.0 * math.pow(2.0, _zoomSaatIni);
    const double ukuranSelPx = 46.0;
    final petaSel = <String, List<MitraItemModel>>{};

    for (final item in pinTampil) {
      final x = (item.lng + 180.0) / 360.0 * ukuranDunia;
      final sinLat = math.sin(item.lat * math.pi / 180.0).clamp(-0.9999, 0.9999);
      final y =
          (0.5 - math.log((1 + sinLat) / (1 - sinLat)) / (4 * math.pi)) *
          ukuranDunia;
      final kunciSel = '${(x / ukuranSelPx).floor()}_${(y / ukuranSelPx).floor()}';
      petaSel.putIfAbsent(kunciSel, () => []).add(item);
    }

    return petaSel.values.map((daftar) => _KelompokKlaster(daftar)).toList();
  }

  Color _warnaSumber(String sumber) {
    switch (sumber) {
      case 'transportasi':
        return WarnaJejakSumut.primerTeal;
      case 'kuliner':
        return WarnaJejakSumut.aksenTerakota;
      case 'penginapan':
        return WarnaJejakSumut.sekunderHutan;
      case 'tur_guide':
        return WarnaJejakSumut.amberRating;
      default:
        return WarnaJejakSumut.primerTeal;
    }
  }

  IconData _ikonSumber(String sumber) {
    switch (sumber) {
      case 'transportasi':
        return Icons.directions_car_filled_rounded;
      case 'kuliner':
        return Icons.restaurant_rounded;
      case 'penginapan':
        return Icons.hotel_rounded;
      case 'tur_guide':
        return Icons.tour_rounded;
      default:
        return Icons.place_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinTampil = _mitraTerfilter
        .where((m) => _kunciTercentang.contains(m.kunciGabungan))
        .toList();
    final klasterDaftar = _buatKlaster(pinTampil);
    final apiBermasalah =
        _daftarKelompokApi.where((k) => !k.terhubung).toList();

    final bool? statusMasterCheckbox;
    if (_mitraTerfilter.isEmpty) {
      statusMasterCheckbox = false;
    } else {
      final jumlahTercentangDiPanel = _mitraTerfilter
          .where((m) => _kunciTercentang.contains(m.kunciGabungan))
          .length;
      if (jumlahTercentangDiPanel == 0) {
        statusMasterCheckbox = false;
      } else if (jumlahTercentangDiPanel == _mitraTerfilter.length) {
        statusMasterCheckbox = true;
      } else {
        statusMasterCheckbox = null; // Indeterminate
      }
    }

    final isiWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.modeLayarPenuh) ...[
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Peta Layanan & Mitra Sekitar',
                      style: gayaJudulSerif(ukuran: 20),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Eksplorasi transportasi, kuliner, penginapan, dan tur guide di sekitar destinasi.',
                      style: TextStyle(
                        fontSize: 13,
                        color: WarnaJejakSumut.teksSekunder,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _bukaLayarPenuh,
                icon: const Icon(Icons.fullscreen_rounded, size: 18),
                label: const Text('Perbesar'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],

        // Peringatan terpisah bila ada 1+ API mitra yang gagal (API lain tetap tampil)
        if (apiBermasalah.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: WarnaJejakSumut.peringatanLatar,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: WarnaJejakSumut.amberRating.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: WarnaJejakSumut.peringatanTeks,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Sebagian Layanan Mitra Tidak Merespons',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: WarnaJejakSumut.peringatanTeks,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ...apiBermasalah.map(
                  (k) => Text(
                    '• ${k.namaLayanan}: ${k.pesanError}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: WarnaJejakSumut.peringatanTeks,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _muatSemuaDataMitra,
                    child: const Text('Coba Muat Ulang'),
                  ),
                ),
              ],
            ),
          ),

        // Kontrol Titik Pusat & Radius Ala Google Maps
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Titik Pusat: $_labelPusat',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: WarnaJejakSumut.primerTeal,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('Destinasi'),
                      selected: _modePusat == 'destinasi',
                      onSelected: (_) => _kembaliKePusatDestinasi(),
                    ),
                    ChoiceChip(
                      label: Text(
                        _sedangMemuatLokasiGps ? 'Mencari GPS...' : 'Lokasi Saya',
                      ),
                      selected: _modePusat == 'saya',
                      onSelected: _sedangMemuatLokasiGps
                          ? null
                          : (_) => _gunakanLokasiSaya(),
                    ),
                    ChoiceChip(
                      label: Text(
                        _modeKetukGeserPusat
                            ? 'Ketuk Peta untuk Geser'
                            : 'Geser Pusat',
                      ),
                      selected: _modeKetukGeserPusat,
                      onSelected: (aktif) {
                        setState(() {
                          _modeKetukGeserPusat = aktif;
                        });
                        if (aktif) {
                          _tampilkanPesan(
                            'Ketuk titik mana saja pada peta untuk memindahkan pusat radius.',
                          );
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _kontrolCariAlamat,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _prosesCariAlamat(),
                        decoration: const InputDecoration(
                          hintText: 'Cari alamat pusat (mis. Parapat, Medan)',
                          isDense: true,
                          prefixIcon: Icon(Icons.search_rounded, size: 19),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _sedangCariAlamat ? null : _prosesCariAlamat,
                      child: _sedangCariAlamat
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Cari'),
                    ),
                  ],
                ),
                if (_hasilAlamat.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      color: WarnaJejakSumut.latarUtama,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: WarnaJejakSumut.batasHalus),
                    ),
                    child: Column(
                      children: _hasilAlamat.map((alamat) {
                        return ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.location_searching_rounded,
                            size: 18,
                            color: WarnaJejakSumut.primerTeal,
                          ),
                          title: Text(
                            alamat.nama,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          onTap: () => _pilihHasilAlamat(alamat),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _semuaWilayah
                            ? 'Semua mitra (${_mitraDalamRadius.length} mitra)'
                            : '${_mitraDalamRadius.length} mitra dalam radius ${_radiusKm.round()} km',
                        style: gayaAngkaTabular(
                          ukuran: 13,
                          tebal: FontWeight.w700,
                        ),
                      ),
                    ),
                    FilterChip(
                      label: const Text('Semua Wilayah'),
                      selected: _semuaWilayah,
                      onSelected: (nilai) {
                        setState(() {
                          _semuaWilayah = nilai;
                        });
                        _hitungMitraDalamRadius(
                          centangSemuaDefault: true,
                          sesuaikanPeta: true,
                        );
                      },
                    ),
                  ],
                ),
                if (!_semuaWilayah)
                  Row(
                    children: [
                      const Text(
                        '1 km',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: WarnaJejakSumut.teksMetadata,
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: _radiusKm,
                          min: 1,
                          max: 50,
                          divisions: 49,
                          label: '${_radiusKm.round()} km',
                          activeColor: WarnaJejakSumut.primerTeal,
                          onChanged: (nilaiBaru) {
                            setState(() {
                              _radiusKm = nilaiBaru;
                            });
                            _hitungMitraDalamRadius(
                              centangSemuaDefault: true,
                              sesuaikanPeta: false,
                            );
                          },
                          onChangeEnd: (_) => _fitPetaKeRadius(),
                        ),
                      ),
                      const Text(
                        '50 km',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: WarnaJejakSumut.teksMetadata,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Kanvas Peta OpenStreetMap
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: widget.modeLayarPenuh ? 340 : 285,
            width: double.infinity,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _kontrolPeta,
                  options: MapOptions(
                    initialCenter: _titikPusat,
                    initialZoom: _zoomSaatIni,
                    minZoom: 5,
                    maxZoom: 18,
                    onMapReady: () {
                      _petaSiap = true;
                      _fitPetaKeRadius();
                    },
                    onPositionChanged: (posisi, _) {
                      if ((posisi.zoom - _zoomSaatIni).abs() >= 0.35) {
                        setState(() {
                          _zoomSaatIni = posisi.zoom;
                        });
                      }
                    },
                    onTap: (_, titik) {
                      if (!_modeKetukGeserPusat) {
                        return;
                      }
                      setState(() {
                        _titikPusat = titik;
                        _modePusat = 'manual';
                        _labelPusat =
                            'Titik Pilihan (${titik.latitude.toStringAsFixed(4)}, ${titik.longitude.toStringAsFixed(4)})';
                        _modeKetukGeserPusat = false;
                      });
                      _hapusRuteAktif();
                      _hitungMitraDalamRadius(
                        centangSemuaDefault: true,
                        sesuaikanPeta: true,
                      );
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'id.jejaksumut.jejaksumut_mobile',
                    ),
                    if (!_semuaWilayah)
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: _titikPusat,
                            radius: _radiusKm * 1000,
                            useRadiusInMeter: true,
                            color: WarnaJejakSumut.primerTeal.withValues(
                              alpha: 0.11,
                            ),
                            borderColor: WarnaJejakSumut.primerTeal,
                            borderStrokeWidth: 1.8,
                          ),
                        ],
                      ),
                    if (_hasilRuteAktif != null &&
                        _hasilRuteAktif!.daftarRute.isNotEmpty)
                      PolylineLayer(
                        polylines: _hasilRuteAktif!.daftarRute.map((opsi) {
                          final adalahAktif = opsi.indeks == _indeksRuteAktif;
                          return Polyline(
                            points: opsi.koordinat,
                            strokeWidth: adalahAktif ? 5.2 : 3.2,
                            color: adalahAktif
                                ? WarnaJejakSumut.primerTeal
                                : WarnaJejakSumut.teksMetadata.withValues(
                                    alpha: 0.55,
                                  ),
                          );
                        }).toList(),
                      ),
                    MarkerLayer(
                      markers: [
                        // Penanda Titik Pusat Aktif
                        Marker(
                          point: _titikPusat,
                          width: 44,
                          height: 44,
                          child: Container(
                            decoration: BoxDecoration(
                              color: WarnaJejakSumut.aksenTerakota,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2.5),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.28),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                            child: Icon(
                              _modePusat == 'saya'
                                  ? Icons.my_location_rounded
                                  : Icons.flag_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                        // Klaster dan Pin Mitra (tampil di seluruh level zoom)
                        ...klasterDaftar.map((klaster) {
                          if (klaster.anggota.length > 1) {
                            return Marker(
                              point: klaster.titikRata,
                              width: 42,
                              height: 42,
                              child: GestureDetector(
                                onTap: () {
                                  _kontrolPeta.move(
                                    klaster.titikRata,
                                    math.min(18.0, _zoomSaatIni + 2.0),
                                  );
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: WarnaJejakSumut.primerTeal,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${klaster.anggota.length}',
                                      style: gayaAngkaTabular(
                                        ukuran: 13.5,
                                        tebal: FontWeight.w800,
                                        warna: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }

                          final mitra = klaster.anggota.first;
                          final terpilih =
                              _kunciTerpilih == mitra.kunciGabungan ||
                              _kunciSorotan == mitra.kunciGabungan;
                          final warnaPin = _warnaSumber(mitra.sumber);

                          return Marker(
                            point: mitra.titik,
                            width: terpilih ? 44 : 36,
                            height: terpilih ? 44 : 36,
                            child: GestureDetector(
                              onTap: () => _fokusDanBukaKartuMitra(mitra),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: warnaPin,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: terpilih
                                        ? Colors.amberAccent
                                        : Colors.white,
                                    width: terpilih ? 3 : 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.25),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  _ikonSumber(mitra.sumber),
                                  color: Colors.white,
                                  size: terpilih ? 21 : 17,
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ],
                ),
                if (_sedangMemuatMitra)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.18),
                      child: const Center(
                        child: Card(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                  ),
                                ),
                                SizedBox(width: 10),
                                Text('Memuat data 4 API mitra...'),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: FloatingActionButton.small(
                    heroTag: 'btn_fit_radius_${widget.modeLayarPenuh}',
                    onPressed: _fitPetaKeRadius,
                    backgroundColor: Colors.white,
                    foregroundColor: WarnaJejakSumut.primerTeal,
                    tooltip: 'Sesuaikan kamera ke radius',
                    child: const Icon(Icons.center_focus_strong_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Panel Informasi Rute Aktif (Moda + Alternatif + Google Maps + Hapus Rute)
        if (_sedangMemuatRute || _hasilRuteAktif != null) ...[
          const SizedBox(height: 10),
          _bangunPanelRuteAktif(),
        ],

        const SizedBox(height: 12),

        // Panel Checklist Mitra (3 state terpisah, pencarian, filter, indeterminate master)
        _bangunPanelDaftarMitra(statusMasterCheckbox),

        const SizedBox(height: 14),

        // Panel Cek Tarif Transportasi
        _bangunPanelCekTarif(),
      ],
    );

    if (widget.modeLayarPenuh) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Peta Interaktif Mitra'),
          actions: [
            IconButton(
              onPressed: _muatSemuaDataMitra,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Muat ulang data mitra',
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: isiWidget,
        ),
      );
    }

    return isiWidget;
  }

  Widget _bangunPanelRuteAktif() {
    if (_sedangMemuatRute) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
              SizedBox(width: 12),
              Text('Menghitung rute perjalanan ke mitra...'),
            ],
          ),
        ),
      );
    }

    final hasil = _hasilRuteAktif!;
    final opsiAktif = hasil.daftarRute[_indeksRuteAktif];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.alt_route_rounded,
                  color: WarnaJejakSumut.primerTeal,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Rute ke ${_mitraTujuanRute?.nama ?? "Mitra"}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _hapusRuteAktif,
                  icon: const Icon(Icons.close_rounded, size: 20),
                  tooltip: 'Hapus Rute',
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Pilihan moda transportasi
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _chipModa('mobil', 'Mobil', Icons.directions_car_rounded),
                _chipModa('motor', 'Motor', Icons.two_wheeler_rounded),
                _chipModa('jalan_kaki', 'Jalan Kaki', Icons.directions_walk_rounded),
              ],
            ),
            const SizedBox(height: 10),
            if (hasil.pesanPeringatan != null &&
                hasil.pesanPeringatan!.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: WarnaJejakSumut.peringatanLatar,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  hasil.pesanPeringatan!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: WarnaJejakSumut.peringatanTeks,
                  ),
                ),
              ),
            // Rute utama dan alternatif yang dapat dipilih
            if (hasil.daftarRute.length > 1) ...[
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: hasil.daftarRute.map((opsi) {
                  return ChoiceChip(
                    label: Text(
                      '${opsi.label} (${opsi.jarakKm} km · ${opsi.durasiMenit} mnt)',
                    ),
                    selected: opsi.indeks == _indeksRuteAktif,
                    onSelected: (_) {
                      setState(() {
                        _indeksRuteAktif = opsi.indeks;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Text(
                  '${opsiAktif.jarakKm} km',
                  style: gayaAngkaTabular(
                    ukuran: 16,
                    warna: WarnaJejakSumut.primerTeal,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '± ${opsiAktif.durasiMenit} menit',
                  style: gayaAngkaTabular(
                    ukuran: 15,
                    warna: WarnaJejakSumut.teksUtama,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (_mitraTujuanRute != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _bukaGoogleMaps(_mitraTujuanRute!),
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: const Text('Buka di Google Maps'),
                    ),
                  ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _hapusRuteAktif,
                  child: const Text('Hapus Rute'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipModa(String kode, String label, IconData ikon) {
    final dipilih = _modaAktif == kode;
    return ChoiceChip(
      avatar: Icon(
        ikon,
        size: 16,
        color: dipilih ? Colors.white : WarnaJejakSumut.primerTeal,
      ),
      label: Text(label),
      selected: dipilih,
      selectedColor: WarnaJejakSumut.primerTeal,
      labelStyle: TextStyle(
        color: dipilih ? Colors.white : WarnaJejakSumut.teksUtama,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) {
        if (_mitraTujuanRute != null) {
          _hitungRuteKeMitra(_mitraTujuanRute!, modaBaru: kode);
        }
      },
    );
  }

  Widget _bangunPanelDaftarMitra(bool? statusMasterCheckbox) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.checklist_rounded,
                  size: 20,
                  color: WarnaJejakSumut.primerTeal,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Daftar Mitra (${_mitraTerfilter.length})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _kunciTercentang.isEmpty
                      ? null
                      : () {
                          setState(() {
                            _kunciTercentang.clear();
                          });
                        },
                  child: const Text('Hapus semua pilihan'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _kontrolCariMitra,
              onChanged: (teks) {
                _kataCariMitra = teks;
                _terapkanFilterPanel();
              },
              decoration: const InputDecoration(
                hintText: 'Cari nama mitra, alamat, atau layanan...',
                isDense: true,
                prefixIcon: Icon(Icons.search_rounded, size: 19),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chipKategoriPanel('semua', 'Semua'),
                  const SizedBox(width: 6),
                  ...daftarSumberApiMitra.map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _chipKategoriPanel(s.kode, s.namaLayanan),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                FilterChip(
                  label: const Text('Rating ≥ 4.0'),
                  selected: _hanyaRatingTinggi,
                  onSelected: (nilai) {
                    _hanyaRatingTinggi = nilai;
                    _terapkanFilterPanel();
                  },
                ),
                FilterChip(
                  label: const Text('Buka Sekarang'),
                  selected: _hanyaBukaSekarang,
                  onSelected: (nilai) {
                    _hanyaBukaSekarang = nilai;
                    _terapkanFilterPanel();
                  },
                ),
              ],
            ),
            const Divider(height: 16),
            // Master Checkbox dengan dukungan state Indeterminate
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              tristate: true,
              controlAffinity: ListTileControlAffinity.leading,
              value: statusMasterCheckbox,
              title: const Text(
                'Pilih semua mitra yang tampil',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              onChanged: _mitraTerfilter.isEmpty
                  ? null
                  : (nilai) {
                      setState(() {
                        if (statusMasterCheckbox == true) {
                          for (final item in _mitraTerfilter) {
                            _kunciTercentang.remove(item.kunciGabungan);
                          }
                        } else {
                          for (final item in _mitraTerfilter) {
                            _kunciTercentang.add(item.kunciGabungan);
                          }
                        }
                      });
                    },
            ),
            if (_mitraTerfilter.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    'Tidak ada mitra sesuai filter dan radius saat ini. Coba perbesar radius layanan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: WarnaJejakSumut.teksMetadata,
                    ),
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _mitraTerfilter.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, indeks) {
                  final mitra = _mitraTerfilter[indeks];
                  final dicentang = _kunciTercentang.contains(
                    mitra.kunciGabungan,
                  );
                  final dipilih = _kunciTerpilih == mitra.kunciGabungan;
                  final warna = _warnaSumber(mitra.sumber);

                  return InkWell(
                    onTap: () => _fokusDanBukaKartuMitra(mitra),
                    onLongPress: () {
                      setState(() {
                        _kunciSorotan = mitra.kunciGabungan;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      color: dipilih
                          ? WarnaJejakSumut.primerTeal.withValues(alpha: 0.06)
                          : null,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Checkbox(
                            value: dicentang,
                            activeColor: WarnaJejakSumut.primerTeal,
                            onChanged: (nilai) {
                              setState(() {
                                if (nilai == true) {
                                  _kunciTercentang.add(mitra.kunciGabungan);
                                } else {
                                  _kunciTercentang.remove(mitra.kunciGabungan);
                                }
                              });
                            },
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: warna,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        mitra.nama,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                    if (mitra.jarakKm != null)
                                      Text(
                                        '${mitra.jarakKm} km',
                                        style: gayaAngkaTabular(
                                          ukuran: 12,
                                          tebal: FontWeight.w700,
                                          warna: WarnaJejakSumut.primerTeal,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  mitra.namaLayanan,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: warna,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (mitra.alamat.isNotEmpty)
                                  Text(
                                    mitra.alamat,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: WarnaJejakSumut.teksMetadata,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.directions_rounded,
                              size: 20,
                              color: WarnaJejakSumut.aksenTerakota,
                            ),
                            tooltip: 'Tampilkan rute',
                            onPressed: () => _hitungRuteKeMitra(mitra),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _chipKategoriPanel(String kode, String label) {
    final dipilih = _filterSumber == kode;
    return ChoiceChip(
      label: Text(label),
      selected: dipilih,
      onSelected: (_) {
        _filterSumber = kode;
        _terapkanFilterPanel();
      },
    );
  }

  void _tampilkanKartuDetailMitra(MitraItemModel mitra) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: WarnaJejakSumut.permukaan,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (konteksSheet) {
        final durasiEstimasiRute =
            _mitraTujuanRute?.kunciGabungan == mitra.kunciGabungan &&
                    _hasilRuteAktif != null &&
                    _hasilRuteAktif!.daftarRute.isNotEmpty
                ? _hasilRuteAktif!.daftarRute[_indeksRuteAktif].durasiMenit
                : null;
        final nomorWa = normalisasiNomorWhatsApp(mitra.telepon);
        final fotoMitra = widget.konfigurasiServer.selesaikanUrlFoto(
          mitra.foto,
        );

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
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
                  if (fotoMitra.isNotEmpty) ...[
                    GambarDestinasi(
                      url: fotoMitra,
                      tinggi: 155,
                      lebar: double.infinity,
                      radiusSudut: BorderRadius.circular(14),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _warnaSumber(
                                  mitra.sumber,
                                ).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                mitra.namaLayanan,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: _warnaSumber(mitra.sumber),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(mitra.nama, style: gayaJudulSerif(ukuran: 20)),
                          ],
                        ),
                      ),
                      if (mitra.rating > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: WarnaJejakSumut.peringatanLatar,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 17,
                                color: WarnaJejakSumut.amberRating,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                mitra.jumlahUlasan > 0
                                    ? '${mitra.rating.toStringAsFixed(1)} (${mitra.jumlahUlasan})'
                                    : mitra.rating.toStringAsFixed(1),
                                style: gayaAngkaTabular(ukuran: 13),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (mitra.statusBuka.isNotEmpty ||
                      mitra.jamOperasional.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (mitra.statusBuka.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: mitra.apakahSedangBuka
                                    ? WarnaJejakSumut.aktifLatar
                                    : WarnaJejakSumut.kadaluarsaLatar,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                mitra.statusBuka,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: mitra.apakahSedangBuka
                                      ? WarnaJejakSumut.aktifTeks
                                      : WarnaJejakSumut.kadaluarsaTeks,
                                ),
                              ),
                            ),
                          if (mitra.jamOperasional.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.access_time_rounded,
                                  size: 15,
                                  color: WarnaJejakSumut.teksMetadata,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  mitra.jamOperasional,
                                  style: gayaAngkaTabular(
                                    ukuran: 12.5,
                                    tebal: FontWeight.w500,
                                    warna: WarnaJejakSumut.teksSekunder,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  if (mitra.alamat.isNotEmpty)
                    _barisInfoMitra(
                      Icons.location_on_outlined,
                      mitra.alamat,
                    ),
                  if (mitra.jarakKm != null)
                    _barisInfoMitra(
                      Icons.straighten_rounded,
                      durasiEstimasiRute != null
                          ? '${mitra.jarakKm} km dari pusat · ± $durasiEstimasiRute menit'
                          : '${mitra.jarakKm} km dari pusat radius',
                    ),
                  if (mitra.harga.isNotEmpty)
                    _barisInfoMitra(
                      Icons.payments_outlined,
                      mitra.harga,
                    ),
                  if (mitra.catatan.isNotEmpty)
                    _barisInfoMitra(
                      Icons.info_outline_rounded,
                      mitra.catatan,
                    ),
                  if (mitra.daftarLayanan.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: mitra.daftarLayanan
                          .map(
                            (layanan) => Chip(
                              label: Text(
                                layanan,
                                style: const TextStyle(fontSize: 12),
                              ),
                              backgroundColor: WarnaJejakSumut.latarUtama,
                              visualDensity: VisualDensity.compact,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            Navigator.of(konteksSheet).pop();
                            _hitungRuteKeMitra(mitra);
                          },
                          icon: const Icon(Icons.directions_rounded, size: 18),
                          label: const Text('Tampilkan Rute'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _bukaGoogleMaps(mitra),
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          label: const Text('Google Maps'),
                        ),
                      ),
                    ],
                  ),
                  if (mitra.telepon.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _luncurkanTautanEksternal(
                              Uri.parse('tel:${mitra.telepon}'),
                            ),
                            icon: const Icon(Icons.phone_outlined, size: 18),
                            label: Text('Telepon (${mitra.telepon})'),
                          ),
                        ),
                        if (nomorWa.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () => _luncurkanTautanEksternal(
                              Uri.parse('https://wa.me/$nomorWa'),
                            ),
                            icon: const Icon(Icons.chat_outlined, size: 18),
                            label: const Text('WhatsApp'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _barisInfoMitra(IconData ikon, String teks) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 16, color: WarnaJejakSumut.primerTeal),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              teks,
              style: const TextStyle(
                fontSize: 13,
                color: WarnaJejakSumut.teksSekunder,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bangunPanelCekTarif() {
    return Card(
      child: ExpansionTile(
        leading: const Icon(
          Icons.commute_rounded,
          color: WarnaJejakSumut.primerTeal,
        ),
        title: const Text(
          'Simulasi Cek Tarif Transportasi',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
        ),
        subtitle: const Text(
          'Hitung estimasi jadwal & tarif langsung dari API Mitra Transportasi',
          style: TextStyle(fontSize: 12),
        ),
        onExpansionChanged: (terbuka) {
          if (terbuka) {
            _muatSimpulTransportasiJikaPerlu();
          }
        },
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        children: [
          if (_sedangMemuatSimpul)
            const Padding(
              padding: EdgeInsets.all(14),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_daftarSimpul.isEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _errorTarif ?? 'Daftar simpul transportasi belum tersedia.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: WarnaJejakSumut.kadaluarsaTeks,
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () {
                    _tarifSudahDimuat = false;
                    _muatSimpulTransportasiJikaPerlu();
                  },
                  child: const Text('Muat Ulang Simpul'),
                ),
              ],
            )
          else ...[
            DropdownButtonFormField<int>(
              initialValue: _idSimpulAsal,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Simpul Asal'),
              items: _daftarSimpul
                  .map(
                    (s) => DropdownMenuItem<int>(
                      value: s.id,
                      child: Text(
                        s.kota.isNotEmpty ? '${s.nama} (${s.kota})' : s.nama,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (nilai) {
                setState(() {
                  _idSimpulAsal = nilai;
                });
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: _idSimpulTujuan,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Simpul Tujuan'),
              items: _daftarSimpul
                  .map(
                    (s) => DropdownMenuItem<int>(
                      value: s.id,
                      child: Text(
                        s.kota.isNotEmpty ? '${s.nama} (${s.kota})' : s.nama,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (nilai) {
                setState(() {
                  _idSimpulTujuan = nilai;
                });
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _jamBerangkat,
                    decoration: const InputDecoration(
                      labelText: 'Jam Berangkat',
                    ),
                    items: const [
                      DropdownMenuItem(value: '06:00', child: Text('06:00 WIB')),
                      DropdownMenuItem(value: '08:30', child: Text('08:30 WIB')),
                      DropdownMenuItem(value: '13:00', child: Text('13:00 WIB')),
                      DropdownMenuItem(value: '17:00', child: Text('17:00 WIB')),
                    ],
                    onChanged: (nilai) {
                      if (nilai != null) {
                        setState(() {
                          _jamBerangkat = nilai;
                        });
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed:
                      _sedangHitungTarif ? null : _hitungTarifTransportasi,
                  child: _sedangHitungTarif
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Cek Tarif'),
                ),
              ],
            ),
            if (_errorTarif != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorTarif!,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: WarnaJejakSumut.kadaluarsaTeks,
                ),
              ),
            ],
            if (_hasilTarif != null) ...[
              const SizedBox(height: 12),
              Text(
                _hasilTarif!.namaRute.isNotEmpty
                    ? _hasilTarif!.namaRute
                    : 'Hasil Estimasi Tarif',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: WarnaJejakSumut.primerTeal,
                ),
              ),
              const SizedBox(height: 8),
              if (_hasilTarif!.daftarPilihan.isEmpty)
                const Text('Tidak ada jadwal transportasi untuk rute tersebut.')
              else
                ..._hasilTarif!.daftarPilihan.map(
                  (pilihan) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: WarnaJejakSumut.latarUtama,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: WarnaJejakSumut.batasHalus),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pilihan.namaLayanan,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              if (pilihan.moda.isNotEmpty ||
                                  pilihan.jamBerangkat.isNotEmpty)
                                Text(
                                  '${pilihan.moda} · ${pilihan.jamBerangkat} ${pilihan.durasi}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: WarnaJejakSumut.teksMetadata,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (pilihan.tarif.isNotEmpty)
                          Text(
                            pilihan.tarif,
                            style: gayaAngkaTabular(
                              ukuran: 13.5,
                              warna: WarnaJejakSumut.aksenTerakota,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }

  void _bukaLayarPenuh() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PetaMitraHybrid(
          destinasi: widget.destinasi,
          layananApiMitra: widget.layananApiMitra,
          konfigurasiServer: widget.konfigurasiServer,
          modeLayarPenuh: true,
        ),
      ),
    );
  }
}
