import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';
import '../role_selection_screen.dart';

class PelangganMainScreen extends StatefulWidget {
  const PelangganMainScreen({super.key});

  @override
  State<PelangganMainScreen> createState() => _PelangganMainScreenState();
}

class _PelangganMainScreenState extends State<PelangganMainScreen> {
  final _resiController = TextEditingController();
  bool _isTracking = false;
  bool _isLoadingPaket = true;
  bool _isLoggedIn = false;
  String _namaUser = 'Pelanggan';
  int? _idUser;
  String? _paketLoadError;
  String? _konfirmasiSedangDiproses;

  Map<String, dynamic>? _trackingDetail;
  List<dynamic> _paketSaya = [];

  @override
  void initState() {
    super.initState();
    _initPage();
  }

  @override
  void dispose() {
    _resiController.dispose();
    super.dispose();
  }

  Future<void> _initPage() async {
    final token = await ApiService.getToken();
    final nama = await ApiService.getNama();
    final idUser = await ApiService.getUserId();
    if (!mounted) return;
    setState(() {
      _isLoggedIn = token != null && token.isNotEmpty;
      if (nama != null && nama.isNotEmpty) _namaUser = nama;
      _idUser = idUser;
    });

    if (_isLoggedIn) {
      await _fetchPaketSaya();
    } else {
      setState(() => _isLoadingPaket = false);
    }
  }

