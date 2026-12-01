import 'package:flutter/material.dart';

import '../main.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/admin/admin_lokasi_screen.dart';
import '../screens/login_screen.dart';
import '../services/auth_service.dart';

class AdminDrawer extends StatelessWidget {
  final String currentRoute;

  const AdminDrawer({super.key, required this.currentRoute});

  void _pindahHalaman(BuildContext context, String route, Widget page) {
    Navigator.pop(context);
    if (currentRoute == route) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _logout(BuildContext context) async {
    await AuthService.logout();
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final drawerBg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final headerGradient = isDark
        ? const [Color(0xFF091E42), Color(0xFF1E3A8A)]
        : const [Color(0xFF0F3D8A), Color(0xFF1D63D8)];
    final avatarBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final avatarIconColor = isDark
        ? const Color(0xFF60A5FA)
        : const Color(0xFF1557B0);
    final dividerColor = isDark
        ? const Color(0xFF1E293B)
        : const Color(0xFFE2E8F0);
    final logoutColor = isDark
        ? const Color(0xFFF87171)
        : const Color(0xFFDC2626);

    return Drawer(
      backgroundColor: drawerBg,
      surfaceTintColor: Colors.transparent,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 48, 20, 24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: headerGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: avatarBg,
                  child: Icon(
                    Icons.admin_panel_settings_rounded,
                    size: 30,
                    color: avatarIconColor,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Administrator',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Super User',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _item(
                  context,
                  isDark: isDark,
                  route: 'dashboard',
                  icon: Icons.home_rounded,
                  label: 'Dashboard',
                  page: const AdminDashboardScreen(),
                ),
                _item(
                  context,
                  isDark: isDark,
                  route: 'lokasi',
                  icon: Icons.settings_rounded,
                  label: 'Pengaturan Sistem',
                  page: const AdminLokasiScreen(),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: dividerColor),
          ListTile(
            leading: Icon(Icons.logout_rounded, color: logoutColor),
            title: Text(
              'Logout',
              style: TextStyle(color: logoutColor, fontWeight: FontWeight.w600),
            ),
            onTap: () => _logout(context),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _item(
    BuildContext context, {
    required bool isDark,
    required String route,
    required IconData icon,
    required String label,
    required Widget page,
  }) {
    final selected = currentRoute == route;
    final selectedTileColor = isDark
        ? const Color(0xFF172554).withValues(alpha: 0.75)
        : const Color(0xFFEFF6FF);
    final activeColor = isDark
        ? const Color(0xFF60A5FA)
        : const Color(0xFF1565D8);
    final inactiveIconColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final inactiveTextColor = isDark
        ? const Color(0xFFE2E8F0)
        : const Color(0xFF1E293B);

    return ListTile(
      selected: selected,
      selectedTileColor: selectedTileColor,
      leading: Icon(icon, color: selected ? activeColor : inactiveIconColor),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? activeColor : inactiveTextColor,
          fontSize: 14,
        ),
      ),
      onTap: () => _pindahHalaman(context, route, page),
    );
  }
}
