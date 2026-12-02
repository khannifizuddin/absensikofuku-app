import 'package:flutter/material.dart';

import '../main.dart';
import '../services/auth_service.dart';
import 'admin/admin_dashboard_screen.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  Future<void> _handleLogin() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    if (username.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Username dan password wajib diisi.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await AuthService.login(username, password);
      if (!mounted) return;

      if (result['success'] == true) {
        final user = await AuthService.getSavedUser();
        final peran = (user?['peran'] ?? user?['role'] ?? '')
            .toString()
            .toLowerCase();

        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => (peran == 'superuser' || peran == 'admin')
                ? const AdminDashboardScreen()
                : const HomeScreen(),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Login gagal'),
            backgroundColor: Colors.red.shade600,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal terhubung ke server: $e'),
          backgroundColor: Colors.red.shade600,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final isDark = AbsensiApp.isDark(context);

    final pageBg = isDark ? const Color(0xFF0B1120) : Colors.white;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final fieldFill = isDark
        ? const Color(0xFF0F172A)
        : const Color(0xFFF8FAFC);
    final fieldBorder = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF1E293B);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final hintColor = isDark
        ? const Color(0xFF64748B)
        : const Color(0xFF94A3B8);
    final accentBlue = isDark
        ? const Color(0xFF60A5FA)
        : const Color(0xFF1565D8);

    return Scaffold(
      backgroundColor: pageBg,
      body: SingleChildScrollView(
        child: SizedBox(
          height: screenHeight < 660 ? 660 : screenHeight,
          child: Stack(
            children: [
              // 1. Header Gradasi Biru TAMS
              Container(
                height: screenHeight * 0.45,
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? const [
                            Color(0xFF06162E),
                            Color(0xFF0E3978),
                            Color(0xFF1D4ED8),
                          ]
                        : const [
                            Color(0xFF0B2A58),
                            Color(0xFF1254B5),
                            Color(0xFF2176E5),
                          ],
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      top: -50,
                      right: -40,
                      child: Container(
                        width: 190,
                        height: 190,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 36,
                      left: -60,
                      child: Container(
                        width: 160,
                        height: 160,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.05),
                        ),
                      ),
                    ),
                    SafeArea(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: const _TamsBrandHeader(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Kartu Form Putih Sudut Atas Membulat
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  height: screenHeight * 0.61,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(32),
                      topRight: Radius.circular(32),
                    ),
                    border: isDark
                        ? Border(top: BorderSide(color: fieldBorder))
                        : null,
                    boxShadow: isDark
                        ? null
                        : const [
                            BoxShadow(
                              color: Color(0x14000000),
                              blurRadius: 20,
                              offset: Offset(0, -4),
                            ),
                          ],
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 32, 28, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Login ke Akun Anda',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(height: 26),

                            // Input Username
                            _buildInputField(
                              controller: _usernameController,
                              hintText: 'Username',
                              prefixIcon: Icons.person_outline_rounded,
                              textInputAction: TextInputAction.next,
                              fillColor: fieldFill,
                              borderColor: fieldBorder,
                              textColor: textPrimary,
                              hintColor: hintColor,
                              iconColor: textSecondary,
                              focusedBorderColor: accentBlue,
                            ),
                            const SizedBox(height: 16),

                            // Input Password
                            _buildInputField(
                              controller: _passwordController,
                              hintText: 'Password',
                              prefixIcon: Icons.lock_outline_rounded,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _handleLogin(),
                              fillColor: fieldFill,
                              borderColor: fieldBorder,
                              textColor: textPrimary,
                              hintColor: hintColor,
                              iconColor: textSecondary,
                              focusedBorderColor: accentBlue,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: textSecondary,
                                  size: 20,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _obscurePassword = !_obscurePassword;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Tombol Login Biru
                            SizedBox(
                              height: 50,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _handleLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1565D8),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                        height: 22,
                                        width: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.4,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'Login',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Footer "Belum punya akun? Hubungi HR"
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Belum punya akun? ',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: textSecondary,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Silakan hubungi Admin / HR untuk pembuatan akun karyawan.',
                                        ),
                                      ),
                                    );
                                  },
                                  child: Text(
                                    'Hubungi HR',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: accentBlue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    required Color fillColor,
    required Color borderColor,
    required Color textColor,
    required Color hintColor,
    required Color iconColor,
    required Color focusedBorderColor,
    bool obscureText = false,
    TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
    Widget? suffixIcon,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      style: TextStyle(fontSize: 14.5, color: textColor),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(color: hintColor, fontSize: 14),
        filled: true,
        fillColor: fillColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        prefixIcon: Icon(prefixIcon, color: iconColor, size: 20),
        suffixIcon: suffixIcon,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: focusedBorderColor, width: 1.5),
        ),
      ),
    );
  }
}

