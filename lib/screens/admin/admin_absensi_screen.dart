import 'package:flutter/material.dart';

import '../../main.dart';
import '../../services/admin_service.dart';
import 'admin_dashboard_screen.dart';
import 'admin_izin_screen.dart';
import 'admin_karyawan_screen.dart';
import 'admin_lokasi_screen.dart';

class AdminAbsensiScreen extends StatefulWidget {
  final String? initialStatus;
  final DateTime? initialDate;

  const AdminAbsensiScreen({super.key, this.initialStatus, this.initialDate});

  @override
  State<AdminAbsensiScreen> createState() => _AdminAbsensiScreenState();
}

class _AdminAbsensiScreenState extends State<AdminAbsensiScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  bool _loading = true;
  bool _savingManual = false;
  String? _error;
  late DateTime _selectedDate;
  String _selectedDept = 'Semua departemen';
  String _selectedTab = 'Hadir';
  String _query = '';
  List<Map<String, dynamic>> _items = [];
  List<String> _depts = [];
  List<Map<String, dynamic>> _masterShifts = [];
  int _notifCount = 0;

  static const List<String> _tabs = [
    'Semua',
    'Hadir',
    'Terlambat',
    'Tidak Hadir',
    'Izin/Sakit/Cuti',
    'Tanpa Keterangan',
  ];

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
    _selectedTab = _initTab(widget.initialStatus);
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _initTab(String? raw) {
    final s = (raw ?? '').toLowerCase().trim();
    if (s.isEmpty ||
        (s.contains('hadir') &&
            !s.contains('tidak') &&
            !s.contains('belum'))) {
      return 'Hadir';
    }
    if (s == 'semua' || s == 'all') return 'Semua';
    if (s.contains('telat') || s.contains('terlambat')) return 'Terlambat';
    if (s.contains('tanpa') ||
        s.contains('belum') ||
        s.contains('mangkir')) {
      return 'Tanpa Keterangan';
    }
    if (s.contains('tidak')) return 'Tidak Hadir';
    if (s.contains('izin') || s.contains('sakit') || s.contains('cuti')) {
      return 'Izin/Sakit/Cuti';
    }
    return 'Hadir';
  }

  String _fmtDisplay(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _fmtApi(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String? _ymd(dynamic raw) {
    final s = (raw ?? '').toString().trim();
    if (s.isEmpty) return null;
    final parsed = DateTime.tryParse(s);
    if (parsed != null) return _fmtApi(parsed.toLocal());
    final m = RegExp(r'^(\d{4}-\d{2}-\d{2})').firstMatch(s);
    return m?.group(1);
  }

  List<dynamic> _extractList(dynamic res) {
    if (res is List) return res;
    if (res is Map) {
      final d = res['data'];
      if (d is List) return d;
      if (d is Map && d['data'] is List) return d['data'] as List;
    }
    return const [];
  }

  dynamic _extractUserIdRaw(Map<String, dynamic> it) {
    final uid = it['pengguna_id'] ??
        it['user_id'] ??
        it['karyawan_id'] ??
        it['pengguna']?['user_id'] ??
        it['pengguna']?['id'] ??
        it['user']?['user_id'] ??
        it['user']?['id'] ??
        it['profil']?['user_id'] ??
        it['id'];
    if (uid == null) return null;
    final s = uid.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null') return null;
    return int.tryParse(s) ?? s;
  }

  dynamic _extractShiftIdRaw(Map<String, dynamic> shift) {
    final sid = shift['shift_id'] ?? shift['id'];
    if (sid == null) return null;
    final s = sid.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null') return null;
    return int.tryParse(s) ?? s;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
      await _loadData();
    }
  }

  String? _userKey(Map<String, dynamic> it, {bool isUserRecord = false}) {
    final uid = it['pengguna_id'] ??
        it['user_id'] ??
        it['karyawan_id'] ??
        it['pengguna']?['user_id'] ??
        it['pengguna']?['id'] ??
        it['user']?['user_id'] ??
        it['user']?['id'] ??
        it['profil']?['user_id'] ??
        (isUserRecord ? it['id'] : null);
    if (uid != null &&
        uid.toString().trim().isNotEmpty &&
        uid.toString() != 'null') {
      return 'id:${uid.toString().trim()}';
    }
    final nik = _nik(it).toLowerCase();
    if (nik.isNotEmpty) return 'nik:$nik';
    final nama = _nama(it).toLowerCase().trim();
    if (nama.isNotEmpty && nama != 'karyawan') return 'nama:$nama';
    return null;
  }

  String _shiftKey(Map<String, dynamic> shift) {
    final id = shift['shift_id'] ?? shift['id'];
    if (id != null &&
        id.toString().trim().isNotEmpty &&
        id.toString() != 'null') {
      return 'id:${id.toString().trim()}';
    }
    final nama = (shift['nama_shift'] ?? shift['nama'] ?? '').toString().trim();
    final jam = _extractJamMasukFromShiftObj(shift) ?? '';
    return 'name:$nama|$jam';
  }

  String _shiftLabel(Map<String, dynamic> shift) {
    final nama =
        (shift['nama_shift'] ?? shift['nama'] ?? 'Shift').toString().trim();
    final jam = _extractJamMasukFromShiftObj(shift);
    final tol = _extractToleransiFromShiftObj(shift);
    if (jam != null) {
      return '$nama ($jam · tol $tol mnt)';
    }
    return '$nama (tol $tol mnt)';
  }

  Map<String, dynamic>? _extractShiftMap(Map<String, dynamic> it) {
    if (it['jadwal'] is Map) {
      final jadwal = Map<String, dynamic>.from(it['jadwal'] as Map);
      if (jadwal['shift'] is Map) {
        return Map<String, dynamic>.from(jadwal['shift'] as Map);
      }
    }
    if (it['shift'] is Map) {
      return Map<String, dynamic>.from(it['shift'] as Map);
    }
    if (it['pengguna'] is Map && it['pengguna']['shift'] is Map) {
      return Map<String, dynamic>.from(it['pengguna']['shift'] as Map);
    }
    final shiftId = it['shift_id'] ??
        (it['jadwal'] is Map ? it['jadwal']['shift_id'] : null) ??
        (it['pengguna'] is Map ? it['pengguna']['shift_id'] : null);
    if (shiftId != null &&
        shiftId.toString().trim().isNotEmpty &&
        shiftId.toString() != 'null') {
      for (final s in _masterShifts) {
        final sid = s['shift_id'] ?? s['id'];
        if (sid != null && sid.toString() == shiftId.toString()) {
          return s;
        }
      }
    }
    return null;
  }

  int _extractToleransiFromShiftObj(Map<String, dynamic>? shift) {
    if (shift == null) return 0;
    final rawTol = shift['toleransi_menit'] ??
        shift['toleransi'] ??
        shift['batas_toleransi_menit'];
    final parsed = int.tryParse((rawTol ?? '').toString().trim());
    if (parsed != null && parsed >= 0) return parsed;
    return 0;
  }

  String? _extractJamMasukFromShiftObj(Map<String, dynamic>? shift) {
    if (shift == null) return null;
    final rawJam = shift['jam_masuk'] ?? shift['jam_mulai'];
    final s = (rawJam ?? '').toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null') return null;
    final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(s);
    if (m == null) return null;
    final h = int.tryParse(m.group(1)!);
    final min = int.tryParse(m.group(2)!);
    if (h == null || min == null) return null;
    return '${h.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}';
  }

  int _extractToleransiMenit(Map<String, dynamic> it) {
    final shift = _extractShiftMap(it);
    if (shift != null) return _extractToleransiFromShiftObj(shift);
    final rawTol = it['toleransi_menit'] ??
        it['toleransi'] ??
        it['batas_toleransi_menit'];
    final parsed = int.tryParse((rawTol ?? '').toString().trim());
    if (parsed != null && parsed >= 0) return parsed;
    return 0;
  }

  String? _extractJamMasukShift(Map<String, dynamic> it) {
    final shift = _extractShiftMap(it);
    final fromObj = _extractJamMasukFromShiftObj(shift);
    if (fromObj != null) return fromObj;
    final rawJam = it['shift_jam_masuk'] ?? it['jam_masuk_shift'];
    final s = (rawJam ?? '').toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null') return null;
    final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(s);
    if (m == null) return null;
    final h = int.tryParse(m.group(1)!);
    final min = int.tryParse(m.group(2)!);
    if (h == null || min == null) return null;
    return '${h.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> _resolveDefaultShift(Map<String, dynamic> item) {
    final found = _extractShiftMap(item);
    if (found != null) {
      final fKey = _shiftKey(found);
      for (final s in _masterShifts) {
        if (_shiftKey(s) == fKey) return s;
      }
      return found;
    }
    if (_masterShifts.isNotEmpty) {
      return _masterShifts.first;
    }
    return {
      'nama_shift': 'Pagi',
      'jam_masuk': '07:00:00',
      'toleransi_menit': 15,
    };
  }

  bool _isTerlambatByShift(Map<String, dynamic> it, String jamMasukStr) {
    final shiftJam = _extractJamMasukShift(it);
    if (shiftJam == null) return false;
    final tolMenit = _extractToleransiMenit(it);

    final sParts = shiftJam.split(':');
    final aParts = jamMasukStr.split(':');
    if (sParts.length < 2 || aParts.length < 2) return false;

    final sH = int.tryParse(sParts[0]);
    final sM = int.tryParse(sParts[1]);
    final aH = int.tryParse(aParts[0]);
    final aM = int.tryParse(aParts[1]);
    if (sH == null || sM == null || aH == null || aM == null) return false;

    final batasMenit = (sH * 60 + sM) + tolMenit;
    final datangMenit = aH * 60 + aM;
    return datangMenit > batasMenit;
  }

  bool _isTerlambatWithShiftObj(
    Map<String, dynamic> shiftObj,
    String jamMasukStr,
  ) {
    final shiftJam = _extractJamMasukFromShiftObj(shiftObj);
    if (shiftJam == null) return false;
    final tolMenit = _extractToleransiFromShiftObj(shiftObj);

    final sParts = shiftJam.split(':');
    final aParts = jamMasukStr.split(':');
    if (sParts.length < 2 || aParts.length < 2) return false;

    final sH = int.tryParse(sParts[0]);
    final sM = int.tryParse(sParts[1]);
    final aH = int.tryParse(aParts[0]);
    final aM = int.tryParse(aParts[1]);
    if (sH == null || sM == null || aH == null || aM == null) return false;

    final batasMenit = (sH * 60 + sM) + tolMenit;
    final datangMenit = aH * 60 + aM;
    return datangMenit > batasMenit;
  }

  bool _hasCheckedIn(Map<String, dynamic> it) {
    if (it['_belum_absen'] == true) return false;
    final jamMasuk =
        (it['jam_masuk'] ?? it['check_in'] ?? '').toString().trim();
    if (jamMasuk.isNotEmpty && jamMasuk.toLowerCase() != 'null') return true;
    final base = _baseStatus(it);
    return base == 'Hadir' || base == 'Terlambat';
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final target = _fmtApi(_selectedDate);
      List<dynamic> rawAbsensi = [];
      String? absensiError;

      try {
        final absRes = await AdminService.getAbsensi(tanggal: target);
        if (absRes['success'] == true) {
          rawAbsensi = _extractList(absRes);
        } else {
          absensiError =
              absRes['message']?.toString() ?? 'Gagal memuat data absensi';
          rawAbsensi = _extractList(await AdminService.getAbsensiTerbaru());
        }
      } catch (e) {
        absensiError = e.toString();
        try {
          rawAbsensi = _extractList(await AdminService.getAbsensiTerbaru());
        } catch (_) {}
      }

      final deptSet = <String>{};
      final activeKaryawan = <Map<String, dynamic>>[];
      try {
        final kar = await AdminService.getAllKaryawan();
        if (kar['success'] == true && kar['data'] is List) {
          for (final r in kar['data'] as List) {
            if (r is Map) {
              final m = Map<String, dynamic>.from(r);
              final st =
                  (m['status'] ?? 'aktif').toString().toLowerCase().trim();
              if (st == 'aktif' || st == '1' || st == 'active') {
                activeKaryawan.add(m);
              }
              final d = _dept(m);
              if (d.isNotEmpty && d != 'Umum') deptSet.add(d);
            }
          }
        }
      } catch (_) {}

      // Ambil daftar master shift via AdminService.getMaster
      final loadedShifts = <Map<String, dynamic>>[];
      try {
        final shiftRes = await AdminService.getMaster('shift');
        if (shiftRes['success'] == true) {
          for (final r in _extractList(shiftRes)) {
            if (r is Map) {
              loadedShifts.add(Map<String, dynamic>.from(r));
            }
          }
        }
      } catch (_) {}

      // Ambil jadwal shift tanggal terpilih melalui AdminService.getMaster
      final jadwalByUser = <String, Map<String, dynamic>>{};
      try {
        final jadwalRes = await AdminService.getMaster('jadwal?tanggal=$target');
        if (jadwalRes['success'] == true) {
          final rawJadwal = _extractList(jadwalRes);
          for (final r in rawJadwal) {
            if (r is Map) {
              final jMap = Map<String, dynamic>.from(r);
              final jDate = _ymd(jMap['tanggal'] ?? jMap['date']);
              if (jDate != null && jDate != target) continue;
              final key = _userKey(jMap);
              if (key != null) {
                jadwalByUser[key] = jMap;
              }
            }
          }
        }
      } catch (_) {}

      int notif = 0;
      final approvedLeaveKeys = <String>{};
      final approvedLeaveType = <String, String>{};
      final approvedLeaveData = <String, Map<String, dynamic>>{};
      try {
        final izinRes = await AdminService.getAllIzin();
        if (izinRes['success'] == true && izinRes['data'] is List) {
          for (final raw in izinRes['data'] as List) {
            if (raw is! Map) continue;
            final izin = Map<String, dynamic>.from(raw);
            final st =
                (izin['status'] ?? 'menunggu').toString().toLowerCase().trim();
            if (st == 'menunggu' || st == 'pending') notif++;

            if (st == 'disetujui' || st == 'approved' || st == 'setuju') {
              final startYmd = _ymd(
                izin['tanggal_mulai'] ?? izin['start_date'] ?? izin['tanggal'],
              );
              final endYmd =
                  _ymd(izin['tanggal_selesai'] ?? izin['end_date']) ?? startYmd;
              final inRange = startYmd != null &&
                  endYmd != null &&
                  target.compareTo(startYmd) >= 0 &&
                  target.compareTo(endYmd) <= 0;
              if (inRange) {
                final key = _userKey(izin);
                if (key != null) {
                  approvedLeaveKeys.add(key);
                  final jenis = (izin['jenis'] ??
                          izin['jenis_izin'] ??
                          izin['status_kehadiran'] ??
                          'Izin')
                      .toString()
                      .trim();
                  approvedLeaveType[key] = jenis.isEmpty ? 'Izin' : jenis;
                  approvedLeaveData[key] = izin;
                }
              }
            }
          }
        }
      } catch (_) {}

      if (!mounted) return;

      final filteredDate = rawAbsensi
          .whereType<Map>()
          .map((e) {
            final map = Map<String, dynamic>.from(e);
            final k = _userKey(map);
            if (k != null &&
                jadwalByUser.containsKey(k) &&
                map['jadwal'] == null) {
              map['jadwal'] = jadwalByUser[k];
            }
            return map;
          })
          .where((item) {
            final d =
                _ymd(item['tanggal'] ?? item['date'] ?? item['created_at']);
            return d == null || d == target;
          })
          .toList();

      if (filteredDate.isEmpty &&
          absensiError != null &&
          activeKaryawan.isEmpty) {
        setState(() {
          _error = 'Gagal memuat data absensi: $absensiError';
          _loading = false;
        });
        return;
      }

      final recordedKeys = <String>{};
      for (final item in filteredDate) {
        final k = _userKey(item);
        if (k != null) recordedKeys.add(k);
        final d = _dept(item);
        if (d.isNotEmpty && d != 'Umum') deptSet.add(d);
      }

      final merged = <Map<String, dynamic>>[...filteredDate];
      for (final kar in activeKaryawan) {
        final k = _userKey(kar, isUserRecord: true);
        if (k != null && recordedKeys.contains(k)) continue;
        final leaveStatus = k != null ? approvedLeaveType[k] : null;
        final jadwalItem = k != null ? jadwalByUser[k] : null;
        merged.add({
          ...kar,
          if (jadwalItem != null) 'jadwal': jadwalItem,
          'tanggal': target,
          'jam_masuk': null,
          'jam_keluar': null,
          'status_kehadiran': leaveStatus ?? 'tanpa_keterangan',
          'status': leaveStatus ?? 'tanpa_keterangan',
          '_belum_absen': leaveStatus == null,
        });
        if (k != null) recordedKeys.add(k);
      }

      for (final k in approvedLeaveKeys) {
        if (!recordedKeys.contains(k)) {
          final leaveItem = approvedLeaveData[k];
          merged.add({
            if (leaveItem != null) ...leaveItem,
            'nama_lengkap': leaveItem != null
                ? _nama(leaveItem)
                : (k.startsWith('nama:') ? k.substring(5) : 'Karyawan'),
            'departemen': leaveItem != null ? _dept(leaveItem) : 'Umum',
            'tanggal': target,
            'jam_masuk': null,
            'jam_keluar': null,
            'status_kehadiran': approvedLeaveType[k] ?? 'Izin',
            'status': approvedLeaveType[k] ?? 'Izin',
          });
        }
      }

      final sortedDepts = deptSet.toList()..sort();
      final opts = ['Semua departemen', ...sortedDepts];
      setState(() {
        _items = merged;
        _depts = sortedDepts;
        _masterShifts = loadedShifts;
        _notifCount = notif;
        if (!opts.contains(_selectedDept)) _selectedDept = 'Semua departemen';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat data absensi: $e';
        _loading = false;
      });
    }
  }

  Future<bool> _persistAbsenManualToServer({
    required Map<String, dynamic> targetItem,
    required Map<String, dynamic> chosenShift,
    required DateTime chosenDate,
    required String jenis,
    required String jamShort,
    required String keterangan,
    required String statusBaru,
  }) async {
    final userIdRaw = _extractUserIdRaw(targetItem);
    final shiftIdRaw = _extractShiftIdRaw(chosenShift);
    final chosenYmd = _fmtApi(chosenDate);
    final jamFull = '$jamShort:00';

    // 1. Simpan / perbarui jadwal shift untuk pengguna & tanggal terpilih jika tersedia
    if (userIdRaw != null && shiftIdRaw != null) {
      try {
        final jadwalRes = await AdminService.simpanMaster('jadwal', {
          'pengguna_id': userIdRaw,
          'shift_id': shiftIdRaw,
          'tanggal': chosenYmd,
        });
        if (jadwalRes['success'] == false) {
          throw Exception(jadwalRes['message'] ?? 'Gagal menyimpan jadwal shift');
        }
      } catch (e) {
        debugPrint('Warning simpan jadwal manual: $e');
      }
    }

    // 2. Simpan data absensi ke endpoint backend API
    final payload = <String, dynamic>{
      if (userIdRaw != null) 'pengguna_id': userIdRaw,
      if (userIdRaw != null) 'user_id': userIdRaw,
      if (shiftIdRaw != null) 'shift_id': shiftIdRaw,
      'tanggal': chosenYmd,
      'jenis': jenis.toLowerCase(),
      'jam': jamFull,
      if (jenis == 'Masuk') 'jam_masuk': jamFull,
      if (jenis != 'Masuk') 'jam_keluar': jamFull,
      if (jenis == 'Masuk') 'status_kehadiran': statusBaru,
      if (jenis == 'Masuk') 'status': statusBaru,
      if (keterangan.isNotEmpty) 'keterangan': keterangan,
    };

    AdminResult apiRes;
    try {
      apiRes = await AdminService.simpanMaster('absensi/manual', payload);
      if (apiRes['success'] == true) return true;
    } catch (_) {
      apiRes = <String, dynamic>{'success': false};
    }

    final fallbackRes = await AdminService.simpanMaster('absensi', payload);
    if (fallbackRes['success'] == true) return true;

    throw Exception(
      (fallbackRes['message'] ?? apiRes['message'])?.toString() ??
          'Server menolak penyimpanan absensi.',
    );
  }

  String _nama(Map<String, dynamic> it) {
    final v = it['pengguna']?['profil']?['nama_lengkap'] ??
        it['profil']?['nama_lengkap'] ??
        it['user']?['profil']?['nama_lengkap'] ??
        it['user']?['name'] ??
        it['nama_lengkap'] ??
        it['nama'] ??
        it['pengguna']?['nama_pengguna'] ??
        it['nama_pengguna'];
    final s = (v ?? '').toString().trim();
    return s.isNotEmpty ? s : 'Karyawan';
  }

  String _dept(Map<String, dynamic> it) {
    final v = it['pengguna']?['profil']?['departemen'] ??
        it['profil']?['departemen'] ??
        it['user']?['profil']?['departemen'] ??
        it['departemen'] ??
        it['user']?['departemen'] ??
        it['divisi'];
    if (v is Map) {
      return (v['nama'] ?? v['nama_departemen'] ?? 'Umum').toString().trim();
    }
    final s = (v ?? '').toString().trim();
    return s.isNotEmpty ? s : 'Umum';
  }

  String _nik(Map<String, dynamic> it) => (it['nik'] ??
          it['profil']?['nik'] ??
          it['pengguna']?['nama_pengguna'] ??
          it['nama_pengguna'] ??
          '')
      .toString()
      .trim();

  String _baseStatus(Map<String, dynamic> it) {
    final r = (it['status_kehadiran'] ?? it['status'] ?? '')
        .toString()
        .toLowerCase()
        .trim();
    if (r.contains('telat') ||
        r.contains('terlambat') ||
        r.contains('late')) {
      return 'Terlambat';
    }
    if (r.contains('izin') ||
        r.contains('sakit') ||
        r.contains('cuti') ||
        r.contains('leave')) {
      return 'Izin/Sakit/Cuti';
    }
    if (it['_belum_absen'] == true ||
        r.isEmpty ||
        r.contains('tanpa') ||
        r.contains('belum') ||
        r.contains('alpha') ||
        r.contains('mangkir') ||
        r.contains('tidak')) {
      return 'Tanpa Keterangan';
    }
    return 'Hadir';
  }

  bool _matchesTab(Map<String, dynamic> it, String tab) {
    final base = _baseStatus(it);
    switch (tab) {
      case 'Semua':
        return true;
      case 'Hadir':
        return base == 'Hadir';
      case 'Terlambat':
        return base == 'Terlambat';
      case 'Izin/Sakit/Cuti':
        return base == 'Izin/Sakit/Cuti';
      case 'Tanpa Keterangan':
        return base == 'Tanpa Keterangan';
      case 'Tidak Hadir':
        return base == 'Tanpa Keterangan' || base == 'Izin/Sakit/Cuti';
      default:
        return true;
    }
  }

  String _badgeLabel(Map<String, dynamic> it) {
    if (it['_belum_absen'] == true) return 'Belum Hadir';
    final base = _baseStatus(it);
    if (base == 'Izin/Sakit/Cuti') {
      final r =
          (it['status_kehadiran'] ?? it['status'] ?? 'Izin').toString().trim();
      return r.isEmpty
          ? 'Izin'
          : '${r[0].toUpperCase()}${r.substring(1).toLowerCase()}';
    }
    return base;
  }

  String _jam(Map<String, dynamic> it) {
    String shortT(dynamic raw) {
      final s = (raw ?? '').toString().trim();
      if (s.isEmpty || s.toLowerCase() == 'null') return '--:--';
      final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(s);
      if (m != null) {
        return '${m.group(1)!.padLeft(2, '0')}:${m.group(2)}';
      }
      return '--:--';
    }

    final masuk = (it['jam_masuk'] ?? it['check_in'] ?? '').toString().trim();
    final keluar =
        (it['jam_keluar'] ?? it['jam_pulang'] ?? it['check_out'] ?? '')
            .toString()
            .trim();
    return 'Masuk ${shortT(masuk)} · Pulang ${shortT(keluar)}';
  }

  String _initials(String name) {
    final p =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (p.isEmpty) return 'KR';
    if (p.length == 1) {
      return p[0].substring(0, p[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${p[0][0]}${p[1][0]}'.toUpperCase();
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _query.trim().toLowerCase();
    return _items.where((it) {
      final n = _nama(it).toLowerCase();
      final d = _dept(it);
      final k = _nik(it).toLowerCase();
      final okQ = q.isEmpty ||
          n.contains(q) ||
          k.contains(q) ||
          d.toLowerCase().contains(q);
      final okD = _selectedDept == 'Semua departemen' ||
          d.toLowerCase() == _selectedDept.toLowerCase();
      final okT = _matchesTab(it, _selectedTab);
      return okQ && okD && okT;
    }).toList();
  }

  List<Map<String, dynamic>> get _belumMasukCandidates {
    return _items.where((it) => !_hasCheckedIn(it)).toList();
  }

  void _openKoreksi(Map<String, dynamic> it) {
    final isDark = AbsensiApp.isDark(context);
    final sheetBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final primary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final secondary =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    String st;
    final base = _baseStatus(it);
    if (base == 'Tanpa Keterangan') {
      st = 'tanpa_keterangan';
    } else if (base == 'Izin/Sakit/Cuti') {
      final raw = _badgeLabel(it).toLowerCase();
      st = ['izin', 'sakit', 'cuti'].contains(raw) ? raw : 'izin';
    } else {
      st = base.toLowerCase();
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSt) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Koreksi Absensi · ${_nama(it)}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${_dept(it)} · ${_jam(it)}',
                style: TextStyle(fontSize: 12.5, color: secondary),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: st,
                dropdownColor: sheetBg,
                style: TextStyle(color: primary, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Status Kehadiran',
                  labelStyle: TextStyle(color: secondary),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(value: 'hadir', child: Text('Hadir')),
                  DropdownMenuItem(
                    value: 'terlambat',
                    child: Text('Terlambat'),
                  ),
                  DropdownMenuItem(value: 'izin', child: Text('Izin')),
                  DropdownMenuItem(value: 'sakit', child: Text('Sakit')),
                  DropdownMenuItem(value: 'cuti', child: Text('Cuti')),
                  DropdownMenuItem(
                    value: 'tanpa_keterangan',
                    child: Text('Tanpa Keterangan'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setSt(() => st = v);
                },
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1565D8),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    if (!mounted) return;
                    final label =
                        st == 'tanpa_keterangan' ? 'Tanpa Keterangan' : st;
                    setState(() {
                      it['status_kehadiran'] = st;
                      it['status'] = st;
                      it['_belum_absen'] = st == 'tanpa_keterangan';
                    });
                    AbsensiApp.showModernNotif(
                      this.context,
                      title: 'Koreksi Disimpan',
                      message: '${_nama(it)} diperbarui menjadi $label.',
                      isError: false,
                      atTop: false,
                    );
                  },
                  child: const Text('Simpan Koreksi'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAbsenManual() async {
    if (_savingManual) return;
    final candidates = _belumMasukCandidates;
    if (candidates.isEmpty) {
      AbsensiApp.showModernNotif(
        context,
        title: 'Semua Sudah Absen Masuk',
        message: 'Tidak ada karyawan yang belum masuk absen pada tanggal ini.',
        isError: false,
        atTop: false,
      );
      return;
    }

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AbsenManualSheet(
        candidates: candidates,
        masterShifts: _masterShifts,
        initialDate: _selectedDate,
        fmtDisplay: _fmtDisplay,
        namaBuilder: _nama,
        deptBuilder: _dept,
        resolveDefaultShiftBuilder: _resolveDefaultShift,
        shiftKeyBuilder: _shiftKey,
        shiftLabelBuilder: _shiftLabel,
        shiftJamBuilder: _extractJamMasukFromShiftObj,
        toleransiObjBuilder: _extractToleransiFromShiftObj,
        isTerlambatShiftObjBuilder: _isTerlambatWithShiftObj,
      ),
    );
    if (result == null || !mounted) return;

    final targetItem = result['item'] as Map<String, dynamic>;
    final chosenShift = result['shift'] as Map<String, dynamic>;
    final chosenDate = result['tanggal'] as DateTime;
    final jenis = (result['jenis'] ?? 'Masuk').toString();
    final jamShort = (result['jam'] ?? '').toString();
    final keterangan = (result['keterangan'] ?? '').toString().trim();
    final jamFull = '$jamShort:00';
    final chosenYmd = _fmtApi(chosenDate);

    final isLate = _extractJamMasukFromShiftObj(chosenShift) != null
        ? _isTerlambatWithShiftObj(chosenShift, jamShort)
        : _isTerlambatByShift(targetItem, jamShort);
    final statusBaru = isLate ? 'terlambat' : 'hadir';

    setState(() => _savingManual = true);
    try {
      await _persistAbsenManualToServer(
        targetItem: targetItem,
        chosenShift: chosenShift,
        chosenDate: chosenDate,
        jenis: jenis,
        jamShort: jamShort,
        keterangan: keterangan,
        statusBaru: statusBaru,
      );

      if (!mounted) return;
      setState(() {
        _selectedDate = chosenDate;
        _savingManual = false;
      });
      await _loadData();

      if (!mounted) return;
      final statusAkhir = isLate ? 'Terlambat' : 'Hadir';
      AbsensiApp.showModernNotif(
        context,
        title: 'Absen Manual Tersimpan',
        message:
            '${_nama(targetItem)} (${_fmtDisplay(chosenDate)} · $jenis $jamShort) · $statusAkhir.',
        isError: false,
        atTop: false,
      );
    } catch (e) {
      if (!mounted) return;
      // Fallback update lokal jika endpoint khusus absen manual belum tersedia di backend
      setState(() {
        _selectedDate = chosenDate;
        _savingManual = false;
        targetItem['tanggal'] = chosenYmd;
        targetItem['shift'] = chosenShift;
        if (targetItem['jadwal'] is Map) {
          final jMap = Map<String, dynamic>.from(targetItem['jadwal'] as Map);
          jMap['shift'] = chosenShift;
          targetItem['jadwal'] = jMap;
        } else {
          targetItem['jadwal'] = {'shift': chosenShift};
        }

        if (jenis == 'Masuk') {
          targetItem['jam_masuk'] = jamFull;
          targetItem['_belum_absen'] = false;
          targetItem['status_kehadiran'] = statusBaru;
          targetItem['status'] = statusBaru;
        } else {
          targetItem['jam_keluar'] = jamFull;
        }
        if (keterangan.isNotEmpty) {
          targetItem['keterangan'] = keterangan;
        }
      });

      AbsensiApp.showModernNotif(
        context,
        title: 'Tersimpan Sementara (Lokal)',
        message:
            'Endpoint server belum merespons ($e). Data tampil di sesi ini saja.',
        isError: true,
        atTop: false,
      );
    }
  }

  void _back() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final bg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF3F6FB);
    final card = isDark ? const Color(0xFF1E293B) : Colors.white;
    final border = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final primary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final secondary =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const blue = Color(0xFF1565D8);

    int hadir = 0, telat = 0, izin = 0, tanpaKet = 0;
    for (final it in _items) {
      switch (_baseStatus(it)) {
        case 'Hadir':
          hadir++;
          break;
        case 'Terlambat':
          telat++;
          break;
        case 'Izin/Sakit/Cuti':
          izin++;
          break;
        default:
          tanpaKet++;
      }
    }
    final tidakHadirTotal = tanpaKet + izin;
    final deptOpts = ['Semua departemen', ..._depts];
    final list = _filtered;

    return Scaffold(
      backgroundColor: bg,
      resizeToAvoidBottomInset: false,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.of(context).padding.top + 12,
              16,
              18,
            ),
            decoration: const BoxDecoration(
              gradient:
                  LinearGradient(colors: [Color(0xFF0A49C4), Color(0xFF1A66E8)]),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: Row(
              children: [
                InkWell(
                  onTap: _back,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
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
                    'Data Absensi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                InkWell(
                  onTap: _loadData,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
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
                  onTap: _openAbsenManual,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_savingManual)
                          const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        else
                          const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        const SizedBox(width: 4),
                        const Text(
                          'Absen Manual',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 46,
                                color: isDark
                                    ? const Color(0xFFF87171)
                                    : const Color(0xFFDC2626),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style:
                                    TextStyle(color: secondary, fontSize: 13.5),
                              ),
                              const SizedBox(height: 14),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: blue,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: _loadData,
                                child: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: InkWell(
                                      onTap: _pickDate,
                                      borderRadius: BorderRadius.circular(14),
                                      child: Container(
                                        height: 46,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        decoration: BoxDecoration(
                                          color: card,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(color: border),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              _fmtDisplay(_selectedDate),
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                                color: primary,
                                              ),
                                            ),
                                            Icon(
                                              Icons.calendar_today_outlined,
                                              size: 18,
                                              color: secondary,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Container(
                                      height: 46,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: card,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: border),
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<String>(
                                          value: deptOpts.contains(_selectedDept)
                                              ? _selectedDept
                                              : 'Semua departemen',
                                          isExpanded: true,
                                          dropdownColor: card,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: primary,
                                          ),
                                          items: deptOpts
                                              .map(
                                                (d) => DropdownMenuItem(
                                                  value: d,
                                                  child: Text(
                                                    d,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                          onChanged: (v) {
                                            if (v != null) {
                                              setState(() => _selectedDept = v);
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  _stat(
                                    hadir,
                                    'Hadir',
                                    const Color(0xFF10B981),
                                    card,
                                    border,
                                    primary,
                                    secondary,
                                    () => setState(() => _selectedTab = 'Hadir'),
                                  ),
                                  const SizedBox(width: 8),
                                  _stat(
                                    telat,
                                    'Telat',
                                    const Color(0xFFF59E0B),
                                    card,
                                    border,
                                    primary,
                                    secondary,
                                    () => setState(
                                      () => _selectedTab = 'Terlambat',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _stat(
                                    izin,
                                    'Izin dll.',
                                    const Color(0xFF6366F1),
                                    card,
                                    border,
                                    primary,
                                    secondary,
                                    () => setState(
                                      () => _selectedTab = 'Izin/Sakit/Cuti',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _stat(
                                    tidakHadirTotal,
                                    'Belum',
                                    const Color(0xFFEF4444),
                                    card,
                                    border,
                                    primary,
                                    secondary,
                                    () => setState(
                                      () => _selectedTab = 'Tidak Hadir',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Container(
                                height: 46,
                                decoration: BoxDecoration(
                                  color: card,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: border),
                                ),
                                child: TextField(
                                  controller: _searchCtrl,
                                  onChanged: (v) => setState(() => _query = v),
                                  style:
                                      TextStyle(color: primary, fontSize: 13.5),
                                  decoration: InputDecoration(
                                    hintText: 'Cari nama atau NIK',
                                    hintStyle: TextStyle(
                                      color: secondary,
                                      fontSize: 13.5,
                                    ),
                                    prefixIcon: Icon(
                                      Icons.search_rounded,
                                      color: secondary,
                                      size: 20,
                                    ),
                                    suffixIcon: _query.isNotEmpty
                                        ? IconButton(
                                            icon: Icon(
                                              Icons.close_rounded,
                                              color: secondary,
                                              size: 18,
                                            ),
                                            onPressed: () {
                                              _searchCtrl.clear();
                                              setState(() => _query = '');
                                            },
                                          )
                                        : null,
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: _tabs.map((t) {
                                    final act = _selectedTab == t;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(24),
                                        onTap: () =>
                                            setState(() => _selectedTab = t),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 9,
                                          ),
                                          decoration: BoxDecoration(
                                            color: act ? blue : card,
                                            borderRadius:
                                                BorderRadius.circular(24),
                                            border: Border.all(
                                              color: act ? blue : border,
                                            ),
                                          ),
                                          child: Text(
                                            t,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  act ? Colors.white : primary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                '${list.length} data · ketuk baris untuk koreksi',
                                style: TextStyle(
                                    fontSize: 12.5, color: secondary),
                              ),
                              const SizedBox(height: 10),
                              if (list.isEmpty)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: card,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: border),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Belum ada data absensi untuk filter ini.',
                                      style: TextStyle(
                                          color: secondary, fontSize: 13),
                                    ),
                                  ),
                                )
                              else
                                Container(
                                  decoration: BoxDecoration(
                                    color: card,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: border),
                                  ),
                                  child: ListView.separated(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    itemCount: list.length,
                                    separatorBuilder: (_, _) => Divider(
                                      height: 1,
                                      indent: 70,
                                      color: border,
                                    ),
                                    itemBuilder: (context, idx) {
                                      final it = list[idx];
                                      final n = _nama(it);
                                      final d = _dept(it);
                                      final base = _baseStatus(it);
                                      final lbl = _badgeLabel(it);
                                      final late = base == 'Terlambat';
                                      final absent = base == 'Tanpa Keterangan';
                                      final leave = base == 'Izin/Sakit/Cuti';
                                      final pillBg = late
                                          ? (isDark
                                              ? const Color(0xFF451A03)
                                              : const Color(0xFFFEF3C7))
                                          : absent
                                              ? (isDark
                                                  ? const Color(0xFF450A0A)
                                                  : const Color(0xFFFEE2E2))
                                              : leave
                                                  ? (isDark
                                                      ? const Color(0xFF1E1B4B)
                                                      : const Color(0xFFE0E7FF))
                                                  : (isDark
                                                      ? const Color(0xFF14532D)
                                                      : const Color(
                                                          0xFFDCFCE7));
                                      final pillFg = late
                                          ? (isDark
                                              ? const Color(0xFFFBBF24)
                                              : const Color(0xFFB45309))
                                          : absent
                                              ? (isDark
                                                  ? const Color(0xFFF87171)
                                                  : const Color(0xFFDC2626))
                                              : leave
                                                  ? (isDark
                                                      ? const Color(0xFFA5B4FC)
                                                      : const Color(0xFF4338CA))
                                                  : (isDark
                                                      ? const Color(0xFF4ADE80)
                                                      : const Color(
                                                          0xFF16A34A));
                                      final pillIcon = late
                                          ? Icons.schedule_rounded
                                          : absent
                                              ? Icons.cancel_outlined
                                              : leave
                                                  ? Icons.event_note_rounded
                                                  : Icons.check_circle_outline;

                                      return ListTile(
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 6,
                                        ),
                                        onTap: () => _openKoreksi(it),
                                        leading: CircleAvatar(
                                          radius: 21,
                                          backgroundColor: isDark
                                              ? const Color(0xFF172554)
                                              : const Color(0xFFE6EEFF),
                                          child: Text(
                                            _initials(n),
                                            style: TextStyle(
                                              color: isDark
                                                  ? const Color(0xFF93C5FD)
                                                  : const Color(0xFF1D4ED8),
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                        title: Text(
                                          n,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                            color: primary,
                                          ),
                                        ),
                                        subtitle: Text(
                                          '$d\n${_jam(it)}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: secondary,
                                            height: 1.35,
                                          ),
                                        ),
                                        isThreeLine: true,
                                        trailing: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: pillBg,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                pillIcon,
                                                size: 14,
                                                color: pillFg,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                lbl,
                                                style: TextStyle(
                                                  color: pillFg,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: card,
          border: Border(top: BorderSide(color: border)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              _nav(
                Icons.home_rounded,
                'Dashboard',
                true,
                isDark ? const Color(0xFF60A5FA) : blue,
                secondary,
                () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AdminDashboardScreen(),
                  ),
                ),
              ),
              _nav(
                Icons.bar_chart_rounded,
                'Monitoring',
                false,
                isDark ? const Color(0xFF60A5FA) : blue,
                secondary,
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminLokasiScreen()),
                ),
              ),
              _nav(
                Icons.notifications_rounded,
                'Notifikasi',
                false,
                isDark ? const Color(0xFF60A5FA) : blue,
                secondary,
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminIzinScreen()),
                ),
                badge: _notifCount,
              ),
              _nav(
                Icons.settings_rounded,
                'Pengaturan',
                false,
                isDark ? const Color(0xFF60A5FA) : blue,
                secondary,
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AdminKaryawanScreen(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(
    int count,
    String label,
    Color dot,
    Color card,
    Color border,
    Color primary,
    Color secondary,
    VoidCallback onTap,
  ) =>
      Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: dot,
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: secondary),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

  Widget _nav(
    IconData icon,
    String label,
    bool sel,
    Color active,
    Color idle,
    VoidCallback onTap, {
    int badge = 0,
  }) =>
      Expanded(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(icon, size: 22, color: sel ? active : idle),
                    if (badge > 0)
                      Positioned(
                        right: -7,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4.5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$badge',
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
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                    color: sel ? active : idle,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _AbsenManualSheet extends StatefulWidget {
  final List<Map<String, dynamic>> candidates;
  final List<Map<String, dynamic>> masterShifts;
  final DateTime initialDate;
  final String Function(DateTime) fmtDisplay;
  final String Function(Map<String, dynamic>) namaBuilder;
  final String Function(Map<String, dynamic>) deptBuilder;
  final Map<String, dynamic> Function(Map<String, dynamic>)
      resolveDefaultShiftBuilder;
  final String Function(Map<String, dynamic>) shiftKeyBuilder;
  final String Function(Map<String, dynamic>) shiftLabelBuilder;
  final String? Function(Map<String, dynamic>) shiftJamBuilder;
  final int Function(Map<String, dynamic>) toleransiObjBuilder;
  final bool Function(Map<String, dynamic>, String) isTerlambatShiftObjBuilder;

  const _AbsenManualSheet({
    required this.candidates,
    required this.masterShifts,
    required this.initialDate,
    required this.fmtDisplay,
    required this.namaBuilder,
    required this.deptBuilder,
    required this.resolveDefaultShiftBuilder,
    required this.shiftKeyBuilder,
    required this.shiftLabelBuilder,
    required this.shiftJamBuilder,
    required this.toleransiObjBuilder,
    required this.isTerlambatShiftObjBuilder,
  });

  @override
  State<_AbsenManualSheet> createState() => _AbsenManualSheetState();
}

class _AbsenManualSheetState extends State<_AbsenManualSheet> {
  late Map<String, dynamic> _selectedItem;
  late Map<String, dynamic> _selectedShift;
  late DateTime _tanggalAbsen;
  String _jenisAbsen = 'Masuk';
  late final TextEditingController _jamCtrl;
  late final TextEditingController _ketCtrl;
  String? _jamError;

  @override
  void initState() {
    super.initState();
    _selectedItem = widget.candidates.first;
    _tanggalAbsen = widget.initialDate;
    _selectedShift = widget.resolveDefaultShiftBuilder(_selectedItem);
    final now = TimeOfDay.now();
    final jamNow =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    _jamCtrl = TextEditingController(text: jamNow);
    _ketCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _jamCtrl.dispose();
    _ketCtrl.dispose();
    super.dispose();
  }

  String? _normalizeJamInput(String raw) {
    final s = raw.trim();
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(s);
    if (m == null) return null;
    final h = int.tryParse(m.group(1)!);
    final min = int.tryParse(m.group(2)!);
    if (h == null || min == null || h < 0 || h > 23 || min < 0 || min > 59) {
      return null;
    }
    return '${h.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}';
  }

  Future<void> _pickTanggalAbsen() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggalAbsen,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _tanggalAbsen = picked);
    }
  }

  Future<void> _pickTime() async {
    final norm = _normalizeJamInput(_jamCtrl.text);
    final parts = (norm ?? '08:00').split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 8,
      minute: int.tryParse(parts[1]) ?? 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    setState(() {
      _jamError = null;
      _jamCtrl.text =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    });
  }

  List<Map<String, dynamic>> get _shiftOptions {
    final opts = <Map<String, dynamic>>[];
    final seen = <String>{};

    void addIfNew(Map<String, dynamic> s) {
      final k = widget.shiftKeyBuilder(s);
      if (seen.add(k)) opts.add(s);
    }

    for (final s in widget.masterShifts) {
      addIfNew(s);
    }
    addIfNew(_selectedShift);
    return opts;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final sheetBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final fieldFill = isDark ? const Color(0xFF0F172A) : Colors.white;
    final borderCol =
        isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);
    final primary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final secondary =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const blueBtn = Color(0xFF1565D8);

    final shiftOpts = _shiftOptions;
    final currentKey = widget.shiftKeyBuilder(_selectedShift);
    final activeShift = shiftOpts.firstWhere(
      (s) => widget.shiftKeyBuilder(s) == currentKey,
      orElse: () => _selectedShift,
    );

    final shiftJam = widget.shiftJamBuilder(activeShift);
    final toleransiMenit = widget.toleransiObjBuilder(activeShift);
    final normJam = _normalizeJamInput(_jamCtrl.text);
    final previewLate = normJam != null &&
        widget.isTerlambatShiftObjBuilder(activeShift, normJam);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Absen Manual (hari ini)',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF334155)
                            : const Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Karyawan',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<Map<String, dynamic>>(
                initialValue: _selectedItem,
                isExpanded: true,
                dropdownColor: sheetBg,
                style: TextStyle(color: primary, fontSize: 14),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: fieldFill,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderCol),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: blueBtn, width: 1.5),
                  ),
                ),
                items: widget.candidates.map((item) {
                  final nama = widget.namaBuilder(item);
                  final dept = widget.deptBuilder(item);
                  return DropdownMenuItem<Map<String, dynamic>>(
                    value: item,
                    child: Text(
                      '$nama · $dept (belum masuk)',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _selectedItem = val;
                      _selectedShift = widget.resolveDefaultShiftBuilder(val);
                    });
                  }
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Shift',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: widget.shiftKeyBuilder(activeShift),
                          isExpanded: true,
                          dropdownColor: sheetBg,
                          style: TextStyle(color: primary, fontSize: 14),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: fieldFill,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: borderCol),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: blueBtn, width: 1.5),
                            ),
                          ),
                          items: shiftOpts.map((s) {
                            final k = widget.shiftKeyBuilder(s);
                            return DropdownMenuItem<String>(
                              value: k,
                              child: Text(
                                widget.shiftLabelBuilder(s),
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val == null) return;
                            final found = shiftOpts.firstWhere(
                              (s) => widget.shiftKeyBuilder(s) == val,
                              orElse: () => activeShift,
                            );
                            setState(() => _selectedShift = found);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tanggal',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: _pickTanggalAbsen,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: fieldFill,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderCol),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  widget.fmtDisplay(_tanggalAbsen),
                                  style: TextStyle(
                                    color: primary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Icon(
                                  Icons.calendar_today_outlined,
                                  size: 18,
                                  color: primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Jenis absen',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _jenisAbsen,
                isExpanded: true,
                dropdownColor: sheetBg,
                style: TextStyle(color: primary, fontSize: 14),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: fieldFill,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderCol),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: blueBtn, width: 1.5),
                  ),
                ),
                items: const [
                  DropdownMenuItem(value: 'Masuk', child: Text('Masuk')),
                  DropdownMenuItem(value: 'Pulang', child: Text('Pulang')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _jenisAbsen = val);
                },
              ),
              const SizedBox(height: 14),
              Text(
                'Jam',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _jamCtrl,
                style: TextStyle(color: primary, fontSize: 14),
                onChanged: (_) {
                  if (_jamError != null) setState(() => _jamError = null);
                  setState(() {});
                },
                decoration: InputDecoration(
                  hintText: 'HH:mm',
                  errorText: _jamError,
                  filled: true,
                  fillColor: fieldFill,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      Icons.access_time_rounded,
                      size: 20,
                      color: primary,
                    ),
                    onPressed: _pickTime,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderCol),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: blueBtn, width: 1.5),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFDC2626)),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Color(0xFFDC2626),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Keterangan (opsional)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _ketCtrl,
                style: TextStyle(color: primary, fontSize: 14),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: fieldFill,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderCol),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: blueBtn, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _jenisAbsen == 'Masuk'
                    ? 'Status terlambat dihitung otomatis dari jam shift${shiftJam != null ? ' ($shiftJam)' : ''} ditambah toleransi $toleransiMenit menit${normJam != null ? ' (perkiraan: ${previewLate ? 'Terlambat' : 'Hadir'})' : ''}.'
                    : 'Toleransi keterlambatan shift: $toleransiMenit menit.',
                style: TextStyle(fontSize: 12, color: secondary),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: blueBtn,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    final norm = _normalizeJamInput(_jamCtrl.text);
                    if (norm == null) {
                      setState(() => _jamError = 'Format jam harus HH:mm');
                      return;
                    }
                    Navigator.pop(context, {
                      'item': _selectedItem,
                      'shift': activeShift,
                      'tanggal': _tanggalAbsen,
                      'jenis': _jenisAbsen,
                      'jam': norm,
                      'keterangan': _ketCtrl.text.trim(),
                    });
                  },
                  child: const Text(
                    'Simpan Absen',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}