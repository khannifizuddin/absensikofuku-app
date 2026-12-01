import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../config/api_config.dart';
import '../main.dart';
import '../services/absensi_service.dart';
import '../services/auth_service.dart';
import '../widgets/rekap_absensi_section.dart';
import 'absen_camera_screen.dart';
import 'notifikasi_screen.dart';
import 'pengajuan_screen.dart';
import 'profil_screen.dart';
import 'riwayat_screen.dart';

typedef DataMap = Map<String, dynamic>;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  bool _isLoading = true;
  int _rekapRefreshKey = 0;
  int _fotoVersion = 0;
  DateTime _bulanRekap = DateTime.now();

  DataMap? _user;
  DataMap? _hariIni;
  Uint8List? _fotoBytes;

  DataMap? _extractUser(dynamic raw) {
    if (raw is! Map) return null;
    final map = DataMap.from(raw);
    if (map['user'] is Map) return DataMap.from(map['user'] as Map);
    if (map['pengguna'] is Map) return DataMap.from(map['pengguna'] as Map);
    if (map['data'] is Map) {
      final inner = DataMap.from(map['data'] as Map);
      if (inner['user'] is Map) return DataMap.from(inner['user'] as Map);
      if (inner['pengguna'] is Map) {
        return DataMap.from(inner['pengguna'] as Map);
      }
      return inner;
    }
    return map;
  }

  Future<void> _fetchFotoBytes(DataMap? user) async {
    if (user == null) return;
    final profil = (user['profil'] ?? user['profil_pengguna']) as Map?;
    final rawFoto =
        (profil?['foto_profil'] ??
                profil?['foto'] ??
                user['foto_profil'] ??
                user['foto'] ??
                '')
            .toString()
            .trim();

    if (rawFoto.isEmpty || rawFoto == 'null') {
      if (mounted && _fotoBytes != null) {
        setState(() => _fotoBytes = null);
      }
      return;
    }

    final fileName = rawFoto.split('/').last;
    final url =
        '${ApiConfig.baseUrl}/foto-profil/$fileName?t=${DateTime.now().millisecondsSinceEpoch}';

    try {
      final res = await http.get(
        Uri.parse(url),
        headers: await AuthService.authHeaders(isJson: false),
      );
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty && mounted) {
        setState(() {
          _fotoBytes = res.bodyBytes;
          _fotoVersion++;
        });
      }
    } catch (e) {
      debugPrint('Gagal memuat foto profil di Beranda: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _muatDataBeranda();
  }

  Future<void> _muatDataBeranda() async {
    setState(() {
      _isLoading = true;
      _rekapRefreshKey++;
    });

    final savedUser = await AuthService.getSavedUser();
    if (mounted && savedUser != null) {
      final parsedLocal = _extractUser(savedUser);
      setState(() => _user = parsedLocal);
      await _fetchFotoBytes(parsedLocal);
    }

    try {
      final resProfil = await AbsensiService.getProfil();
      final resHariIni = await AbsensiService.getHariIni();

      if (!mounted) return;
      DataMap? latestUser = _user;
      setState(() {
        if (resProfil['success'] == true) {
          final parsed = _extractUser(resProfil['data'] ?? resProfil);
          if (parsed != null) {
            _user = parsed;
            latestUser = parsed;
          }
        }
        if (resHariIni['success'] == true && resHariIni['data'] is Map) {
          _hariIni = DataMap.from(resHariIni['data'] as Map);
        }
      });
      await _fetchFotoBytes(latestUser);
    } catch (_) {
      // Tetap gunakan data lokal jika gagal memuat ulang
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pilihBulanRekap() async {
    final now = DateTime.now();
    final isDark = AbsensiApp.isDark(context);
    final sheetBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final borderColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final cardIdleBg = isDark
        ? const Color(0xFF0F172A)
        : const Color(0xFFF8FAFC);

    final List<DateTime> daftarBulan = List.generate(
      12,
      (i) => DateTime(now.year, now.month - i, 1),
    );

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetCtx).size.height * 0.68,
          ),
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A0F172A),
                blurRadius: 24,
                offset: Offset(0, -6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF475569)
                      : const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 14, 12),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1E3A8A).withValues(alpha: 0.45)
                            : const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF3B82F6).withValues(alpha: 0.4)
                              : const Color(0xFFBFDBFE),
                        ),
                      ),
                      child: const Icon(
                        Icons.calendar_month_rounded,
                        color: Color(0xFF3B82F6),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pilih Bulan Rekap',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Ringkasan kehadiran bulanan karyawan',
                            style: TextStyle(
                              fontSize: 12,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        if (mounted) {
                          setState(() {
                            _bulanRekap = DateTime(now.year, now.month, 1);
                            _rekapRefreshKey++;
                          });
                        }
                        Navigator.pop(sheetCtx);
                      },
                      icon: const Icon(Icons.today_rounded, size: 16),
                      label: const Text(
                        'Bulan Ini',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF3B82F6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderColor),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
                  itemCount: daftarBulan.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final dt = daftarBulan[index];
                    final isSelected =
                        dt.year == _bulanRekap.year &&
                        dt.month == _bulanRekap.month;
                    final isCurrentMonth =
                        dt.year == now.year && dt.month == now.month;
                    final label = DateFormat('MMMM yyyy', 'id_ID').format(dt);

                    return Material(
                      color: isSelected
                          ? (isDark
                                ? const Color(0xFF1D4ED8)
                                      .withValues(alpha: 0.25)
                                : const Color(0xFFEFF6FF))
                          : cardIdleBg,
                      borderRadius: BorderRadius.circular(15),
                      child: InkWell(
                        onTap: () {
                          if (mounted) {
                            setState(() {
                              _bulanRekap = dt;
                              _rekapRefreshKey++;
                            });
                          }
                          Navigator.pop(sheetCtx);
                        },
                        borderRadius: BorderRadius.circular(15),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFF3B82F6)
                                  : borderColor,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                        color: isSelected
                                            ? (isDark
                                                  ? const Color(0xFF60A5FA)
                                                  : const Color(0xFF1565D8))
                                            : textPrimary,
                                      ),
                                    ),
                                    if (isCurrentMonth) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? const Color(0xFF16A34A)
                                                    .withValues(alpha: 0.22)
                                              : const Color(0xFFDCFCE7),
                                          borderRadius: BorderRadius.circular(
                                            99,
                                          ),
                                        ),
                                        child: Text(
                                          'Aktif',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? const Color(0xFF4ADE80)
                                                : const Color(0xFF15803D),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (isSelected)
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF1565D8),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.check_rounded,
                                    color: Colors.white,
                                    size: 15,
                                  ),
                                )
                              else
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: textSecondary,
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Membuka layar Live Kamera Selfie + Deteksi Radius GPS
  Future<void> _prosesAbsen(String tipe) async {
    final result = await Navigator.push<DataMap>(
      context,
      MaterialPageRoute(builder: (_) => AbsenCameraScreen(tipe: tipe)),
    );

    if (!mounted) return;
    if (result != null && result['success'] == true) {
      _tampilkanPesan(result['message'] ?? 'Absensi $tipe berhasil!');
      await _muatDataBeranda();
    }
  }

  void _tampilkanPesan(String pesan, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(pesan),
        backgroundColor: isError
            ? Colors.red.shade600
            : const Color(0xFF16A34A),
      ),
    );
  }

  Widget _buildAvatarInitial(String namaLengkap) {
    return Text(
      namaLengkap.isNotEmpty ? namaLengkap[0].toUpperCase() : 'K',
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w800,
        fontSize: 17,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final pageBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final notifCardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final notifBorder = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final navBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final unselectedNav = isDark
        ? const Color(0xFF64748B)
        : const Color(0xFF94A3B8);

    final profil = (_user?['profil'] ?? _user?['profil_pengguna']) as Map?;
    final namaLengkap =
        (profil?['nama_lengkap'] ??
                _user?['nama_lengkap'] ??
                _user?['nama_pengguna'] ??
                'Karyawan')
            .toString();

    final absensi = _hariIni?['absensi'] as Map?;
    final jadwal = _hariIni?['jadwal'] as Map?;
    final shift = jadwal?['shift'] as Map?;

    final jamMasuk = absensi?['jam_masuk']?.toString();
    final jamKeluar = absensi?['jam_keluar']?.toString();
    final sudahMasuk = jamMasuk != null && jamMasuk.isNotEmpty;
    final sudahKeluar = jamKeluar != null && jamKeluar.isNotEmpty;

    final tanggalSekarang = DateFormat(
      'EEEE, dd MMM yyyy',
      'id_ID',
    ).format(DateTime.now());

    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        child: _selectedIndex == 0
            ? RefreshIndicator(
                onRefresh: _muatDataBeranda,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 500),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Header Sapaan & Avatar
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Halo,\n$namaLengkap 👋',
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: textPrimary,
                                        height: 1.22,
                                        letterSpacing: -0.4,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Semangat bekerja hari ini!',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: textSecondary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Material(
                                color: notifCardBg,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(color: notifBorder),
                                ),
                                child: InkWell(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const NotifikasiScreen(),
                                      ),
                                    ).then((_) {
                                      if (mounted) _muatDataBeranda();
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(14),
                                  child: SizedBox(
                                    width: 42,
                                    height: 42,
                                    child: Icon(
                                      Icons.notifications_none_rounded,
                                      color: isDark
                                          ? const Color(0xFF60A5FA)
                                          : const Color(0xFF1565D8),
                                      size: 22,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              GestureDetector(
                                onTap: () => setState(() => _selectedIndex = 3),
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isDark
                                          ? const Color(0xFF60A5FA)
                                          : const Color(0xFF1565D8),
                                      width: 1.8,
                                    ),
                                  ),
                                  child: CircleAvatar(
                                    radius: 21,
                                    backgroundColor: const Color(0xFF1565D8),
                                    child: _fotoBytes != null
                                        ? ClipOval(
                                            child: Image.memory(
                                              _fotoBytes!,
                                              key: ValueKey(
                                                'home_avatar_$_fotoVersion',
                                              ),
                                              width: 42,
                                              height: 42,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  _buildAvatarInitial(
                                                    namaLengkap,
                                                  ),
                                            ),
                                          )
                                        : _buildAvatarInitial(namaLengkap),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // 2. Kartu Biru Jadwal & Status Hari Ini
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFF1D4ED8),
                                  Color(0xFF1565D8),
                                  Color(0xFF2563EB),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x2E1565D8),
                                  blurRadius: 20,
                                  offset: Offset(0, 8),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Stack(
                                children: [
                                  Positioned(
                                    right: -24,
                                    top: -24,
                                    child: Container(
                                      width: 110,
                                      height: 110,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.white.withValues(
                                          alpha: 0.08,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(18),
                                    child: Column(
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: Colors.white.withValues(
                                                  alpha: 0.18,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(13),
                                              ),
                                              child: const Icon(
                                                Icons.calendar_today_rounded,
                                                color: Colors.white,
                                                size: 22,
                                              ),
                                            ),
                                            const SizedBox(width: 14),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    'Hari Ini',
                                                    style: TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    tanggalSekarang,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 15.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: -0.2,
                                                    ),
                                                  ),
                                                  if (shift != null) ...[
                                                    const SizedBox(height: 3),
                                                    Text(
                                                      'Shift ${shift['nama_shift']} (${AbsensiService.formatJamMenit(shift['jam_masuk'])} - ${AbsensiService.formatJamMenit(shift['jam_keluar'])})',
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            const Icon(
                                              Icons.chevron_right_rounded,
                                              color: Colors.white70,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 16),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 11,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.14,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              15,
                                            ),
                                            border: Border.all(
                                              color: Colors.white.withValues(
                                                alpha: 0.18,
                                              ),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceAround,
                                            children: [
                                              _buildInfoJam(
                                                'Jam Masuk',
                                                sudahMasuk
                                                    ? AbsensiService.formatJamMenit(
                                                        jamMasuk,
                                                      )
                                                    : '--:--',
                                              ),
                                              Container(
                                                width: 1,
                                                height: 28,
                                                color: Colors.white24,
                                              ),
                                              _buildInfoJam(
                                                'Jam Keluar',
                                                sudahKeluar
                                                    ? AbsensiService.formatJamMenit(
                                                        jamKeluar,
                                                      )
                                                    : '--:--',
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // 3. Dua Tombol Besar: Absen Masuk & Absen Keluar
                          Row(
                            children: [
                              Expanded(
                                child: _buildTombolAbsen(
                                  label: 'Absen\nMasuk',
                                  icon: Icons.login_rounded,
                                  bgColor: isDark
                                      ? const Color(0xFF14532D)
                                      : const Color(0xFFE6F6EC),
                                  accentColor: isDark
                                      ? const Color(0xFF4ADE80)
                                      : const Color(0xFF16A34A),
                                  isDark: isDark,
                                  aktif: !sudahMasuk && !_isLoading,
                                  onTap: () => _prosesAbsen('masuk'),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: _buildTombolAbsen(
                                  label: 'Absen\nKeluar',
                                  icon: Icons.logout_rounded,
                                  bgColor: isDark
                                      ? const Color(0xFF7F1D1D)
                                      : const Color(0xFFFDECEC),
                                  accentColor: isDark
                                      ? const Color(0xFFF87171)
                                      : const Color(0xFFDC2626),
                                  isDark: isDark,
                                  aktif:
                                      sudahMasuk && !sudahKeluar && !_isLoading,
                                  onTap: () => _prosesAbsen('keluar'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // 4. Rekap Absensi
                          RekapAbsensiSection(
                            key: ValueKey(
                              'rekap_${_rekapRefreshKey}_${_bulanRekap.year}_${_bulanRekap.month}',
                            ),
                            onLihatSelengkapnya: () =>
                                setState(() => _selectedIndex = 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            : _buildTabLainnya(_selectedIndex),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (idx) async {
          setState(() => _selectedIndex = idx);
          if (idx == 0) {
            final resProfil = await AbsensiService.getProfil();
            if (!mounted) return;
            if (resProfil['success'] == true) {
              final parsed = _extractUser(resProfil['data'] ?? resProfil);
              if (parsed != null) {
                setState(() => _user = parsed);
                await _fetchFotoBytes(parsed);
                return;
              }
            }
            await _fetchFotoBytes(_user);
          }
        },
        backgroundColor: navBg,
        elevation: 8,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: isDark
            ? const Color(0xFF60A5FA)
            : const Color(0xFF1565D8),
        unselectedItemColor: unselectedNav,
        selectedFontSize: 12,
        unselectedFontSize: 12,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history_outlined),
            activeIcon: Icon(Icons.history_rounded),
            label: 'Riwayat',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_outlined),
            activeIcon: Icon(Icons.assignment_rounded),
            label: 'Pengajuan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            activeIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  Widget _buildInfoJam(String label, String waktu) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          waktu,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildTombolAbsen({
    required String label,
    required IconData icon,
    required Color bgColor,
    required Color accentColor,
    required bool isDark,
    required bool aktif,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: aktif
              ? accentColor.withValues(alpha: 0.28)
              : Colors.transparent,
        ),
        boxShadow: aktif
            ? [
                BoxShadow(
                  color: accentColor.withValues(alpha: 0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: aktif ? onTap : null,
          borderRadius: BorderRadius.circular(18),
          child: Opacity(
            opacity: aktif ? 1.0 : 0.45,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
              child: Column(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.25)
                          : Colors.white.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(icon, color: accentColor, size: 24),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: accentColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      height: 1.22,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabLainnya(int index) {
    if (index == 1) return const RiwayatScreen();
    if (index == 2) return const PengajuanScreen();
    return const ProfilScreen();
  }
}
