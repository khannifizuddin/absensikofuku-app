import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../main.dart';
import '../../services/admin_service.dart';
import '../../widgets/admin_bottom_nav.dart';

class AdminRekapAbsensiScreen extends StatefulWidget {
  final int bottomNavIndex;

  const AdminRekapAbsensiScreen({super.key, this.bottomNavIndex = 0});

  @override
  State<AdminRekapAbsensiScreen> createState() => _AdminRekapAbsensiScreenState();
}

class _AdminRekapAbsensiScreenState extends State<AdminRekapAbsensiScreen> {
  bool _isLoading = true;
  String? _errorMessage;

  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  String _selectedDept = 'Semua departemen';
  String _searchQuery = '';
  String _sortBy = 'nama_asc'; // nama_asc, nama_desc, persen_desc, persen_asc
  int? _selectedDay;

  List<String> _departments = ['Semua departemen'];
  List<Map<String, dynamic>> _karyawanList = [];
  List<Map<String, dynamic>> _absensiBulanIni = [];
  List<Map<String, dynamic>> _izinBulanIni = [];
  int _notifCount = 0;

  @override
  void initState() {
    super.initState();
    _loadRekapData();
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

  String? _extractYmd(dynamic raw) {
    final s = (raw ?? '').toString().trim();
    if (s.isEmpty) return null;
    final parsed = DateTime.tryParse(s);
    if (parsed != null) {
      final local = parsed.toLocal();
      return _ymd(local);
    }
    final m = RegExp(r'^(\d{4}-\d{2}-\d{2})').firstMatch(s);
    return m?.group(1);
  }

  String _deptName(Map<String, dynamic> item) {
    final raw =
        item['pengguna']?['profil']?['departemen'] ??
        item['profil']?['departemen'] ??
        item['departemen'] ??
        item['user']?['departemen'] ??
        item['divisi'];
    if (raw is Map) {
      final v = (raw['nama'] ?? raw['nama_departemen'] ?? raw['name'] ?? '')
          .toString()
          .trim();
      return v.isNotEmpty ? v : 'Umum';
    }
    final s = (raw ?? '').toString().trim();
    return s.isNotEmpty ? s : 'Umum';
  }

  String _userKey(Map<String, dynamic> item) {
    final uid =
        item['pengguna_id'] ??
        item['user_id'] ??
        item['pengguna']?['user_id'] ??
        item['pengguna']?['id'] ??
        item['user']?['id'] ??
        item['id'];
    if (uid != null && uid.toString().trim().isNotEmpty) {
      return 'id:${uid.toString().trim().toLowerCase()}';
    }
    final nik = (item['nik'] ?? item['pengguna']?['profil']?['nik'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    if (nik.isNotEmpty) return 'nik:$nik';
    final nama =
        (item['pengguna']?['profil']?['nama_lengkap'] ??
                item['profil']?['nama_lengkap'] ??
                item['user']?['name'] ??
                item['nama_lengkap'] ??
                item['nama'] ??
                '')
            .toString()
            .trim()
            .toLowerCase();
    return 'nama:$nama';
  }

  String _namaKaryawan(Map<String, dynamic> item) {
    final v =
        (item['pengguna']?['profil']?['nama_lengkap'] ??
                item['profil']?['nama_lengkap'] ??
                item['user']?['name'] ??
                item['nama_lengkap'] ??
                item['nama'] ??
                'Karyawan')
            .toString()
            .trim();
    return v.isEmpty ? 'Karyawan' : v;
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

  Future<void> _loadRekapData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _selectedDay = null;
    });

    try {
      final year = _selectedMonth.year;
      final month = _selectedMonth.month;
      final daysInMonth = DateTime(year, month + 1, 0).day;
      final now = DateTime.now();
      final maxDay = (year == now.year && month == now.month)
          ? now.day
          : daysInMonth;

      final karyawanRes = await AdminService.getAllKaryawan();
      final rawKaryawan = _extractList(karyawanRes)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      final deptSet = <String>{};
      for (final k in rawKaryawan) {
        final d = _deptName(k);
        if (d.isNotEmpty && d.toLowerCase() != 'umum') {
          deptSet.add(d);
        }
      }

      final List<Map<String, dynamic>> collectedAbsensi = [];
      for (int day = 1; day <= maxDay; day++) {
        final tgl = _ymd(DateTime(year, month, day));
        try {
          final res = await AdminService.getAbsensi(tanggal: tgl);
          final list = _extractList(res)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          for (final row in list) {
            row['_tanggal_ymd'] = _extractYmd(row['tanggal']) ?? tgl;
            collectedAbsensi.add(row);
          }
        } catch (_) {}
      }

      List<Map<String, dynamic>> izinApproved = [];
      int pendingCount = 0;
      try {
        final izinRes = await AdminService.getAllIzin();
        final izinList = _extractList(izinRes)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        for (final iz in izinList) {
          final st = (iz['status'] ?? 'pending').toString().toLowerCase().trim();
          if (st == 'pending' || st == 'menunggu') {
            pendingCount++;
          } else if (st == 'disetujui' || st == 'approved' || st == 'setuju') {
            izinApproved.add(iz);
          }
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _karyawanList = rawKaryawan;
        _absensiBulanIni = collectedAbsensi;
        _izinBulanIni = izinApproved;
        _notifCount = pendingCount;
        final sortedDepts = deptSet.toList()..sort();
        _departments = ['Semua departemen', ...sortedDepts];
        if (!_departments.contains(_selectedDept)) {
          _selectedDept = 'Semua departemen';
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat rekap absensi: $e';
        _isLoading = false;
      });
    }
  }

  bool _isTerlambat(Map<String, dynamic> item) {
    final st = (item['status_kehadiran'] ?? item['status'] ?? '')
        .toString()
        .toLowerCase()
        .trim();
    return st.contains('telat') || st.contains('terlambat') || st.contains('late');
  }

  bool _isIzinCutiSakit(Map<String, dynamic> item) {
    final st = (item['status_kehadiran'] ?? item['status'] ?? '')
        .toString()
        .toLowerCase()
        .trim();
    return st.contains('izin') || st.contains('sakit') || st.contains('cuti');
  }

  bool _isHadir(Map<String, dynamic> item) {
    if (_isTerlambat(item) || _isIzinCutiSakit(item)) return false;
    final st = (item['status_kehadiran'] ?? item['status'] ?? '')
        .toString()
        .toLowerCase()
        .trim();
    final jam = (item['jam_masuk'] ?? item['check_in'] ?? '').toString().trim();
    final hasJam = jam.isNotEmpty && jam.toLowerCase() != 'null';
    final isAbsent =
        st.contains('tanpa') ||
        st.contains('belum') ||
        st.contains('alpha') ||
        st.contains('mangkir') ||
        st.contains('tidak');
    return !isAbsent && (st.contains('hadir') || hasJam);
  }

  bool _hasIzinOnDate(String key, String ymd) {
    for (final iz in _izinBulanIni) {
      if (_userKey(iz) != key) continue;
      final start = _extractYmd(iz['tanggal_mulai']);
      final end = _extractYmd(iz['tanggal_selesai']) ?? start;
      if (start != null && end != null) {
        if (ymd.compareTo(start) >= 0 && ymd.compareTo(end) <= 0) {
          return true;
        }
      }
    }
    return false;
  }

  List<Map<String, dynamic>> _buildEmployeeRekap() {
    final filteredKaryawan = _karyawanList.where((k) {
      if (_selectedDept != 'Semua departemen' &&
          _deptName(k).toLowerCase() != _selectedDept.toLowerCase()) {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final nama = _namaKaryawan(k).toLowerCase();
        final nik = (k['nik'] ?? k['profil']?['nik'] ?? '')
            .toString()
            .toLowerCase();
        final dept = _deptName(k).toLowerCase();
        if (!nama.contains(q) && !nik.contains(q) && !dept.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    final year = _selectedMonth.year;
    final month = _selectedMonth.month;
    final now = DateTime.now();
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final maxDay = (year == now.year && month == now.month)
        ? now.day
        : daysInMonth;

    final List<Map<String, dynamic>> result = [];

    for (final k in filteredKaryawan) {
      final key = _userKey(k);
      int hadir = 0;
      int telat = 0;
      int izin = 0;
      int alpa = 0;

      for (int d = 1; d <= maxDay; d++) {
        final tgl = _ymd(DateTime(year, month, d));
        final absItem = _absensiBulanIni.cast<Map<String, dynamic>?>().firstWhere(
          (a) => a != null && _userKey(a) == key && a['_tanggal_ymd'] == tgl,
          orElse: () => null,
        );

        if (absItem != null) {
          if (_isTerlambat(absItem)) {
            telat++;
          } else if (_isIzinCutiSakit(absItem)) {
            izin++;
          } else if (_isHadir(absItem)) {
            hadir++;
          } else {
            alpa++;
          }
        } else if (_hasIzinOnDate(key, tgl)) {
          izin++;
        } else {
          alpa++;
        }
      }

      final totalHari = (hadir + telat + izin + alpa).clamp(1, 9999);
      final persen = (((hadir + telat) / totalHari) * 100).round();

      result.add({
        'nama': _namaKaryawan(k),
        'dept': _deptName(k),
        'nik': (k['nik'] ?? k['profil']?['nik'] ?? '-').toString(),
        'hadir': hadir,
        'telat': telat,
        'izin': izin,
        'alpa': alpa,
        'persen': persen,
      });
    }

    result.sort((a, b) {
      switch (_sortBy) {
        case 'nama_desc':
          return (b['nama'] as String).compareTo(a['nama'] as String);
        case 'persen_desc':
          return (b['persen'] as int).compareTo(a['persen'] as int);
        case 'persen_asc':
          return (a['persen'] as int).compareTo(b['persen'] as int);
        case 'nama_asc':
        default:
          return (a['nama'] as String).compareTo(b['nama'] as String);
      }
    });

    return result;
  }

  Future<void> _exportCsv(List<Map<String, dynamic>> rows) async {
    final buffer = StringBuffer();
    buffer.writeln('NIK,Nama,Departemen,Hadir,Telat,Izin,Alpa,Persentase');
    for (final r in rows) {
      buffer.writeln(
        '"${r['nik']}","${r['nama']}","${r['dept']}",${r['hadir']},${r['telat']},${r['izin']},${r['alpa']},${r['persen']}%',
      );
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Data rekap CSV berhasil disalin ke clipboard.'),
      ),
    );
  }

  String _monthLabel(DateTime dt) {
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return '${months[dt.month - 1]} ${dt.year}';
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

    final rekapRows = _buildEmployeeRekap();
    int totalHadir = 0;
    int totalTelat = 0;
    int totalIzin = 0;
    int totalAlpa = 0;
    for (final r in rekapRows) {
      totalHadir += r['hadir'] as int;
      totalTelat += r['telat'] as int;
      totalIzin += r['izin'] as int;
      totalAlpa += r['alpa'] as int;
    }
    final grandTotal = (totalHadir + totalTelat + totalIzin + totalAlpa);
    final tingkatKehadiran = grandTotal > 0
        ? (((totalHadir + totalTelat) / grandTotal) * 100).toStringAsFixed(1)
        : '0.0';

    final now = DateTime.now();
    final year = _selectedMonth.year;
    final month = _selectedMonth.month;
    final maxDay = (year == now.year && month == now.month)
        ? now.day
        : DateTime(year, month + 1, 0).day;

    final monthOptions = List.generate(6, (i) {
      final d = DateTime(now.year, now.month - i, 1);
      return DateTime(d.year, d.month);
    });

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
                    'Rekap Absensi',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _exportCsv(rekapRows),
                  icon: const Icon(Icons.download_rounded, size: 17),
                  label: const Text(
                    'CSV',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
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
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: textSecondary),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _loadRekapData,
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadRekapData,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _dropdownBox(
                                bg: cardBg,
                                border: borderColor,
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<DateTime>(
                                    isExpanded: true,
                                    value: _selectedMonth,
                                    dropdownColor: cardBg,
                                    style: TextStyle(
                                      color: textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    items: monthOptions
                                        .map(
                                          (m) => DropdownMenuItem(
                                            value: m,
                                            child: Text(_monthLabel(m)),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() => _selectedMonth = val);
                                        _loadRekapData();
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _dropdownBox(
                                bg: cardBg,
                                border: borderColor,
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    isExpanded: true,
                                    value: _selectedDept,
                                    dropdownColor: cardBg,
                                    style: TextStyle(
                                      color: textPrimary,
                                      fontSize: 14,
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
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() => _selectedDept = val);
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tingkat kehadiran (termasuk terlambat)',
                                style: TextStyle(
                                  color: textSecondary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '$tingkatKehadiran%',
                                style: TextStyle(
                                  color: bluePrimary,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _miniStat(
                              cardBg: cardBg,
                              border: borderColor,
                              value: '$totalHadir',
                              label: 'Hadir',
                              color: textPrimary,
                              subColor: textSecondary,
                            ),
                            const SizedBox(width: 8),
                            _miniStat(
                              cardBg: cardBg,
                              border: borderColor,
                              value: '$totalTelat',
                              label: 'Telat',
                              color: textPrimary,
                              subColor: textSecondary,
                            ),
                            const SizedBox(width: 8),
                            _miniStat(
                              cardBg: cardBg,
                              border: borderColor,
                              value: '$totalIzin',
                              label: 'Izin dll.',
                              color: textPrimary,
                              subColor: textSecondary,
                            ),
                            const SizedBox(width: 8),
                            _miniStat(
                              cardBg: cardBg,
                              border: borderColor,
                              value: '$totalAlpa',
                              label: 'Alpa',
                              color: textPrimary,
                              subColor: textSecondary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Kehadiran harian',
                                style: TextStyle(
                                  color: textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 14,
                                runSpacing: 6,
                                children: [
                                  _legendDot(
                                    const Color(0xFF10B981),
                                    'Hadir',
                                    textSecondary,
                                  ),
                                  _legendDot(
                                    const Color(0xFFF59E0B),
                                    'Terlambat',
                                    textSecondary,
                                  ),
                                  _legendDot(
                                    const Color(0xFF6366F1),
                                    'Izin/Sakit/Cuti',
                                    textSecondary,
                                  ),
                                  _legendDot(
                                    const Color(0xFFDC2626),
                                    'Alpa/Belum',
                                    textSecondary,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                height: 140,
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.end,
                                    children: List.generate(maxDay, (idx) {
                                      final day = idx + 1;
                                      final tgl = _ymd(
                                        DateTime(year, month, day),
                                      );
                                      final dayAbs = _absensiBulanIni
                                          .where((a) => a['_tanggal_ymd'] == tgl)
                                          .toList();
                                      int h = 0;
                                      int t = 0;
                                      int iz = 0;
                                      for (final row in dayAbs) {
                                        if (_isTerlambat(row)) {
                                          t++;
                                        } else if (_isIzinCutiSakit(row)) {
                                          iz++;
                                        } else if (_isHadir(row)) {
                                          h++;
                                        }
                                      }
                                      final empCount = rekapRows.length;
                                      final al = empCount > 0
                                          ? (empCount - (h + t + iz))
                                                .clamp(0, empCount)
                                          : 0;

                                      return GestureDetector(
                                        onTap: () =>
                                            setState(() => _selectedDay = day),
                                        child: Container(
                                          width: 34,
                                          margin: const EdgeInsets.only(
                                            right: 6,
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              SizedBox(
                                                height: 108,
                                                child: Column(
                                                  children: [
                                                    if (al > 0)
                                                      Expanded(
                                                        flex: al,
                                                        child: Container(
                                                          color: const Color(
                                                            0xFFDC2626,
                                                          ),
                                                        ),
                                                      ),
                                                    if (iz > 0)
                                                      Expanded(
                                                        flex: iz,
                                                        child: Container(
                                                          color: const Color(
                                                            0xFF6366F1,
                                                          ),
                                                        ),
                                                      ),
                                                    if (t > 0)
                                                      Expanded(
                                                        flex: t,
                                                        child: Container(
                                                          color: const Color(
                                                            0xFFF59E0B,
                                                          ),
                                                        ),
                                                      ),
                                                    Expanded(
                                                      flex: (h > 0 ? h : 1),
                                                      child: Container(
                                                        color: h > 0
                                                            ? const Color(
                                                                0xFF10B981,
                                                              )
                                                            : const Color(
                                                                0xFFE2E8F0,
                                                              ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                '$day',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: _selectedDay == day
                                                      ? FontWeight.w800
                                                      : FontWeight.w500,
                                                  color: _selectedDay == day
                                                      ? bluePrimary
                                                      : textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _selectedDay == null
                                    ? 'Ketuk sebuah batang untuk melihat angkanya.'
                                    : 'Tanggal $_selectedDay ${_monthLabel(_selectedMonth)} dipilih.',
                                style: TextStyle(
                                  color: textSecondary,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          onChanged: (v) => setState(() => _searchQuery = v),
                          style: TextStyle(color: textPrimary),
                          decoration: InputDecoration(
                            hintText: 'Cari nama karyawan',
                            hintStyle: TextStyle(color: textSecondary),
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              color: textSecondary,
                            ),
                            filled: true,
                            fillColor: cardBg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: borderColor),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: borderColor),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        _dropdownBox(
                          bg: cardBg,
                          border: borderColor,
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _sortBy,
                              dropdownColor: cardBg,
                              style: TextStyle(
                                color: textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'nama_asc',
                                  child: Text('Urutkan: Nama A–Z'),
                                ),
                                DropdownMenuItem(
                                  value: 'nama_desc',
                                  child: Text('Urutkan: Nama Z–A'),
                                ),
                                DropdownMenuItem(
                                  value: 'persen_desc',
                                  child: Text('Urutkan: Kehadiran Tertinggi'),
                                ),
                                DropdownMenuItem(
                                  value: 'persen_asc',
                                  child: Text('Urutkan: Kehadiran Terendah'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _sortBy = v);
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        ...rekapRows.map(
                          (row) => Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor: const Color(0xFFE8F0FE),
                                  child: Text(
                                    _initials(row['nama'] as String),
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
                                        row['nama'] as String,
                                        style: TextStyle(
                                          color: textPrimary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                      Text(
                                        row['dept'] as String,
                                        style: TextStyle(
                                          color: textSecondary,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Hadir ${row['hadir']} · Telat ${row['telat']} · Izin ${row['izin']} · Alpa ${row['alpa']}',
                                        style: TextStyle(
                                          color: textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${row['persen']}%',
                                  style: TextStyle(
                                    color: textPrimary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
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

  Widget _dropdownBox({
    required Color bg,
    required Color border,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: child,
    );
  }

  Widget _miniStat({
    required Color cardBg,
    required Color border,
    required String value,
    required String label,
    required Color color,
    required Color subColor,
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
                color: color,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: subColor, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label, Color textColor) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(color: textColor, fontSize: 12)),
      ],
    );
  }
}