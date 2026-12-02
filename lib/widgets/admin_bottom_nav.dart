import 'package:flutter/material.dart';

import '../main.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/admin/admin_monitoring_screen.dart';
import '../screens/admin/admin_notif_controller.dart';
import '../screens/notifikasi_screen.dart';
import '../screens/profil_screen.dart';

class AdminBottomNav extends StatefulWidget {
  final int currentIndex;
  final int? notifCount;
  final ValueChanged<int>? onTap;

  const AdminBottomNav({
    super.key,
    required this.currentIndex,
    this.notifCount,
    this.onTap,
  });

  @override
  State<AdminBottomNav> createState() => _AdminBottomNavState();
}

class _AdminBottomNavState extends State<AdminBottomNav>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AdminNotifController.instance.startPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AdminNotifController.instance.startPolling();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      AdminNotifController.instance.stopPolling();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AdminNotifController.instance.stopPolling();
    super.dispose();
  }

  void _handleTap(BuildContext context, int index) {
    if (widget.onTap != null) {
      widget.onTap!(index);
      return;
    }

    // Jika sudah di tab Dashboard (0), pastikan kembali ke AdminDashboardScreen
    // (berguna saat berada di sub-menu yang dibuka dari Dashboard).
    if (index == 0) {
      if (widget.currentIndex == 0 && Navigator.of(context).canPop()) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        return;
      }
      if (widget.currentIndex == 0) return;
    } else if (index == widget.currentIndex) {
      return;
    }

    Widget target;
    switch (index) {
      case 0:
        target = const AdminDashboardScreen();
        break;
      case 1:
        target = const AdminMonitoringScreen();
        break;
      case 2:
        target = const NotifikasiScreen(isAdmin: true);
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
    const activeColor = Color(0xFF1A68E8);
    final inactiveColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF6B778D);

    return ValueListenableBuilder<int>(
      valueListenable: AdminNotifController.instance.unreadCount,
      builder: (context, controllerUnread, _) {
        final localBadge = widget.notifCount ?? 0;
        final effectiveBadge = localBadge > controllerUnread
            ? localBadge
            : controllerUnread;

        return Container(
          decoration: BoxDecoration(
            color: navBg,
            border: Border(
              top: BorderSide(
                color: isDark
                    ? const Color(0xFF1E293B)
                    : const Color(0xFFE8EEF5),
                width: 1,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 62,
              child: Row(
                children: [
                  _navItem(
                    context,
                    index: 0,
                    icon: Icons.home_rounded,
                    label: 'Dashboard',
                    activeColor: activeColor,
                    inactiveColor: inactiveColor,
                  ),
                  _navItem(
                    context,
                    index: 1,
                    icon: Icons.bar_chart_rounded,
                    label: 'Monitoring',
                    activeColor: activeColor,
                    inactiveColor: inactiveColor,
                  ),
                  _navItem(
                    context,
                    index: 2,
                    icon: Icons.notifications_rounded,
                    label: 'Notifikasi',
                    badge: effectiveBadge,
                    activeColor: activeColor,
                    inactiveColor: inactiveColor,
                  ),
                  _navItem(
                    context,
                    index: 3,
                    icon: Icons.person_rounded,
                    label: 'Profil',
                    activeColor: activeColor,
                    inactiveColor: inactiveColor,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _navItem(
    BuildContext context, {
    required int index,
    required IconData icon,
    required String label,
    required Color activeColor,
    required Color inactiveColor,
    int badge = 0,
  }) {
    final active = widget.currentIndex == index;
    final color = active ? activeColor : inactiveColor;

    return Expanded(
      child: InkWell(
        onTap: () => _handleTap(context, index),
        splashColor: activeColor.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, color: color, size: 24),
                if (badge > 0)
                  Positioned(
                    right: -9,
                    top: -5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5.5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Center(
                        child: Text(
                          badge > 99 ? '99+' : '$badge',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
