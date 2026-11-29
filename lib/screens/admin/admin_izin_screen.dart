import 'package:flutter/material.dart';
import '../../services/admin_service.dart';
import '../../widgets/admin_drawer.dart';
import '../../widgets/admin_bottom_nav.dart';

class AdminIzinScreen extends StatefulWidget {
  const AdminIzinScreen({super.key});

  @override
  State<AdminIzinScreen> createState() => _AdminIzinScreenState();
}

class _AdminIzinScreenState extends State<AdminIzinScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<dynamic> _izinList = [];
  String _selectedFilter = 'pending'; // 'semua', 'pending', 'disetujui', 'ditolak'

  @override
  void initState() {
    super.initState();
    _loadIzinData();
  }

  Future<void> _loadIzinData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await AdminService.getAllIzin();
      if (!mounted) return;

      if (response['success'] == true) {
        setState(() {
          _izinList = response['data'] ?? [];
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = response['message'] ?? 'Gagal memuat daftar izin';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Terjadi kesalahan koneksi: $e';
        _isLoading = false;
      });
    }
  }

  List<dynamic> get _filteredIzinList {
    if (_selectedFilter == 'semua') return _izinList;
    return _izinList.where((item) {
      final status = (item['status'] ?? 'pending').toString().toLowerCase();
      return status == _selectedFilter;
    }).toList();
  }

  Future<void> _handleApproval(int id, String status, String namaKaryawan) async {
    final bool isApprove = status == 'disetujui';
    final TextEditingController catatanController = TextEditingController();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isApprove ? 'Setujui Pengajuan Izin' : 'Tolak Pengajuan Izin'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Apakah Anda yakin ingin ${isApprove ? 'menyetujui' : 'menolak'} pengajuan izin dari $namaKaryawan?',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: catatanController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Catatan Admin (Opsional)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isApprove ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isApprove ? 'Setujui' : 'Tolak'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final response = await AdminService.updateStatusIzin(
        id: id,
        status: status,
        catatanAdmin: catatanController.text.trim(),
      );

      if (!mounted) return;

      if (response['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Pengajuan izin berhasil ${isApprove ? 'disetujui' : 'ditolak'}.',
            ),
            backgroundColor: isApprove ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
          ),
        );
        _loadIzinData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message'] ?? 'Gagal memproses pengajuan izin.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredList = _filteredIzinList;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Approval Izin & Cuti',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat Ulang',
            onPressed: _loadIzinData,
          ),
        ],
      ),
      drawer: const AdminDrawer(currentRoute: '/admin/izin'),
      body: Column(
        children: [
          _buildFilterChips(),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? _buildErrorView()
                    : RefreshIndicator(
                        onRefresh: _loadIzinData,
                        child: filteredList.isEmpty
                            ? _buildEmptyView()
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: filteredList.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  return _buildIzinCard(filteredList[index]);
                                },
                              ),
                      ),
          ),
        ],
      ),
      floatingActionButton: const AdminCenterFab(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: const AdminBottomNav(currentIndex: 2),
    );
  }

  Widget _buildFilterChips() {
    final filters = [
      {'key': 'pending', 'label': 'Pending'},
      {'key': 'disetujui', 'label': 'Disetujui'},
      {'key': 'ditolak', 'label': 'Ditolak'},
      {'key': 'semua', 'label': 'Semua'},
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: Colors.white,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: filters.map((f) {
            final isSelected = _selectedFilter == f['key'];
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(f['label']!),
                selected: isSelected,
                selectedColor: const Color(0xFF1E3A8A),
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : Colors.black87,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
                onSelected: (_) {
                  setState(() {
                    _selectedFilter = f['key']!;
                  });
                },
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildIzinCard(Map<String, dynamic> item) {
    final int id = item['id'] ?? 0;
    final String nama = item['user']?['name'] ?? item['nama'] ?? 'Karyawan';
    final String jenis = (item['jenis_izin'] ?? item['jenis'] ?? 'Izin').toString();
    final String tglMulai = item['tanggal_mulai'] ?? '-';
    final String tglSelesai = item['tanggal_selesai'] ?? '-';
    final String keterangan = item['keterangan'] ?? item['alasan'] ?? '-';
    final String status = (item['status'] ?? 'pending').toString().toLowerCase();

    Color statusColor;
    if (status == 'disetujui') {
      statusColor = const Color(0xFF16A34A);
    } else if (status == 'ditolak') {
      statusColor = const Color(0xFFDC2626);
    } else {
      statusColor = const Color(0xFFD97706);
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  nama,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.category_outlined, size: 16, color: Color(0xFF2563EB)),
              const SizedBox(width: 6),
              Text(
                'Jenis: ${jenis.toUpperCase()}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2563EB),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.date_range_rounded, size: 16, color: Colors.grey[600]),
              const SizedBox(width: 6),
              Text(
                '$tglMulai  s/d  $tglSelesai',
                style: TextStyle(fontSize: 13, color: Colors.grey[700]),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              keterangan,
              style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
            ),
          ),
          if (status == 'pending') ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _handleApproval(id, 'ditolak', nama),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Tolak'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFDC2626)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _handleApproval(id, 'disetujui', nama),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Setujui'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyView() {
    return ListView(
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.5,
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inbox_rounded, size: 52, color: Colors.grey),
                SizedBox(height: 12),
                Text(
                  'Tidak ada pengajuan izin pada kategori ini.',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, size: 56, color: Colors.red),
            const SizedBox(height: 12),
            Text(_errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadIzinData,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A8A),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}