import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../config/api_config.dart';
import '../main.dart';
import '../services/absensi_service.dart';
import '../services/auth_service.dart';
import '../widgets/admin_bottom_nav.dart';
import 'admin/admin_izin_screen.dart';
import 'admin/admin_monitoring_screen.dart';
import 'admin/admin_notif_controller.dart';

class NotifikasiScreen extends StatefulWidget {
  final bool isAdmin;
  final int bottomNavIndex;

  const NotifikasiScreen({
    super.key,
    this.isAdmin = false,
    this.bottomNavIndex = 2,
  });

  @override
  State<NotifikasiScreen> createState() => _NotifikasiScreenState();
}

class _NotifikasiScreenState extends State<NotifikasiScreen> {
  bool _isLoading = true;
  String _filter = 'semua';
  List<Map<String, dynamic>> _items = [];
  final Set<String> _dibaca = {};

  @override
  void initState() {
    super.initState();
    if (widget.isAdmin) {
      _isLoading = false;
      AdminNotifController.instance.refresh(showLoading: true);
    } else {
      _muat();
    }
  }

  String _jam(dynamic raw) {
    if (raw == null) return '--:--';
    final s = raw.toString().trim();
    if (s.isEmpty || s == 'null') return '--:--';
    if (s.length >= 5 && s.contains(':')) {
      return s.substring(0, 5);
    }
    return s;
  }

  String _tgl(dynamic raw) {
    if (raw == null) return 'Hari ini';
    final s = raw.toString().trim();
    if (s.isEmpty || s == 'null') return 'Hari ini';
    try {
      final dt = DateTime.parse(s);
      return DateFormat('dd MMM yyyy', 'id_ID').format(dt);
    } catch (_) {
      return s;
    }
  }

