import 'package:flutter/material.dart';

import '../../main.dart';
import '../../services/admin_service.dart';
import '../../widgets/admin_bottom_nav.dart';

class AdminIzinScreen extends StatefulWidget {
  final int bottomNavIndex;

  const AdminIzinScreen({super.key, this.bottomNavIndex = 0});

  @override
  State<AdminIzinScreen> createState() => _AdminIzinScreenState();
}

class _AdminIzinScreenState extends State<AdminIzinScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _izinList = [];
  List<Map<String, dynamic>> _karyawanList = [];
  String _selectedTab = 'menunggu'; // menunggu, disetujui, ditolak

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  List<dynamic> _extractList(dynamic raw) {
    if (raw is List) return raw;
    if (raw is Map) {
      final inner = raw['data'];
      if (inner is List) return inner;
      if (inner is Map && inner['data'] is List) {
        return inner['data'] as List;
      }
    }
    return const [];
  }

  // Primary key di App\Models\Izin adalah 'izin_id'
  int _extractIzinId(Map<String, dynamic> item) {
    final rawId =
        item['izin_id'] ??
        item['id'] ??
        item['izin']?['izin_id'] ??
        item['izin']?['id'];
    if (rawId == null) return 0;
    return int.tryParse(rawId.toString().trim()) ?? 0;
  }

  String _formatDateField(dynamic raw) {
    final s = (raw ?? '').toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null' || s == '-') return '-';
    final match = RegExp(r'^(\d{4}-\d{2}-\d{2})').firstMatch(s);
    if (match != null) {
      final parts = match.group(1)!.split('-');
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'Mei',
        'Jun',
        'Jul',
        'Agu',
        'Sep',
        'Okt',
        'Nov',
        'Des',
      ];
      final y = parts[0];
      final m = (int.tryParse(parts[1]) ?? 1).clamp(1, 12);
      final d = int.tryParse(parts[2]) ?? 1;
      return '$d ${months[m - 1]} $y';
    }
    return s;
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final izinRes = await AdminService.getAllIzin();
      List<Map<String, dynamic>> karyawan = [];
      try {
        final kRes = await AdminService.getAllKaryawan();
        karyawan = _extractList(kRes)
            .whereType()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {}

      if (!mounted) return;
      if (izinRes['success'] == true || izinRes['data'] != null) {
        final parsed = _extractList(izinRes)
            .whereType()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        setState(() {
          _izinList = parsed;
          _karyawanList = karyawan;
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage =
              izinRes['message']?.toString() ?? 'Gagal memuat pengajuan izin';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error: $e';
        _isLoading = false;
      });
    }
  }

  String _normStatus(Map<String, dynamic> item) {
    final s = (item['status'] ?? 'menunggu').toString().toLowerCase().trim();
    if (s == 'pending' || s == 'menunggu') return 'menunggu';
    if (s == 'disetujui' || s == 'approved' || s == 'setuju') return 'disetujui';
    if (s == 'ditolak' || s == 'rejected' || s == 'tolak') return 'ditolak';
    return 'menunggu';
  }

  int get _menungguCount =>
      _izinList.where((e) => _normStatus(e) == 'menunggu').length;
  int get _disetujuiCount =>
      _izinList.where((e) => _normStatus(e) == 'disetujui').length;
  int get _ditolakCount =>
      _izinList.where((e) => _normStatus(e) == 'ditolak').length;

  List<Map<String, dynamic>> get _filteredList =>
      _izinList.where((e) => _normStatus(e) == _selectedTab).toList();

  String _namaKaryawan(Map<String, dynamic> item) {
    return (item['pengguna']?['profil']?['nama_lengkap'] ??
            item['pengguna']?['nama_pengguna'] ??
            item['profil']?['nama_lengkap'] ??
            item['nama_lengkap'] ??
            item['nama'] ??
            'Karyawan')
        .toString();
  }

  String _deptKaryawan(Map<String, dynamic> item) {
    final raw =
        item['pengguna']?['profil']?['departemen'] ??
        item['profil']?['departemen'] ??
        item['departemen'] ??
        '';
    if (raw is Map) {
      return (raw['nama'] ?? raw['nama_departemen'] ?? '').toString();
    }
    return raw.toString();
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'KR';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  Future<void> _handleApproval(int izinId, String status, String nama) async {
    if (izinId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'izin_id tidak valid (0). Pastikan respons GET /api/admin/izin mengembalikan izin_id.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final isApprove = status == 'disetujui';
    final catatanCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isApprove ? 'Setujui Pengajuan' : 'Tolak Pengajuan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${isApprove ? 'Setujui' : 'Tolak'} pengajuan dari $nama?',
            ),
            const SizedBox(height: 10),
            TextField(
              controller: catatanCtrl,
              decoration: const InputDecoration(
                labelText: 'Catatan Admin (Opsional)',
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
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isApprove ? 'Setujui' : 'Tolak'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final res = await AdminService.updateStatusIzin(
      id: izinId,
      status: status,
      catatanAdmin: catatanCtrl.text.trim(),
    );
    if (!mounted) return;
    if (res['success'] == true || res['data'] != null) {
      _loadData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message']?.toString() ?? 'Gagal memproses izin'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _openAjukanDialog() async {
    // Sesuai enum migrasi tabel izin: cuti, sakit, dinas_luar
    String jenis = 'cuti';
    final tglMulaiCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().split('T').first,
    );
    final tglSelesaiCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().split('T').first,
    );
    final alasanCtrl = TextEditingController();
    dynamic selectedPenggunaId = _karyawanList.isNotEmpty
        ? (_karyawanList.first['user_id'] ??
              _karyawanList.first['pengguna_id'] ??
              _karyawanList.first['id'])
        : null;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ajukan Cuti / Sakit / Dinas Luar'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_karyawanList.isNotEmpty)
                DropdownButtonFormField<dynamic>(
                  initialValue: selectedPenggunaId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Karyawan'),
                  items: _karyawanList.map((k) {
                    final uid = k['user_id'] ?? k['pengguna_id'] ?? k['id'];
                    return DropdownMenuItem<dynamic>(
                      value: uid,
                      child: Text(
                        _namaKaryawan(k),
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (v) => selectedPenggunaId = v,
                ),
              DropdownButtonFormField<String>(
                initialValue: jenis,
                decoration: const InputDecoration(labelText: 'Jenis Izin'),
                items: const [
                  DropdownMenuItem(value: 'cuti', child: Text('Cuti')),
                  DropdownMenuItem(value: 'sakit', child: Text('Sakit')),
                  DropdownMenuItem(
                    value: 'dinas_luar',
                    child: Text('Dinas Luar'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) jenis = v;
                },
              ),
              TextField(
                controller: tglMulaiCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tanggal Mulai (YYYY-MM-DD)',
                ),
              ),
              TextField(
                controller: tglSelesaiCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tanggal Selesai (YYYY-MM-DD)',
                ),
              ),
              TextField(
                controller: alasanCtrl,
                decoration: const InputDecoration(labelText: 'Alasan'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final payload = {
      ?'pengguna_id': selectedPenggunaId,
      'jenis_izin': jenis,
      'tgl_mulai': tglMulaiCtrl.text.trim(),
      'tgl_selesai': tglSelesaiCtrl.text.trim(),
      'alasan': alasanCtrl.text.trim(),
      'status': 'menunggu',
    };

    try {
      final res = await AdminService.createMaster('izin', payload);
      if (!mounted) return;
      if (res['success'] == true || res['data'] != null) {
        _loadData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message']?.toString() ?? 'Gagal mengajukan izin'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final pageBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF3F6FB);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final bluePrimary = isDark
        ? const Color(0xFF2563EB)
        : const Color(0xFF0B57D0);

    final tabs = [
      {'key': 'menunggu', 'label': 'Menunggu ($_menungguCount)'},
      {'key': 'disetujui', 'label': 'Disetujui ($_disetujuiCount)'},
      {'key': 'ditolak', 'label': 'Ditolak ($_ditolakCount)'},
    ];

    return Scaffold(
      backgroundColor: pageBg,
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.of(context).padding.top + 12,
              16,
              20,
            ),
            decoration: BoxDecoration(
              color: bluePrimary,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
            ),
            child: Row(
              children: [
                InkWell(
                  onTap: () => Navigator.of(context).maybePop(),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.chevron_left_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Pengajuan Izin',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _openAjukanDialog,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text(
                    'Ajukan',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE8EEF7),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: tabs.map((t) {
                final active = _selectedTab == t['key'];
                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _selectedTab = t['key']!),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: active ? cardBg : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          t['label']!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: active ? bluePrimary : textSecondary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                ? Center(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: textSecondary),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: _filteredList.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 120),
                              Center(
                                child: Text(
                                  'Tidak ada pengajuan pada tab ini.',
                                  style: TextStyle(color: textSecondary),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                            itemCount: _filteredList.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (_, idx) {
                              final item = _filteredList[idx];
                              final izinId = _extractIzinId(item);
                              final nama = _namaKaryawan(item);
                              final dept = _deptKaryawan(item);
                              final jenisRaw =
                                  (item['jenis_izin'] ?? 'Izin').toString();
                              final jenisLabel = jenisRaw == 'dinas_luar'
                                  ? 'Dinas Luar'
                                  : jenisRaw.isNotEmpty
                                      ? jenisRaw[0].toUpperCase() +
                                            jenisRaw.substring(1).toLowerCase()
                                      : 'Izin';
                              final tgl1 = _formatDateField(item['tgl_mulai']);
                              final tgl2 = _formatDateField(
                                item['tgl_selesai'] ?? item['tgl_mulai'],
                              );
                              final alasan = (item['alasan'] ?? '-').toString();

                              return Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 22,
                                          backgroundColor: const Color(
                                            0xFFE8F0FE,
                                          ),
                                          child: Text(
                                            _initials(nama),
                                            style: TextStyle(
                                              color: bluePrimary,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                nama,
                                                style: TextStyle(
                                                  color: textPrimary,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 15.5,
                                                ),
                                              ),
                                              if (dept.isNotEmpty)
                                                Text(
                                                  dept,
                                                  style: TextStyle(
                                                    color: textSecondary,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFE8F0FE),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Text(
                                            jenisLabel,
                                            style: TextStyle(
                                              color: bluePrimary,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      tgl1 == tgl2 ? tgl1 : '$tgl1 – $tgl2',
                                      style: TextStyle(
                                        color: textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      alasan,
                                      style: TextStyle(
                                        color: textSecondary,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    if (_selectedTab == 'menunggu') ...[
                                      const SizedBox(height: 14),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: SizedBox(
                                              height: 44,
                                              child: ElevatedButton(
                                                onPressed: izinId <= 0
                                                    ? null
                                                    : () => _handleApproval(
                                                          izinId,
                                                          'ditolak',
                                                          nama,
                                                        ),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: const Color(
                                                    0xFFFCE8E8,
                                                  ),
                                                  foregroundColor: const Color(
                                                    0xFFD93025,
                                                  ),
                                                  elevation: 0,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                  ),
                                                ),
                                                child: const Text(
                                                  'Tolak',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: SizedBox(
                                              height: 44,
                                              child: ElevatedButton(
                                                onPressed: izinId <= 0
                                                    ? null
                                                    : () => _handleApproval(
                                                          izinId,
                                                          'disetujui',
                                                          nama,
                                                        ),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: const Color(
                                                    0xFF15803D,
                                                  ),
                                                  foregroundColor: Colors.white,
                                                  elevation: 0,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                  ),
                                                ),
                                                child: const Text(
                                                  'Setujui',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                  ),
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
                            },
                          ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: AdminBottomNav(
        currentIndex: widget.bottomNavIndex,
        notifCount: _menungguCount,
      ),
    );
  }
}