  Future<void> _fetchPaketSaya() async {
    setState(() {
      _isLoadingPaket = true;
      _paketLoadError = null;
    });
    try {
      final raw = await ApiService.getPaketSaya();
      if (!mounted) return;
      setState(() {
        _paketSaya = raw
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _paketLoadError = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _isLoadingPaket = false);
    }
  }

  Map<String, dynamic>? _findPaketSaya(String resi) {
    for (final item in _paketSaya) {
      if (item is! Map) continue;
      final paket = Map<String, dynamic>.from(item);
      final nomorResi =
          (paket['noResi'] ??
                  paket['no_resi'] ??
                  paket['nomorResi'] ??
                  paket['nomor_resi'] ??
                  '')
              .toString();
      if (nomorResi == resi) return paket;
    }
    return null;
  }

  String _alamatTujuanTracking(
    Map<String, dynamic> tracking,
    Map<String, dynamic>? paketAkun,
  ) {
    for (final paket in [tracking, paketAkun]) {
      if (paket == null) continue;
      for (final key in [
        'alamatTujuan',
        'alamat_tujuan',
        'alamatPenerima',
        'alamat_penerima',
      ]) {
        final alamat = paket[key]?.toString().trim();
        if (alamat != null && alamat.isNotEmpty && alamat != '-') {
          return alamat;
        }
      }
    }
    return '-';
  }

  String _statusPaket(Map<String, dynamic> paket) {
    return (paket['statusTerkini'] ?? paket['status_terkini'] ?? '-')
        .toString();
  }

  Future<void> _konfirmasiPenerimaanPaket(String resi) async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi penerimaan paket'),
        content: Text('Apakah paket $resi sudah Anda terima?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Belum'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ya, sudah diterima'),
          ),
        ],
      ),
    );
    if (konfirmasi != true || !mounted) return;

    setState(() => _konfirmasiSedangDiproses = resi);
    try {
      final updatedPaket = await ApiService.konfirmasiPaketDiterima(resi);
      if (!mounted) return;

      final statusBaru =
          (updatedPaket['statusTerkini'] ??
                  updatedPaket['status_terkini'] ??
                  'Paket telah diterima pelanggan')
              .toString();
      setState(() {
        _paketSaya = _paketSaya.map((item) {
          final paket = Map<String, dynamic>.from(item as Map);
          final nomorResi = (paket['noResi'] ?? paket['no_resi'] ?? '')
              .toString();
          if (nomorResi != resi) return paket;
          return {...paket, 'statusTerkini': statusBaru};
        }).toList();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Penerimaan paket berhasil dikonfirmasi.'),
        ),
      );

      final trackingResi =
          (_trackingDetail?['noResi'] ?? _trackingDetail?['no_resi'] ?? '')
              .toString();
      if (trackingResi == resi) await _lacakResi(resi);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _konfirmasiSedangDiproses = null);
    }
  }

  Future<void> _lacakResi([String? resiParam]) async {
    final resi = (resiParam ?? _resiController.text).trim();
    if (resi.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Masukkan nomor resi terlebih dahulu.'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    _resiController.text = resi;
    setState(() {
      _isTracking = true;
      _trackingDetail = null;
    });

    try {
      final raw = await ApiService.trackPaketPublic(resi);
      final data = (raw['data'] is Map<String, dynamic>)
          ? raw['data'] as Map<String, dynamic>
          : raw;
      if (!mounted) return;
      setState(() => _trackingDetail = data);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isTracking = false);
    }
  }

  Future<void> _logout() async {
    await ApiService.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const RoleSelectionScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final rawRiwayat =
        _trackingDetail?['riwayat'] ??
        _trackingDetail?['riwayatPelacakan'] ??
        _trackingDetail?['riwayat_pelacakan'];
    final riwayat = rawRiwayat is List ? rawRiwayat : const <dynamic>[];
    final trackingResi =
        (_trackingDetail?['noResi'] ??
                _trackingDetail?['no_resi'] ??
                _resiController.text)
            .toString();
    final paketTrackingAkun = _trackingDetail == null
        ? null
        : _findPaketSaya(trackingResi);
    final statusTracking =
        (_trackingDetail?['statusTerkini'] ??
                _trackingDetail?['status_terkini'] ??
                '-')
            .toString();
    final menungguKonfirmasiTracking =
        paketTrackingAkun != null &&
        ApiService.isPaketMenungguKonfirmasiPelanggan(
          _statusPaket(paketTrackingAkun),
        );
    final sudahDikonfirmasiTracking =
        ApiService.isPaketSudahDikonfirmasiPelanggan(statusTracking);
    final warnaBadgeStatus = sudahDikonfirmasiTracking
        ? AppColors.badgeGreenBg
        : menungguKonfirmasiTracking
        ? AppColors.yellowSoft
        : AppColors.surfaceGray;
    final warnaTeksStatus = sudahDikonfirmasiTracking
        ? AppColors.badgeGreenText
        : menungguKonfirmasiTracking
        ? AppColors.yellowText
        : AppColors.navyPrimary;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _initPage,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              // HEADER PELANGGAN
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isLoggedIn
                            ? 'Halo, $_namaUser${_idUser == null ? '' : ' (ID: $_idUser)'}'
                            : 'Mode Pelacakan Publik',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Text(
                        'Pantau posisi & jejak perjalanan paketmu',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: _logout,
                    icon: Icon(
                      _isLoggedIn ? Icons.logout : Icons.login,
                      size: 18,
                      color: _isLoggedIn
                          ? Colors.red.shade700
                          : AppColors.navyPrimary,
                    ),
                    label: Text(
                      _isLoggedIn ? 'Keluar' : 'Masuk',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _isLoggedIn
                            ? Colors.red.shade700
                            : AppColors.navyPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // KOTAK LACAK RESI UTAMA
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.navyPrimary,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.local_shipping_outlined,
                          color: AppColors.yellowAccent,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Lacak Nomor Resi',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _resiController,
                      decoration: InputDecoration(
                        hintText: 'Masukkan nomor resi (misal: SPK-...)',
                        hintStyle: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textMuted,
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        prefixIcon: const Icon(
                          Icons.search,
                          color: AppColors.navyPrimary,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed: _isTracking ? null : () => _lacakResi(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.yellowAccent,
                          foregroundColor: AppColors.navyPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          _isTracking ? 'Melacak...' : 'Cek Status Resi',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // HASIL VERTICAL TIMELINE
              if (_trackingDetail != null) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.borderLight,
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            (_trackingDetail!['noResi'] ??
                                    _trackingDetail!['no_resi'] ??
                                    _resiController.text)
                                .toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: warnaBadgeStatus,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              statusTracking,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ).copyWith(color: warnaTeksStatus),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Penerima: ${_trackingDetail!['namaPenerima'] ?? _trackingDetail!['nama_penerima'] ?? '-'}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        'Alamat Tujuan: ${_alamatTujuanTracking(_trackingDetail!, paketTrackingAkun)}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const Divider(height: 24),
                      const Text(
                        'Jejak Perjalanan Paket',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (riwayat.isEmpty)
                        const Text(
                          'Paket baru didaftarkan di loket pengiriman.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        )
                      else
                        ...List.generate(riwayat.length, (idx) {
                          final riwayatItem = riwayat[idx];
                          if (riwayatItem is! Map) {
                            return const SizedBox.shrink();
                          }
                          final item = Map<String, dynamic>.from(riwayatItem);
                          final isLatest = idx == 0;
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Column(
                                children: [
                                  Icon(
                                    isLatest
                                        ? Icons.radio_button_checked
                                        : Icons.circle,
                                    size: isLatest ? 16 : 12,
                                    color: isLatest
                                        ? AppColors.navyPrimary
                                        : AppColors.textMuted,
                                  ),
                                  if (idx != riwayat.length - 1)
                                    Container(
                                      width: 2,
                                      height: 34,
                                      color: AppColors.borderLight,
                                    ),
                                ],
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (item['lokasiUpdate'] ??
                                                item['lokasi_update'] ??
                                                '-')
                                            .toString(),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                          color: isLatest
                                              ? AppColors.navyPrimary
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        (item['deskripsiStatus'] ??
                                                item['deskripsi_status'] ??
                                                '-')
                                            .toString(),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        }),
                      if (menungguKonfirmasiTracking) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _konfirmasiSedangDiproses == null
                                ? () => _konfirmasiPenerimaanPaket(trackingResi)
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.navyPrimary,
                              foregroundColor: Colors.white,
                            ),
                            icon: _konfirmasiSedangDiproses == trackingResi
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.check_circle_outline),
                            label: Text(
                              _konfirmasiSedangDiproses == trackingResi
                                  ? 'Menyimpan konfirmasi...'
                                  : 'Konfirmasi paket sudah diterima',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              // DAFTAR PAKET TERHUBUNG KE AKUN (JIKA LOGIN)
              if (_isLoggedIn) ...[
                const SizedBox(height: 24),
                const Text(
                  'Paket Terhubung ke Akunmu',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Ketuk kartu paket untuk melihat timeline perjalanan.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                if (_isLoadingPaket)
                  const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.navyPrimary,
                    ),
                  )
                else if (_paketLoadError != null)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceGray,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Text(
                          _paketLoadError!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.red.shade700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _fetchPaketSaya,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  )
                else if (_paketSaya.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceGray,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text(
                      'Belum ada kiriman paket yang terdaftar atas akun ini.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                else
                  ..._paketSaya.map((p) {
                    final resi = (p['noResi'] ?? p['no_resi'] ?? '-')
                        .toString();
                    final penerima =
                        (p['namaPenerima'] ?? p['nama_penerima'] ?? '-')
                            .toString();
                    final status = _statusPaket(
                      Map<String, dynamic>.from(p as Map),
                    );
                    final sudahDikonfirmasi =
                        ApiService.isPaketSudahDikonfirmasiPelanggan(status);
                    final bisaDikonfirmasi =
                        !sudahDikonfirmasi &&
                        ApiService.isPaketMenungguKonfirmasiPelanggan(status);
                    final statusTampilan = sudahDikonfirmasi
                        ? 'Paket telah diterima pelanggan'
                        : status;
                    final isConfirming = _konfirmasiSedangDiproses == resi;

                    return GestureDetector(
                      onTap: () => _lacakResi(resi),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceGray,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        resi,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        'Penerima: $penerima',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          statusTampilan,
                                          textAlign: TextAlign.end,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.navyPrimary,
                                          ),
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right,
                                        color: AppColors.navyPrimary,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (bisaDikonfirmasi) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: _konfirmasiSedangDiproses == null
                                      ? () => _konfirmasiPenerimaanPaket(resi)
                                      : null,
                                  icon: isConfirming
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.check_circle_outline),
                                  label: Text(
                                    isConfirming
                                        ? 'Menyimpan konfirmasi...'
                                        : 'Konfirmasi terima paket',
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
