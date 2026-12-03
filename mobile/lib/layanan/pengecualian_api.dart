/// Pengecualian terstruktur untuk seluruh kegagalan permintaan REST API JejakSumut.
class PengecualianApi implements Exception {
  final int kodeStatus;
  final String pesan;
  final Map<String, dynamic>? detailValidasi;

  const PengecualianApi({
    required this.kodeStatus,
    required this.pesan,
    this.detailValidasi,
  });

  bool get apakahKonflik => kodeStatus == 409;
  bool get apakahTidakSah => kodeStatus == 401;

  @override
  String toString() => pesan;
}
