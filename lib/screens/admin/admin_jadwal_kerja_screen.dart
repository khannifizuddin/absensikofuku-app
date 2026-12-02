import 'package:flutter/material.dart';

import '../../main.dart';
import '../../services/admin_service.dart';
import '../../widgets/admin_bottom_nav.dart';

class AdminJadwalKerjaScreen extends StatefulWidget {
  final int bottomNavIndex;

  const AdminJadwalKerjaScreen({super.key, this.bottomNavIndex = 0});

  @override
  State<AdminJadwalKerjaScreen> createState() => _AdminJadwalKerjaScreenState();
}

class _AdminJadwalKerjaScreenState extends State<AdminJadwalKerjaScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  int _tabIndex = 0; // 0: Shift, 1: Roster, 2: Hari Libur

  List<Map<String, dynamic>> _shifts = [];
  List<Map<String, dynamic>> _karyawan = [];
  List<Map<String, dynamic>> _rosters = [];
  List<Map<String, dynamic>> _holidays = [];
  int _toleransiMenit = 10;
  int _notifCount = 0;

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

  String _ymd(DateTime d) {
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      List<Map<String, dynamic>> shifts = [];
      try {
        final sRes = await AdminService.getMaster('shift');
        shifts = _extractList(sRes)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {}

      List<Map<String, dynamic>> karyawan = [];
      try {
        final kRes = await AdminService.getAllKaryawan();
        karyawan = _extractList(kRes)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {}

      List<Map<String, dynamic>> rosters = [];
      try {
        final jRes = await AdminService.getMaster('jadwal?tanggal=${_ymd(DateTime.now())}');
        rosters = _extractList(jRes)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {}

      List<Map<String, dynamic>> holidays = [];
      for (final path in ['libur', 'hari-libur']) {
        try {
          final hRes = await AdminService.getMaster(path);
          final parsed = _extractList(hRes)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          if (parsed.isNotEmpty) {
            holidays = parsed;
            break;
          }
        } catch (_) {}
      }

      int pendingIzin = 0;
      try {
        final izRes = await AdminService.getAllIzin();
        pendingIzin = _extractList(izRes).whereType<Map>().where((e) {
          final st = (e['status'] ?? 'pending').toString().toLowerCase().trim();
          return st == 'pending' || st == 'menunggu';
        }).length;
      } catch (_) {}

      int tol = 10;
      for (final s in shifts) {
        final rawTol = s['toleransi_menit'] ?? s['toleransi'];
        if (rawTol != null) {
          final parsedTol = int.tryParse(rawTol.toString());
          if (parsedTol != null) {
            tol = parsedTol;
            break;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _shifts = shifts;
        _karyawan = karyawan;
        _rosters = rosters;
        _holidays = holidays;
        _toleransiMenit = tol;
        _notifCount = pendingIzin;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat jadwal kerja: $e';
        _isLoading = false;
      });
    }
  }

  int _countKaryawanForShift(Map<String, dynamic> shift) {
    final shiftId = shift['id']?.toString();
    final shiftNama = (shift['nama_shift'] ?? shift['nama'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    return _karyawan.where((k) {
      final kShiftObj = k['shift'];
      final kShiftId = (k['shift_id'] ??
              (kShiftObj is Map ? kShiftObj['id'] : null) ??
              '')
          .toString()
          .trim();
      final kShiftName = (k['nama_shift'] ??
              (kShiftObj is Map
                  ? (kShiftObj['nama_shift'] ?? kShiftObj['nama'])
                  : kShiftObj) ??
              '')
          .toString()
          .trim()
          .toLowerCase();

      if (shiftId != null && shiftId.isNotEmpty && kShiftId == shiftId) {
        return true;
      }
      if (shiftNama.isNotEmpty && kShiftName == shiftNama) {
        return true;
      }
      return false;
    }).length;
  }

  Future<void> _openShiftDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final namaCtrl = TextEditingController(
      text: (existing?['nama_shift'] ?? existing?['nama'] ?? '').toString(),
    );
    final masukCtrl = TextEditingController(
      text: (existing?['jam_masuk'] ?? '08:00').toString(),
    );
    final pulangCtrl = TextEditingController(
      text: (existing?['jam_pulang'] ?? '17:00').toString(),
    );
    final tolCtrl = TextEditingController(
      text: (existing?['toleransi_menit'] ?? existing?['toleransi'] ?? _toleransiMenit)
          .toString(),
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Ubah Shift' : 'Tambah Shift'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: namaCtrl,
              decoration: const InputDecoration(labelText: 'Nama Shift'),
            ),
            TextField(
              controller: masukCtrl,
              decoration: const InputDecoration(labelText: 'Jam Masuk (HH:mm)'),
            ),
            TextField(
              controller: pulangCtrl,
              decoration: const InputDecoration(labelText: 'Jam Pulang (HH:mm)'),
            ),
            TextField(
              controller: tolCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Toleransi (menit)'),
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

    if (saved != true) return;

    final payload = <String, dynamic>{
      'nama_shift': namaCtrl.text.trim(),
      'jam_masuk': masukCtrl.text.trim(),
      'jam_pulang': pulangCtrl.text.trim(),
      'toleransi_menit': int.tryParse(tolCtrl.text.trim()) ?? _toleransiMenit,
    };

    try {
      final res = isEdit
          ? await AdminService.updateMaster('shift/${existing['id']}', payload)
          : await AdminService.createMaster('shift', payload);
      if (!mounted) return;
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEdit ? 'Shift berhasil diperbarui.' : 'Shift berhasil ditambah.',
            ),
          ),
        );
        _loadData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message']?.toString() ?? 'Gagal menyimpan shift'),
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
                    'Jadwal Kerja',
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
          Container(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE8EEF7),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: ['Shift', 'Roster', 'Hari Libur'].asMap().entries.map((
                entry,
              ) {
                final idx = entry.key;
                final label = entry.value;
                final selected = _tabIndex == idx;
                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _tabIndex = idx),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: selected ? cardBg : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            color: selected ? bluePrimary : textSecondary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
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
                    child: _tabIndex == 0
                        ? _buildShiftTab(
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                            bluePrimary: bluePrimary,
                          )
                        : _tabIndex == 1
                        ? _buildRosterTab(
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          )
                        : _buildHolidayTab(
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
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

  Widget _buildShiftTab({
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color bluePrimary,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              for (int i = 0; i < _shifts.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFFE8F0FE),
                        child: Text(
                          ((_shifts[i]['nama_shift'] ?? _shifts[i]['nama'] ?? 'S')
                                  .toString()
                                  .trim()
                                  .isNotEmpty)
                              ? (_shifts[i]['nama_shift'] ?? _shifts[i]['nama'])
                                    .toString()
                                    .trim()[0]
                                    .toUpperCase()
                              : 'S',
                          style: TextStyle(
                            color: bluePrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (_shifts[i]['nama_shift'] ??
                                      _shifts[i]['nama'] ??
                                      'Shift')
                                  .toString(),
                              style: TextStyle(
                                color: textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 15.5,
                              ),
                            ),
                            Text(
                              '${_shifts[i]['jam_masuk'] ?? '--:--'} – ${_shifts[i]['jam_pulang'] ?? '--:--'} · ${_countKaryawanForShift(_shifts[i])} karyawan',
                              style: TextStyle(
                                color: textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => _openShiftDialog(existing: _shifts[i]),
                        style: TextButton.styleFrom(
                          backgroundColor: const Color(0xFFE8F0FE),
                          foregroundColor: bluePrimary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Ubah',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < _shifts.length - 1)
                  Divider(height: 1, color: borderColor),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 48,
          child: ElevatedButton.icon(
            onPressed: () => _openShiftDialog(),
            icon: const Icon(Icons.add_rounded),
            label: const Text(
              'Tambah Shift',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: bluePrimary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Toleransi terlambat saat ini $_toleransiMenit menit. Bisa diubah di Pengaturan.',
          style: TextStyle(color: textSecondary, fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildRosterTab({
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    if (_rosters.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Text(
              'Belum ada data roster harian di server.',
              style: TextStyle(color: textSecondary),
            ),
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      itemCount: _rosters.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final r = _rosters[idx];
        final nama =
            (r['pengguna']?['profil']?['nama_lengkap'] ??
                    r['nama_lengkap'] ??
                    r['nama'] ??
                    'Karyawan')
                .toString();
        final shift =
            (r['shift']?['nama_shift'] ?? r['nama_shift'] ?? '-')
                .toString();
        final tgl = (r['tanggal'] ?? '-').toString();
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nama,
                    style: TextStyle(
                      color: textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Tanggal: $tgl',
                    style: TextStyle(color: textSecondary, fontSize: 12.5),
                  ),
                ],
              ),
              Text(
                shift,
                style: TextStyle(
                  color: textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHolidayTab({
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    if (_holidays.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Text(
              'Belum ada data hari libur di server.',
              style: TextStyle(color: textSecondary),
            ),
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      itemCount: _holidays.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final h = _holidays[idx];
        final nama = (h['nama'] ?? h['keterangan'] ?? 'Hari Libur').toString();
        final tgl = (h['tanggal'] ?? '-').toString();
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                nama,
                style: TextStyle(
                  color: textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(tgl, style: TextStyle(color: textSecondary, fontSize: 13)),
            ],
          ),
        );
      },
    );
  }
}