class _TamsBrandHeader extends StatelessWidget {
  const _TamsBrandHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 140,
          height: 82,
          child: CustomPaint(painter: _TamsEmblemPainter()),
        ),
        const SizedBox(height: 4),
        const Text(
          'TAMS',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            letterSpacing: 1.5,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 1.2,
              color: Colors.white.withValues(alpha: 0.72),
            ),
            const SizedBox(width: 6),
            Text(
              'TTEC Attendance Management System',
              style: TextStyle(
                fontSize: 10.5,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.92),
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 16,
              height: 1.2,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ],
        ),
      ],
    );
  }
}

class _TamsEmblemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Pusatkan seluruh komposisi emblem (orang + jam + swoosh) tepat di tengah kanvas
    final cx = size.width * 0.5;
    final cy = size.height * 0.52;

    final whitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final whiteStroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.round;

    // 1. Lingkaran jam putih di sisi kanan-tengah emblem
    final clockCenter = Offset(cx + 12, cy - 8);
    const clockRadius = 22.5;

    canvas.drawArc(
      Rect.fromCircle(center: clockCenter, radius: clockRadius),
      -1.05,
      4.45,
      false,
      whiteStroke,
    );

    // Tanda jarum jam & centang putih di dalam jam
    canvas.drawLine(
      Offset(clockCenter.dx, clockCenter.dy - 14),
      Offset(clockCenter.dx, clockCenter.dy - 8.5),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(clockCenter.dx + 9.5, clockCenter.dy + 2.5),
      Offset(clockCenter.dx + 14.5, clockCenter.dy + 2.5),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round,
    );

    final checkPath = Path()
      ..moveTo(clockCenter.dx - 9.5, clockCenter.dy - 0.5)
      ..lineTo(clockCenter.dx - 2.5, clockCenter.dy + 6.5)
      ..lineTo(clockCenter.dx + 9.5, clockCenter.dy - 6.5);
    canvas.drawPath(
      checkPath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // 2. Siluet dua orang putih di sisi kiri-tengah emblem
    final backHead = Offset(cx - 23, cy - 8);
    canvas.drawCircle(backHead, 7.2, whitePaint);
    canvas.drawArc(
      Rect.fromCenter(center: Offset(cx - 23, cy + 12), width: 22, height: 19),
      3.14,
      3.14,
      true,
      whitePaint,
    );

    // Pemisah tipis agar orang depan terlihat jelas di atas orang belakang
    final gapPaint = Paint()
      ..color = const Color(0xFF1557B0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;

    final frontHead = Offset(cx - 8, cy - 4.5);
    final frontShoulderRect = Rect.fromCenter(
      center: Offset(cx - 8, cy + 15.5),
      width: 24,
      height: 20,
    );

    canvas.drawCircle(frontHead, 8.3, gapPaint);
    canvas.drawArc(frontShoulderRect, 3.14, 3.14, true, gapPaint);
    canvas.drawCircle(frontHead, 7.3, whitePaint);
    canvas.drawArc(frontShoulderRect, 3.14, 3.14, true, whitePaint);

    // 3. Lengkungan swoosh putih di bawah emblem, terpusat terhadap cx
    final swooshPath = Path()
      ..moveTo(cx - 48, cy + 20)
      ..quadraticBezierTo(cx - 4, cy + 33, cx + 48, cy + 4)
      ..quadraticBezierTo(cx + 4, cy + 23, cx - 44, cy + 13)
      ..close();

    canvas.drawPath(swooshPath, whitePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
