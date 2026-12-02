import 'package:flutter/material.dart';

import '../../main.dart';
import '../../services/admin_service.dart';
import '../../widgets/admin_bottom_nav.dart';
import '../../widgets/admin_drawer.dart';
import 'admin_dashboard_screen.dart';

class AdminKaryawanScreen extends StatefulWidget {
  final int bottomNavIndex;

  const AdminKaryawanScreen({super.key, this.bottomNavIndex = 1});

  @override
  State<AdminKaryawanScreen> createState() => _AdminKaryawanScreenState();
}

class _AdminKaryawanScreenState extends State<AdminKaryawanScreen> {
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMessage;
  var _karyawanList = <dynamic>[];
  var _masterDepartments = <String>[];
  String _selectedDepartemen = 'Semua departemen';
  String _selectedStatus = 'Semua status';
  String _searchQuery = '';
  int _notifCount = 0;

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

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    AbsensiApp.showModernNotif(
      context,
      title: isError ? 'Terjadi Kendala' : 'Berhasil',
      message: message,
      isError: isError,
      atTop: false,
      duration: const Duration(seconds: 3),
    );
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
        final rawData = response['data'];
        final rawList = rawData is List ? rawData : const [];

        final fetchedDepts = <String>[];
        try {
          final deptRes = await AdminService.getMaster('departemen');
          final deptData = deptRes['data'];
          final deptList = deptData is List ? deptData : const [];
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
        } catch (_) {}

        int pendingNotif = 0;
        try {
          final izinRes = await AdminService.getAllIzin();
          if (izinRes['success'] == true && izinRes['data'] is List) {
            pendingNotif = (izinRes['data'] as List).whereType().where((e) {
              final st = (e['status'] ?? 'pending')
                  .toString()
                  .toLowerCase()
                  .trim();
              return st == 'pending' || st == 'menunggu';
            }).length;
          }
        } catch (_) {}

