import 'package:flutter/material.dart';

import '../../main.dart';
import '../../services/admin_service.dart';
import '../../widgets/admin_bottom_nav.dart';

class AdminDepartemenScreen extends StatefulWidget {
  final int bottomNavIndex;

  const AdminDepartemenScreen({super.key, this.bottomNavIndex = 0});

  @override
  State<AdminDepartemenScreen> createState() => _AdminDepartemenScreenState();
}

class _AdminDepartemenScreenState extends State<AdminDepartemenScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _departments = [];
  int _totalKaryawan = 0;
  int _notifCount = 0;

  @override
  void initState() {
    super.initState();
    _loadDepartments();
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

  String _ymdToday() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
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

  Future<void> _loadDepartments() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      List<Map<String, dynamic>> masterDepts = [];
      try {
        final dRes = await AdminService.getMaster('departemen');
        masterDepts = _extractList(dRes)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {}

      final kRes = await AdminService.getAllKaryawan();
      final karyawan = _extractList(kRes)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      List<Map<String, dynamic>> todayAbs = [];
      try {
        final aRes = await AdminService.getAbsensi(tanggal: _ymdToday());
        todayAbs = _extractList(aRes)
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

      final Map<String, int> countByDept = {};
      for (final k in karyawan) {
        final d = _deptFromItem(k);
        countByDept[d] = (countByDept[d] ?? 0) + 1;
      }

      final Map<String, int> hadirByDept = {};
      for (final a in todayAbs) {
        final d = _deptFromItem(a);
        hadirByDept[d] = (hadirByDept[d] ?? 0) + 1;
      }

      final List<Map<String, dynamic>> rows = [];
      final seenNames = <String>{};

      for (final m in masterDepts) {
        final name = (m['nama'] ?? m['nama_departemen'] ?? m['name'] ?? '')
            .toString()
            .trim();
        if (name.isEmpty) continue;
        seenNames.add(name.toLowerCase());
        final empCount = countByDept[name] ?? int.tryParse((m['jumlah_karyawan'] ?? 0).toString()) ?? 0;
        final hadirCount = hadirByDept[name] ?? 0;
        final pct = empCount > 0
            ? ((hadirCount / empCount) * 100).round().clamp(0, 100)
            : 0;
        rows.add({
          'nama': name,
          'kepala': (m['kepala'] ?? m['kepala_departemen'] ?? '-').toString(),
          'jumlah': empCount,
          'persen': pct,
        });
      }

      for (final entry in countByDept.entries) {
        if (seenNames.contains(entry.key.toLowerCase())) continue;
        final empCount = entry.value;
        final hadirCount = hadirByDept[entry.key] ?? 0;
        final pct = empCount > 0
            ? ((hadirCount / empCount) * 100).round().clamp(0, 100)
            : 0;
        rows.add({
          'nama': entry.key,
          'kepala': '-',
          'jumlah': empCount,
          'persen': pct,
        });
      }

      if (!mounted) return;
      setState(() {
        _departments = rows;
        _totalKaryawan = karyawan.length;
        _notifCount = pendingIzin;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat departemen: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _openTambahDepartemen() async {
    final namaCtrl = TextEditingController();
    final kepalaCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Departemen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: namaCtrl,
              decoration: const InputDecoration(labelText: 'Nama Departemen'),
            ),
            TextField(
              controller: kepalaCtrl,
              decoration: const InputDecoration(labelText: 'Kepala Departemen'),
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
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (ok != true || namaCtrl.text.trim().isEmpty) return;

    try {
      final res = await AdminService.createMaster('departemen', {
        'nama': namaCtrl.text.trim(),
        'nama_departemen': namaCtrl.text.trim(),
        'kepala': kepalaCtrl.text.trim(),
      });
      if (!mounted) return;
      if (res['success'] == true) {
        _loadDepartments();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ?? 'Gagal menambah departemen',
            ),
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

  String _codeFromName(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty && e != '&')
        .toList();
    if (words.isEmpty) return 'DPT';
    if (words.length == 1) {
      return words[0].substring(0, words[0].length >= 3 ? 3 : words[0].length).toUpperCase();
    }
    return words.take(3).map((w) => w[0].toUpperCase()).join();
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
                    'Departemen',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _openTambahDepartemen,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text(
                    'Tambah',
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
                    onRefresh: _loadDepartments,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      children: [
                        Text(
                          '${_departments.length} departemen · $_totalKaryawan karyawan. Persentase = sudah masuk hari ini.',
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ..._departments.map((d) {
                          final nama = d['nama'] as String;
                          final kepala = d['kepala'] as String;
                          final jumlah = d['jumlah'] as int;
                          final persen = d['persen'] as int;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8F0FE),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Center(
                                        child: Text(
                                          _codeFromName(nama),
                                          style: TextStyle(
                                            color: bluePrimary,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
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
                                              fontSize: 16,
                                            ),
                                          ),
                                          Text(
                                            'Kepala: $kepala · $jumlah orang',
                                            style: TextStyle(
                                              color: textSecondary,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '$persen%',
                                      style: TextStyle(
                                        color: textPrimary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 17,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: (persen / 100).clamp(0.0, 1.0),
                                    minHeight: 7,
                                    backgroundColor: isDark
                                        ? const Color(0xFF334155)
                                        : const Color(0xFFE2E8F0),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      bluePrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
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
}