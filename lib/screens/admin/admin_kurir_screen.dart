import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';

class AdminKurirScreen extends StatefulWidget {
  const AdminKurirScreen({super.key});

  @override
  State<AdminKurirScreen> createState() => _AdminKurirScreenState();
}

class _AdminKurirScreenState extends State<AdminKurirScreen> {
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _hanyaTersedia = false;
  List<Map<String, dynamic>> _daftarPaket = [];
  List<Map<String, dynamic>> _daftarKurir = [];
  String? _selectedResi;
  int? _selectedKurirId;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  String? _noResi(Map<String, dynamic> paket) {
    final value = paket['noResi'] ?? paket['no_resi'];
    final resi = value?.toString();
    return resi == null || resi.isEmpty ? null : resi;
  }

  bool _isPaketSelesai(Map<String, dynamic> paket) {
    final status = (paket['statusTerkini'] ?? paket['status_terkini'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    return status.contains('selesai');
  }

  int? _idKurir(Map<String, dynamic> kurir) {
    return int.tryParse(
      (kurir['idPengguna'] ?? kurir['id_pengguna'] ?? '').toString(),
    );
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    try {
      final paketRaw = await ApiService.getGudangPaket();
      final kurirRaw = await ApiService.getDaftarKurir(
        tersedia: _hanyaTersedia ? true : null,
      );
      final paketList = paketRaw
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final paketBelumSelesai = paketList
          .where((paket) => !_isPaketSelesai(paket))
          .toList();
      final kurirList = kurirRaw
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        _daftarPaket = paketBelumSelesai;
        _daftarKurir = kurirList;

        final resiList = paketBelumSelesai
            .map(_noResi)
            .whereType<String>()
            .toList();
        if (!resiList.contains(_selectedResi)) {
          _selectedResi = resiList.isEmpty ? null : resiList.first;
        }

        final kurirIdList = kurirList.map(_idKurir).whereType<int>().toList();
        if (!kurirIdList.contains(_selectedKurirId)) {
          _selectedKurirId = kurirIdList.isEmpty ? null : kurirIdList.first;
        }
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

  Future<void> _tugaskanKurir() async {
    final resi = _selectedResi;
    final idKurir = _selectedKurirId;
    if (resi == null || idKurir == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih resi dan kurir terlebih dahulu.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ApiService.assignKurir(noResi: resi, idKurir: idKurir);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Kurir berhasil ditugaskan untuk $resi!'),
          backgroundColor: AppColors.navyPrimary,
        ),
      );
      await _fetchData();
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

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _fetchData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Daftar Kurir',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              IconButton(
                onPressed: _fetchData,
                icon: const Icon(Icons.refresh, color: AppColors.navyPrimary),
              ),
            ],
          ),
          Text(
            'Total ${_daftarKurir.length} kurir terdaftar',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),

          _buildPenugasanPanel(),
          const SizedBox(height: 20),

          // Filter Ketersediaan Kurir
          Row(
            children: [
              ChoiceChip(
                label: const Text(
                  'Semua Kurir',
                  style: TextStyle(fontSize: 12),
                ),
                selected: !_hanyaTersedia,
                onSelected: (_) {
                  setState(() => _hanyaTersedia = false);
                  _fetchData();
                },
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text(
                  'Aktif / Tersedia',
                  style: TextStyle(fontSize: 12),
                ),
                selected: _hanyaTersedia,
                onSelected: (_) {
                  setState(() => _hanyaTersedia = true);
                  _fetchData();
                },
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (_isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 60),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.navyPrimary),
              ),
            )
          else if (_daftarKurir.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(
                child: Text(
                  'Belum ada data kurir terdaftar.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          else
            ..._daftarKurir.map((k) {
              final nama = (k['namaLengkap'] ?? k['nama_lengkap'] ?? 'Kurir')
                  .toString();
              final plat = (k['platKendaraan'] ?? k['plat_kendaraan'] ?? '-')
                  .toString();
              final idKurir = (k['idPengguna'] ?? k['id_pengguna'] ?? '-')
                  .toString();
              final statusRaw =
                  k['statusKetersediaan'] ?? k['status_ketersediaan'];
              final tersedia =
                  ApiService.parseStatusKetersediaan(statusRaw) ?? false;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceGray,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$nama (ID: $idKurir)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Plat: $plat',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: tersedia
                            ? AppColors.badgeGreenBg
                            : AppColors.yellowSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tersedia ? 'Aktif' : 'Tidak Aktif',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: tersedia
                              ? AppColors.badgeGreenText
                              : AppColors.yellowText,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildPenugasanPanel() {
    final paketDenganResi = _daftarPaket
        .where((paket) => _noResi(paket) != null)
        .toList();
    final kurirDenganId = _daftarKurir
        .where((kurir) => _idKurir(kurir) != null)
        .toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceGray,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Penugasan Kurir',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          if (paketDenganResi.isEmpty)
            const Text(
              'Tidak ada paket aktif untuk ditugaskan. Paket yang sudah selesai tidak ditampilkan.',
              style: TextStyle(color: AppColors.textSecondary),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedResi,
                  isExpanded: true,
                  items: paketDenganResi.map((paket) {
                    final resi = _noResi(paket)!;
                    final penerima =
                        (paket['namaPenerima'] ?? paket['nama_penerima'] ?? '-')
                            .toString();
                    return DropdownMenuItem<String>(
                      value: resi,
                      child: Text('$resi · $penerima'),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() => _selectedResi = value),
                ),
              ),
            ),
          const SizedBox(height: 10),
          if (kurirDenganId.isEmpty)
            const Text(
              'Belum ada kurir yang dapat ditugaskan.',
              style: TextStyle(color: AppColors.textSecondary),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _selectedKurirId,
                  isExpanded: true,
                  items: kurirDenganId.map((kurir) {
                    final id = _idKurir(kurir)!;
                    final nama =
                        (kurir['namaLengkap'] ??
                                kurir['nama_lengkap'] ??
                                'Kurir')
                            .toString();
                    final plat =
                        (kurir['platKendaraan'] ??
                                kurir['plat_kendaraan'] ??
                                '-')
                            .toString();
                    return DropdownMenuItem<int>(
                      value: id,
                      child: Text('$nama ($plat)'),
                    );
                  }).toList(),
                  onChanged: (value) =>
                      setState(() => _selectedKurirId = value),
                ),
              ),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed:
                  _isSubmitting ||
                      paketDenganResi.isEmpty ||
                      kurirDenganId.isEmpty
                  ? null
                  : _tugaskanKurir,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navyPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: Text(
                _isSubmitting ? 'Menyimpan...' : 'Tugaskan Kurir',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
