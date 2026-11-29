import 'package:flutter/material.dart';
import '../services/absensi_service.dart';
import '../services/auth_service.dart';
import '../widgets/admin_bottom_nav.dart';
import '../widgets/admin_drawer.dart';
import 'login_screen.dart';

typedef ProfilMap = Map<String, dynamic>;

class ProfilScreen extends StatefulWidget {
  final bool isAdmin;
  const ProfilScreen({super.key, this.isAdmin = false});

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  bool _isLoading = true;
  ProfilMap? _user;

  ProfilMap? _extractUser(dynamic raw) {
    if (raw is! Map) return null;
    final map = ProfilMap.from(raw);
    if (map['user'] is Map) return ProfilMap.from(map['user'] as Map);
    if (map['pengguna'] is Map) return ProfilMap.from(map['pengguna'] as Map);
    return map;
  }

  @override
  void initState() {
    super.initState();
    _muatProfil();
  }

  Future<void> _muatProfil() async {
    setState(() => _isLoading = true);
    final saved = await AuthService.getSavedUser();
    if (mounted) setState(() => _user = _extractUser(saved));

    try {
      final res = await AbsensiService.getProfil();
      if (!mounted) return;
      if (res['success'] == true) {
        final parsed = _extractUser(res['data']);
        if (parsed != null) setState(() => _user = parsed);
      }
    } catch (_) {
      // Gunakan cache lokal jika offline
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _bukaDialogUbahPassword() {
    final lamaCtrl = TextEditingController();
    final baruCtrl = TextEditingController();
    final konfirmasiCtrl = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Ubah Password',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: lamaCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password Lama',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: baruCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password Baru',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: konfirmasiCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Konfirmasi Password Baru',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      if (lamaCtrl.text.isEmpty ||
                          baruCtrl.text.isEmpty ||
                          konfirmasiCtrl.text.isEmpty) {
                        _tampilkanPesan(
                          'Semua kolom password wajib diisi.',
                          isError: true,
                        );
                        return;
                      }
                      setDialogState(() => isSaving = true);
                      try {
                        final res = await AuthService.ubahPassword(
                          passwordLama: lamaCtrl.text,
                          passwordBaru: baruCtrl.text,
                          konfirmasiPassword: konfirmasiCtrl.text,
                        );
                        if (!ctx.mounted) return;
                        if (res['success'] == true) {
                          Navigator.pop(ctx);
                          _tampilkanPesan(res['message']);
                        } else {
                          setDialogState(() => isSaving = false);
                          _tampilkanPesan(res['message'], isError: true);
                        }
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        _tampilkanPesan('Terjadi kesalahan: $e', isError: true);
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1565D8),
                foregroundColor: Colors.white,
              ),
              child: isSaving
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  void _tampilkanPesan(String pesan, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pesan),
        backgroundColor: isError ? Colors.red.shade600 : const Color(0xFF16A34A),
      ),
    );
  }

  Future<void> _logout() async {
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
    final profil = (_user?['profil'] ?? _user?['profil_pengguna']) as Map?;
    final namaLengkap = (profil?['nama_lengkap'] ??
            _user?['nama_lengkap'] ??
            _user?['nama_pengguna'] ??
            'Karyawan')
        .toString();
    final username = (_user?['nama_pengguna'] ?? '-').toString();
    final email = (_user?['email'] ?? profil?['email'] ?? '-').toString();
    final peran = (_user?['peran'] ?? 'member').toString().toUpperCase();
    final nip = (profil?['nip'] ?? profil?['nik'] ?? '-').toString();
    final jabatan = (profil?['jabatan'] ?? '-').toString();
    final departemen = (profil?['departemen'] ?? profil?['divisi'] ?? '-').toString();
    final noHp = (profil?['no_hp'] ?? profil?['telepon'] ?? '-').toString();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF4F7FB),
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Profil Saya',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ),
      drawer: widget.isAdmin ? const AdminDrawer(currentRoute: 'profil') : null,
      body: RefreshIndicator(
        onRefresh: _muatProfil,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Header Kartu Profil
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1557B0), Color(0xFF2176E5)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: Colors.white,
                          child: Text(
                            namaLengkap.isNotEmpty
                                ? namaLengkap[0].toUpperCase()
                                : 'K',
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1565D8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          namaLengkap,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '@$username',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            peran,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 2. Detail Informasi Karyawan
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x08000000),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: _isLoading
                        ? const Padding(
                            padding: EdgeInsets.all(20),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        : Column(
                            children: [
                              _buildInfoRow(Icons.badge_outlined, 'NIP / ID', nip),
                              const Divider(height: 20),
                              _buildInfoRow(Icons.work_outline_rounded, 'Jabatan', jabatan),
                              const Divider(height: 20),
                              _buildInfoRow(Icons.apartment_rounded, 'Departemen', departemen),
                              const Divider(height: 20),
                              _buildInfoRow(Icons.email_outlined, 'Email', email),
                              const Divider(height: 20),
                              _buildInfoRow(Icons.phone_outlined, 'No. HP', noHp),
                            ],
                          ),
                  ),
                  const SizedBox(height: 18),

                  // 3. Tombol Ubah Password & Keluar
                  OutlinedButton.icon(
                    onPressed: _bukaDialogUbahPassword,
                    icon: const Icon(Icons.lock_reset_rounded),
                    label: const Text('Ubah Password'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1565D8),
                      side: const BorderSide(color: Color(0xFF1565D8)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _logout,
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Keluar Akun'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: widget.isAdmin ? const AdminCenterFab() : null,
      floatingActionButtonLocation: widget.isAdmin
          ? FloatingActionButtonLocation.centerDocked
          : null,
      bottomNavigationBar: widget.isAdmin
          ? const AdminBottomNav(currentIndex: 3)
          : null,
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: const Color(0xFF1565D8)),
        const SizedBox(width: 12),
        Text(
          label,
          style: const TextStyle(fontSize: 13.5, color: Color(0xFF64748B)),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }
}