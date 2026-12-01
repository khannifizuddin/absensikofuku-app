import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../main.dart';
import '../../services/admin_service.dart';
import '../../widgets/admin_bottom_nav.dart';
import '../../widgets/admin_drawer.dart';

class AdminLokasiScreen extends StatefulWidget {
  const AdminLokasiScreen({super.key});

  @override
  State<AdminLokasiScreen> createState() => _AdminLokasiScreenState();
}

class _AdminLokasiScreenState extends State<AdminLokasiScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isGettingLocation = false;
  String? _errorMessage;
  int? _lokasiId;

  final _formKey = GlobalKey<FormState>();
  final TextEditingController _namaLokasiController = TextEditingController();
  final TextEditingController _latitudeController = TextEditingController();
  final TextEditingController _longitudeController = TextEditingController();
  final TextEditingController _radiusController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadLokasiData();
  }

  @override
  void dispose() {
    _namaLokasiController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    _radiusController.dispose();
    super.dispose();
  }

  Future<void> _loadLokasiData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await AdminService.getLokasiKantor();
      if (!mounted) return;

      if (response['success'] == true) {
        final data = response['data'] ?? {};
        setState(() {
          _lokasiId = int.tryParse(
            data['lokasi_id']?.toString() ?? data['id']?.toString() ?? '',
          );
          _namaLokasiController.text =
              (data['nama_lokasi'] ?? data['nama'] ?? 'Kantor Pusat')
                  .toString();
          _latitudeController.text =
              (data['lintang'] ?? data['latitude'] ?? '-6.2088000').toString();
          _longitudeController.text =
              (data['garis_bujur'] ?? data['longitude'] ?? '106.8456000')
                  .toString();
          _radiusController.text =
              (data['radius_meter'] ?? data['radius'] ?? '100').toString();
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage =
              response['message'] ?? 'Gagal memuat pengaturan lokasi';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Terjadi kesalahan koneksi: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _useCurrentGpsLocation() async {
    setState(() {
      _isGettingLocation = true;
    });

    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Layanan GPS / Lokasi tidak aktif pada perangkat.');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Izin akses lokasi ditolak.');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Izin akses lokasi ditolak permanen. Aktifkan melalui pengaturan aplikasi.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;
      setState(() {
        _latitudeController.text = position.latitude.toStringAsFixed(7);
        _longitudeController.text = position.longitude.toStringAsFixed(7);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Koordinat GPS saat ini berhasil diambil.'),
          backgroundColor: Color(0xFF16A34A),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isGettingLocation = false;
        });
      }
    }
  }

  Future<void> _saveLokasiSettings() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final payload = {
        'nama_lokasi': _namaLokasiController.text.trim(),
        'lintang': double.parse(_latitudeController.text.trim()),
        'garis_bujur': double.parse(_longitudeController.text.trim()),
        'radius_meter': int.parse(_radiusController.text.trim()),
      };

      final response = await AdminService.updateLokasiKantor(
        payload,
        _lokasiId,
      );
      if (!mounted) return;

      if (response['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pengaturan lokasi dan radius berhasil disimpan.'),
            backgroundColor: Color(0xFF16A34A),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              response['message'] ?? 'Gagal menyimpan pengaturan lokasi.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final pageBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final fieldBg = isDark ? const Color(0xFF0F172A) : Colors.transparent;
    final borderColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final inputBorderColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFCBD5E1);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final accentColor = isDark
        ? const Color(0xFF60A5FA)
        : const Color(0xFF1E3A8A);
    final primaryBtnColor = isDark
        ? const Color(0xFF2563EB)
        : const Color(0xFF1E3A8A);

    InputDecoration buildInputDeco({
      required String label,
      required IconData icon,
      String? hintText,
      String? suffixText,
    }) {
      return InputDecoration(
        labelText: label,
        hintText: hintText,
        suffixText: suffixText,
        labelStyle: TextStyle(color: textSecondary),
        hintStyle: TextStyle(color: textSecondary),
        suffixStyle: TextStyle(color: textSecondary),
        prefixIcon: Icon(icon, color: accentColor),
        filled: isDark,
        fillColor: fieldBg,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: inputBorderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: isDark ? const Color(0xFFF87171) : Colors.red,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: isDark ? const Color(0xFFF87171) : Colors.red,
            width: 1.5,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        title: const Text(
          'Pengaturan Lokasi & Radius',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: isDark
            ? const Color(0xFF0F172A)
            : const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat Ulang',
            onPressed: _loadLokasiData,
          ),
        ],
      ),
      drawer: const AdminDrawer(currentRoute: 'izin'),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? _buildErrorView(isDark: isDark, textSecondary: textSecondary)
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoBanner(isDark: isDark, accentColor: accentColor),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                        boxShadow: isDark
                            ? null
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Konfigurasi Titik Absensi',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _namaLokasiController,
                            style: TextStyle(color: textPrimary),
                            decoration: buildInputDeco(
                              label: 'Nama Lokasi / Kantor',
                              icon: Icons.business_rounded,
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Nama lokasi wajib diisi';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _latitudeController,
                            style: TextStyle(color: textPrimary),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration: buildInputDeco(
                              label: 'Latitude',
                              icon: Icons.explore_rounded,
                              hintText: 'Contoh: -6.2088000',
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Latitude wajib diisi';
                              }
                              final parsed = double.tryParse(val.trim());
                              if (parsed == null ||
                                  parsed < -90 ||
                                  parsed > 90) {
                                return 'Masukkan nilai latitude yang valid (-90 s/d 90)';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _longitudeController,
                            style: TextStyle(color: textPrimary),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration: buildInputDeco(
                              label: 'Longitude',
                              icon: Icons.explore_outlined,
                              hintText: 'Contoh: 106.8456000',
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Longitude wajib diisi';
                              }
                              final parsed = double.tryParse(val.trim());
                              if (parsed == null ||
                                  parsed < -180 ||
                                  parsed > 180) {
                                return 'Masukkan nilai longitude yang valid (-180 s/d 180)';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _isGettingLocation
                                  ? null
                                  : _useCurrentGpsLocation,
                              icon: _isGettingLocation
                                  ? SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: accentColor,
                                      ),
                                    )
                                  : Icon(
                                      Icons.my_location_rounded,
                                      color: accentColor,
                                    ),
                              label: Text(
                                _isGettingLocation
                                    ? 'Mengambil Koordinat GPS...'
                                    : 'Gunakan Koordinat GPS Saat Ini',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: accentColor,
                                side: BorderSide(color: accentColor),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _radiusController,
                            style: TextStyle(color: textPrimary),
                            keyboardType: TextInputType.number,
                            decoration: buildInputDeco(
                              label: 'Radius Maksimal Absensi (Meter)',
                              icon: Icons.radar_rounded,
                              hintText: 'Contoh: 100',
                              suffixText: 'meter',
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Radius wajib diisi';
                              }
                              final parsed = int.tryParse(val.trim());
                              if (parsed == null || parsed < 10) {
                                return 'Radius minimal 10 meter';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _saveLokasiSettings,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_rounded),
                        label: Text(
                          _isSaving
                              ? 'Menyimpan...'
                              : 'Simpan Pengaturan Lokasi',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryBtnColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      floatingActionButton: const AdminCenterFab(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: const AdminBottomNav(currentIndex: 2),
    );
  }

  Widget _buildInfoBanner({required bool isDark, required Color accentColor}) {
    final bannerBg = isDark
        ? const Color(0xFF172554).withValues(alpha: 0.65)
        : const Color(0xFF2563EB).withValues(alpha: 0.08);
    final bannerBorder = isDark
        ? const Color(0xFF3B82F6).withValues(alpha: 0.4)
        : const Color(0xFF2563EB).withValues(alpha: 0.25);
    final bannerText = isDark
        ? const Color(0xFFBFDBFE)
        : const Color(0xFF1E3A8A);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bannerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: bannerBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: accentColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Karyawan hanya dapat melakukan absensi masuk dan pulang jika berada dalam radius yang ditentukan dari titik koordinat kantor.',
              style: TextStyle(fontSize: 12.5, color: bannerText),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView({required bool isDark, required Color textSecondary}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 56,
              color: isDark ? const Color(0xFFF87171) : Colors.red,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(color: textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadLokasiData,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
              style: ElevatedButton.styleFrom(
                backgroundColor: isDark
                    ? const Color(0xFF2563EB)
                    : const Color(0xFF1E3A8A),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