        if (!mounted) return;
        setState(() {
          _karyawanList = rawList
              .whereType()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _masterDepartments = fetchedDepts;
          _notifCount = pendingNotif;

          if (!_departemenOptions.contains(_selectedDepartemen)) {
            _selectedDepartemen = 'Semua departemen';
          }
          if (!_statusOptions.contains(_selectedStatus)) {
            _selectedStatus = 'Semua status';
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
    final rawId =
        item['user_id'] ?? item['id'] ?? item['profil']?['user_id'] ?? 0;
    return int.tryParse(rawId.toString()) ?? 0;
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

  String _extractBagian(Map<String, dynamic> item) {
    final raw =
        item['bagian'] ??
        item['profil']?['bagian'] ??
        item['jabatan'] ??
        item['profil']?['jabatan'] ??
        item['profil']?['jobdesk'] ??
        item['jobdesk'] ??
        '';
    final str = raw.toString().trim();
    if (str.isEmpty || str.toLowerCase() == 'null') return 'Operator';
    return _toTitleCase(str);
  }

  bool _isUserActive(Map<String, dynamic> item) {
    final status =
        item['status'] ?? item['is_active'] ?? item['profil']?['status'] ?? 1;
    if (status is bool) return status;
    if (status is num) return status == 1;
    final str = status.toString().toLowerCase().trim();
    return str == '1' ||
        str == 'aktif' ||
        str == 'active' ||
        str == 'true' ||
        str == 'tetap' ||
        str == 'kontrak';
  }

  String _statusDisplay(Map<String, dynamic> item) {
    return _isUserActive(item) ? 'Aktif' : 'Inaktif';
  }

  bool _isAdminUser(Map<String, dynamic> item) {
    final role = (item['role'] ?? item['peran'] ?? '').toString().toLowerCase();
    return role.contains('admin') || role.contains('super');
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

  List<String> get _departemenOptions {
    final deptMap = <String, String>{};

    for (final d in _masterDepartments) {
      final key = d.toLowerCase();
      if (key != 'semua' && key != 'semua departemen') {
        deptMap.putIfAbsent(key, () => _toTitleCase(d));
      }
    }

    for (final item in _karyawanList) {
      final mapItem = Map<String, dynamic>.from(item as Map);
      final d = _extractDepartemen(mapItem);
      final key = d.toLowerCase();
      if (d.isNotEmpty && key != 'semua' && key != 'semua departemen') {
        deptMap.putIfAbsent(key, () => _toTitleCase(d));
      }
    }

    return ['Semua departemen', ...deptMap.values];
  }

  List<String> get _statusOptions => const ['Semua status', 'Aktif', 'Inaktif'];

  List<MapEntry<int, Map<String, dynamic>>> get _filteredKaryawanEntries {
    final query = _searchQuery.trim().toLowerCase();
    final entries = <MapEntry<int, Map<String, dynamic>>>[];

    for (int i = 0; i < _karyawanList.length; i++) {
      final item = Map<String, dynamic>.from(_karyawanList[i] as Map);
      final nama = _extractNama(item).toLowerCase();
      final username = (item['nama_pengguna'] ?? '').toString().toLowerCase();
      final email = (item['email'] ?? '').toString().toLowerCase();
      final bagian = _extractBagian(item).toLowerCase();
      final departemen = _extractDepartemen(item).toLowerCase();
      final statusStr = _statusDisplay(item);

      final matchesSearch =
          query.isEmpty ||
          nama.contains(query) ||
          username.contains(query) ||
          email.contains(query) ||
          bagian.contains(query) ||
          departemen.contains(query);

      if (!matchesSearch) continue;

      final matchesDept =
          _selectedDepartemen == 'Semua departemen' ||
          departemen == _selectedDepartemen.toLowerCase();
      if (!matchesDept) continue;

      final matchesStatus =
          _selectedStatus == 'Semua status' || statusStr == _selectedStatus;
      if (!matchesStatus) continue;

      entries.add(MapEntry(i, item));
    }

    return entries;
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

  void _showTambahKaryawanSheet() {
    final nextNumber = (_karyawanList.length + 1).toString().padLeft(4, '0');
    final namaCtrl = TextEditingController();
    final usernameCtrl = TextEditingController();
    final nikCtrl = TextEditingController(text: 'TTEC-$nextNumber');
    final jabatanCtrl = TextEditingController(text: 'Operator');
    final teleponCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController(text: '123456');

    final deptList = _departemenOptions
        .where((d) => d != 'Semua departemen')
        .toList();
    String selectedDept = deptList.contains('Production')
        ? 'Production'
        : (deptList.isNotEmpty ? deptList.first : 'Logistic');

    const shiftOptions = <String>[
      'Shift Pagi (07:00–16:00)',
      'Shift Siang (16:00–00:00)',
      'Shift Malam (00:00–07:00)',
    ];
    String selectedShift = shiftOptions.first;
    String selectedStatus = 'Aktif';
    String selectedPeran = 'member';
    DateTime selectedTanggalMasuk = DateTime.now();
    bool isSubmitting = false;

    String formatTanggal(DateTime d) {
      final dd = d.day.toString().padLeft(2, '0');
      final mm = d.month.toString().padLeft(2, '0');
      return '$dd/$mm/${d.year}';
    }

    String formatTanggalApi(DateTime d) {
      final dd = d.day.toString().padLeft(2, '0');
      final mm = d.month.toString().padLeft(2, '0');
      return '${d.year}-$mm-$dd';
    }

    final isDark = AbsensiApp.isDark(context);
    final sheetBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final inputBorder = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);
    final closeBtnBg = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFF1F5F9);

    InputDecoration fieldDeco({String? hint, Widget? suffixIcon}) {
      return InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: textSecondary, fontSize: 13.5),
        suffixIcon: suffixIcon,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF1565D8), width: 1.5),
        ),
      );
    }

    Widget fieldLabel(String label) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6, top: 12),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
      );
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            final maxHeight = MediaQuery.of(ctx).size.height * 0.90;

            return Container(
              constraints: BoxConstraints(maxHeight: maxHeight),
              padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Tambah Karyawan',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      InkWell(
                        onTap: isSubmitting ? null : () => Navigator.pop(ctx),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: closeBtnBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          fieldLabel('Nama lengkap'),
                          TextField(
                            controller: namaCtrl,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: fieldDeco(
                              hint: 'Masukkan nama lengkap',
                            ),
                          ),
                          fieldLabel('Nama pengguna (username)'),
                          TextField(
                            controller: usernameCtrl,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: fieldDeco(
                              hint: 'Kosongkan untuk otomatis dari nama',
                            ),
                          ),
                          fieldLabel('NIK'),
                          TextField(
                            controller: nikCtrl,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: fieldDeco(),
                          ),
                          fieldLabel('Departemen'),
                          DropdownButtonFormField<String>(
                            initialValue: selectedDept,
                            dropdownColor: sheetBg,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: fieldDeco(),
                            items:
                                (deptList.isEmpty
                                        ? ['Production', 'Logistic']
                                        : deptList)
                                    .map(
                                      (d) => DropdownMenuItem<String>(
                                        value: d,
                                        child: Text(d),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => selectedDept = v);
                              }
                            },
                          ),
                          fieldLabel('Jabatan / Jobdesk'),
                          TextField(
                            controller: jabatanCtrl,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: fieldDeco(),
                          ),
                          fieldLabel('Shift utama'),
                          DropdownButtonFormField<String>(
                            initialValue: selectedShift,
                            dropdownColor: sheetBg,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: fieldDeco(),
                            items: shiftOptions
                                .map(
                                  (s) => DropdownMenuItem<String>(
                                    value: s,
                                    child: Text(s),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => selectedShift = v);
                              }
                            },
                          ),
                          fieldLabel('Status'),
                          DropdownButtonFormField<String>(
                            initialValue: selectedStatus,
                            dropdownColor: sheetBg,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: fieldDeco(),
                            items: const [
                              DropdownMenuItem(
                                value: 'Aktif',
                                child: Text('Aktif'),
                              ),
                              DropdownMenuItem(
                                value: 'Inaktif',
                                child: Text('Inaktif'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => selectedStatus = v);
                              }
                            },
                          ),
                          fieldLabel('Peran'),
                          DropdownButtonFormField<String>(
                            initialValue: selectedPeran,
                            dropdownColor: sheetBg,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: fieldDeco(),
                            items: const [
                              DropdownMenuItem(
                                value: 'member',
                                child: Text('Member'),
                              ),
                              DropdownMenuItem(
                                value: 'superuser',
                                child: Text('Superuser'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => selectedPeran = v);
                              }
                            },
                          ),
                          fieldLabel('Tanggal masuk'),
                          InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: selectedTanggalMasuk,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (picked != null) {
                                setModalState(
                                  () => selectedTanggalMasuk = picked,
                                );
                              }
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: InputDecorator(
                              decoration: fieldDeco(
                                suffixIcon: Icon(
                                  Icons.calendar_today_outlined,
                                  size: 18,
                                  color: textSecondary,
                                ),
                              ),
                              child: Text(
                                formatTanggal(selectedTanggalMasuk),
                                style: TextStyle(
                                  color: textPrimary,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ),
                          fieldLabel('Telepon'),
                          TextField(
                            controller: teleponCtrl,
                            keyboardType: TextInputType.phone,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: fieldDeco(hint: '08xxxxxxxxxx'),
                          ),
                          fieldLabel('Email'),
                          TextField(
                            controller: emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: fieldDeco(hint: 'nama@perusahaan.com'),
                          ),
                          fieldLabel('Kata sandi'),
                          TextField(
                            controller: passwordCtrl,
                            obscureText: true,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: fieldDeco(hint: 'Minimal 6 karakter'),
                          ),
                          const SizedBox(height: 18),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0E47C8),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final nama = namaCtrl.text.trim();
                              final kataSandi = passwordCtrl.text.trim();
                              final manualUsername = usernameCtrl.text
                                  .trim()
                                  .toLowerCase();
                              final autoUsername = nama
                                  .toLowerCase()
                                  .replaceAll(RegExp(r'[^a-z0-9_]'), '');
                              final namaPengguna = manualUsername.isNotEmpty
                                  ? manualUsername
                                  : (autoUsername.isNotEmpty
                                        ? '${autoUsername}_$nextNumber'
                                        : 'user_$nextNumber');

                              if (nama.isEmpty || kataSandi.length < 6) {
                                _showSnack(
                                  'Nama lengkap wajib diisi dan kata sandi minimal 6 karakter.',
                                  isError: true,
                                );
                                return;
                              }

                              setModalState(() => isSubmitting = true);
                              final jobdeskVal = jabatanCtrl.text.trim();
                              final payload = <String, dynamic>{
                                'nama_pengguna': namaPengguna,
                                'kata_sandi': kataSandi,
                                'peran': selectedPeran,
                                'status': selectedStatus == 'Aktif'
                                    ? 'aktif'
                                    : 'inaktif',
                                'nama_lengkap': nama,
                                'tanggal_efektif_kerja': formatTanggalApi(
                                  selectedTanggalMasuk,
                                ),
                                'jobdesk': jobdeskVal.isEmpty
                                    ? 'Operator'
                                    : jobdeskVal,
                                'departemen': selectedDept,
                              };

                              try {
                                final res = await AdminService.createKaryawan(
                                  payload,
                                );
                                if (!ctx.mounted) return;
                                Navigator.pop(ctx);
                                if (!mounted) return;
                                if (res['success'] == true) {
                                  _showSnack(
                                    'Karyawan baru berhasil ditambahkan.',
                                  );
                                  await _loadKaryawanData();
                                } else {
                                  _showSnack(
                                    res['message']?.toString() ??
                                        'Gagal menambah karyawan.',
                                    isError: true,
                                  );
                                }
                              } catch (e) {
                                if (!ctx.mounted) return;
                                setModalState(() => isSubmitting = false);
                                _showSnack('Error: $e', isError: true);
                              }
                            },
                      child: Text(
                        isSubmitting ? 'Menyimpan...' : 'Tambah Karyawan',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showFormDialog({Map<String, dynamic>? karyawan}) {
    final bool isEdit = karyawan != null;
    final nameController = TextEditingController(
      text: isEdit ? _extractNama(karyawan) : '',
    );
    final usernameController = TextEditingController(
      text: isEdit ? (karyawan['nama_pengguna'] ?? '').toString() : '',
    );
    final passwordController = TextEditingController();
    final bagianController = TextEditingController(
      text: isEdit ? _extractBagian(karyawan) : 'Operator',
    );
    final departemenController = TextEditingController(
      text: isEdit ? _extractDepartemen(karyawan) : '',
    );

    String selectedRole = isEdit && _isAdminUser(karyawan)
        ? 'superuser'
        : 'member';
    String selectedStatus = isEdit ? _statusDisplay(karyawan) : 'Aktif';

    final existingDepts = _departemenOptions
        .where((f) => f != 'Semua departemen')
        .toList();

    final isDark = AbsensiApp.isDark(context);
    final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final fieldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final chipBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFEEF2F8);

    InputDecoration dialogInputDeco(String label, {String? hintText}) {
      return InputDecoration(
        labelText: label,
        hintText: hintText,
        labelStyle: TextStyle(color: textSecondary, fontSize: 12.5),
        hintStyle: TextStyle(color: textSecondary, fontSize: 12.5),
        filled: true,
        fillColor: fieldBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 11,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: Color(0xFF1565D8), width: 1.5),
        ),
        isDense: true,
      );
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: dialogBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFF1565D8).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isEdit ? Icons.edit_rounded : Icons.person_add_alt_1_rounded,
                  color: const Color(0xFF1565D8),
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isEdit ? 'Edit Data Karyawan' : 'Tambah Karyawan Baru',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                TextField(
                  controller: nameController,
                  style: TextStyle(color: textPrimary, fontSize: 13.5),
                  decoration: dialogInputDeco('Nama Lengkap *'),
                ),
                const SizedBox(height: 11),
                TextField(
                  controller: usernameController,
                  style: TextStyle(color: textPrimary, fontSize: 13.5),
                  decoration: dialogInputDeco('Nama Pengguna (Username) *'),
                ),
                const SizedBox(height: 11),
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  style: TextStyle(color: textPrimary, fontSize: 13.5),
                  decoration: dialogInputDeco(
                    isEdit ? 'Kata Sandi Baru (Opsional)' : 'Kata Sandi *',
                  ),
                ),
                const SizedBox(height: 11),
                TextField(
                  controller: departemenController,
                  style: TextStyle(color: textPrimary, fontSize: 13.5),
                  decoration: dialogInputDeco(
                    'Departemen / Divisi',
                    hintText: 'Contoh: Logistic, Production',
                  ),
                ),
                if (existingDepts.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: existingDepts.map((dept) {
                      final activeDept =
                          departemenController.text.trim().toLowerCase() ==
                          dept.toLowerCase();
                      return ChoiceChip(
                        selected: activeDept,
                        label: Text(
                          dept,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: activeDept
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: activeDept ? Colors.white : textPrimary,
                          ),
                        ),
                        selectedColor: const Color(0xFF1565D8),
                        backgroundColor: chipBg,
                        side: BorderSide(
                          color: activeDept
                              ? const Color(0xFF1565D8)
                              : borderColor,
                        ),
                        onSelected: (_) {
                          setDialogState(() {
                            departemenController.text = dept;
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 11),
                TextField(
                  controller: bagianController,
                  style: TextStyle(color: textPrimary, fontSize: 13.5),
                  decoration: dialogInputDeco(
                    'Bagian / Jobdesk',
                    hintText: 'Contoh: Operator, Leader',
                  ),
                ),
                const SizedBox(height: 11),
                DropdownButtonFormField<String>(
                  initialValue: selectedStatus,
                  dropdownColor: dialogBg,
                  style: TextStyle(color: textPrimary, fontSize: 13.5),
                  decoration: dialogInputDeco('Status Akun'),
                  items: const [
                    DropdownMenuItem(value: 'Aktif', child: Text('Aktif')),
                    DropdownMenuItem(value: 'Inaktif', child: Text('Inaktif')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedStatus = val);
                    }
                  },
                ),
                const SizedBox(height: 11),
                DropdownButtonFormField<String>(
                  initialValue: selectedRole,
                  dropdownColor: dialogBg,
                  style: TextStyle(color: textPrimary, fontSize: 13.5),
                  decoration: dialogInputDeco('Peran / Hak Akses'),
                  items: const [
                    DropdownMenuItem(value: 'member', child: Text('Member')),
                    DropdownMenuItem(
                      value: 'superuser',
                      child: Text('Superuser'),
                    ),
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
              child: Text('Batal', style: TextStyle(color: textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1565D8),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              onPressed: () async {
                final nama = nameController.text.trim();
                final username = usernameController.text.trim().toLowerCase();
                final password = passwordController.text.trim();

                if (nama.isEmpty ||
                    username.isEmpty ||
                    (!isEdit && password.length < 6)) {
                  _showSnack(
                    isEdit ? 'Nama lengkap dan nama pengguna wajib diisi.' : 'Nama lengkap, nama pengguna, dan kata sandi (min. 6 karakter) wajib diisi.',
                    isError: true,
                  );
                  return;
                }

                if (password.isNotEmpty && password.length < 6) {
                  _showSnack(
                    'Kata sandi baru minimal 6 karakter.',
                    isError: true,
                  );
                  return;
                }

                Navigator.pop(ctx);

                final isActiveValue = selectedStatus == 'Aktif';
                final bagianVal = bagianController.text.trim();
                final payload = <String, dynamic>{
                  'nama_pengguna': username,
                  'nama_lengkap': nama,
                  'jobdesk': bagianVal,
                  'departemen': departemenController.text.trim(),
                  'status': isActiveValue ? 'aktif' : 'inaktif',
                  'is_active': isActiveValue ? 1 : 0,
                  'peran': selectedRole,
                };
                if (password.isNotEmpty) {
                  payload['kata_sandi'] = password;
                }

                try {
                  final int karyawanId = _extractId(karyawan ?? const {});
                  if (isEdit && karyawanId == 0) {
                    _showSnack('ID karyawan tidak ditemukan.', isError: true);
                    return;
                  }

                  final response = isEdit
                      ? await AdminService.updateKaryawan(karyawanId, payload)
                      : await AdminService.createKaryawan(payload);

                  if (!mounted) return;
                  if (response['success'] == true) {
                    _showSnack(
                      isEdit
                          ? 'Data karyawan berhasil diperbarui.'
                          : 'Karyawan baru berhasil ditambahkan.',
                    );
                    await _loadKaryawanData();
                  } else {
                    _showSnack(
                      response['message']?.toString() ??
                          'Gagal menyimpan data karyawan.',
                      isError: true,
                    );
                  }
                } catch (e) {
                  _showSnack('Error: $e', isError: true);
                }
              },
              child: Text(
                isEdit ? 'Simpan Perubahan' : 'Tambah',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleStatus(Map<String, dynamic> item, bool nextActive) async {
    final int id = _extractId(item);
    if (id == 0) {
      _showSnack('ID karyawan tidak ditemukan.', isError: true);
      return;
    }

    try {
      final response = await AdminService.updateKaryawan(id, {
        'status': nextActive ? 'aktif' : 'inaktif',
        'is_active': nextActive ? 1 : 0,
      });
      if (!mounted) return;
      if (response['success'] == true) {
        _showSnack(
          nextActive
              ? 'Status karyawan diaktifkan.'
              : 'Status karyawan dinonaktifkan.',
        );
        await _loadKaryawanData();
      } else {
        _showSnack(
          response['message']?.toString() ?? 'Gagal mengubah status.',
          isError: true,
        );
      }
    } catch (e) {
      _showSnack('Error: $e', isError: true);
    }
  }

  Future<void> _confirmDelete(int id, String nama) async {
    if (id == 0) {
      _showSnack('ID karyawan tidak ditemukan.', isError: true);
      return;
    }

    final isDark = AbsensiApp.isDark(context);
    final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF334155);

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: dialogBg,
        surfaceTintColor: dialogBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Hapus Karyawan',
          style: TextStyle(color: textPrimary, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus data "$nama"?',
          style: TextStyle(color: textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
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
        _showSnack('Data karyawan berhasil dihapus.');
        await _loadKaryawanData();
      } else {
        _showSnack(
          response['message']?.toString() ?? 'Gagal menghapus data.',
          isError: true,
        );
      }
    } catch (e) {
      _showSnack('Error: $e', isError: true);
    }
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
        : const Color(0xFF64748B);
    final accentBlue = isDark
        ? const Color(0xFF60A5FA)
        : const Color(0xFF1565D8);

    final deptOptions = _departemenOptions;
    final statusOptions = _statusOptions;
    final filteredEntries = _filteredKaryawanEntries;

    int activeCount = 0;
    int inactiveCount = 0;
    for (final entry in filteredEntries) {
      if (_isUserActive(entry.value)) {
        activeCount++;
      } else {
        inactiveCount++;
      }
    }

    return Scaffold(
      backgroundColor: pageBg,
      resizeToAvoidBottomInset: false,
      drawer: const AdminDrawer(currentRoute: 'karyawan'),
      body: Column(
        children: [
          _buildTopBlueHeader(context, isDark: isDark),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                ? _buildErrorView(isDark: isDark, textSecondary: textSecondary)
                : RefreshIndicator(
                    onRefresh: _loadKaryawanData,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSearchBox(
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          ),
                          const SizedBox(height: 10),
                          _buildDropdownFilterRow(
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            deptOptions: deptOptions,
                            statusOptions: statusOptions,
                          ),
                          const SizedBox(height: 14),
                          _buildSummaryStrip(
                            total: filteredEntries.length,
                            activeCount: activeCount,
                            inactiveCount: inactiveCount,
                            isDark: isDark,
                            textSecondary: textSecondary,
                          ),
                          const SizedBox(height: 10),
                          filteredEntries.isEmpty
                              ? _buildEmptyCard(
                                  cardBg: cardBg,
                                  borderColor: borderColor,
                                  textSecondary: textSecondary,
                                )
                              : _buildKaryawanListCard(
                                  entries: filteredEntries,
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

  Widget _buildSummaryStrip({
    required int total,
    required int activeCount,
    required int inactiveCount,
    required bool isDark,
    required Color textSecondary,
  }) {
    final greenFg = isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
    final greenBg = isDark ? const Color(0xFF052E16) : const Color(0xFFDCFCE7);
    final redFg = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
    final redBg = isDark ? const Color(0xFF450A0A) : const Color(0xFFFEE2E2);

    Widget miniPill(String label, int count, Color fg, Color bg) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              '$count $label',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Text(
          '$total karyawan',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: textSecondary,
          ),
        ),
        const Spacer(),
        miniPill('Aktif', activeCount, greenFg, greenBg),
        const SizedBox(width: 6),
        miniPill('Inaktif', inactiveCount, redFg, redBg),
      ],
    );
  }

  Widget _buildTopBlueHeader(BuildContext context, {required bool isDark}) {
    final topPad = MediaQuery.of(context).padding.top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(14, topPad + 10, 14, 16),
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
          InkWell(
            onTap: _handleBack,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.chevron_left_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Data Karyawan',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          InkWell(
            onTap: () {
              _showSnack('Export data karyawan sedang disiapkan...');
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.download_rounded,
                color: Colors.white,
                size: 19,
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: _showTambahKaryawanSheet,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, color: Colors.white, size: 18),
                  SizedBox(width: 4),
                  Text(
                    'Tambah',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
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

  Widget _buildSearchBox({
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: TextField(
        controller: _searchController,
        style: TextStyle(color: textPrimary, fontSize: 13),
        onChanged: (value) {
          setState(() {
            _searchQuery = value;
          });
        },
        decoration: InputDecoration(
          hintText: 'Cari nama, departemen, atau bagian',
          hintStyle: TextStyle(color: textSecondary, fontSize: 13),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: textSecondary,
            size: 20,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.clear_rounded,
                    size: 18,
                    color: textSecondary,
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
          contentPadding: const EdgeInsets.symmetric(vertical: 11),
        ),
      ),
    );
  }

  Widget _buildDropdownFilterRow({
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required List<String> deptOptions,
    required List<String> statusOptions,
  }) {
    Widget buildBox({
      required String value,
      required List<String> items,
      required ValueChanged<String?> onChanged,
    }) {
      return Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: borderColor),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: value,
            isExpanded: true,
            dropdownColor: cardBg,
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 19,
              color: textPrimary,
            ),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: textPrimary,
            ),
            items: items
                .map(
                  (e) => DropdownMenuItem<String>(
                    value: e,
                    child: Text(
                      e,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: onChanged,
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: buildBox(
            value: _selectedDepartemen,
            items: deptOptions,
            onChanged: (val) {
              if (val != null) setState(() => _selectedDepartemen = val);
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: buildBox(
            value: _selectedStatus,
            items: statusOptions,
            onChanged: (val) {
              if (val != null) setState(() => _selectedStatus = val);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildKaryawanListCard({
    required List<MapEntry<int, Map<String, dynamic>>> entries,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color accentBlue,
  }) {
    final avatarBg = isDark ? const Color(0xFF172554) : const Color(0xFFE3ECFF);
    final activeBg = isDark ? const Color(0xFF052E16) : const Color(0xFFDCFCE7);
    final activeFg = isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
    final inactiveBg = isDark
        ? const Color(0xFF450A0A)
        : const Color(0xFFFEE2E2);
    final inactiveFg = isDark
        ? const Color(0xFFF87171)
        : const Color(0xFFDC2626);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: entries.length,
        separatorBuilder: (_, _) =>
            Divider(height: 1, thickness: 1, color: borderColor),
        itemBuilder: (context, idx) {
          final entry = entries[idx];
          final item = entry.value;

          final int id = _extractId(item);
          final String nama = _extractNama(item);
          final String deptRaw = _extractDepartemen(item);
          final String dept = deptRaw.isEmpty
              ? 'Logistic'
              : _toTitleCase(deptRaw);
          final String bagian = _extractBagian(item);
          final bool isActive = _isUserActive(item);
          final bool isSuper = _isAdminUser(item);
          final String statusText = isActive ? 'Aktif' : 'Inaktif';

          final badgeBg = isActive ? activeBg : inactiveBg;
          final badgeFg = isActive ? activeFg : inactiveFg;

          return InkWell(
            onTap: () => _showFormDialog(karyawan: item),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 21,
                    backgroundColor: avatarBg,
                    child: Text(
                      _initialsFromName(nama),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: accentBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                nama,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            if (isSuper) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: accentBlue.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Admin',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: accentBlue,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '$dept · $bagian',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    constraints: const BoxConstraints(minWidth: 72),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: badgeFg,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          statusText,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: badgeFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    color: cardBg,
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: textSecondary,
                      size: 19,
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
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(
                              Icons.edit_rounded,
                              size: 18,
                              color: accentBlue,
                            ),
                            const SizedBox(width: 8),
                            Text('Edit', style: TextStyle(color: textPrimary)),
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
                              color: isActive ? inactiveFg : activeFg,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isActive ? 'Ubah Inaktif' : 'Ubah Aktif',
                              style: TextStyle(color: textPrimary),
                            ),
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
                            Text(
                              'Hapus',
                              style: TextStyle(color: Color(0xFFDC2626)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyCard({
    required Color cardBg,
    required Color borderColor,
    required Color textSecondary,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.people_outline_rounded, size: 48, color: textSecondary),
          const SizedBox(height: 10),
          Text(
            'Data karyawan tidak ditemukan.',
            style: TextStyle(color: textSecondary, fontSize: 13.5),
          ),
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
              size: 56,
              color: isDark ? const Color(0xFFF87171) : Colors.red,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(color: textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadKaryawanData,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1565D8),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
