import 'package:flutter/material.dart';

import '../../main.dart';
import '../../services/admin_service.dart';
import '../../widgets/admin_bottom_nav.dart';
import '../../widgets/admin_drawer.dart';
import 'admin_absensi_screen.dart';
import 'admin_izin_screen.dart';
import 'admin_karyawan_screen.dart';
import 'admin_lokasi_screen.dart';
import 'admin_departemen_screen.dart';
import 'admin_jadwal_kerja_screen.dart';
import 'admin_laporan_screen.dart';
import 'admin_manajemen_user_screen.dart';
import 'admin_rekap_absensi_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic> _stats = <String, dynamic>{};
  List<dynamic> _recentAbsensi = [];
  List<dynamic> _todayAbsensi = [];
  int _pendingIzinCount = 0;
  String _selectedPeriod = 'Bulan Ini';
  bool _showAllMenus = false;
  final int _bottomNavIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  List<dynamic> _extractListFromResponse(dynamic raw) {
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

  Future<void> _loadDashboardData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final statsRes = await AdminService.getDashboardStats();
      final absensiRes = await AdminService.getAbsensiTerbaru();
      List<dynamic> todayList = const [];
      try {
        final todayRes = await AdminService.getAbsensi(tanggal: _todayYmd());
        todayList = _extractListFromResponse(todayRes);
      } catch (_) {}

      final parsedRecent = _extractListFromResponse(absensiRes);
      final effectiveRecent = parsedRecent.isNotEmpty
          ? parsedRecent
          : todayList;

      int pendingIzin = 0;
      try {
        final izinRes = await AdminService.getAllIzin();
        final izinList = _extractListFromResponse(izinRes);
        pendingIzin = izinList.whereType<Map>().where((e) {
          final st = (e['status'] ?? 'pending').toString().toLowerCase().trim();
          return st == 'pending' || st == 'menunggu';
        }).length;
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _stats = statsRes['data'] is Map<String, dynamic>
            ? statsRes['data'] as Map<String, dynamic>
            : statsRes['data'] is Map
            ? Map<String, dynamic>.from(statsRes['data'] as Map)
            : <String, dynamic>{};
        _recentAbsensi = effectiveRecent;
        _todayAbsensi = todayList;
        _pendingIzinCount = pendingIzin;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString().replaceAll(RegExp(r'[^0-9-]'), '')) ??
        0;
  }

  String _todayYmd() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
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

  List<Map<String, dynamic>> _todayAbsensiItems() {
    final today = _todayYmd();
    final source = _todayAbsensi.isNotEmpty ? _todayAbsensi : _recentAbsensi;
    return source
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((item) {
          final d = _extractYmd(
            item['tanggal'] ??
                item['date'] ??
                item['created_at'] ??
                item['waktu'],
          );
          return d == null || d == today;
        })
        .toList();
  }

  bool _isTerlambatItem(Map<String, dynamic> item) {
    final statusRaw = (item['status_kehadiran'] ?? item['status'] ?? '')
        .toString()
        .toLowerCase()
        .trim();
    return statusRaw.contains('telat') ||
        statusRaw.contains('terlambat') ||
        statusRaw.contains('late');
  }

  bool _isHadirOrTerlambatItem(Map<String, dynamic> item) {
    final statusRaw = (item['status_kehadiran'] ?? item['status'] ?? '')
        .toString()
        .toLowerCase()
        .trim();
    final jamMasuk = (item['jam_masuk'] ?? item['check_in'] ?? '')
        .toString()
        .trim();
    final hasJamMasuk = jamMasuk.isNotEmpty && jamMasuk.toLowerCase() != 'null';

    final isLeaveOrAbsent =
        statusRaw.contains('izin') ||
        statusRaw.contains('sakit') ||
        statusRaw.contains('cuti') ||
        statusRaw.contains('tanpa') ||
        statusRaw.contains('belum') ||
        statusRaw.contains('alpha') ||
        statusRaw.contains('mangkir') ||
        statusRaw.contains('tidak');

    return !isLeaveOrAbsent &&
        (statusRaw.contains('hadir') || _isTerlambatItem(item) || hasJamMasuk);
  }

  String _itemIdentityKey(Map<String, dynamic> item) {
    return (item['pengguna_id'] ??
            item['user_id'] ??
            item['pengguna']?['user_id'] ??
            item['pengguna']?['id'] ??
            item['user']?['user_id'] ??
            item['user']?['id'] ??
            item['profil']?['nama_lengkap'] ??
            item['nama_lengkap'] ??
            item['nama'] ??
            '')
        .toString()
        .trim()
        .toLowerCase();
  }

  int _countUniqueByCondition(
    List<Map<String, dynamic>> source,
    bool Function(Map<String, dynamic>) predicate,
  ) {
    final seen = <String>{};
    int count = 0;

    for (final item in source) {
      if (!predicate(item)) continue;
      final key = _itemIdentityKey(item);
      if (key.isNotEmpty) {
        if (!seen.add(key)) continue;
      }
      count++;
    }

    return count;
  }

  int _getTerlambatCount() {
    final todayList = _todayAbsensiItems();
    if (todayList.isNotEmpty) {
      return _countUniqueByCondition(todayList, _isTerlambatItem);
    }
    return _toInt(_stats['terlambat'] ?? 0);
  }

  int _getHadirOnlyCount() {
    final todayList = _todayAbsensiItems();
    if (todayList.isNotEmpty) {
      return _countUniqueByCondition(
        todayList,
        (item) => _isHadirOrTerlambatItem(item) && !_isTerlambatItem(item),
      );
    }
    return _toInt(_stats['hadir_saja'] ?? _stats['hadir'] ?? 0);
  }

  int _getHadirTermasukTerlambat() {
    final todayList = _todayAbsensiItems();
    if (todayList.isNotEmpty) {
      return _countUniqueByCondition(todayList, _isHadirOrTerlambatItem);
    }
    return _getHadirOnlyCount() + _getTerlambatCount();
  }

  int _getNotifBadgeCount() {
    return _toInt(
      _stats['notifikasi_count'] ?? _stats['izin_pending'] ?? _pendingIzinCount,
    );
  }

  String _formatRibuan(int number) {
    final str = number.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(str[i]);
    }
    return number < 0 ? '-${buffer.toString()}' : buffer.toString();
  }

  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning, Admin!';
    if (hour < 17) return 'Good Afternoon, Admin!';
    return 'Good Evening, Admin!';
  }

  String _formattedTodayDate() {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final now = DateTime.now();
    final dayName = days[(now.weekday - 1).clamp(0, 6)];
    final monthName = months[(now.month - 1).clamp(0, 11)];
    return '$dayName, ${now.day} $monthName ${now.year}';
  }

  String _initialsFromName(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'KR';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  Future<void> _pushFromDashboard(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (!mounted) return;
    if (_bottomNavIndex == 0) {
      _loadDashboardData();
    }
  }

  void _openAbsensiHariIni({String status = 'Hadir'}) {
    _pushFromDashboard(
      AdminAbsensiScreen(
        initialStatus: status,
        initialDate: DateTime.now(),
        bottomNavIndex: 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final pageBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF4F7FC);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);
    final accentBlue = isDark
        ? const Color(0xFF60A5FA)
        : const Color(0xFF1565D8);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: pageBg,
      drawer: const AdminDrawer(currentRoute: 'dashboard'),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? _buildErrorView(isDark: isDark, textSecondary: textSecondary)
          : RefreshIndicator(
              onRefresh: _loadDashboardData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTopHeroSection(context, isDark: isDark),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSummaryMetricsGrid(
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          ),
                          const SizedBox(height: 16),
                          _buildAttendanceOverviewCard(
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                            accentBlue: accentBlue,
                          ),
                          const SizedBox(height: 22),
                          _buildSectionHeader(
                            title: 'Menu Utama',
                            actionLabel: _showAllMenus
                                ? 'Ringkas ^'
                                : 'Lihat Semua >',
                            accentBlue: accentBlue,
                            textPrimary: textPrimary,
                            onActionTap: () =>
                                setState(() => _showAllMenus = !_showAllMenus),
                          ),
                          const SizedBox(height: 12),
                          _buildMainMenuGrid(
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            accentBlue: accentBlue,
                          ),
                          const SizedBox(height: 22),
                          _buildSectionHeader(
                            title: 'Aktivitas Terbaru',
                            actionLabel: 'Lihat Semua >',
                            accentBlue: accentBlue,
                            textPrimary: textPrimary,
                            onActionTap: () => _pushFromDashboard(
                              const AdminIzinScreen(bottomNavIndex: 0),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildRecentActivityList(
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                            accentBlue: accentBlue,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: AdminBottomNav(
        currentIndex: _bottomNavIndex,
        notifCount: _getNotifBadgeCount(),
      ),
    );
  }

  Widget _buildTopHeroSection(BuildContext context, {required bool isDark}) {
    final topPad = MediaQuery.of(context).padding.top;
    final pendingBadge = _getNotifBadgeCount();

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16, topPad + 12, 16, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF0A2558), Color(0xFF15459E), Color(0xFF0F172A)]
              : const [Color(0xFF0E47C8), Color(0xFF1D64EC), Color(0xFF3B82F6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Builder(
                builder: (ctx) => InkWell(
                  onTap: () => Scaffold.of(ctx).openDrawer(),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.widgets_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TAMS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        height: 1.05,
                      ),
                    ),
                    Text(
                      'Attendance Management System',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Administrator',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: 3),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    onPressed: _loadDashboardData,
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(6),
                    icon: const Icon(
                      Icons.notifications_none_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  if (pendingBadge > 0)
                    Positioned(
                      right: 2,
                      top: 1,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$pendingBadge',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            _greetingText(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_rounded,
                color: Colors.white70,
                size: 13.5,
              ),
              const SizedBox(width: 6),
              Text(
                _formattedTodayDate(),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryMetricsGrid({
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final totalKaryawan = _toInt(
      _stats['total_karyawan'] ?? _stats['total_user'] ?? 0,
    );
    final hadirHariIni = _getHadirTermasukTerlambat();
    final terlambat = _getTerlambatCount();
    final belumHadir = totalKaryawan > 0
        ? (totalKaryawan - hadirHariIni).clamp(0, totalKaryawan)
        : _toInt(_stats['belum_hadir'] ?? 0);

    Widget metricCard({
      required int count,
      required String label,
      required IconData icon,
      required Color iconColor,
      required Color numberColor,
      required Color tintBg,
      required Color borderTint,
      required Color badgeBg,
      VoidCallback? onTap,
    }) {
      return InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? cardBg : tintBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: isDark ? borderColor : borderTint),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: badgeBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _formatRibuan(count),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        color: isDark ? textPrimary : numberColor,
                        height: 1.08,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      label,
                      maxLines: 1,
                      softWrap: true,
                      overflow: TextOverflow.clip,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      mainAxisExtent: 82,
      children: [
        metricCard(
          count: totalKaryawan,
          label: 'Total Karyawan',
          icon: Icons.people_alt_rounded,
          iconColor: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1565D8),
          numberColor: const Color(0xFF0F2B6B),
          tintBg: const Color(0xFFEEF4FF),
          borderTint: const Color(0xFFDCE8FF),
          badgeBg: isDark ? const Color(0xFF172554) : const Color(0xFFDCE8FF),
          onTap: () =>
              _pushFromDashboard(const AdminKaryawanScreen(bottomNavIndex: 0)),
        ),
        metricCard(
          count: hadirHariIni,
          label: 'Hadir Hari Ini',
          icon: Icons.check_circle_rounded,
          iconColor: isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A),
          numberColor: const Color(0xFF15803D),
          tintBg: const Color(0xFFECFDF3),
          borderTint: const Color(0xFFD1FAE5),
          badgeBg: isDark ? const Color(0xFF14532D) : const Color(0xFFD1FAE5),
          onTap: () => _openAbsensiHariIni(status: 'Hadir'),
        ),
        metricCard(
          count: terlambat,
          label: 'Terlambat',
          icon: Icons.access_time_filled_rounded,
          iconColor: isDark ? const Color(0xFFFBBF24) : const Color(0xFFEA580C),
          numberColor: const Color(0xFFEA580C),
          tintBg: const Color(0xFFFFF7ED),
          borderTint: const Color(0xFFFFEDD5),
          badgeBg: isDark ? const Color(0xFF451A03) : const Color(0xFFFFEDD5),
          onTap: () => _openAbsensiHariIni(status: 'Terlambat'),
        ),
        metricCard(
          count: belumHadir,
          label: 'Belum Hadir',
          icon: Icons.person_remove_rounded,
          iconColor: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
          numberColor: const Color(0xFFDC2626),
          tintBg: const Color(0xFFFEF2F2),
          borderTint: const Color(0xFFFEE2E2),
          badgeBg: isDark ? const Color(0xFF450A0A) : const Color(0xFFFEE2E2),
          onTap: () => _openAbsensiHariIni(status: 'Tidak Hadir'),
        ),
      ],
    );
  }

  Widget _buildAttendanceOverviewCard({
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color accentBlue,
  }) {
    final totalKaryawan = _toInt(
      _stats['total_karyawan'] ?? _stats['total_user'] ?? 0,
    );
    final hadirHariIni = _getHadirTermasukTerlambat();
    final workDays = _toInt(_stats['hari_kerja'] ?? 21);

    double pct = 0;
    if (totalKaryawan > 0) {
      pct = ((hadirHariIni / totalKaryawan) * 100).clamp(0.0, 100.0);
    } else {
      final rawPct =
          _stats['persentase_kehadiran'] ?? _stats['attendance_rate'];
      if (rawPct != null) {
        pct = (double.tryParse(rawPct.toString().replaceAll('%', '')) ?? 0)
            .clamp(0.0, 100.0);
      }
    }
    final clampedProgress = (pct / 100).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.trending_up_rounded, color: accentBlue, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Attendance Overview',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedPeriod,
                    isDense: true,
                    dropdownColor: cardBg,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Bulan Ini',
                        child: Text('Bulan Ini'),
                      ),
                      DropdownMenuItem(
                        value: 'Minggu Ini',
                        child: Text('Minggu Ini'),
                      ),
                      DropdownMenuItem(
                        value: 'Hari Ini',
                        child: Text('Hari Ini'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedPeriod = val);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '${pct.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: clampedProgress,
                    minHeight: 10,
                    backgroundColor: isDark
                        ? const Color(0xFF334155)
                        : const Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation<Color>(accentBlue),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Rata-rata ${_formatRibuan(hadirHariIni)} dari ${_formatRibuan(totalKaryawan)} karyawan, $workDays hari kerja',
            style: TextStyle(fontSize: 12, color: textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String actionLabel,
    required Color accentBlue,
    required Color textPrimary,
    required VoidCallback onActionTap,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                color: accentBlue,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
          ],
        ),
        InkWell(
          onTap: onActionTap,
          child: Text(
            actionLabel,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: accentBlue,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMainMenuGrid({
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color accentBlue,
  }) {
    final menus = <_MainMenuItem>[
      _MainMenuItem(
        label: 'Data\nKaryawan',
        icon: Icons.groups_rounded,
        page: const AdminKaryawanScreen(bottomNavIndex: 0),
      ),
      _MainMenuItem(
        label: 'Data\nAbsensi',
        icon: Icons.event_available_rounded,
        page: AdminAbsensiScreen(
          initialDate: DateTime.now(),
          bottomNavIndex: 0,
        ),
      ),
      _MainMenuItem(
        label: 'Rekap\nAbsensi',
        icon: Icons.bar_chart_rounded,
        page: const AdminRekapAbsensiScreen(bottomNavIndex: 0),
      ),
      _MainMenuItem(
        label: 'Jadwal\nKerja',
        icon: Icons.calendar_month_rounded,
        page: const AdminJadwalKerjaScreen(bottomNavIndex: 0),
      ),
      _MainMenuItem(
        label: 'Manajemen\nUser',
        icon: Icons.settings_suggest_rounded,
        page: const AdminManajemenUserScreen(bottomNavIndex: 0),
      ),
      _MainMenuItem(
        label: 'Pengajuan\nIzin',
        icon: Icons.description_rounded,
        page: const AdminIzinScreen(bottomNavIndex: 0),
      ),
      _MainMenuItem(
        label: 'Departemen',
        icon: Icons.apartment_rounded,
        page: const AdminDepartemenScreen(bottomNavIndex: 0),
      ),
      _MainMenuItem(
        label: 'Laporan',
        icon: Icons.insights_rounded,
        page: const AdminLaporanScreen(bottomNavIndex: 0),
      ),
    ];

    final visibleMenus = _showAllMenus ? menus : menus.take(8).toList();
    final iconTileBg = isDark
        ? const Color(0xFF172554)
        : const Color(0xFFEEF4FF);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: visibleMenus.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 92,
      ),
      itemBuilder: (context, index) {
        final item = visibleMenus[index];
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _pushFromDashboard(item.page),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: iconTileBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(item.icon, color: accentBlue, size: 20),
                ),
                const SizedBox(height: 6),
                Text(
                  item.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRecentActivityList({
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color accentBlue,
  }) {
    if (_recentAbsensi.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Center(
          child: Text(
            'Belum ada aktivitas absensi terbaru.',
            style: TextStyle(color: textSecondary, fontSize: 12.5),
          ),
        ),
      );
    }

    final avatarBg = isDark ? const Color(0xFF172554) : const Color(0xFFE6EEFF);

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _recentAbsensi.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final raw = _recentAbsensi[index];
        final item = raw is Map
            ? Map<String, dynamic>.from(raw)
            : <String, dynamic>{};
        final namaRaw =
            item['pengguna']?['profil']?['nama_lengkap'] ??
            item['profil']?['nama_lengkap'] ??
            item['user']?['name'] ??
            item['nama_lengkap'] ??
            item['nama'] ??
            item['nama_pengguna'];
        final namaStr = (namaRaw ?? '').toString().trim();
        final nama = namaStr.isNotEmpty ? namaStr : 'Karyawan';

        final deptRaw =
            item['pengguna']?['profil']?['departemen'] ??
            item['profil']?['departemen'] ??
            item['departemen'] ??
            item['user']?['departemen'] ??
            item['divisi'];
        final deptStr = deptRaw is Map
            ? (deptRaw['nama'] ?? deptRaw['nama_departemen'] ?? '')
                  .toString()
                  .trim()
            : (deptRaw ?? '').toString().trim();
        final dept = deptStr.isNotEmpty ? deptStr : 'Umum';

        final jamRaw =
            (item['jam_masuk'] ?? item['check_in'] ?? item['waktu'] ?? '')
                .toString()
                .trim();
        final jamMatch = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(jamRaw);
        final jam = jamMatch != null
            ? '${jamMatch.group(1)!.padLeft(2, '0')}:${jamMatch.group(2)}'
            : '--:--';
        final statusRaw =
            (item['status_kehadiran'] ?? item['status'] ?? 'Hadir').toString();

        final isLate = _isTerlambatItem(item);
        final badgeBg = isLate
            ? (isDark ? const Color(0xFF451A03) : const Color(0xFFFEF3C7))
            : (isDark ? const Color(0xFF14532D) : const Color(0xFFDCFCE7));
        final badgeFg = isLate
            ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309))
            : (isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D));

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: avatarBg,
                child: Text(
                  _initialsFromName(nama),
                  style: TextStyle(
                    color: accentBlue,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dept,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.access_time_rounded,
                    size: 14,
                    color: textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    jam,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isLate
                          ? Icons.error_outline_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 13,
                      color: badgeFg,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isLate ? 'Terlambat' : statusRaw,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: badgeFg,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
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
              size: 48,
              color: isDark ? const Color(0xFFF87171) : Colors.red,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage ?? 'Terjadi kesalahan',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadDashboardData,
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MainMenuItem {
  final String label;
  final IconData icon;
  final Widget page;

  const _MainMenuItem({
    required this.label,
    required this.icon,
    required this.page,
  });
}
