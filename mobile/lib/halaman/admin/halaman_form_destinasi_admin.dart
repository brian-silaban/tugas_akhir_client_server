import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../inti/format_wisata.dart';
import '../../inti/tema_jejaksumut.dart';
import '../../layanan/layanan_api_backend.dart';
import '../../layanan/pengecualian_api.dart';
import '../../model/kabupaten_kota_model.dart';
import '../../model/kategori_model.dart';

/// Formulir Tambah / Edit Destinasi Wisata Admin dengan dukungan Optimistic Locking (`versi_data`)
/// dan pemilih titik koordinat peta Sumatera Utara.
class HalamanFormDestinasiAdmin extends StatefulWidget {
  final LayananApiBackend layananBackend;
  final int? idDestinasi;

  const HalamanFormDestinasiAdmin({
    super.key,
    required this.layananBackend,
    this.idDestinasi,
  });

  @override
  State<HalamanFormDestinasiAdmin> createState() =>
      _HalamanFormDestinasiAdminState();
}

class _HalamanFormDestinasiAdminState extends State<HalamanFormDestinasiAdmin> {
  final _kunciForm = GlobalKey<FormState>();
  final _kontrolNama = TextEditingController();
  final _kontrolSlug = TextEditingController();
  final _kontrolSubKategori = TextEditingController();
  final _kontrolHarga = TextEditingController(text: '0');
  final _kontrolDeskripsi = TextEditingController();
  final _kontrolAlamat = TextEditingController();
  final _kontrolFoto = TextEditingController();
  final _kontrolJamBuka = TextEditingController(text: '08:00');
  final _kontrolJamTutup = TextEditingController(text: '17:00');
  final _kontrolLat = TextEditingController(text: '2.6687');
  final _kontrolLng = TextEditingController(text: '98.9347');

  bool _sedangMemuatAwal = true;
  bool _sedangSimpan = false;
  bool _adaKonflikVersi = false;
  String? _pesanError;
  String _versiData = '';

  List<KategoriModel> _daftarKategori = const [];
  List<KabupatenKotaModel> _daftarKabupaten = const [];
  int? _idKategoriDipilih;
  String? _kodeKabupatenDipilih;

  bool get _apakahModeEdit => widget.idDestinasi != null;

  @override
  void initState() {
    super.initState();
    _muatMasterDanDataEdit();
  }

  @override
  void dispose() {
    _kontrolNama.dispose();
    _kontrolSlug.dispose();
    _kontrolSubKategori.dispose();
    _kontrolHarga.dispose();
    _kontrolDeskripsi.dispose();
    _kontrolAlamat.dispose();
    _kontrolFoto.dispose();
    _kontrolJamBuka.dispose();
    _kontrolJamTutup.dispose();
    _kontrolLat.dispose();
    _kontrolLng.dispose();
    super.dispose();
  }

  Future<void> _muatMasterDanDataEdit() async {
    setState(() {
      _sedangMemuatAwal = true;
      _pesanError = null;
      _adaKonflikVersi = false;
    });

    try {
      final master = await Future.wait<dynamic>([
        widget.layananBackend.ambilDaftarKategori(),
        widget.layananBackend.ambilDaftarKabupatenKota(),
      ]);

      final daftarKat = master[0] as List<KategoriModel>;
      final daftarKab = master[1] as List<KabupatenKotaModel>;

      if (_apakahModeEdit) {
        final detail = await widget.layananBackend.ambilDetailDestinasiAdmin(
          widget.idDestinasi!,
        );
        _kontrolNama.text = detail.nama;
        _kontrolSlug.text = detail.slug;
        _kontrolSubKategori.text = detail.subKategori;
        _kontrolHarga.text = '${detail.hargaTiket}';
        _kontrolDeskripsi.text = detail.deskripsi;
        _kontrolAlamat.text = detail.alamat;
        _kontrolFoto.text = detail.fotoUtama;
        _kontrolJamBuka.text = detail.jamBuka.length >= 5
            ? detail.jamBuka.substring(0, 5)
            : detail.jamBuka;
        _kontrolJamTutup.text = detail.jamTutup.length >= 5
            ? detail.jamTutup.substring(0, 5)
            : detail.jamTutup;
        _kontrolLat.text = '${detail.garisLintang}';
        _kontrolLng.text = '${detail.garisBujur}';
        _idKategoriDipilih = detail.idKategori;
        _kodeKabupatenDipilih = detail.kodeKabupaten;
        _versiData = detail.versiData;
      } else {
        if (daftarKat.isNotEmpty) {
          _idKategoriDipilih = daftarKat.first.id;
        }
        if (daftarKab.isNotEmpty) {
          _kodeKabupatenDipilih = daftarKab.first.kodeKabupaten;
        }
      }

      if (mounted) {
        setState(() {
          _daftarKategori = daftarKat;
          _daftarKabupaten = daftarKab;
          _sedangMemuatAwal = false;
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _pesanError = err.toString();
          _sedangMemuatAwal = false;
        });
      }
    }
  }

