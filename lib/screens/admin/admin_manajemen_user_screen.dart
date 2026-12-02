import 'package:flutter/material.dart';

import '../../main.dart';
import '../../services/admin_service.dart';
import '../../widgets/admin_bottom_nav.dart';

class AdminManajemenUserScreen extends StatefulWidget {
  final int bottomNavIndex;

  const AdminManajemenUserScreen({super.key, this.bottomNavIndex = 0});

  @override
  State<AdminManajemenUserScreen> createState() =>
      _AdminManajemenUserScreenState();
}

class _AdminManajemenUserScreenState extends State<AdminManajemenUserScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  int _tabIndex = 0; // 0: Pengguna, 1: Hak Akses

  List<Map<String, dynamic>> _users = [];
  List<String> _rolesFromApi = [];
  final Map<String, Map<String, bool>> _permissions = {};
  int _notifCount = 0;

  static const List<String> _menuKeys = [
    'Data Karyawan',
    'Data Absensi',
    'Rekap Absensi',
    'Jadwal Kerja',
    'Manajemen User',
    'Pengajuan Izin',
    'Departemen',
    'Laporan',
  ];

  @override
  void initState() {
    super.initState();
    _loadUsersAndRoles();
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

  String _formatRoleLabel(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return 'Admin';
    final lower = clean.toLowerCase();
    if (lower == 'admin' || lower == 'administrator' || lower == 'superuser') {
      return 'Admin';
    }
    return clean[0].toUpperCase() + clean.substring(1);
  }

  bool _isActiveStatus(Map<String, dynamic> u) {
    final status = (u['status'] ?? u['is_active'] ?? u['aktif'] ?? 'aktif')
        .toString()
        .toLowerCase()
        .trim();
    return status == 'aktif' ||
        status == 'active' ||
        status == '1' ||
        status == 'true';
  }

  Future<void> _loadUsersAndRoles() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      List<Map<String, dynamic>> usersList = [];
      for (final endpoint in ['users', 'user', 'pengguna']) {
        try {
          final res = await AdminService.getMaster(endpoint);
          final parsed = _extractList(res)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          if (parsed.isNotEmpty) {
            usersList = parsed;
            break;
          }
        } catch (_) {}
      }

      if (usersList.isEmpty) {
        final kRes = await AdminService.getAllKaryawan();
        usersList = _extractList(kRes)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      final Set<String> distinctRoles = {};
      for (final u in usersList) {
        final rRaw =
            (u['role'] ??
                    u['hak_akses'] ??
                    u['level'] ??
                    u['profil']?['jabatan'] ??
                    '')
                .toString()
                .trim();
        if (rRaw.isNotEmpty) {
          distinctRoles.add(_formatRoleLabel(rRaw));
        }
      }

      try {
        final roleRes = await AdminService.getMaster('roles');
        for (final item in _extractList(roleRes)) {
          if (item is Map) {
            final name = (item['name'] ?? item['nama'] ?? item['role'] ?? '')
                .toString()
                .trim();
            if (name.isNotEmpty) distinctRoles.add(_formatRoleLabel(name));
          } else if (item != null && item.toString().trim().isNotEmpty) {
            distinctRoles.add(_formatRoleLabel(item.toString()));
          }
        }
      } catch (_) {}

      final rolesList = distinctRoles.toList();
      if (rolesList.isEmpty) {
        rolesList.add('Admin');
      }

      for (final menu in _menuKeys) {
        _permissions.putIfAbsent(menu, () => <String, bool>{});
        for (final role in rolesList) {
          _permissions[menu]!.putIfAbsent(role, () => true);
        }
      }

      try {
        final permRes = await AdminService.getMaster('hak-akses');
        for (final item in _extractList(permRes)) {
          if (item is Map) {
            final menu = (item['menu'] ?? item['nama_menu'] ?? '').toString();
            final role = _formatRoleLabel((item['role'] ?? '').toString());
            final allowed = item['allowed'] == true ||
                item['is_allowed'] == true ||
                item['aktif'] == true ||
                item['allowed']?.toString() == '1';
            if (_permissions.containsKey(menu) && rolesList.contains(role)) {
              _permissions[menu]![role] = allowed;
            }
          }
        }
      } catch (_) {}

      int pendingIzin = 0;
      try {
        final izRes = await AdminService.getAllIzin();
        pendingIzin = _extractList(izRes).whereType<Map>().where((e) {
          final st = (e['status'] ?? 'pending').toString().toLowerCase().trim();
          return st == 'pending' || st == 'menunggu';
        }).length;
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _users = usersList;
        _rolesFromApi = rolesList;
        _notifCount = pendingIzin;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat manajemen user: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleUserStatus(Map<String, dynamic> user) async {
    final currentActive = _isActiveStatus(user);
    final nextStatus = currentActive ? 'nonaktif' : 'aktif';
    final id = user['id'];

    setState(() {
      user['status'] = nextStatus;
    });

    if (id == null) return;
    try {
      for (final path in ['users/$id', 'user/$id']) {
        final res = await AdminService.updateMaster(path, {'status': nextStatus});
        if (res['success'] == true) break;
      }
    } catch (_) {}
  }

  Future<void> _openTambahUserDialog() async {
    final namaCtrl = TextEditingController();
    final usernameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    final roleOptions = _rolesFromApi.isNotEmpty ? _rolesFromApi : ['Admin'];
    String selectedRole = roleOptions.first.toLowerCase();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah User'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: namaCtrl,
                decoration: const InputDecoration(labelText: 'Nama Lengkap'),
              ),
              TextField(
                controller: usernameCtrl,
                decoration: const InputDecoration(labelText: 'Username'),
              ),
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              TextField(
                controller: passwordCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: selectedRole,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Role'),
                items: roleOptions
                    .map(
                      (r) => DropdownMenuItem<String>(
                        value: r.toLowerCase(),
                        child: Text(r),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) selectedRole = v;
                },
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
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved != true) return;

    final payload = {
      'name': namaCtrl.text.trim(),
      'nama_lengkap': namaCtrl.text.trim(),
      'username': usernameCtrl.text.trim(),
      'email': emailCtrl.text.trim(),
      'password': passwordCtrl.text,
      'role': selectedRole,
      'status': 'aktif',
    };

    try {
      for (final path in ['users', 'user']) {
        final res = await AdminService.createMaster(path, payload);
        if (res['success'] == true) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('User berhasil ditambahkan.')),
          );
          _loadUsersAndRoles();
          return;
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'US';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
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
                    'Manajemen User',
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
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE8EEF7),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: ['Pengguna', 'Hak Akses'].asMap().entries.map((entry) {
                final idx = entry.key;
                final label = entry.value;
                final active = _tabIndex == idx;
                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _tabIndex = idx),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: active ? cardBg : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            color: active ? bluePrimary : textSecondary,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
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
                    onRefresh: _loadUsersAndRoles,
                    child: _tabIndex == 0
                        ? _buildUsersTab(
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                            bluePrimary: bluePrimary,
                          )
                        : _buildHakAksesTab(
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                            bluePrimary: bluePrimary,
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

  Widget _buildUsersTab({
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color bluePrimary,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              for (int i = 0; i < _users.length; i++) ...[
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
                          _initials(
                            (_users[i]['name'] ??
                                    _users[i]['nama_lengkap'] ??
                                    _users[i]['nama'] ??
                                    'User')
                                .toString(),
                          ),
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
                              (_users[i]['name'] ??
                                      _users[i]['nama_lengkap'] ??
                                      _users[i]['nama'] ??
                                      'User')
                                  .toString(),
                              style: TextStyle(
                                color: textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 15.5,
                              ),
                            ),
                            Text(
                              '@${(_users[i]['username'] ?? _users[i]['email'] ?? 'user').toString().split('@').first} · ${_formatRoleLabel((_users[i]['role'] ?? _users[i]['hak_akses'] ?? 'Admin').toString())}',
                              style: TextStyle(
                                color: textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              '${_isActiveStatus(_users[i]) ? 'Aktif' : 'Nonaktif'} · ketuk untuk ubah',
                              style: TextStyle(
                                color: textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _isActiveStatus(_users[i]),
                        activeTrackColor: bluePrimary,
                        onChanged: (_) => _toggleUserStatus(_users[i]),
                      ),
                    ],
                  ),
                ),
                if (i < _users.length - 1)
                  Divider(height: 1, color: borderColor),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            onPressed: _openTambahUserDialog,
            icon: const Icon(Icons.add_rounded),
            label: const Text(
              'Tambah User',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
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
      ],
    );
  }

  Widget _buildHakAksesTab({
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color bluePrimary,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(
          'Atur menu yang boleh dibuka tiap peran sesuai data sistem.',
          style: TextStyle(color: textSecondary, fontSize: 13.5),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AbsensiApp.isDark(context)
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFF1F5F9),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(18),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        'Menu',
                        style: TextStyle(
                          color: textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    for (final role in _rolesFromApi)
                      Expanded(
                        flex: 2,
                        child: Center(
                          child: Text(
                            role,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              for (int i = 0; i < _menuKeys.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          _menuKeys[i],
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      for (final role in _rolesFromApi)
                        Expanded(
                          flex: 2,
                          child: Center(
                            child: Switch(
                              value: _permissions[_menuKeys[i]]?[role] ?? true,
                              activeTrackColor: bluePrimary,
                              onChanged: (val) {
                                setState(() {
                                  _permissions[_menuKeys[i]]![role] = val;
                                });
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (i < _menuKeys.length - 1)
                  Divider(height: 1, color: borderColor),
              ],
            ],
          ),
        ),
      ],
    );
  }
}