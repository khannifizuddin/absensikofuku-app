import 'package:flutter/material.dart';

import '../../services/admin_service.dart';
import '../../widgets/admin_drawer.dart';
import '../../widgets/admin_bottom_nav.dart';
import 'admin_dashboard_screen.dart';

class AdminKaryawanScreen extends StatefulWidget {
  const AdminKaryawanScreen({super.key});

  @override
  State<AdminKaryawanScreen> createState() => _AdminKaryawanScreenState();
}

class _AdminKaryawanScreenState extends State<AdminKaryawanScreen> {
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _karyawanList = [];
  List<String> _masterDepartments = [];
  String _selectedFilter = 'Semua';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadKaryawanData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadKaryawanData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await AdminService.getAllKaryawan();
      if (!mounted) return;

      if (response['success'] == true) {
        final rawList = (response['data'] as List?) ?? [];

        final List<String> fetchedDepts = [];
        try {
          final deptRes = await AdminService.getMaster('departemen');
          final deptList = (deptRes['data'] as List?) ?? [];
          for (final item in deptList) {
            if (item is Map) {
              final namaDept =
                  (item['nama'] ??
                          item['nama_departemen'] ??
                          item['name'] ??
                          '')
                      .toString()
                      .trim();
              if (namaDept.isNotEmpty) fetchedDepts.add(namaDept);
            } else if (item != null && item.toString().trim().isNotEmpty) {
              fetchedDepts.add(item.toString().trim());
            }
          }
        } catch (_) {
          // Tetap berjalan normal menggunakan data departemen dari list user
        }

        if (!mounted) return;
        setState(() {
          _karyawanList = rawList
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _masterDepartments = fetchedDepts;

          if (!_dynamicFilters.contains(_selectedFilter)) {
            _selectedFilter = 'Semua';
          }
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = response['message'] ?? 'Gagal memuat data user';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Terjadi kesalahan koneksi: $e';
        _isLoading = false;
      });
    }
  }

  String _toTitleCase(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '';
    return trimmed
        .split(RegExp(r'\s+'))
        .map(
          (w) => w.isEmpty
              ? ''
              : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  String _extractDepartemen(Map<String, dynamic> item) {
    final raw =
        item['departemen'] ??
        item['profil']?['departemen'] ??
        item['department'] ??
        item['divisi'];
    if (raw is Map) {
      return (raw['nama'] ?? raw['nama_departemen'] ?? raw['name'] ?? '')
          .toString()
          .trim();
    }
    return (raw ?? '').toString().trim();
  }

  String _extractNip(Map<String, dynamic> item) {
    return (item['nip'] ?? item['nik'] ?? item['profil']?['nip'] ?? '')
        .toString()
        .trim();
  }

  String _extractJabatan(Map<String, dynamic> item) {
    return (item['jabatan'] ?? item['profil']?['jabatan'] ?? '')
        .toString()
        .trim();
  }

  bool _isAdminUser(Map<String, dynamic> item) {
    final role = (item['role'] ?? item['peran'] ?? '').toString().toLowerCase();
    return role.contains('admin') || role.contains('super');
  }

  bool _isUserActive(Map<String, dynamic> item) {
    final status =
        item['status'] ?? item['is_active'] ?? item['profil']?['status'] ?? 1;
    if (status is bool) return status;
    if (status is num) return status == 1;
    final str = status.toString().toLowerCase();
    return str == '1' || str == 'aktif' || str == 'active' || str == 'true';
  }

  List<String> get _dynamicFilters {
    final Map<String, String> deptMap = {};

    for (final d in _masterDepartments) {
      final key = d.toLowerCase();
      if (key != 'semua' && key != 'admin' && key != 'super user') {
        deptMap.putIfAbsent(key, () => _toTitleCase(d));
      }
    }

    for (final item in _karyawanList) {
      final d = _extractDepartemen(item);
      final key = d.toLowerCase();
      if (d.isNotEmpty &&
          key != 'semua' &&
          key != 'admin' &&
          key != 'super user') {
        deptMap.putIfAbsent(key, () => _toTitleCase(d));
      }
    }

    return ['Semua', ...deptMap.values, 'Admin'];
  }

  List<Map<String, dynamic>> get _filteredKaryawanList {
    final query = _searchQuery.trim().toLowerCase();

    return _karyawanList.where((item) {
      final nama = _extractNama(item).toLowerCase();
      final username = (item['nama_pengguna'] ?? '').toString().toLowerCase();
      final email = (item['email'] ?? '').toString().toLowerCase();
      final nip = _extractNip(item).toLowerCase();
      final jabatan = _extractJabatan(item).toLowerCase();
      final departemen = _extractDepartemen(item).toLowerCase();

      final matchesSearch =
          query.isEmpty ||
          nama.contains(query) ||
          username.contains(query) ||
          email.contains(query) ||
          nip.contains(query) ||
          jabatan.contains(query) ||
          departemen.contains(query);

      if (!matchesSearch) return false;

      if (_selectedFilter == 'Semua') return true;
      if (_selectedFilter == 'Admin') return _isAdminUser(item);

      return departemen == _selectedFilter.toLowerCase();
    }).toList();
  }

  String _formatRoleOrDeptLabel(Map<String, dynamic> item) {
    final jabatan = _extractJabatan(item);
    final departemen = _toTitleCase(_extractDepartemen(item));

    if (_isAdminUser(item)) {
      if (jabatan.isNotEmpty) return jabatan;
      final role = (item['role'] ?? 'admin').toString().toLowerCase();
      if (role.contains('super')) return 'Super User';
      return departemen.isNotEmpty ? 'Admin • $departemen' : 'Admin';
    }

    if (departemen.isNotEmpty && jabatan.isNotEmpty) {
      return '$jabatan • $departemen';
    }
    if (departemen.isNotEmpty) return departemen;
    if (jabatan.isNotEmpty) return jabatan;
    return 'Karyawan';
  }

  String _formatBottomInfo(Map<String, dynamic> item) {
    final lastLogin = item['terakhir_login'] ?? item['last_login_at'];
    if (lastLogin != null && lastLogin.toString().trim().isNotEmpty) {
      return 'Terakhir login: $lastLogin';
    }
    return 'Terakhir login: Belum pernah login';
  }

  void _handleBack() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
      );
    }
  }

  void _showFormDialog({Map<String, dynamic>? karyawan}) {
    final bool isEdit = karyawan != null;
    final nameController = TextEditingController(
      text: isEdit ? (karyawan['name'] ?? karyawan['nama'] ?? '') : '',
    );
    final emailController = TextEditingController(
      text: isEdit ? (karyawan['email'] ?? '') : '',
    );
    final passwordController = TextEditingController();
    final nipController = TextEditingController(
      text: isEdit ? _extractNip(karyawan) : '',
    );
    final jabatanController = TextEditingController(
      text: isEdit ? _extractJabatan(karyawan) : '',
    );
    final departemenController = TextEditingController(
      text: isEdit ? _extractDepartemen(karyawan) : '',
    );

    String selectedRole = isEdit && _isAdminUser(karyawan)
        ? 'admin'
        : 'karyawan';
    final existingDepts = _dynamicFilters
        .where((f) => f != 'Semua' && f != 'Admin')
        .toList();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            isEdit ? 'Edit Data User' : 'Tambah User Baru',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Lengkap *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: isEdit
                        ? 'Password Baru (Opsional)'
                        : 'Password *',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nipController,
                  decoration: const InputDecoration(
                    labelText: 'NIP / NIK',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: jabatanController,
                  decoration: const InputDecoration(
                    labelText: 'Jabatan',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: departemenController,
                  decoration: const InputDecoration(
                    labelText: 'Departemen / Divisi',
                    hintText: 'Contoh: Logistic, Delivery, dll.',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (existingDepts.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: existingDepts.map((dept) {
                      return ActionChip(
                        label: Text(dept, style: const TextStyle(fontSize: 12)),
                        backgroundColor: const Color(0xFFEEF2F8),
                        side: BorderSide.none,
                        onPressed: () {
                          setDialogState(() {
                            departemenController.text = dept;
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedRole,
                  decoration: const InputDecoration(
                    labelText: 'Role / Hak Akses',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'karyawan',
                      child: Text('Karyawan'),
                    ),
                    DropdownMenuItem(value: 'admin', child: Text('Admin')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedRole = val);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F56D9),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final nama = nameController.text.trim();
                final email = emailController.text.trim();
                final password = passwordController.text.trim();

                if (nama.isEmpty ||
                    email.isEmpty ||
                    (!isEdit && password.isEmpty)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Harap lengkapi field wajib (*).'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                Navigator.pop(ctx);

                final payload = <String, dynamic>{
                  'name': nama,
                  'email': email,
                  'nip': nipController.text.trim(),
                  'jabatan': jabatanController.text.trim(),
                  'departemen': departemenController.text.trim(),
                  'role': selectedRole,
                };
                if (password.isNotEmpty) {
                  payload['password'] = password;
                }

                try {
                  final int karyawanId =
                      int.tryParse(karyawan?['id']?.toString() ?? '') ?? 0;
                  final response = isEdit
                      ? await AdminService.updateKaryawan(karyawanId, payload)
                      : await AdminService.createKaryawan(payload);

                  if (!mounted) return;
                  if (response['success'] == true) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isEdit
                              ? 'Data user berhasil diperbarui.'
                              : 'User baru berhasil ditambahkan.',
                        ),
                        backgroundColor: const Color(0xFF16A34A),
                      ),
                    );
                    _loadKaryawanData();
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          response['message'] ?? 'Gagal menyimpan data user.',
                        ),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              child: Text(isEdit ? 'Simpan Perubahan' : 'Tambah'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleStatus(Map<String, dynamic> item, bool nextActive) async {
    final int id = int.tryParse(item['id']?.toString() ?? '') ?? 0;
    if (id == 0) return;

    try {
      final response = await AdminService.updateKaryawan(id, {
        'status': nextActive ? 'aktif' : 'nonaktif',
        'is_active': nextActive ? 1 : 0,
      });
      if (!mounted) return;
      if (response['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Status user berhasil diperbarui.'),
            backgroundColor: Color(0xFF16A34A),
          ),
        );
        _loadKaryawanData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message'] ?? 'Gagal mengubah status.'),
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

  Future<void> _confirmDelete(int id, String nama) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus User'),
        content: Text('Apakah Anda yakin ingin menghapus akun "$nama"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final response = await AdminService.deleteKaryawan(id);
      if (!mounted) return;

      if (response['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User berhasil dihapus.'),
            backgroundColor: Color(0xFF16A34A),
          ),
        );
        _loadKaryawanData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message'] ?? 'Gagal menghapus user.'),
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
    final filters = _dynamicFilters;
    final filteredList = _filteredKaryawanList;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F8FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F8FF),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: _handleBack,
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Color(0xFF0F172A),
            size: 20,
          ),
        ),
        title: const Text(
          'Manajemen User',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      drawer: const AdminDrawer(currentRoute: 'karyawan'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    onPressed: () => _showFormDialog(),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text(
                      'Tambah User',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F56D9),
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shadowColor: const Color(0xFF0F56D9)
                          .withValues(alpha: 0.3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2F8),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Cari nama atau NIK...',
                      hintStyle: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 14,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: Color(0xFF475569),
                        size: 22,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(
                                Icons.clear_rounded,
                                size: 18,
                                color: Color(0xFF64748B),
                              ),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: filters.map((filter) {
                      final isSelected = _selectedFilter == filter;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedFilter = filter),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF0F56D9)
                                  : const Color(0xFFEEF2F8),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Text(
                              filter,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF334155),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                ? _buildErrorView()
                : RefreshIndicator(
                    onRefresh: _loadKaryawanData,
                    child: filteredList.isEmpty
                        ? _buildEmptyView()
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                            itemCount: filteredList.length,
                            separatorBuilder: (_, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              return _buildKaryawanCard(filteredList[index]);
                            },
                          ),
                  ),
          ),
        ],
      ),
      floatingActionButton: const AdminCenterFab(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: const AdminBottomNav(currentIndex: 1),
    );
  }

  String _extractNama(Map<String, dynamic> item) {
    final nama =
        item['profil']?['nama_lengkap'] ??
        item['profil']?['nama'] ??
        item['nama_lengkap'] ??
        item['name'] ??
        item['nama'] ??
        item['nama_pengguna'];
    final str = (nama ?? '').toString().trim();
    return str.isNotEmpty ? str : 'Karyawan';
  }

  int _extractId(Map<String, dynamic> item) {
    final rawId = item['user_id'] ?? item['id'] ?? 0;
    return int.tryParse(rawId.toString()) ?? 0;
  }

  Widget _buildKaryawanCard(Map<String, dynamic> item) {
    final int id = _extractId(item);
    final String nama = _extractNama(item);
    final String subtitleLabel = _formatRoleOrDeptLabel(item);
    final String bottomInfo = _formatBottomInfo(item);
    final bool isActive = _isUserActive(item);
    final String photoUrl =
        (item['foto'] ?? item['photo_url'] ?? item['profil']?['foto'] ?? '')
            .toString();

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 27,
            backgroundColor: const Color(0xFFE2E8F0),
            backgroundImage: photoUrl.startsWith('http')
                ? NetworkImage(photoUrl)
                : null,
            child: !photoUrl.startsWith('http')
                ? Text(
                    nama.isNotEmpty ? nama[0].toUpperCase() : 'K',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F56D9),
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nama,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitleLabel,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFE8EEF5),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isActive ? 'Aktif' : 'Nonaktif',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isActive
                              ? const Color(0xFF15803D)
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  bottomInfo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(
              Icons.more_vert_rounded,
              color: Color(0xFF1E293B),
              size: 22,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (value) {
              if (value == 'edit') {
                _showFormDialog(karyawan: item);
              } else if (value == 'toggle') {
                _toggleStatus(item, !isActive);
              } else if (value == 'delete') {
                _confirmDelete(id, nama);
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(
                      Icons.edit_rounded,
                      size: 18,
                      color: Color(0xFF0F56D9),
                    ),
                    SizedBox(width: 8),
                    Text('Edit'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'toggle',
                child: Row(
                  children: [
                    Icon(
                      isActive
                          ? Icons.block_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 18,
                      color: const Color(0xFFD97706),
                    ),
                    const SizedBox(width: 8),
                    Text(isActive ? 'Nonaktifkan' : 'Aktifkan'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_rounded,
                      size: 18,
                      color: Color(0xFFDC2626),
                    ),
                    SizedBox(width: 8),
                    Text('Hapus', style: TextStyle(color: Color(0xFFDC2626))),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyView() {
    return ListView(
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.45,
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.people_outline_rounded,
                  size: 52,
                  color: Colors.grey,
                ),
                SizedBox(height: 12),
                Text(
                  'Data user tidak ditemukan.',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 56,
              color: Colors.red,
            ),
            const SizedBox(height: 12),
            Text(_errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadKaryawanData,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F56D9),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
