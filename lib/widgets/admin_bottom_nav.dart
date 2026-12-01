import 'package:flutter/material.dart';

import '../main.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/admin/admin_izin_screen.dart';
import '../screens/admin/admin_karyawan_screen.dart';
import '../screens/admin/admin_lokasi_screen.dart';
import '../screens/profil_screen.dart';

class AdminBottomNav extends StatelessWidget {
  final int currentIndex;

  const AdminBottomNav({super.key, required this.currentIndex});

  void _onTap(BuildContext context, int index) {
    if (index == currentIndex) return;

    Widget target;
    switch (index) {
      case 0:
        target = const AdminDashboardScreen();
        break;
      case 1:
        target = const AdminKaryawanScreen();
        break;
      case 2:
        target = const AdminIzinScreen();
        break;
      case 3:
        target = const ProfilScreen(isAdmin: true);
        break;
      default:
        return;
    }

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => target,
        transitionDuration: Duration.zero,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final navBg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final shadowColor = isDark
        ? Colors.black.withValues(alpha: 0.45)
        : Colors.black.withValues(alpha: 0.15);

    return BottomAppBar(
      shape: const CircularNotchedRectangle(),
      notchMargin: 8,
      color: navBg,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shadowColor: shadowColor,
      padding: EdgeInsets.zero,
      height: 64,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(
            context,
            isDark: isDark,
            index: 0,
            icon: Icons.home_rounded,
            label: 'Dashboard',
          ),
          _navItem(
            context,
            isDark: isDark,
            index: 1,
            icon: Icons.grid_view_rounded,
            label: 'Kelola',
          ),
          const SizedBox(width: 48), // Ruang untuk tombol '+' tengah
          _navItem(
            context,
            isDark: isDark,
            index: 2,
            icon: Icons.assignment_rounded,
            label: 'Laporan',
          ),
          _navItem(
            context,
            isDark: isDark,
            index: 3,
            icon: Icons.person_rounded,
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  Widget _navItem(
    BuildContext context, {
    required bool isDark,
    required int index,
    required IconData icon,
    required String label,
  }) {
    final active = currentIndex == index;
    final activeColor = isDark
        ? const Color(0xFF60A5FA)
        : const Color(0xFF1565D8);
    final inactiveColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF94A3B8);
    final color = active ? activeColor : inactiveColor;

    return Expanded(
      child: InkWell(
        onTap: () => _onTap(context, index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminCenterFab extends StatelessWidget {
  const AdminCenterFab({super.key});

  void _showQuickActions(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final sheetBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final handleColor = isDark
        ? const Color(0xFF475569)
        : const Color(0xFFCBD5E1);
    final titleColor = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final subtitleColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final chevronColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);

    showModalBottomSheet(
      context: context,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: handleColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Aksi Cepat Super User',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: titleColor,
              ),
            ),
            const SizedBox(height: 16),
            _sheetTile(
              ctx,
              isDark: isDark,
              icon: Icons.person_add_alt_1_rounded,
              color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1565D8),
              title: 'Manajemen Karyawan',
              subtitle: 'Tambah, ubah peran, atau kelola akun user',
              titleColor: titleColor,
              subtitleColor: subtitleColor,
              chevronColor: chevronColor,
              page: const AdminKaryawanScreen(),
            ),
            _sheetTile(
              ctx,
              isDark: isDark,
              icon: Icons.fact_check_rounded,
              color: isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A),
              title: 'Approval Pengajuan Izin',
              subtitle: 'Setujui atau tolak izin & cuti karyawan',
              titleColor: titleColor,
              subtitleColor: subtitleColor,
              chevronColor: chevronColor,
              page: const AdminIzinScreen(),
            ),
            _sheetTile(
              ctx,
              isDark: isDark,
              icon: Icons.location_on_rounded,
              color: isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C),
              title: 'Master Lokasi & Shift',
              subtitle: 'Atur koordinat kantor, radius GPS, & jadwal',
              titleColor: titleColor,
              subtitleColor: subtitleColor,
              chevronColor: chevronColor,
              page: const AdminLokasiScreen(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sheetTile(
    BuildContext context, {
    required bool isDark,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required Color titleColor,
    required Color subtitleColor,
    required Color chevronColor,
    required Widget page,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      leading: CircleAvatar(
        radius: 22,
        backgroundColor: color.withValues(alpha: isDark ? 0.18 : 0.12),
        child: Icon(icon, color: color),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14.5,
          color: titleColor,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: subtitleColor),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: chevronColor),
      onTap: () {
        Navigator.pop(context);
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final fabBg = isDark ? const Color(0xFF2563EB) : const Color(0xFF1565D8);

    return SizedBox(
      width: 56,
      height: 56,
      child: FloatingActionButton(
        onPressed: () => _showQuickActions(context),
        backgroundColor: fabBg,
        foregroundColor: Colors.white,
        elevation: 4,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 30),
      ),
    );
  }
}
