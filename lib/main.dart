import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'screens/admin/admin_dashboard_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  final token = await AuthService.getToken();

  String peran = '';
  if (token != null) {
    final user = await AuthService.getSavedUser();
    peran = (user?['peran'] ?? user?['role'] ?? '').toString().toLowerCase();
  }

  runApp(
    AbsensiApp(
      isLoggedIn: token != null,
      isSuperUser: peran == 'superuser' || peran == 'admin',
    ),
  );
}

class AbsensiApp extends StatelessWidget {
  final bool isLoggedIn;
  final bool isSuperUser;

  static final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static final ValueNotifier<ThemeMode> themeModeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.light);

  static ThemeMode get themeMode => themeModeNotifier.value;

  static void setThemeMode(ThemeMode mode) {
    themeModeNotifier.value = mode;
  }

  static void toggleDarkMode(BuildContext context) {
    final currentlyDark = isDark(context);
    themeModeNotifier.value = currentlyDark ? ThemeMode.light : ThemeMode.dark;
  }

  static bool isDark(BuildContext context) {
    final mode = themeModeNotifier.value;
    if (mode == ThemeMode.dark) return true;
    if (mode == ThemeMode.light) return false;
    return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
  }

  static void showModernNotif(
    BuildContext context, {
    required String title,
    required String message,
    bool isError = true,
    bool atTop = true,
    Duration duration = const Duration(seconds: 4),
  }) {
    final messenger =
        scaffoldMessengerKey.currentState ?? ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();

    final dark = isDark(context);
    final accentColor = isError
        ? (dark ? const Color(0xFFF87171) : const Color(0xFFDC2626))
        : (dark ? const Color(0xFF60A5FA) : const Color(0xFF1565D8));
    final bgColor = isError
        ? (dark ? const Color(0xFF2A1418) : const Color(0xFFFFF5F5))
        : (dark ? const Color(0xFF10213D) : const Color(0xFFEFF6FF));
    final borderColor = isError
        ? (dark ? const Color(0xFF7F1D1D) : const Color(0xFFFECACA))
        : (dark ? const Color(0xFF1E3A8A) : const Color(0xFFBFDBFE));
    final bodyColor = dark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B);
    final closeColor = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final iconData = isError
        ? Icons.gpp_bad_rounded
        : Icons.check_circle_rounded;

    final size = MediaQuery.of(context).size;
    final topPad = MediaQuery.of(context).padding.top;
    final topMargin = atTop
        ? (topPad + 168).clamp(16.0, size.height * 0.36)
        : 24.0;
    final bottomMargin = atTop
        ? (size.height - topMargin - 96).clamp(24.0, size.height - 120)
        : 28.0;

    messenger.showSnackBar(
      SnackBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        behavior: SnackBarBehavior.floating,
        duration: duration,
        margin: EdgeInsets.fromLTRB(16, topMargin, 16, bottomMargin),
        padding: EdgeInsets.zero,
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.32 : 0.08),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(iconData, color: accentColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      message,
                      style: TextStyle(
                        color: bodyColor,
                        fontSize: 12.5,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: () => messenger.hideCurrentSnackBar(),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(Icons.close_rounded, size: 16, color: closeColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  const AbsensiApp({
    super.key,
    required this.isLoggedIn,
    this.isSuperUser = false,
  });

  ThemeData _buildLightTheme() {
    const seed = Color(0xFF1565D8);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
      primary: const Color(0xFF1565D8),
      surface: const Color(0xFFF1F5F9),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF1F5F9),
      cardColor: Colors.white,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF1F5F9),
        foregroundColor: Color(0xFF0F172A),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      dividerColor: const Color(0xFFE2E8F0),
    );
  }

  ThemeData _buildDarkTheme() {
    const seed = Color(0xFF3B82F6);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
      primary: const Color(0xFF3B82F6),
      surface: const Color(0xFF0B1120),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF0B1120),
      cardColor: const Color(0xFF1E293B),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0B1120),
        foregroundColor: Color(0xFFF8FAFC),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      dividerColor: const Color(0xFF334155),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget initialScreen = const LoginScreen();
    if (isLoggedIn) {
      initialScreen = isSuperUser
          ? const AdminDashboardScreen()
          : const HomeScreen();
    }

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, currentMode, _) {
        return MaterialApp(
          title: 'Absensi Kofuku',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: scaffoldMessengerKey,
          themeMode: currentMode,
          theme: _buildLightTheme(),
          darkTheme: _buildDarkTheme(),
          home: initialScreen,
        );
      },
    );
  }
}
