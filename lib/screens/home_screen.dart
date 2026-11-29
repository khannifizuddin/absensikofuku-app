import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/absensi_service.dart';
import '../services/auth_service.dart';
import 'absen_camera_screen.dart';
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

  DataMap? _user;
  DataMap? _hariIni;

  DataMap? _extractUser(dynamic raw) {
    if (raw is! Map) return null;
    final map = DataMap.from(raw);
    if (map['user'] is Map) return DataMap.from(map['user'] as Map);
    if (map['pengguna'] is Map) return DataMap.from(map['pengguna'] as Map);
    return map;
  }

  @override
  void initState() {
    super.initState();
    _muatDataBeranda();
  }

  Future<void> _muatDataBeranda() async {
    setState(() => _isLoading = true);
    final savedUser = await AuthService.getSavedUser();
    if (mounted) {
      setState(() => _user = _extractUser(savedUser));
    }

    try {
      final resProfil = await AbsensiService.getProfil();
      final resHariIni = await AbsensiService.getHariIni();

      if (!mounted) return;
      setState(() {
        if (resProfil['success'] == true) {
          final parsed = _extractUser(resProfil['data']);
          if (parsed != null) _user = parsed;
        }
        if (resHariIni['success'] == true && resHariIni['data'] is Map) {
          _hariIni = DataMap.from(resHariIni['data'] as Map);
        }
      });
    } catch (_) {
      // Tetap gunakan data lokal jika gagal memuat ulang
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Membuka layar Live Kamera Selfie + Deteksi Radius GPS
  Future<void> _prosesAbsen(String tipe) async {
    final result = await Navigator.push<DataMap>(
      context,
      MaterialPageRoute(
        builder: (_) => AbsenCameraScreen(tipe: tipe),
      ),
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
        content: Text(pesan),
        backgroundColor: isError ? Colors.red.shade600 : const Color(0xFF16A34A),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profil = (_user?['profil'] ?? _user?['profil_pengguna']) as Map?;
    final namaLengkap = (profil?['nama_lengkap'] ??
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

    final tanggalSekarang = DateFormat('EEEE, dd MMM yyyy').format(DateTime.now());

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      body: SafeArea(
        child: _selectedIndex == 0
            ? RefreshIndicator(
                onRefresh: _muatDataBeranda,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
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
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F172A),
                                        height: 1.25,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Semangat bekerja hari ini!',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: _muatDataBeranda,
                                icon: const Icon(
                                  Icons.notifications_none_rounded,
                                  color: Color(0xFF1565D8),
                                  size: 26,
                                ),
                              ),
                              const SizedBox(width: 4),
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: const Color(0xFF1565D8),
                                child: Text(
                                  namaLengkap.isNotEmpty
                                      ? namaLengkap[0].toUpperCase()
                                      : 'K',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // 2. Kartu Biru Jadwal & Status Hari Ini
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF1557B0), Color(0xFF2176E5)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x261565D8),
                                  blurRadius: 14,
                                  offset: Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.calendar_today_rounded,
                                        color: Colors.white,
                                        size: 24,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Hari Ini',
                                            style: TextStyle(
                                              color: Colors.white70,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            tanggalSekarang,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          if (shift != null) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              'Shift ${shift['nama_shift']} (${shift['jam_masuk']} - ${shift['jam_keluar']})',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                                    children: [
                                      _buildInfoJam(
                                        'Jam Masuk',
                                        sudahMasuk ? jamMasuk : '--:--:--',
                                      ),
                                      Container(
                                        width: 1,
                                        height: 26,
                                        color: Colors.white24,
                                      ),
                                      _buildInfoJam(
                                        'Jam Keluar',
                                        sudahKeluar ? jamKeluar : '--:--:--',
                                      ),
                                    ],
                                  ),
                                ),
                              ],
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
                                  bgColor: const Color(0xFFE6F6EC),
                                  accentColor: const Color(0xFF16A34A),
                                  aktif: !sudahMasuk && !_isLoading,
                                  onTap: () => _prosesAbsen('masuk'),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: _buildTombolAbsen(
                                  label: 'Absen\nKeluar',
                                  icon: Icons.logout_rounded,
                                  bgColor: const Color(0xFFFDECEC),
                                  accentColor: const Color(0xFFDC2626),
                                  aktif: sudahMasuk && !sudahKeluar && !_isLoading,
                                  onTap: () => _prosesAbsen('keluar'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // 4. Grid Menu Utama
                          const Text(
                            'Menu Utama',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 12),
                          GridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 1.55,
                            children: [
                              _buildKartuMenu(
                                icon: Icons.bar_chart_rounded,
                                title: 'Rekap\nAbsensi',
                                onTap: () => setState(() => _selectedIndex = 1),
                              ),
                              _buildKartuMenu(
                                icon: Icons.history_rounded,
                                title: 'Riwayat\nAbsensi',
                                onTap: () => setState(() => _selectedIndex = 1),
                              ),
                              _buildKartuMenu(
                                icon: Icons.event_note_rounded,
                                title: 'Pengajuan\nCuti/Izin/Sakit',
                                onTap: () => setState(() => _selectedIndex = 2),
                              ),
                              _buildKartuMenu(
                                icon: Icons.settings_outlined,
                                title: 'Pengaturan /\nProfil',
                                onTap: () => setState(() => _selectedIndex = 3),
                              ),
                            ],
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
        onTap: (idx) => setState(() => _selectedIndex = idx),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF1565D8),
        unselectedItemColor: const Color(0xFF94A3B8),
        selectedFontSize: 12,
        unselectedFontSize: 12,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history_rounded),
            label: 'Riwayat',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_outlined),
            label: 'Pengajuan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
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
          style: const TextStyle(color: Colors.white70, fontSize: 11.5),
        ),
        const SizedBox(height: 3),
        Text(
          waktu,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w700,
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
    required bool aktif,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: aktif ? onTap : null,
      borderRadius: BorderRadius.circular(16),
      child: Opacity(
        opacity: aktif ? 1.0 : 0.45,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Icon(icon, color: accentColor, size: 28),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: accentColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKartuMenu({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF1565D8), size: 26),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E293B),
                height: 1.25,
              ),
            ),
          ],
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