  void _buatSlugOtomatis(String nama) {
    if (_apakahModeEdit) {
      return;
    }
    final slug = nama
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '-');
    _kontrolSlug.text = slug;
  }

  Future<void> _pilihKoordinatDiPeta() async {
    final latAwal = bacaDoubleAman(_kontrolLat.text, bawaan: 2.6687);
    final lngAwal = bacaDoubleAman(_kontrolLng.text, bawaan: 98.9347);
    var titikSementara = LatLng(
      latAwal == 0 ? 2.6687 : latAwal,
      lngAwal == 0 ? 98.9347 : lngAwal,
    );

    final hasilTitik = await showDialog<LatLng>(
      context: context,
      builder: (konteksDialog) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Ketuk Peta untuk Pilih Lokasi'),
              content: SizedBox(
                width: double.maxFinite,
                height: 300,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: titikSementara,
                      initialZoom: 11,
                      onTap: (_, titik) {
                        setDialogState(() {
                          titikSementara = titik;
                        });
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'id.jejaksumut.jejaksumut_mobile',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: titikSementara,
                            width: 40,
                            height: 40,
                            child: const Icon(
                              Icons.location_on_rounded,
                              color: WarnaJejakSumut.aksenTerakota,
                              size: 38,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(konteksDialog).pop(),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.of(konteksDialog).pop(titikSementara),
                  child: const Text('Gunakan Titik Ini'),
                ),
              ],
            );
          },
        );
      },
    );

    if (hasilTitik != null) {
      setState(() {
        _kontrolLat.text = hasilTitik.latitude.toStringAsFixed(6);
        _kontrolLng.text = hasilTitik.longitude.toStringAsFixed(6);
      });
    }
  }

  Future<void> _prosesSimpan() async {
    if (!(_kunciForm.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _sedangSimpan = true;
      _pesanError = null;
      _adaKonflikVersi = false;
    });

    final payload = <String, dynamic>{
      'nama': _kontrolNama.text.trim(),
      'slug': _kontrolSlug.text.trim(),
      'id_kategori': _idKategoriDipilih,
      'kode_kabupaten': _kodeKabupatenDipilih,
      'sub_kategori': _kontrolSubKategori.text.trim(),
      'harga_tiket': bacaIntAman(_kontrolHarga.text),
      'deskripsi': _kontrolDeskripsi.text.trim(),
      'alamat': _kontrolAlamat.text.trim(),
      'foto_utama': _kontrolFoto.text.trim(),
      'jam_buka': _kontrolJamBuka.text.trim(),
      'jam_tutup': _kontrolJamTutup.text.trim(),
      'garis_lintang': bacaDoubleAman(_kontrolLat.text),
      'garis_bujur': bacaDoubleAman(_kontrolLng.text),
    };

    if (_apakahModeEdit) {
      payload['versi_data'] = _versiData;
    }

    try {
      final String pesan;
      if (_apakahModeEdit) {
        pesan = await widget.layananBackend.ubahDestinasiAdmin(
          widget.idDestinasi!,
          payload,
        );
      } else {
        pesan = await widget.layananBackend.tambahDestinasiAdmin(payload);
      }

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
      );
      Navigator.of(context).pop(true);
    } on PengecualianApi catch (err) {
      setState(() {
        _pesanError = err.pesan;
        _adaKonflikVersi = err.apakahKonflik &&
            (err.detailValidasi?['konflik'] == 'versi_data');
      });
    } finally {
      if (mounted) {
        setState(() {
          _sedangSimpan = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_apakahModeEdit ? 'Edit Destinasi' : 'Tambah Destinasi'),
      ),
      body: _sedangMemuatAwal
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _kunciForm,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_pesanError != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: WarnaJejakSumut.kadaluarsaLatar,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _pesanError!,
                              style: const TextStyle(
                                color: WarnaJejakSumut.kadaluarsaTeks,
                                fontSize: 13,
                              ),
                            ),
                            if (_adaKonflikVersi) ...[
                              const SizedBox(height: 8),
                              OutlinedButton(
                                onPressed: _muatMasterDanDataEdit,
                                child: const Text('Muat Data Terbaru'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    TextFormField(
                      controller: _kontrolNama,
                      onChanged: _buatSlugOtomatis,
                      decoration: const InputDecoration(
                        labelText: 'Nama Destinasi *',
                      ),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Nama wajib diisi.' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _kontrolSlug,
                      decoration: const InputDecoration(
                        labelText: 'Slug URL (huruf kecil & tanda hubung) *',
                      ),
                      validator: (v) {
                        final teks = (v ?? '').trim();
                        if (!RegExp(
                          r'^(?=.*[a-z])[a-z0-9]+(?:-[a-z0-9]+)*$',
                        ).hasMatch(teks)) {
                          return 'Gunakan huruf kecil, angka, dan tanda hubung saja.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: _idKategoriDipilih,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Kategori *'),
                      items: _daftarKategori
                          .map(
                            (k) => DropdownMenuItem<int>(
                              value: k.id,
                              child: Text(k.nama),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _idKategoriDipilih = v),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _kodeKabupatenDipilih,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Kabupaten / Kota *',
                      ),
                      items: _daftarKabupaten
                          .map(
                            (d) => DropdownMenuItem<String>(
                              value: d.kodeKabupaten,
                              child: Text(d.namaKabupatenKota),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _kodeKabupatenDipilih = v),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _kontrolSubKategori,
                      decoration: const InputDecoration(
                        labelText: 'Sub Kategori',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _kontrolHarga,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Harga Tiket (Rp, isi 0 jika Gratis) *',
                      ),
                      validator: (v) {
                        final angka = int.tryParse((v ?? '').trim());
                        if (angka == null || angka < 0) {
                          return 'Masukkan nominal angka >= 0.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _kontrolJamBuka,
                            decoration: const InputDecoration(
                              labelText: 'Jam Buka (HH:MM)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _kontrolJamTutup,
                            decoration: const InputDecoration(
                              labelText: 'Jam Tutup (HH:MM)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _kontrolLat,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Garis Lintang (Lat) *',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _kontrolLng,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Garis Bujur (Lng) *',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _pilihKoordinatDiPeta,
                      icon: const Icon(Icons.pin_drop_outlined, size: 18),
                      label: const Text('Pilih Koordinat di Peta'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _kontrolAlamat,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Alamat Lengkap',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _kontrolFoto,
                      decoration: const InputDecoration(
                        labelText: 'URL Foto Utama (https://...)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _kontrolDeskripsi,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Deskripsi Destinasi *',
                      ),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Deskripsi wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _sedangSimpan ? null : _prosesSimpan,
                      child: _sedangSimpan
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _apakahModeEdit
                                  ? 'Simpan Perubahan'
                                  : 'Tambah Destinasi',
                            ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
