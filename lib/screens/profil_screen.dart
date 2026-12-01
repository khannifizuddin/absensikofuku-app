import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import '../main.dart';
import '../services/absensi_service.dart';
import '../services/auth_service.dart';
import '../widgets/admin_bottom_nav.dart';
import '../widgets/admin_drawer.dart';
import 'login_screen.dart';

class ProfilScreen extends StatefulWidget {
  final bool isAdmin;

  const ProfilScreen({super.key, this.isAdmin = false});

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  bool _isLoading = true;
  bool _isUploadingPhoto = false;

  Map<String, dynamic>? _user;
  Uint8List? _localAvatarBytes;
  Uint8List? _networkAvatarBytes;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadProfil();
  }

  Map<String, dynamic>? _extractUser(dynamic raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    if (map['user'] is Map) return Map<String, dynamic>.from(map['user']);
    if (map['pengguna'] is Map) {
      return Map<String, dynamic>.from(map['pengguna']);
    }
    return map;
  }

  Future<void> _loadProfil() async {
    setState(() => _isLoading = true);
    final saved = await AuthService.getSavedUser();
    if (mounted && saved != null) {
      final extracted = _extractUser(saved);
      setState(() => _user = extracted);
      await _fetchFotoBytes(
        (extracted?['profil'] ?? extracted?['profil_pengguna']) as Map?,
      );
    }

    try {
      final res = await AbsensiService.getProfil();
      if (!mounted) return;
      if (res['success'] == true) {
        final parsed = _extractUser(res['data']);
        if (parsed != null) {
          setState(() => _user = parsed);
          await _fetchFotoBytes(
            (parsed['profil'] ?? parsed['profil_pengguna']) as Map?,
          );
        }
      }
    } catch (_) {
      // Tetap gunakan data lokal jika gagal fetch ulang
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchFotoBytes(Map? profil) async {
    final rawFoto =
        (profil?['foto_profil'] ??
                profil?['foto'] ??
                _user?['foto_profil'] ??
                _user?['foto'] ??
                '')
            .toString()
            .trim();
    if (rawFoto.isEmpty || rawFoto == 'null') return;

    final fileName = rawFoto.split('/').last;
    final url =
        '${ApiConfig.baseUrl}/foto-profil/$fileName?t=${DateTime.now().millisecondsSinceEpoch}';

    try {
      final res = await http.get(
        Uri.parse(url),
        headers: await AuthService.authHeaders(isJson: false),
      );
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty && mounted) {
        setState(() => _networkAvatarBytes = res.bodyBytes);
      }
    } catch (e) {
      debugPrint('Gagal memuat foto profil: $e');
    }
  }

  /// Memilih foto baru dari galeri & mengunggah ke API Laravel
  Future<void> _ubahFotoProfil() async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      setState(() {
        _localAvatarBytes = bytes;
        _isUploadingPhoto = true;
      });

      final headers = await AuthService.authHeaders(isJson: false);
      final req = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiConfig.baseUrl}/me/foto'),
      );
      req.headers.addAll(headers);
      req.files.add(
        http.MultipartFile.fromBytes(
          'foto',
          bytes,
          filename: picked.name.isNotEmpty ? picked.name : 'avatar.jpg',
        ),
      );

      final streamed = await req.send();
      final response = await http.Response.fromStream(streamed);

      if (!mounted) return;
      if (response.statusCode == 200 || response.statusCode == 201) {
        _tampilkanSnackBar('Foto profil berhasil diperbarui!');
        await _loadProfil();
      } else {
        _tampilkanSnackBar(
          'Gagal simpan ke server (${response.statusCode})',
          isError: true,
        );
      }
    } catch (e) {
      if (!mounted) return;
      _tampilkanSnackBar('Gagal mengunggah foto: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  void _tampilkanSnackBar(String pesan, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(pesan),
        backgroundColor: isError
            ? const Color(0xFFDC2626)
            : const Color(0xFF16A34A),
      ),
    );
  }

  String _labelTema(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.dark:
        return 'Mode Gelap';
      case ThemeMode.light:
        return 'Mode Terang';
      case ThemeMode.system:
        return 'Otomatis (Sistem)';
    }
  }

  /// Bottom sheet pemilih tema Terang / Gelap / Sistem
  void _bukaPilihanTema() {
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

    final opsi = [
      (
        mode: ThemeMode.light,
        title: 'Mode Terang',
        subtitle: 'Tampilan cerah & bersih untuk siang hari',
        icon: Icons.light_mode_rounded,
        accent: const Color(0xFFD97706),
        badgeBg: const Color(0xFFFEF3C7),
      ),
      (
        mode: ThemeMode.dark,
        title: 'Mode Gelap',
        subtitle: 'Nyaman di mata untuk ruangan redup / malam',
        icon: Icons.dark_mode_rounded,
        accent: const Color(0xFF3B82F6),
        badgeBg: const Color(0xFF1E3A8A),
      ),
      (
        mode: ThemeMode.system,
        title: 'Otomatis (Ikuti Perangkat)',
        subtitle: 'Menyesuaikan pengaturan tema sistem HP/PC',
        icon: Icons.brightness_auto_rounded,
        accent: const Color(0xFF0D9488),
        badgeBg: const Color(0xFFCCFBF1),
      ),
    ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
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
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1E3A8A).withValues(alpha: 0.45)
                              : const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.palette_outlined,
                          color: Color(0xFF3B82F6),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tema Tampilan',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                          Text(
                            'Pilih nuansa warna aplikasi Absensi Kofuku',
                            style: TextStyle(
                              fontSize: 12,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ...opsi.map((item) {
                    final selected = AbsensiApp.themeMode == item.mode;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: selected
                            ? (isDark
                                  ? const Color(0xFF1D4ED8)
                                        .withValues(alpha: 0.25)
                                  : const Color(0xFFEFF6FF))
                            : cardIdleBg,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          onTap: () {
                            AbsensiApp.setThemeMode(item.mode);
                            if (mounted) setState(() {});
                            Navigator.pop(sheetCtx);
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: selected
                                    ? const Color(0xFF3B82F6)
                                    : borderColor,
                                width: selected ? 1.4 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? item.accent.withValues(alpha: 0.2)
                                        : item.badgeBg,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Icon(
                                    item.icon,
                                    color: item.accent,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.subtitle,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (selected)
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
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Bottom sheet untuk menu "Informasi Akun"
  void _bukaInformasiAkun(Map? profil, String namaLengkap, String departemen) {
    final isDark = AbsensiApp.isDark(context);
    final sheetBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final boxBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);

    final nip = (profil?['nip'] ?? profil?['nik'] ?? _user?['nip'] ?? '-')
        .toString();
    final jabatan =
        (profil?['jobdesk'] ?? profil?['jabatan'] ?? _user?['jabatan'] ?? '-')
            .toString();
    final email = (_user?['email'] ?? profil?['email'] ?? '-').toString();
    final noHp =
        (profil?['no_hp'] ?? profil?['telepon'] ?? _user?['no_hp'] ?? '-')
            .toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF475569)
                        : const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1E3A8A).withValues(alpha: 0.45)
                            : const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.badge_rounded,
                        color: Color(0xFF3B82F6),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Informasi Akun',
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                        Text(
                          'Detail data kepegawaian terdaftar',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: boxBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    children: [
                      _buildInfoRow(
                        Icons.person_outline_rounded,
                        'Nama Lengkap',
                        namaLengkap,
                        isDark: isDark,
                      ),
                      _buildInfoRow(
                        Icons.badge_outlined,
                        'NIP / ID',
                        nip,
                        isDark: isDark,
                      ),
                      _buildInfoRow(
                        Icons.apartment_rounded,
                        'Departemen',
                        departemen,
                        isDark: isDark,
                      ),
                      _buildInfoRow(
                        Icons.work_outline_rounded,
                        'Jabatan',
                        jabatan,
                        isDark: isDark,
                      ),
                      _buildInfoRow(
                        Icons.email_outlined,
                        'Email',
                        email,
                        isDark: isDark,
                      ),
                      _buildInfoRow(
                        Icons.phone_outlined,
                        'No. HP',
                        noHp,
                        isDark: isDark,
                        isLast: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(
    IconData icon,
    String label,
    String value, {
    required bool isDark,
    bool isLast = false,
  }) {
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final dividerColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF3B82F6), size: 19),
              const SizedBox(width: 10),
              Text(
                label,
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value.isEmpty || value == 'null' ? '-' : value,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!isLast) Divider(height: 1, color: dividerColor),
      ],
    );
  }

  /// Dialog modern untuk menu "Ubah Password"
  void _bukaUbahPassword() {
    final isDark = AbsensiApp.isDark(context);
    final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final headerBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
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

    final lamaCtrl = TextEditingController();
    final baruCtrl = TextEditingController();
    final konfirmasiCtrl = TextEditingController();

    bool isSaving = false;
    bool hideLama = true;
    bool hideBaru = true;
    bool hideKonfirmasi = true;

    ({String label, Color color, double progress}) hitungKekuatan(String pw) {
      if (pw.isEmpty) {
        return (label: '', color: const Color(0xFFCBD5E1), progress: 0);
      }
      int score = 0;
      if (pw.length >= 6) score++;
      if (pw.length >= 8) score++;
      if (RegExp(r'[A-Z]').hasMatch(pw) && RegExp(r'[a-z]').hasMatch(pw)) {
        score++;
      }
      if (RegExp(r'[0-9!@#\$%^&*(),.?":{}|<>]').hasMatch(pw)) score++;

      if (score <= 1) {
        return (label: 'Lemah', color: const Color(0xFFDC2626), progress: 0.33);
      }
      if (score <= 2) {
        return (
          label: 'Sedang',
          color: const Color(0xFFD97706),
          progress: 0.66,
        );
      }
      return (label: 'Kuat', color: const Color(0xFF16A34A), progress: 1.0);
    }

    InputDecoration fieldDeco({
      required String label,
      required IconData prefixIcon,
      required bool obscure,
      required VoidCallback onToggle,
    }) {
      return InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontSize: 13, color: textSecondary),
        floatingLabelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFF3B82F6),
        ),
        prefixIcon: Icon(prefixIcon, size: 19, color: textSecondary),
        filled: true,
        fillColor: fieldBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 1.6),
        ),
        suffixIcon: IconButton(
          icon: Icon(
            obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            size: 19,
            color: textSecondary,
          ),
          onPressed: onToggle,
        ),
      );
    }

    showDialog(
      context: context,
      barrierDismissible: !isSaving,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final strength = hitungKekuatan(baruCtrl.text);
            final hasConfirm = konfirmasiCtrl.text.isNotEmpty;
            final isMatch = baruCtrl.text == konfirmasiCtrl.text;

            return Dialog(
              backgroundColor: dialogBg,
              surfaceTintColor: dialogBg,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header Dialog
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 18, 12, 16),
                        decoration: BoxDecoration(
                          color: headerBg,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                          border: Border(
                            bottom: BorderSide(color: borderColor),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFFD97706)
                                          .withValues(alpha: 0.2)
                                    : const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.lock_reset_rounded,
                                color: Color(0xFFD97706),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Ubah Password',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16.5,
                                      color: textPrimary,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    'Gunakan minimal 6 karakter yang kuat',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: isSaving
                                  ? null
                                  : () => Navigator.pop(dialogCtx),
                              icon: Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Form Input
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: lamaCtrl,
                              obscureText: hideLama,
                              enabled: !isSaving,
                              style: TextStyle(color: textPrimary),
                              decoration: fieldDeco(
                                label: 'Password Lama',
                                prefixIcon: Icons.key_outlined,
                                obscure: hideLama,
                                onToggle: () =>
                                    setDialogState(() => hideLama = !hideLama),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: baruCtrl,
                              obscureText: hideBaru,
                              enabled: !isSaving,
                              style: TextStyle(color: textPrimary),
                              onChanged: (_) => setDialogState(() {}),
                              decoration: fieldDeco(
                                label: 'Password Baru',
                                prefixIcon: Icons.lock_outline_rounded,
                                obscure: hideBaru,
                                onToggle: () =>
                                    setDialogState(() => hideBaru = !hideBaru),
                              ),
                            ),
                            if (baruCtrl.text.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: strength.progress,
                                        minHeight: 5,
                                        backgroundColor: borderColor,
                                        valueColor: AlwaysStoppedAnimation(
                                          strength.color,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    strength.label,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: strength.color,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 12),
                            TextField(
                              controller: konfirmasiCtrl,
                              obscureText: hideKonfirmasi,
                              enabled: !isSaving,
                              style: TextStyle(color: textPrimary),
                              onChanged: (_) => setDialogState(() {}),
                              decoration: fieldDeco(
                                label: 'Konfirmasi Password Baru',
                                prefixIcon: Icons.verified_user_outlined,
                                obscure: hideKonfirmasi,
                                onToggle: () => setDialogState(
                                  () => hideKonfirmasi = !hideKonfirmasi,
                                ),
                              ),
                            ),
                            if (hasConfirm) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(
                                    isMatch
                                        ? Icons.check_circle_rounded
                                        : Icons.error_outline_rounded,
                                    size: 14,
                                    color: isMatch
                                        ? const Color(0xFF16A34A)
                                        : const Color(0xFFDC2626),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    isMatch
                                        ? 'Password baru cocok'
                                        : 'Password baru belum sama',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: isMatch
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFFDC2626),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: isSaving
                                        ? null
                                        : () => Navigator.pop(dialogCtx),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: textSecondary,
                                      side: BorderSide(color: borderColor),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: const Text(
                                      'Batal',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: isSaving
                                        ? null
                                        : () async {
                                            if (baruCtrl.text.length < 6) {
                                              _tampilkanSnackBar(
                                                'Password baru minimal 6 karakter',
                                                isError: true,
                                              );
                                              return;
                                            }
                                            if (baruCtrl.text !=
                                                konfirmasiCtrl.text) {
                                              _tampilkanSnackBar(
                                                'Konfirmasi password tidak cocok',
                                                isError: true,
                                              );
                                              return;
                                            }

                                            setDialogState(
                                              () => isSaving = true,
                                            );
                                            try {
                                              final res = await http.post(
                                                Uri.parse(
                                                  '${ApiConfig.baseUrl}/ubah-password',
                                                ),
                                                headers:
                                                    await AuthService.authHeaders(),
                                                body: jsonEncode({
                                                  'password_lama':
                                                      lamaCtrl.text,
                                                  'password_baru':
                                                      baruCtrl.text,
                                                  'password_baru_confirmation':
                                                      konfirmasiCtrl.text,
                                                }),
                                              );
                                              if (!mounted) return;
                                              final body = jsonDecode(res.body);
                                              if (res.statusCode == 200) {
                                                if (dialogCtx.mounted) {
                                                  Navigator.pop(dialogCtx);
                                                }
                                                _tampilkanSnackBar(
                                                  body['message'] ?? 'Password berhasil diubah!',
                                                );
                                              } else {
                                                setDialogState(
                                                  () => isSaving = false,
                                                );
                                                _tampilkanSnackBar(
                                                  body['message'] ??
                                                      'Gagal mengubah password',
                                                  isError: true,
                                                );
                                              }
                                            } catch (e) {
                                              if (!mounted) return;
                                              setDialogState(
                                                () => isSaving = false,
                                              );
                                              _tampilkanSnackBar(
                                                'Kesalahan koneksi: $e',
                                                isError: true,
                                              );
                                            }
                                          },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF1565D8),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: isSaving
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Text(
                                            'Simpan',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Dialog untuk menu "Tentang Aplikasi"
  void _bukaTentangAplikasi() {
    final isDark = AbsensiApp.isDark(context);
    final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: dialogBg,
        surfaceTintColor: dialogBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E3A8A).withValues(alpha: 0.45)
                    : const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                color: Color(0xFF3B82F6),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Absensi Kofuku',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 17,
                color: textPrimary,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Aplikasi sistem absensi karyawan berbasis GPS Geofencing & Live Selfie.',
              style: TextStyle(
                color: textSecondary,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Versi 1.0.0',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1565D8),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  /// Konfirmasi & proses "Keluar"
  Future<void> _konfirmasiKeluar() async {
    final isDark = AbsensiApp.isDark(context);
    final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);

    final yakin = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: dialogBg,
        surfaceTintColor: dialogBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFFDC2626).withValues(alpha: 0.2)
                    : const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.logout_rounded,
                color: Color(0xFFDC2626),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Keluar Akun',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 17,
                color: textPrimary,
              ),
            ),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin keluar dari aplikasi?',
          style: TextStyle(color: textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (yakin != true) return;
    await AuthService.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final pageBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final dividerColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFF1F5F9);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final sectionLabelColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);

    final profil = (_user?['profil'] ?? _user?['profil_pengguna']) as Map?;
    final namaLengkap =
        (profil?['nama_lengkap'] ??
                _user?['nama_lengkap'] ??
                _user?['nama_pengguna'] ??
                'Karyawan')
            .toString();

    final deptObj = profil?['departemen'] ?? _user?['departemen'];
    final departemenRaw =
        (deptObj is Map
                ? (deptObj['nama_departemen'] ?? deptObj['nama'] ?? '')
                : (profil?['departemen'] ??
                      profil?['nama_departemen'] ??
                      profil?['divisi'] ??
                      profil?['bagian'] ??
                      _user?['departemen'] ??
                      _user?['nama_departemen'] ??
                      ''))
            .toString()
            .trim();

    final departemen = departemenRaw.isEmpty || departemenRaw == 'null'
        ? '-'
        : departemenRaw;

    final jabatanRaw =
        (profil?['jobdesk'] ?? profil?['jabatan'] ?? _user?['jabatan'] ?? '')
            .toString()
            .trim();
    final emailRaw = (_user?['email'] ?? profil?['email'] ?? '')
        .toString()
        .trim();

    return Scaffold(
      backgroundColor: pageBg,
      drawer: widget.isAdmin
          ? const AdminDrawer(currentRoute: '/profil')
          : null,
      appBar: AppBar(
        backgroundColor: pageBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: widget.isAdmin,
        iconTheme: IconThemeData(color: textPrimary),
        title: Text(
          'Profil',
          style: TextStyle(
            color: textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 18,
            letterSpacing: -0.3,
          ),
        ),
      ),
      bottomNavigationBar: widget.isAdmin
          ? const AdminBottomNav(currentIndex: 3)
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadProfil,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Hero Identity Card Modern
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
                            borderRadius: BorderRadius.circular(26),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x2E1565D8),
                                blurRadius: 20,
                                offset: Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(26),
                            child: Stack(
                              children: [
                                Positioned(
                                  right: -28,
                                  top: -28,
                                  child: Container(
                                    width: 120,
                                    height: 120,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withValues(
                                        alpha: 0.08,
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: -34,
                                  bottom: -40,
                                  child: Container(
                                    width: 110,
                                    height: 110,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withValues(
                                        alpha: 0.06,
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    26,
                                    20,
                                    24,
                                  ),
                                  child: Column(
                                    children: [
                                      Center(
                                        child: Stack(
                                          alignment: Alignment.bottomRight,
                                          children: [
                                            Container(
                                              width: 98,
                                              height: 98,
                                              padding: const EdgeInsets.all(3),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: Colors.white.withValues(
                                                  alpha: 0.25,
                                                ),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.85),
                                                  width: 2,
                                                ),
                                              ),
                                              child: ClipOval(
                                                child: _localAvatarBytes != null
                                                    ? Image.memory(
                                                        _localAvatarBytes!,
                                                        fit: BoxFit.cover,
                                                      )
                                                    : (_networkAvatarBytes !=
                                                              null
                                                          ? Image.memory(
                                                              _networkAvatarBytes!,
                                                              fit: BoxFit.cover,
                                                            )
                                                          : _buildInitialAvatar(
                                                              namaLengkap,
                                                            )),
                                              ),
                                            ),
                                            Material(
                                              color: Colors.white,
                                              shape: const CircleBorder(),
                                              elevation: 3,
                                              child: InkWell(
                                                onTap: _isUploadingPhoto
                                                    ? null
                                                    : _ubahFotoProfil,
                                                customBorder:
                                                    const CircleBorder(),
                                                child: SizedBox(
                                                  width: 32,
                                                  height: 32,
                                                  child: _isUploadingPhoto
                                                      ? const Padding(
                                                          padding:
                                                              EdgeInsets.all(7),
                                                          child:
                                                              CircularProgressIndicator(
                                                                strokeWidth: 2,
                                                              ),
                                                        )
                                                      : const Icon(
                                                          Icons
                                                              .camera_alt_rounded,
                                                          color: Color(
                                                            0xFF1565D8,
                                                          ),
                                                          size: 16,
                                                        ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      Text(
                                        namaLengkap,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.3,
                                        ),
                                      ),
                                      if (emailRaw.isNotEmpty &&
                                          emailRaw != 'null') ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          emailRaw,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.85,
                                            ),
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 12),
                                      Wrap(
                                        alignment: WrapAlignment.center,
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(
                                                alpha: 0.18,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              border: Border.all(
                                                color: Colors.white.withValues(
                                                  alpha: 0.35,
                                                ),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.apartment_rounded,
                                                  size: 13,
                                                  color: Colors.white,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  departemen.toUpperCase(),
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.8,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (jabatanRaw.isNotEmpty &&
                                              jabatanRaw != 'null' &&
                                              jabatanRaw != '-')
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.black.withValues(
                                                  alpha: 0.16,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              child: Text(
                                                jabatanRaw,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),

                        // 2. Section Label & Kartu Menu Utama
                        Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 8),
                          child: Text(
                            'AKUN & KEAMANAN',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: sectionLabelColor,
                            ),
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: borderColor),
                            boxShadow: isDark
                                ? null
                                : const [
                                    BoxShadow(
                                      color: Color(0x060F172A),
                                      blurRadius: 10,
                                      offset: Offset(0, 3),
                                    ),
                                  ],
                          ),
                          child: Column(
                            children: [
                              _buildMenuTile(
                                icon: Icons.person_outline_rounded,
                                iconBg: isDark
                                    ? const Color(0xFF3B82F6)
                                          .withValues(alpha: 0.2)
                                    : const Color(0xFFEFF6FF),
                                iconColor: const Color(0xFF3B82F6),
                                title: 'Informasi Akun',
                                subtitle: 'NIP, departemen, jabatan & kontak',
                                isDark: isDark,
                                isFirst: true,
                                onTap: () => _bukaInformasiAkun(
                                  profil,
                                  namaLengkap,
                                  departemen,
                                ),
                              ),
                              Divider(
                                height: 1,
                                indent: 66,
                                endIndent: 16,
                                color: dividerColor,
                              ),
                              _buildMenuTile(
                                icon: Icons.lock_outline_rounded,
                                iconBg: isDark
                                    ? const Color(0xFFD97706)
                                          .withValues(alpha: 0.2)
                                    : const Color(0xFFFEF3C7),
                                iconColor: const Color(0xFFD97706),
                                title: 'Ubah Password',
                                subtitle: 'Perbarui kata sandi keamanan akun',
                                isDark: isDark,
                                isLast: true,
                                onTap: _bukaUbahPassword,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 3. Section Tampilan & Aplikasi
                        Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 8),
                          child: Text(
                            'TAMPILAN & APLIKASI',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: sectionLabelColor,
                            ),
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: borderColor),
                            boxShadow: isDark
                                ? null
                                : const [
                                    BoxShadow(
                                      color: Color(0x060F172A),
                                      blurRadius: 10,
                                      offset: Offset(0, 3),
                                    ),
                                  ],
                          ),
                          child: Column(
                            children: [
                              _buildMenuTile(
                                icon: isDark
                                    ? Icons.dark_mode_rounded
                                    : Icons.light_mode_rounded,
                                iconBg: isDark
                                    ? const Color(0xFF6366F1)
                                          .withValues(alpha: 0.22)
                                    : const Color(0xFFEEF2FF),
                                iconColor: isDark
                                    ? const Color(0xFF818CF8)
                                    : const Color(0xFF4F46E5),
                                title: 'Tema Tampilan',
                                subtitle: _labelTema(AbsensiApp.themeMode),
                                isDark: isDark,
                                isFirst: true,
                                trailing: Switch.adaptive(
                                  value: isDark,
                                  activeTrackColor: const Color(0xFF3B82F6),
                                  onChanged: (val) {
                                    AbsensiApp.setThemeMode(
                                      val ? ThemeMode.dark : ThemeMode.light,
                                    );
                                    setState(() {});
                                  },
                                ),
                                onTap: _bukaPilihanTema,
                              ),
                              Divider(
                                height: 1,
                                indent: 66,
                                endIndent: 16,
                                color: dividerColor,
                              ),
                              _buildMenuTile(
                                icon: Icons.info_outline_rounded,
                                iconBg: isDark
                                    ? const Color(0xFF0284C7)
                                          .withValues(alpha: 0.2)
                                    : const Color(0xFFE0F2FE),
                                iconColor: const Color(0xFF0284C7),
                                title: 'Tentang Aplikasi',
                                subtitle: 'Versi aplikasi & informasi sistem',
                                isDark: isDark,
                                onTap: _bukaTentangAplikasi,
                              ),
                              Divider(
                                height: 1,
                                indent: 66,
                                endIndent: 16,
                                color: dividerColor,
                              ),
                              _buildMenuTile(
                                icon: Icons.logout_rounded,
                                iconBg: isDark
                                    ? const Color(0xFFDC2626)
                                          .withValues(alpha: 0.2)
                                    : const Color(0xFFFEE2E2),
                                iconColor: const Color(0xFFDC2626),
                                title: 'Keluar',
                                subtitle: 'Akhiri sesi aktif di perangkat ini',
                                isDark: isDark,
                                isDanger: true,
                                isLast: true,
                                onTap: _konfirmasiKeluar,
                              ),
                            ],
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

  Widget _buildInitialAvatar(String nama) {
    return Container(
      color: Colors.white,
      alignment: Alignment.center,
      child: Text(
        nama.isNotEmpty ? nama[0].toUpperCase() : 'K',
        style: const TextStyle(
          color: Color(0xFF1565D8),
          fontSize: 36,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildMenuTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required bool isDark,
    Widget? trailing,
    bool isDanger = false,
    bool isFirst = false,
    bool isLast = false,
  }) {
    final titleColor = isDanger
        ? const Color(0xFFEF4444)
        : (isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A));
    final subtitleColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.vertical(
          top: isFirst ? const Radius.circular(20) : Radius.zero,
          bottom: isLast ? const Radius.circular(20) : Radius.zero,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: subtitleColor),
                    ),
                  ],
                ),
              ),
              trailing ??
                  Icon(
                    Icons.chevron_right_rounded,
                    color: isDanger
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF94A3B8),
                    size: 21,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
