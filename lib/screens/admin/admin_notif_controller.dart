import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../services/admin_service.dart';

class AdminNotifItem {
  final String id;
  final String title;
  final String subtitle;
  final String timeLabel;
  final String category;
  final bool isUnread;

  const AdminNotifItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.timeLabel,
    required this.category,
    required this.isUnread,
  });

  AdminNotifItem copyWith({bool? isUnread}) {
    return AdminNotifItem(
      id: id,
      title: title,
      subtitle: subtitle,
      timeLabel: timeLabel,
      category: category,
      isUnread: isUnread ?? this.isUnread,
    );
  }
}

class AdminNotifController {
  AdminNotifController._();

  static final AdminNotifController instance = AdminNotifController._();

  final ValueNotifier<List<AdminNotifItem>> items =
      ValueNotifier<List<AdminNotifItem>>(const []);
  final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);
  final ValueNotifier<bool> isLoading = ValueNotifier<bool>(false);

  final Set<String> _readIds = <String>{};
  final Set<String> _dismissedIds = <String>{};

  Timer? _pollTimer;
  bool _isRefreshing = false;

  void startPolling({
    Duration interval = const Duration(seconds: 15),
  }) {
    _pollTimer?.cancel();
    refresh();
    _pollTimer = Timer.periodic(interval, (_) => refresh());
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> refresh({bool showLoading = false}) async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    if (showLoading) isLoading.value = true;

    try {
      final results = await Future.wait([
        _safeGetIzin(),
        _safeGetAbsensi(),
      ]);
      final built = <AdminNotifItem>[];

      for (final raw in results[0]) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        final status = (map['status'] ?? 'menunggu')
            .toString()
            .toLowerCase()
            .trim();
        if (status != 'menunggu' && status != 'pending') continue;

        final izinId =
            (map['izin_id'] ?? map['id'] ?? map['pengguna_id'] ?? '').toString();
        final id = 'izin_$izinId';
        if (_dismissedIds.contains(id)) continue;

        final jenisRaw = (map['jenis_izin'] ?? 'izin').toString();
        final jenisLabel = jenisRaw == 'dinas_luar'
            ? 'dinas luar'
            : jenisRaw.replaceAll('_', ' ');
        built.add(
          AdminNotifItem(
            id: id,
            title: 'Pengajuan izin baru',
            subtitle:
                '${_extractNama(map)} mengajukan $jenisLabel, menunggu persetujuan.',
            timeLabel: _extractDateOrTime(
              map['tgl_mulai'] ?? map['created_at'],
            ),
            category: 'izin',
            isUnread: !_readIds.contains(id),
          ),
        );
      }

      for (final raw in results[1]) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        final status = (map['status_kehadiran'] ?? map['status'] ?? '')
            .toString()
            .toLowerCase()
            .trim();
        if (status != 'terlambat') continue;

        final absenId =
            (map['absensi_id'] ??
                    map['id'] ??
                    '${map['pengguna_id'] ?? ''}_${map['tanggal'] ?? ''}_${map['jam_masuk'] ?? ''}')
                .toString();
        final id = 'terlambat_$absenId';
        if (_dismissedIds.contains(id)) continue;

        final jamMasuk = _extractJam(map['jam_masuk'] ?? map['created_at']);
        final dept = _extractDept(map);
        final deptText = dept.isNotEmpty ? ' ($dept)' : '';
        built.add(
          AdminNotifItem(
            id: id,
            title: 'Karyawan terlambat',
            subtitle: '${_extractNama(map)}$deptText absen masuk pukul $jamMasuk.',
            timeLabel: jamMasuk,
            category: 'terlambat',
            isUnread: !_readIds.contains(id),
          ),
        );
      }

      items.value = built;
      unreadCount.value = built.where((item) => item.isUnread).length;
    } catch (_) {
      // Keep the previous state if a refresh fails.
    } finally {
      _isRefreshing = false;
      if (showLoading) isLoading.value = false;
    }
  }

  void markAsRead(String id) {
    _readIds.add(id);
    final updated = items.value
        .map((item) => item.id == id ? item.copyWith(isUnread: false) : item)
        .toList();
    items.value = updated;
    unreadCount.value = updated.where((item) => item.isUnread).length;
  }

  void markAllAsRead() {
    for (final item in items.value) {
      _readIds.add(item.id);
    }
    final updated =
        items.value.map((item) => item.copyWith(isUnread: false)).toList();
    items.value = updated;
    unreadCount.value = 0;
  }

  void dismissItem(String id) {
    _dismissedIds.add(id);
    final updated = items.value.where((item) => item.id != id).toList();
    items.value = updated;
    unreadCount.value = updated.where((item) => item.isUnread).length;
  }

  void clearAll() {
    for (final item in items.value) {
      _dismissedIds.add(item.id);
    }
    items.value = const [];
    unreadCount.value = 0;
  }

  static Future<List<dynamic>> _safeGetIzin() async {
    try {
      final result = await AdminService.getIzin();
      final list = result['list'] ?? result['data'];
      return list is List ? list : const [];
    } catch (_) {
      return const [];
    }
  }

  static Future<List<dynamic>> _safeGetAbsensi() async {
    try {
      final result = await AdminService.getAbsensi();
      final list = result['list'] ?? result['data'];
      return list is List ? list : const [];
    } catch (_) {
      return const [];
    }
  }

  static String _extractNama(Map<String, dynamic> map) {
    return (map['pengguna']?['profil']?['nama_lengkap'] ??
            map['pengguna']?['nama_pengguna'] ??
            map['profil']?['nama_lengkap'] ??
            map['nama_lengkap'] ??
            map['nama'] ??
            'Karyawan')
        .toString();
  }

  static String _extractDept(Map<String, dynamic> map) {
    final raw =
        map['pengguna']?['profil']?['departemen'] ??
        map['profil']?['departemen'] ??
        map['departemen'] ??
        '';
    if (raw is Map) {
      return (raw['nama'] ?? raw['nama_departemen'] ?? '').toString();
    }
    return raw.toString();
  }

  static String _extractJam(dynamic raw) {
    final value = (raw ?? '').toString().trim();
    if (value.isEmpty) return '--:--';
    final match = RegExp(r'(\d{2}:\d{2})').firstMatch(value);
    return match?.group(1) ?? value;
  }

  static String _extractDateOrTime(dynamic raw) {
    final value = (raw ?? '').toString().trim();
    if (value.isEmpty) return 'Baru saja';
    final match = RegExp(r'^(\d{4}-\d{2}-\d{2})').firstMatch(value);
    return match?.group(1) ?? value;
  }
}