  Future<void> _muat() async {
    if (widget.isAdmin) {
      await AdminNotifController.instance.refresh(showLoading: true);
      return;
    }

    setState(() => _isLoading = true);
    final List<Map<String, dynamic>> list = [];

    try {
      final h = await AbsensiService.getHariIni();
      if (h['success'] == true && h['data'] is Map) {
        final d = Map<String, dynamic>.from(h['data'] as Map);
        final a = d['absensi'] is Map
            ? Map<String, dynamic>.from(d['absensi'] as Map)
            : <String, dynamic>{};
        final t = _tgl(d['tanggal'] ?? a['tanggal'] ?? DateTime.now());

        final jk = a['jam_keluar']?.toString().trim() ?? '';
        if (jk.isNotEmpty && jk != 'null') {
          final jamStr = _jam(jk);
          list.add({
            'id': 'out_${t}_$jamStr',
            'kat': 'absensi',
            'judul': 'Berhasil Absen Keluar Hari Ini',
            'pesan': 'Absen keluar pada $t pukul $jamStr WIB tercatat.',
            'waktu': '$t - $jamStr',
            'badge': 'BERHASIL',
          });
        }

        final jm = a['jam_masuk']?.toString().trim() ?? '';
        if (jm.isNotEmpty && jm != 'null') {
          final jamStr = _jam(jm);
          list.add({
            'id': 'in_${t}_$jamStr',
            'kat': 'absensi',
            'judul': 'Berhasil Absen Masuk Hari Ini',
            'pesan': 'Absen masuk pada $t pukul $jamStr WIB tercatat.',
            'waktu': '$t - $jamStr',
            'badge': 'BERHASIL',
          });
        }
      }
    } catch (_) {}

    for (final ep in ['/izin', '/pengajuan']) {
      try {
        final res = await http.get(
          Uri.parse('${ApiConfig.baseUrl}$ep'),
          headers: await AuthService.authHeaders(),
        );
        if (res.statusCode == 200) {
          final b = jsonDecode(res.body);
          final raw = b is Map
              ? (b['data'] ?? b['izin'] ?? b['pengajuan'] ?? [])
              : b;
          if (raw is List) {
            for (var i = 0; i < raw.length; i++) {
              final entry = raw[i];
              if (entry is! Map) continue;
              final m = Map<String, dynamic>.from(entry);
              final st = (m['status'] ?? m['status_pengajuan'] ?? '')
                  .toString()
                  .toLowerCase();
              final ok =
                  st.contains('setuju') ||
                  st.contains('disetujui') ||
                  st.contains('approved') ||
                  st.contains('acc');
              if (!ok) continue;

              final jRaw = (m['jenis'] ?? m['jenis_pengajuan'] ?? 'Izin')
                  .toString();
              final j = jRaw.isEmpty
                  ? 'Pengajuan'
                  : jRaw[0].toUpperCase() + jRaw.substring(1).toLowerCase();
              final tm = _tgl(
                m['tanggal_mulai'] ?? m['tgl_mulai'] ?? m['tanggal'],
              );
              list.add({
                'id': 'p_${ep}_${i}_$j',
                'kat': 'pengajuan',
                'judul': 'Pengajuan $j Disetujui',
                'pesan': 'Pengajuan $j tanggal $tm telah disetujui.',
                'waktu': tm,
                'badge': 'DISETUJUI',
              });
            }
          }
          break;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _items = list;
      _isLoading = false;
    });
  }

  String _mapAdminCategory(String category) {
    final c = category.toLowerCase().trim();
    if (c == 'izin' || c == 'pengajuan') return 'pengajuan';
    if (c == 'terlambat' || c == 'absensi') return 'absensi';
    return 'semua';
  }

  void _onTapAdminItem(AdminNotifItem item) {
    AdminNotifController.instance.markAsRead(item.id);
    final cat = _mapAdminCategory(item.category);
    if (cat == 'pengajuan') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const AdminIzinScreen(bottomNavIndex: 2),
        ),
      ).then((_) => AdminNotifController.instance.refresh());
    } else if (cat == 'absensi') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const AdminMonitoringScreen()),
      ).then((_) => AdminNotifController.instance.refresh());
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
    final textMuted = isDark
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF475569);
    final bluePrimary = isDark
        ? const Color(0xFF2563EB)
        : const Color(0xFF0B57D0);
    final accentBlue = isDark
        ? const Color(0xFF60A5FA)
        : const Color(0xFF1565D8);

    if (widget.isAdmin) {
      return Scaffold(
        backgroundColor: pageBg,
        body: Column(
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(
                16,
                MediaQuery.of(context).padding.top + 12,
                16,
                22,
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
                      'Notifikasi',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        AdminNotifController.instance.markAllAsRead(),
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Tandai dibaca',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () =>
                        AdminNotifController.instance.refresh(showLoading: true),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.refresh_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  _tab('Semua', 'semua', isDark: isDark, activeColor: bluePrimary),
                  const SizedBox(width: 8),
                  _tab(
                    'Absensi',
                    'absensi',
                    isDark: isDark,
                    activeColor: bluePrimary,
                  ),
                  const SizedBox(width: 8),
                  _tab(
                    'Pengajuan',
                    'pengajuan',
                    isDark: isDark,
                    activeColor: bluePrimary,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ValueListenableBuilder<bool>(
                valueListenable: AdminNotifController.instance.isLoading,
                builder: (context, loading, _) {
                  if (loading &&
                      AdminNotifController.instance.items.value.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  return ValueListenableBuilder<List<AdminNotifItem>>(
                    valueListenable: AdminNotifController.instance.items,
                    builder: (context, allItems, _) {
                      final visibleItems = _filter == 'semua'
                          ? allItems
                          : allItems
                                .where(
                                  (e) => _mapAdminCategory(e.category) == _filter,
                                )
                                .toList();

                      return RefreshIndicator(
                        onRefresh: () => AdminNotifController.instance.refresh(
                          showLoading: true,
                        ),
                        child: visibleItems.isEmpty
                            ? ListView(
                                children: [
                                  const SizedBox(height: 120),
                                  Center(
                                    child: Text(
                                      'Belum ada notifikasi.',
                                      style: TextStyle(color: textSecondary),
                                    ),
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  6,
                                  16,
                                  24,
                                ),
                                itemCount: visibleItems.length + 1,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, idx) {
                                  if (idx == visibleItems.length) {
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: TextButton(
                                        onPressed: () => AdminNotifController
                                            .instance
                                            .clearAll(),
                                        child: Text(
                                          'Hapus semua notifikasi',
                                          style: TextStyle(
                                            color: bluePrimary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    );
                                  }

                                  final item = visibleItems[idx];
                                  final isPengajuan =
                                      _mapAdminCategory(item.category) ==
                                      'pengajuan';
                                  final c = isPengajuan
                                      ? (isDark
                                            ? const Color(0xFF60A5FA)
                                            : const Color(0xFF1565D8))
                                      : (isDark
                                            ? const Color(0xFFFBBF24)
                                            : const Color(0xFFD97706));
                                  final bg = isPengajuan
                                      ? (isDark
                                            ? const Color(0xFF172554)
                                            : const Color(0xFFEFF6FF))
                                      : (isDark
                                            ? const Color(0xFF451A03)
                                            : const Color(0xFFFEF3C7));

                                  return Container(
                                    decoration: BoxDecoration(
                                      color: item.isUnread
                                          ? (isDark
                                                ? const Color(0xFF172554)
                                                : const Color(0xFFF0F6FF))
                                          : cardBg,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: item.isUnread
                                            ? c.withValues(alpha: 0.45)
                                            : borderColor,
                                      ),
                                    ),
                                    child: ListTile(
                                      onTap: () => _onTapAdminItem(item),
                                      leading: Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: bg,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Icon(
                                          isPengajuan
                                              ? Icons.assignment_outlined
                                              : Icons.notifications_rounded,
                                          color: c,
                                        ),
                                      ),
                                      title: Text(
                                        item.title,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary,
                                        ),
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const SizedBox(height: 3),
                                          Text(
                                            item.subtitle,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: textMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            '${item.timeLabel} · ${item.isUnread ? 'Belum dibaca' : 'Dibaca'}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: c,
                                            ),
                                          ),
                                        ],
                                      ),
                                      trailing: Icon(
                                        Icons.chevron_right_rounded,
                                        color: textSecondary,
                                      ),
                                    ),
                                  );
                                },
                              ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
        bottomNavigationBar: AdminBottomNav(currentIndex: widget.bottomNavIndex),
      );
    }

    final show = _filter == 'semua'
        ? _items
        : _items.where((e) => e['kat'] == _filter).toList();

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: pageBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: textPrimary),
        title: Text(
          'Notifikasi',
          style: TextStyle(
            color: textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _muat,
            icon: Icon(Icons.refresh_rounded, color: accentBlue),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
            child: Row(
              children: [
                _tab('Semua', 'semua', isDark: isDark, activeColor: accentBlue),
                const SizedBox(width: 8),
                _tab(
                  'Absensi',
                  'absensi',
                  isDark: isDark,
                  activeColor: accentBlue,
                ),
                const SizedBox(width: 8),
                _tab(
                  'Pengajuan',
                  'pengajuan',
                  isDark: isDark,
                  activeColor: accentBlue,
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : show.isEmpty
                ? RefreshIndicator(
                    onRefresh: _muat,
                    child: ListView(
                      children: [
                        const SizedBox(height: 120),
                        Center(
                          child: Text(
                            'Belum ada notifikasi.',
                            style: TextStyle(color: textSecondary),
                          ),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _muat,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                      itemCount: show.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final it = show[idx];
                        final id = it['id'].toString();
                        final unread = !_dibaca.contains(id);
                        final isP = it['kat'] == 'pengajuan';
                        final c = isP
                            ? (isDark
                                  ? const Color(0xFF60A5FA)
                                  : const Color(0xFF1565D8))
                            : (isDark
                                  ? const Color(0xFF4ADE80)
                                  : const Color(0xFF16A34A));
                        final bg = isP
                            ? (isDark
                                  ? const Color(0xFF172554)
                                  : const Color(0xFFEFF6FF))
                            : (isDark
                                  ? const Color(0xFF14532D)
                                  : const Color(0xFFDCFCE7));

                        return Container(
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: unread
                                  ? c.withValues(alpha: 0.45)
                                  : borderColor,
                            ),
                          ),
                          child: ListTile(
                            onTap: () => setState(() => _dibaca.add(id)),
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: bg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                isP
                                    ? Icons.verified_rounded
                                    : Icons.check_circle_rounded,
                                color: c,
                              ),
                            ),
                            title: Text(
                              it['judul'].toString(),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 3),
                                Text(
                                  it['pesan'].toString(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textMuted,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${it['waktu']} - ${it['badge']}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: c,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tab(
    String label,
    String val, {
    required bool isDark,
    required Color activeColor,
  }) {
    final act = _filter == val;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final inactiveText = isDark
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF334155);

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _filter = val),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: act ? activeColor : cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: act ? activeColor : borderColor),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: act ? Colors.white : inactiveText,
            ),
          ),
        ),
      ),
    );
  }
}