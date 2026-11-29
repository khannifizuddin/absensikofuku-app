import 'package:flutter/material.dart';
import 'screens/admin/admin_dashboard_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

  const AbsensiApp({
    super.key,
    required this.isLoggedIn,
    this.isSuperUser = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget initialScreen = const LoginScreen();
    if (isLoggedIn) {
      initialScreen =
          isSuperUser ? const AdminDashboardScreen() : const HomeScreen();
    }

    return MaterialApp(
      title: 'Absensi Kofuku',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1565D8)),
        useMaterial3: true,
      ),
      home: initialScreen,
    );
  }
}