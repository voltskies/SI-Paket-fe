import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';

class AdminPaketScreen extends StatefulWidget {
  const AdminPaketScreen({super.key});

  @override
  State<AdminPaketScreen> createState() => _AdminPaketScreenState();
}

class _AdminPaketScreenState extends State<AdminPaketScreen> {
  bool _isLoading = true;
  bool _isSubmitting = false;
  List<Map<String, dynamic>> _daftarPaket = [];
  String _selectedStatus = ''; // '' = Semua

  @override
  void initState() {
    super.initState();
    _fetchPaket();
  }

  Future<void> _fetchPaket() async {
    setState(() => _isLoading = true);
    try {
      final raw = await ApiService.getGudangPaket();
      if (!mounted) return;
      setState(() {
        _daftarPaket = raw
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paketDitampilkan = _daftarPaket.where(_sesuaiFilterStatus).toList();

    return RefreshIndicator(
      onRefresh: _fetchPaket,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Semua Daftar Paket',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              IconButton(
                onPressed: _fetchPaket,
                icon: const Icon(Icons.refresh, color: AppColors.navyPrimary),
              ),
            ],
          ),
          Text(
            'Total ${_daftarPaket.length} paket di database',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('Semua', ''),
                const SizedBox(width: 8),
                _buildFilterChip('Menunggu', 'Menunggu Penjemputan'),
                const SizedBox(width: 8),
                _buildFilterChip('Perjalanan', 'Dalam Perjalanan'),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'Menunggu Konfirmasi',
                  'Menunggu Konfirmasi Pelanggan',
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'Diterima Pelanggan',
                  'Paket telah diterima pelanggan',
                ),
                const SizedBox(width: 8),
                _buildFilterChip('Selesai', 'Selesai'),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (_isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 60),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.navyPrimary),
              ),
            )
          else if (_daftarPaket.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(
                child: Text(
                  'Belum ada data paket pada filter ini.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          else if (paketDitampilkan.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(
                child: Text(
                  'Belum ada data paket pada filter ini.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          else
            ...paketDitampilkan.map((paket) => _buildPaketCard(paket)),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String statusValue) {
    final selected = _selectedStatus == statusValue;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (_) {
        setState(() => _selectedStatus = statusValue);
      },
    );
  }

  bool _sesuaiFilterStatus(Map<String, dynamic> paket) {
    if (_selectedStatus.isEmpty) return true;

    final status = (paket['statusTerkini'] ?? paket['status_terkini'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    switch (_selectedStatus) {
      case 'Menunggu Penjemputan':
        return status == 'menunggu penjemputan';
      case 'Dalam Perjalanan':
        return status.contains('perjalanan') ||
            status.contains('transit') ||
            status.contains('diantar kurir');
      case 'Menunggu Konfirmasi Pelanggan':
        return status.contains('menunggu konfirmasi');
      case 'Paket telah diterima pelanggan':
        return status.contains('diterima pelanggan');
      case 'Selesai':
        return status.contains('selesai');
      default:
        return status == _selectedStatus.toLowerCase();
    }
  }

  bool _isPaketSelesai(String status) =>
      status.trim().toLowerCase().contains('selesai');

  Color _warnaLatarStatus(String status) {
    final normalized = status.trim().toLowerCase();
    if (_isPaketSelesai(normalized)) return AppColors.badgeGreenBg;
    if (normalized.contains('diterima pelanggan')) {
      return const Color(0xFFDCFCE7);
    }
    if (normalized.contains('menunggu konfirmasi')) {
      return const Color(0xFFFFF7ED);
    }
    if (normalized.contains('perjalanan') ||
        normalized.contains('transit') ||
        normalized.contains('antar')) {
      return AppColors.badgeBlueBg;
    }
    return AppColors.yellowSoft;
  }

  Color _warnaTeksStatus(String status) {
    final normalized = status.trim().toLowerCase();
    if (_isPaketSelesai(normalized)) return AppColors.badgeGreenText;
    if (normalized.contains('diterima pelanggan')) {
      return const Color(0xFF15803D);
    }
    if (normalized.contains('menunggu konfirmasi')) {
      return const Color(0xFFC2410C);
    }
    if (normalized.contains('perjalanan') ||
        normalized.contains('transit') ||
        normalized.contains('antar')) {
      return AppColors.badgeBlueText;
    }
    return AppColors.yellowText;
  }

  Future<void> _showUpdateTransitSheet(String resi) async {
    var selectedTransit = 'DC Surabaya';
    final lokasiTransit = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Update titik DC ($resi)',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  children: ['DC Cakung', 'DC Semarang', 'DC Surabaya']
                      .map(
                        (dc) => ChoiceChip(
                          label: Text(dc),
                          selected: selectedTransit == dc,
                          onSelected: (_) =>
                              setSheetState(() => selectedTransit = dc),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () =>
                        Navigator.of(sheetContext).pop(selectedTransit),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.navyPrimary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: const Text(
                      'Simpan Titik Transit',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (lokasiTransit == null || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      await ApiService.tambahTransit(noResi: resi, lokasiUpdate: lokasiTransit);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$lokasiTransit berhasil ditambahkan untuk $resi.'),
          backgroundColor: AppColors.navyPrimary,
        ),
      );
      await _fetchPaket();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _buildPaketCard(Map<String, dynamic> paket) {
    final resi = (paket['noResi'] ?? paket['no_resi'] ?? '-').toString();
    final penerima = (paket['namaPenerima'] ?? paket['nama_penerima'] ?? '-')
        .toString();
    final tujuan = (paket['alamatTujuan'] ?? paket['alamat_tujuan'] ?? '-')
        .toString();
    final jenis = (paket['jenisPaket'] ?? paket['jenis_paket'] ?? 'Reguler')
        .toString();
    final status =
        (paket['statusTerkini'] ??
                paket['status_terkini'] ??
                'Menunggu Penjemputan')
            .toString();

    return Container(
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
              const Icon(
                Icons.inventory_2_outlined,
                size: 16,
                color: AppColors.navyPrimary,
              ),
              const SizedBox(width: 6),
              Text(
                resi,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            penerima,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  tujuan,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                jenis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _warnaLatarStatus(status),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              status,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _warnaTeksStatus(status),
              ),
            ),
          ),
          if (!_isPaketSelesai(status)) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _isSubmitting
                    ? null
                    : () => _showUpdateTransitSheet(resi),
                icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                label: const Text('Update titik DC'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
