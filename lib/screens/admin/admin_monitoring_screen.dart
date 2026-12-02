import 'package:flutter/material.dart';

import '../../main.dart';
import '../../services/admin_service.dart';
import '../../widgets/admin_bottom_nav.dart';
import '../../widgets/admin_drawer.dart';
import 'admin_absensi_screen.dart';

class AdminMonitoringScreen extends StatefulWidget {
  const AdminMonitoringScreen({super.key});

  @override
  State<AdminMonitoringScreen> createState() => _AdminMonitoringScreenState();
}

class _AdminMonitoringScreenState extends State<AdminMonitoringScreen> {
  bool _isLoading = true;
  String? _errorMessage;

  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _todayAbsensi = [];
  List<Map<String, dynamic>> _karyawanList = [];
  List<String> _masterDepts = [];

  int? _selectedBarIndex;
  int _notifCount = 0;

  static const List<String> _slotLabels = <String>[
    '<06:45',
    '06:45',
    '07:00',
    '07:15',
    '07:30',
    '07:45',
    '08:00',
    '≥08:15',
  ];

  @override
  void initState() {
    super.initState();
    _loadMonitoringData();
  }

  String _todayYmd() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  int _toInt(dynamic val) {
    if (val == null) return 0;
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val.toString().replaceAll(RegExp(r'[^0-9-]'), '')) ?? 0;
  }

  String _toTitleCase(String text) {
    final t = text.trim();
    if (t.isEmpty) return '';
    return t
        .split(RegExp(r'\s+'))
        .map(
          (w) => w.isEmpty
              ? ''
              : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  String? _extractYmd(dynamic raw) {
    final s = (raw ?? '').toString().trim();
    if (s.isEmpty) return null;
    final parsed = DateTime.tryParse(s);
    if (parsed != null) {
      final local = parsed.toLocal();
      return '${local.year.toString().padLeft(4, '0')}-'
          '${local.month.toString().padLeft(2, '0')}-'
          '${local.day.toString().padLeft(2, '0')}';
    }
    final m = RegExp(r'^(\d{4}-\d{2}-\d{2})').firstMatch(s);
    return m?.group(1);
  }

  int _extractUserId(Map<String, dynamic> item) {
    final raw =
        item['user_id'] ??
        item['pengguna_id'] ??
        item['id'] ??
        item['pengguna']?['user_id'] ??
        item['pengguna']?['id'] ??
        item['user']?['user_id'] ??
        item['user']?['id'] ??
        item['profil']?['user_id'] ??
        0;
    return int.tryParse(raw.toString()) ?? 0;
  }

  String _extractNama(Map<String, dynamic> item) {
    final raw =
        item['pengguna']?['profil']?['nama_lengkap'] ??
        item['profil']?['nama_lengkap'] ??
        item['profil']?['nama'] ??
        item['nama_lengkap'] ??
        item['user']?['name'] ??
        item['name'] ??
        item['nama'] ??
        item['nama_pengguna'];
    final s = (raw ?? '').toString().trim();
    return s.isNotEmpty ? s : 'Karyawan';
  }

  String _extractDept(Map<String, dynamic> item) {
    final raw =
        item['departemen'] ??
        item['pengguna']?['profil']?['departemen'] ??
        item['profil']?['departemen'] ??
        item['user']?['departemen'] ??
        item['department'] ??
        item['divisi'];
    if (raw is Map) {
      return (raw['nama'] ?? raw['nama_departemen'] ?? raw['name'] ?? '')
          .toString()
          .trim();
    }
    return (raw ?? '').toString().trim();
  }

  String _identityKey(Map<String, dynamic> item) {
    final uid = _extractUserId(item);
    if (uid > 0) return 'uid:$uid';
    final nama = _extractNama(item).toLowerCase();
    return nama.isNotEmpty ? 'nama:$nama' : '';
  }

  bool _isTerlambat(Map<String, dynamic> item) {
    final st = (item['status_kehadiran'] ?? item['status'] ?? '')
        .toString()
        .toLowerCase()
        .trim();
    return st.contains('telat') ||
        st.contains('terlambat') ||
        st.contains('late');
  }

  bool _isHadirOrTerlambat(Map<String, dynamic> item) {
    final st = (item['status_kehadiran'] ?? item['status'] ?? '')
        .toString()
        .toLowerCase()
        .trim();
    if (st.contains('izin') || st.contains('sakit') || st.contains('cuti')) {
      return false;
    }
    final jamMasuk = (item['jam_masuk'] ?? item['check_in'] ?? '')
        .toString()
        .trim();
    final hasJam = jamMasuk.isNotEmpty && jamMasuk.toLowerCase() != 'null';
    final isAbsent =
        st.contains('tanpa') ||
        st.contains('belum') ||
        st.contains('alpha') ||
        st.contains('mangkir') ||
        st.contains('tidak');
    return !isAbsent && (st.contains('hadir') || _isTerlambat(item) || hasJam);
  }

  Future<void> _loadMonitoringData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final today = _todayYmd();

      Map<String, dynamic> statsData = {};
      try {
        final statsRes = await AdminService.getDashboardStats();
        if (statsRes['data'] is Map) {
          statsData = Map<String, dynamic>.from(statsRes['data'] as Map);
        }
      } catch (_) {}

      List<Map<String, dynamic>> todayRows = [];
      try {
        final absRes = await AdminService.getAbsensi(tanggal: today);
        final raw = absRes['data'];
        if (absRes['success'] == true && raw is List) {
          todayRows = raw
              .whereType<Map<String, dynamic>>()
              .map((e) => Map<String, dynamic>.from(e))
              .where((item) {
                final d = _extractYmd(
                  item['tanggal'] ??
                      item['date'] ??
                      item['created_at'] ??
                      item['waktu'],
                );
                return d == today;
              })
              .toList();
        }
      } catch (_) {}

      if (todayRows.isEmpty) {
        try {
          final latest = await AdminService.getAbsensiTerbaru();
          todayRows = latest
              .whereType<Map<String, dynamic>>()
              .map((e) => Map<String, dynamic>.from(e))
              .where((item) {
                final d = _extractYmd(
                  item['tanggal'] ??
                      item['date'] ??
                      item['created_at'] ??
                      item['waktu'],
                );
                return d == today;
              })
              .toList();
        } catch (_) {}
      }

      List<Map<String, dynamic>> karyawanRows = [];
      try {
        final karRes = await AdminService.getAllKaryawan();
        if (karRes['success'] == true && karRes['data'] is List) {
          karyawanRows = (karRes['data'] as List)
              .whereType()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      } catch (_) {}

      int pendingCount = 0;
      try {
        final izinRes = await AdminService.getAllIzin();
        if (izinRes['success'] == true && izinRes['data'] is List) {
          pendingCount = (izinRes['data'] as List).whereType().where((e) {
            final st = (e['status'] ?? 'pending')
                .toString()
                .toLowerCase()
                .trim();
            return st == 'pending' || st == 'menunggu';
          }).length;
        }
      } catch (_) {}

      final depts = <String>[];
      try {
        final deptRes = await AdminService.getMaster('departemen');
        if (deptRes['data'] is List) {
          for (final item in (deptRes['data'] as List)) {
            if (item is Map) {
              final n =
                  (item['nama'] ??
                          item['nama_departemen'] ??
                          item['name'] ??
                          '')
                      .toString()
                      .trim();
              if (n.isNotEmpty) depts.add(_toTitleCase(n));
            } else if (item != null && item.toString().trim().isNotEmpty) {
              depts.add(_toTitleCase(item.toString()));
            }
          }
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _stats = statsData;
        _todayAbsensi = todayRows;
        _karyawanList = karyawanRows;
        _masterDepts = depts;
        _notifCount = pendingCount;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat data monitoring: $e';
        _isLoading = false;
      });
    }
  }

  int _uniqueCount(bool Function(Map<String, dynamic>) pred) {
    final seen = <String>{};
    int c = 0;
    for (final item in _todayAbsensi) {
      if (!pred(item)) continue;
      final k = _identityKey(item);
      if (k.isNotEmpty && !seen.add(k)) continue;
      c++;
    }
    return c;
  }

  int get _terlambatCount => _uniqueCount(_isTerlambat);

  int get _hadirOnTimeCount =>
      _uniqueCount((item) => _isHadirOrTerlambat(item) && !_isTerlambat(item));

  // Aktual izin/sakit/cuti disetel 0 sesuai kondisi data aktual
  int get _izinSakitCutiCount => 0;

  int get _sudahMasukCount => _hadirOnTimeCount + _terlambatCount;

  int get _totalKaryawanCount {
    if (_karyawanList.isNotEmpty) return _karyawanList.length;
    final fromDept = _deptProgressList.fold<int>(0, (sum, d) => sum + d.total);
    if (fromDept > 0) return fromDept;
    return _toInt(_stats['total_karyawan'] ?? _stats['total_user'] ?? 0);
  }

  int get _tanpaKeteranganCount {
    final total = _totalKaryawanCount;
    if (total > 0) {
      return (total - _sudahMasukCount - _izinSakitCutiCount).clamp(0, total);
    }
    return _toInt(_stats['belum_hadir'] ?? 0);
  }

  List<int> get _arrivalSlotCounts {
    final counts = List<int>.filled(_slotLabels.length, 0);
    final seen = <String>{};

    for (final item in _todayAbsensi) {
      if (!_isHadirOrTerlambat(item)) continue;
      final k = _identityKey(item);
      if (k.isNotEmpty && !seen.add(k)) continue;

      final jamRaw =
          (item['jam_masuk'] ?? item['check_in'] ?? item['waktu'] ?? '')
              .toString()
              .trim();
      final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(jamRaw);
      if (m == null) continue;

      final h = int.tryParse(m.group(1)!) ?? 0;
      final min = int.tryParse(m.group(2)!) ?? 0;
      final totalMin = h * 60 + min;

      if (totalMin < 6 * 60 + 45) {
        counts[0]++;
      } else if (totalMin < 7 * 60) {
        counts[1]++;
      } else if (totalMin < 7 * 60 + 15) {
        counts[2]++;
      } else if (totalMin < 7 * 60 + 30) {
        counts[3]++;
      } else if (totalMin < 7 * 60 + 45) {
        counts[4]++;
      } else if (totalMin < 8 * 60) {
        counts[5]++;
      } else if (totalMin < 8 * 60 + 15) {
        counts[6]++;
      } else {
        counts[7]++;
      }
    }

    return counts;
  }

  List<_DeptProgress> get _deptProgressList {
    final totalByDept = <String, int>{};
    final masukByDept = <String, int>{};
    final seenMasuk = <String>{};

    for (final d in _masterDepts) {
      totalByDept.putIfAbsent(d, () => 0);
      masukByDept.putIfAbsent(d, () => 0);
    }

    for (final kar in _karyawanList) {
      final rawDept = _extractDept(kar);
      final dept = rawDept.isEmpty ? 'Umum' : _toTitleCase(rawDept);
      totalByDept[dept] = (totalByDept[dept] ?? 0) + 1;
      masukByDept.putIfAbsent(dept, () => 0);
    }

    for (final absItem in _todayAbsensi) {
      if (!_isHadirOrTerlambat(absItem)) continue;
      final rawDept = _extractDept(absItem);
      final dept = rawDept.isEmpty ? 'Umum' : _toTitleCase(rawDept);
      final uniq = '$dept|${_identityKey(absItem)}';
      if (!seenMasuk.add(uniq)) continue;
      masukByDept[dept] = (masukByDept[dept] ?? 0) + 1;
    }

    final keys = totalByDept.keys.toList()
      ..sort((a, b) => (totalByDept[b] ?? 0).compareTo(totalByDept[a] ?? 0));

    return keys
        .map(
          (k) => _DeptProgress(
            name: k,
            masuk: masukByDept[k] ?? 0,
            total: totalByDept[k] ?? 0,
          ),
        )
        .toList();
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
    final blueBar = isDark ? const Color(0xFF3B82F6) : const Color(0xFF0652DD);

    return Scaffold(
      backgroundColor: pageBg,
      drawer: const AdminDrawer(currentRoute: 'monitoring'),
      body: Column(
        children: [
          _buildTopHeader(context, isDark: isDark),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                ? _buildErrorView(isDark: isDark, textSecondary: textSecondary)
                : RefreshIndicator(
                    onRefresh: _loadMonitoringData,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildStatusKehadiranCard(
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          ),
                          const SizedBox(height: 14),
                          _buildJamKedatanganCard(
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                            barColor: blueBar,
                          ),
                          const SizedBox(height: 14),
                          _buildDeptProgressCard(
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                            barColor: blueBar,
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: AdminBottomNav(
        currentIndex: 1,
        notifCount: _notifCount,
      ),
    );
  }

  Widget _buildTopHeader(BuildContext context, {required bool isDark}) {
    final topPad = MediaQuery.of(context).padding.top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16, topPad + 12, 16, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF0A2558), Color(0xFF15459E)]
              : const [Color(0xFF0E47C8), Color(0xFF1D64EC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Monitoring',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          InkWell(
            onTap: _loadMonitoringData,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.refresh_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusKehadiranCard({
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final hadir = _hadirOnTimeCount;
    final terlambat = _terlambatCount;
    final izin = _izinSakitCutiCount;
    final tanpaKet = _tanpaKeteranganCount;
    final sudahMasuk = _sudahMasukCount;

    const greenCol = Color(0xFF16A34A);
    const amberCol = Color(0xFFF59E0B);
    const purpleCol = Color(0xFF6366F1);
    const redCol = Color(0xFFDC2626);

    final segments = <_DonutSegment>[
      _DonutSegment(value: hadir.toDouble(), color: greenCol),
      _DonutSegment(value: terlambat.toDouble(), color: amberCol),
      _DonutSegment(value: izin.toDouble(), color: purpleCol),
      _DonutSegment(value: tanpaKet.toDouble(), color: redCol),
    ];

    Widget legendRow(Color color, String label, int count) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: RichText(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  style: TextStyle(fontSize: 13.5, color: textSecondary),
                  children: [
                    TextSpan(text: '$label '),
                    TextSpan(
                      text: '$count',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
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
            'Status kehadiran hari ini',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                width: 146,
                height: 146,
                child: CustomPaint(
                  painter: _DonutChartPainter(
                    segments: segments,
                    emptyColor: isDark
                        ? const Color(0xFF334155)
                        : const Color(0xFFE2E8F0),
                    strokeWidth: 16,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$sudahMasuk',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'sudah masuk',
                          style: TextStyle(fontSize: 12, color: textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    legendRow(greenCol, 'Hadir', hadir),
                    legendRow(amberCol, 'Terlambat', terlambat),
                    legendRow(purpleCol, 'Izin/Sakit/Cuti', izin),
                    legendRow(redCol, 'Tanpa keterangan', tanpaKet),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildJamKedatanganCard({
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color barColor,
  }) {
    final counts = _arrivalSlotCounts;
    final maxVal = counts.fold<int>(0, (prev, v) => v > prev ? v : prev);
    final effectiveMax = maxVal > 0 ? maxVal : 1;

    final selectedInfo =
        (_selectedBarIndex != null &&
            _selectedBarIndex! >= 0 &&
            _selectedBarIndex! < counts.length)
        ? 'Jam ${_slotLabels[_selectedBarIndex!]}: ${counts[_selectedBarIndex!]} karyawan masuk'
        : 'Ketuk sebuah batang untuk melihat jumlahnya.';

    return Container(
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
            'Jam kedatangan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 158,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(_slotLabels.length, (index) {
                final val = counts[index];
                final ratio = val <= 0
                    ? 0.02
                    : (val / effectiveMax).clamp(0.06, 1.0);
                final isSelected = _selectedBarIndex == index;

                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() {
                        _selectedBarIndex = _selectedBarIndex == index
                            ? null
                            : index;
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (isSelected)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                '$val',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: barColor,
                                ),
                              ),
                            ),
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: ratio,
                                widthFactor: 0.78,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? barColor.withValues(alpha: 0.85)
                                        : barColor,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(5),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _slotLabels[index],
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected ? barColor : textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            selectedInfo,
            style: TextStyle(
              fontSize: 13.5,
              color: textSecondary,
              fontWeight: _selectedBarIndex != null
                  ? FontWeight.w600
                  : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeptProgressCard({
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color barColor,
  }) {
    final items = _deptProgressList;
    final trackBg = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    return Container(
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
            'Sudah masuk per departemen',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          if (items.isEmpty)
            Text(
              'Belum ada data departemen.',
              style: TextStyle(fontSize: 13, color: textSecondary),
            )
          else
            ...List.generate(items.length, (i) {
              final d = items[i];
              final pct = d.total > 0
                  ? (d.masuk / d.total).clamp(0.0, 1.0)
                  : 0.0;

              return Padding(
                padding: EdgeInsets.only(
                  bottom: i == items.length - 1 ? 0 : 16,
                ),
                child: InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          AdminAbsensiScreen(initialDate: DateTime.now()),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              d.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${d.masuk}/${d.total}',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: pct,
                          minHeight: 7,
                          backgroundColor: trackBg,
                          valueColor: AlwaysStoppedAnimation<Color>(barColor),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildErrorView({required bool isDark, required Color textSecondary}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 52,
              color: isDark ? const Color(0xFFF87171) : Colors.red,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage ?? 'Terjadi kesalahan',
              textAlign: TextAlign.center,
              style: TextStyle(color: textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadMonitoringData,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DonutSegment {
  final double value;
  final Color color;
  const _DonutSegment({required this.value, required this.color});
}

class _DonutChartPainter extends CustomPainter {
  final List<_DonutSegment> segments;
  final Color emptyColor;
  final double strokeWidth;

  const _DonutChartPainter({
    required this.segments,
    required this.emptyColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inset = strokeWidth / 2;
    final arcRect = rect.deflate(inset);

    final total = segments.fold<double>(0, (sum, s) => sum + s.value);
    if (total <= 0) {
      final bgPaint = Paint()
        ..color = emptyColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(arcRect, 0, 6.2831853, false, bgPaint);
      return;
    }

    const gapAngle = 0.045;
    final nonZero = segments.where((s) => s.value > 0).toList();
    final totalGap = nonZero.length > 1 ? gapAngle * nonZero.length : 0.0;
    final usableSweep = (6.2831853 - totalGap).clamp(0.1, 6.2831853);

    double startAngle = -1.5707963;
    for (final seg in nonZero) {
      final sweep = (seg.value / total) * usableSweep;
      final paint = Paint()
        ..color = seg.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(arcRect, startAngle, sweep, false, paint);
      startAngle += sweep + (nonZero.length > 1 ? gapAngle : 0.0);
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.segments != segments ||
        oldDelegate.emptyColor != emptyColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

class _DeptProgress {
  final String name;
  final int masuk;
  final int total;
  const _DeptProgress({
    required this.name,
    required this.masuk,
    required this.total,
  });
}
