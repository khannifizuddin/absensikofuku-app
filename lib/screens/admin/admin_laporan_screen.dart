import 'package:flutter/material.dart';

import '../../main.dart';
import '../../services/admin_service.dart';
import '../../widgets/admin_bottom_nav.dart';

class AdminLaporanScreen extends StatefulWidget {
  final int bottomNavIndex;

  const AdminLaporanScreen({super.key, this.bottomNavIndex = 0});

  @override
  State<AdminLaporanScreen> createState() => _AdminLaporanScreenState();
}

class _AdminLaporanScreenState extends State<AdminLaporanScreen> {
  bool _isLoading = true;
  String? _errorMessage;

  String _reportType = 'Laporan Harian';
  DateTime _selectedDate = DateTime.now();
  String _selectedDept = 'Semua departemen';
  List<String> _departments = ['Semua departemen'];

  List<Map<String, dynamic>> _rows = [];
  int _notifCount = 0;

  @override
  void initState() {
    super.initState();
    _loadLaporan();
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

  String _ymd(DateTime d) {
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  String _formatSlash(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/'
        '${d.year}';
  }

  String _formatIndoDate(DateTime d) {
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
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
    return '${days[(d.weekday - 1).clamp(0, 6)]}, ${d.day} ${months[d.month - 1]} ${d.year}';
  }

  String _deptFromItem(Map<String, dynamic> item) {
    final raw =
        item['pengguna']?['profil']?['departemen'] ??
        item['profil']?['departemen'] ??
        item['departemen'] ??
        item['user']?['departemen'] ??
        item['divisi'];
    if (raw is Map) {
      return (raw['nama'] ?? raw['nama_departemen'] ?? raw['name'] ?? 'Umum')
          .toString()
          .trim();
    }
    final s = (raw ?? '').toString().trim();
    return s.isNotEmpty ? s : 'Umum';
  }

  String _nikFromItem(Map<String, dynamic> item) {
    return (item['nik'] ??
            item['pengguna']?['profil']?['nik'] ??
            item['profil']?['nik'] ??
            '-')
        .toString();
  }

  String _namaFromItem(Map<String, dynamic> item) {
    return (item['pengguna']?['profil']?['nama_lengkap'] ??
            item['profil']?['nama_lengkap'] ??
            item['user']?['name'] ??
            item['nama_lengkap'] ??
            item['nama'] ??
            'Karyawan')
        .toString();
  }

  String _jamHhMm(dynamic raw) {
    final s = (raw ?? '').toString().trim();
    final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(s);
    if (m != null) {
      return '${m.group(1)!.padLeft(2, '0')}:${m.group(2)}';
    }
    return '-';
  }

  String _statusCategory(Map<String, dynamic> item) {
    final raw = (item['status_kehadiran'] ?? item['status'] ?? '')
        .toString()
        .toLowerCase()
        .trim();
    if (raw.contains('telat') || raw.contains('terlambat')) return 'Terlambat';
    if (raw.contains('izin') || raw.contains('sakit') || raw.contains('cuti')) {
      return 'Izin';
    }
    if (raw.contains('hadir')) return 'Hadir';
    return 'Belum';
  }

  Future<void> _loadLaporan() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final tgl = _ymd(_selectedDate);
      final absRes = await AdminService.getAbsensi(tanggal: tgl);
      final absList = _extractList(absRes)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      List<Map<String, dynamic>> karyawan = [];
      try {
        final kRes = await AdminService.getAllKaryawan();
        karyawan = _extractList(kRes)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {}

      int pendingIzin = 0;
      try {
        final izRes = await AdminService.getAllIzin();
        pendingIzin = _extractList(izRes).whereType<Map>().where((e) {
          final st = (e['status'] ?? 'pending').toString().toLowerCase().trim();
          return st == 'pending' || st == 'menunggu';
        }).length;
      } catch (_) {}

      final Set<String> deptSet = {};
      final List<Map<String, dynamic>> combined = [];

      for (final a in absList) {
        final dept = _deptFromItem(a);
        if (dept.isNotEmpty && dept.toLowerCase() != 'umum') {
          deptSet.add(dept);
        }
        combined.add({
          'nik': _nikFromItem(a),
          'nama': _namaFromItem(a),
          'dept': dept,
          'masuk': _jamHhMm(a['jam_masuk'] ?? a['check_in']),
          'pulang': _jamHhMm(a['jam_pulang'] ?? a['check_out']),
          'status': _statusCategory(a),
        });
      }

      for (final k in karyawan) {
        final dept = _deptFromItem(k);
        if (dept.isNotEmpty && dept.toLowerCase() != 'umum') {
          deptSet.add(dept);
        }
        final nama = _namaFromItem(k);
        final already = combined.any(
          (r) => (r['nama'] as String).toLowerCase() == nama.toLowerCase(),
        );
        if (!already) {
          combined.add({
            'nik': _nikFromItem(k),
            'nama': nama,
            'dept': dept,
            'masuk': '-',
            'pulang': '-',
            'status': 'Belum',
          });
        }
      }

      if (!mounted) return;
      final sortedDepts = deptSet.toList()..sort();
      setState(() {
        _rows = combined;
        _departments = ['Semua departemen', ...sortedDepts];
        if (!_departments.contains(_selectedDept)) {
          _selectedDept = 'Semua departemen';
        }
        _notifCount = pendingIzin;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat laporan: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      _loadLaporan();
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

    final visibleRows = _rows.where((r) {
      if (_selectedDept == 'Semua departemen') return true;
      return (r['dept'] as String).toLowerCase() ==
          _selectedDept.toLowerCase();
    }).toList();

    final hadirCount = visibleRows.where((r) => r['status'] == 'Hadir').length;
    final telatCount =
        visibleRows.where((r) => r['status'] == 'Terlambat').length;
    final izinCount = visibleRows.where((r) => r['status'] == 'Izin').length;
    final belumCount = visibleRows.where((r) => r['status'] == 'Belum').length;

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
                    'Laporan',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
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
                    onRefresh: _loadLaporan,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderColor),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _reportType,
                              dropdownColor: cardBg,
                              style: TextStyle(
                                color: textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'Laporan Harian',
                                  child: Text('Laporan Harian'),
                                ),
                                DropdownMenuItem(
                                  value: 'Laporan Bulanan',
                                  child: Text('Laporan Bulanan'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _reportType = v);
                                  _loadLaporan();
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: _pickDate,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        _formatSlash(_selectedDate),
                                        style: TextStyle(
                                          color: textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Icon(
                                        Icons.calendar_today_rounded,
                                        size: 18,
                                        color: textSecondary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: borderColor),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    isExpanded: true,
                                    value: _selectedDept,
                                    dropdownColor: cardBg,
                                    style: TextStyle(
                                      color: textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    items: _departments
                                        .map(
                                          (d) => DropdownMenuItem(
                                            value: d,
                                            child: Text(
                                              d,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(() => _selectedDept = v);
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _reportType,
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_formatIndoDate(_selectedDate)} · $_selectedDept',
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _statCard(
                              cardBg: cardBg,
                              border: borderColor,
                              value: '$hadirCount',
                              label: 'Hadir',
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                            ),
                            const SizedBox(width: 8),
                            _statCard(
                              cardBg: cardBg,
                              border: borderColor,
                              value: '$telatCount',
                              label: 'Telat',
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                            ),
                            const SizedBox(width: 8),
                            _statCard(
                              cardBg: cardBg,
                              border: borderColor,
                              value: '$izinCount',
                              label: 'Izin dll.',
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                            ),
                            const SizedBox(width: 8),
                            _statCard(
                              cardBg: cardBg,
                              border: borderColor,
                              value: '$belumCount',
                              label: 'Belum',
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(
                              isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFEFF4FA),
                            ),
                            columns: const [
                              DataColumn(label: Text('NIK')),
                              DataColumn(label: Text('Nama')),
                              DataColumn(label: Text('Departemen')),
                              DataColumn(label: Text('Masuk')),
                              DataColumn(label: Text('Pulang')),
                              DataColumn(label: Text('Status')),
                            ],
                            rows: visibleRows
                                .map(
                                  (r) => DataRow(
                                    cells: [
                                      DataCell(Text(r['nik'] as String)),
                                      DataCell(Text(r['nama'] as String)),
                                      DataCell(Text(r['dept'] as String)),
                                      DataCell(Text(r['masuk'] as String)),
                                      DataCell(Text(r['pulang'] as String)),
                                      DataCell(Text(r['status'] as String)),
                                    ],
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: AdminBottomNav(
        currentIndex: widget.bottomNavIndex,
        notifCount: _notifCount,
      ),
    );
  }

  Widget _statCard({
    required Color cardBg,
    required Color border,
    required String value,
    required String label,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: textSecondary, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}