import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../main.dart';
import '../../services/admin_service.dart';
import '../../widgets/admin_bottom_nav.dart';

class AdminLokasiScreen extends StatefulWidget {
  final int bottomNavIndex;

  const AdminLokasiScreen({super.key, this.bottomNavIndex = 0});

  @override
  State<AdminLokasiScreen> createState() => _AdminLokasiScreenState();
}

class _AdminLokasiScreenState extends State<AdminLokasiScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaCtrl = TextEditingController(text: 'Kantor Pusat');
  final _latCtrl = TextEditingController(text: '-6.2834667');
  final _lngCtrl = TextEditingController(text: '107.0735272');
  final _radiusCtrl = TextEditingController(text: '100');

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isFetchingGps = false;
  int? _lokasiId;

  static const List<int> _presetRadius = [50, 100, 200, 500];

  @override
  void initState() {
    super.initState();
    _loadLokasi();
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _radiusCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLokasi() async {
    setState(() => _isLoading = true);
    try {
      final res = await AdminService.getLokasiKantor();
      if (!mounted) return;
      final data = res['data'];
      if (data is Map) {
        final map = Map<String, dynamic>.from(data);
        final rawId = map['lokasi_id'] ?? map['id'];
        _lokasiId = int.tryParse((rawId ?? '').toString());
        if ((map['nama_lokasi'] ?? '').toString().trim().isNotEmpty) {
          _namaCtrl.text = map['nama_lokasi'].toString();
        }
        final lat = map['lintang'] ?? map['latitude'];
        final lng = map['garis_bujur'] ?? map['longitude'];
        final rad = map['radius_meter'] ?? map['radius'];
        if (lat != null && lat.toString().isNotEmpty) {
          _latCtrl.text = lat.toString();
        }
        if (lng != null && lng.toString().isNotEmpty) {
          _lngCtrl.text = lng.toString();
        }
        if (rad != null && rad.toString().isNotEmpty) {
          _radiusCtrl.text = rad.toString();
        }
      }
    } catch (_) {
      // Tetap gunakan nilai default jika gagal memuat awal
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _ambilKoordinatGps() async {
    setState(() => _isFetchingGps = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showSnack(
          'Layanan GPS / lokasi perangkat belum aktif.',
          isError: true,
        );
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showSnack('Izin akses lokasi ditolak.', isError: true);
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      setState(() {
        _latCtrl.text = pos.latitude.toStringAsFixed(7);
        _lngCtrl.text = pos.longitude.toStringAsFixed(7);
      });
      _showSnack('Koordinat GPS berhasil diperbarui.');
    } catch (e) {
      _showSnack('Gagal mengambil GPS: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isFetchingGps = false);
      }
    }
  }

  Future<void> _simpanLokasi() async {
    if (!_formKey.currentState!.validate()) return;

    final lat = double.tryParse(_latCtrl.text.trim());
    final lng = double.tryParse(_lngCtrl.text.trim());
    final radius = int.tryParse(_radiusCtrl.text.trim());

    if (lat == null || lng == null || radius == null) {
      _showSnack(
        'Pastikan koordinat dan radius berupa angka valid.',
        isError: true,
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final payload = <String, dynamic>{
        if (_lokasiId != null) 'lokasi_id': _lokasiId,
        'nama_lokasi': _namaCtrl.text.trim(),
        'lintang': lat,
        'garis_bujur': lng,
        'radius_meter': radius,
      };

      final res = await AdminService.updateLokasiKantor(payload, _lokasiId);
      if (!mounted) return;
      if (res['success'] == true) {
        setState(() {});
        _showSnack(
          res['message']?.toString() ?? 'Pengaturan lokasi berhasil disimpan.',
        );
      } else {
        _showSnack(
          res['message']?.toString() ?? 'Gagal menyimpan pengaturan lokasi.',
          isError: true,
        );
      }
    } catch (e) {
      _showSnack('Terjadi kesalahan: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError
            ? const Color(0xFFD93025)
            : const Color(0xFF15803D),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final pageBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF3F6FB);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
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
    final bluePrimary = isDark
        ? const Color(0xFF2563EB)
        : const Color(0xFF0B57D0);

    final activeRadius = int.tryParse(_radiusCtrl.text.trim()) ?? 100;
    final namaPreview = _namaCtrl.text.trim().isEmpty
        ? 'Kantor Pusat'
        : _namaCtrl.text.trim();
    final latPreview = _latCtrl.text.trim().isEmpty
        ? '-'
        : _latCtrl.text.trim();
    final lngPreview = _lngCtrl.text.trim().isEmpty
        ? '-'
        : _lngCtrl.text.trim();

    return Scaffold(
      backgroundColor: pageBg,
      body: Column(
        children: [
          // Header melengkung konsisten dengan layar admin lainnya
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.of(context).padding.top + 12,
              16,
              22,
            ),
            decoration: BoxDecoration(
              color: bluePrimary,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
            ),
            child: Row(
              children: [
                InkWell(
                  onTap: () => Navigator.of(context).maybePop(),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.chevron_left_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Pengaturan Lokasi & Radius',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _isLoading ? null : _loadLokasi,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.refresh_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Kartu ringkasan zona geofence aktif
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: isDark
                                    ? [
                                        const Color(0xFF172554),
                                        const Color(0xFF1E3A8A),
                                      ]
                                    : [
                                        const Color(0xFFEFF6FF),
                                        const Color(0xFFDBEAFE),
                                      ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: bluePrimary.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: bluePrimary.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    Icons.radar_rounded,
                                    color: bluePrimary,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              namaPreview,
                                              style: TextStyle(
                                                color: textPrimary,
                                                fontSize: 15,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: bluePrimary,
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              'Radius ${activeRadius}m',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Koordinat: $latPreview, $lngPreview',
                                        style: TextStyle(
                                          color: textSecondary,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Karyawan hanya dapat melakukan absensi masuk dan pulang saat berada di dalam radius titik kantor.',
                                        style: TextStyle(
                                          color: textSecondary,
                                          fontSize: 12,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Kartu konfigurasi titik absensi
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Konfigurasi Titik Absensi',
                                  style: TextStyle(
                                    color: textPrimary,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 14),

                                _buildLabel(
                                  'Nama Lokasi / Kantor',
                                  textSecondary,
                                ),
                                _buildInputField(
                                  controller: _namaCtrl,
                                  hintText: 'Contoh: Kantor Pusat / Warehouse',
                                  prefixIcon: Icons.apartment_rounded,
                                  fillColor: fieldBg,
                                  borderColor: borderColor,
                                  textColor: textPrimary,
                                  hintColor: textSecondary,
                                  onChanged: (_) => setState(() {}),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                      ? 'Nama lokasi wajib diisi'
                                      : null,
                                ),

                                const SizedBox(height: 12),
                                _buildLabel('Latitude', textSecondary),
                                _buildInputField(
                                  controller: _latCtrl,
                                  hintText: '-6.2834667',
                                  prefixIcon: Icons.my_location_rounded,
                                  fillColor: fieldBg,
                                  borderColor: borderColor,
                                  textColor: textPrimary,
                                  hintColor: textSecondary,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                  onChanged: (_) => setState(() {}),
                                ),

                                const SizedBox(height: 12),
                                _buildLabel('Longitude', textSecondary),
                                _buildInputField(
                                  controller: _lngCtrl,
                                  hintText: '107.0735272',
                                  prefixIcon: Icons.explore_rounded,
                                  fillColor: fieldBg,
                                  borderColor: borderColor,
                                  textColor: textPrimary,
                                  hintColor: textSecondary,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                  onChanged: (_) => setState(() {}),
                                ),

                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  height: 44,
                                  child: OutlinedButton.icon(
                                    onPressed: _isFetchingGps
                                        ? null
                                        : _ambilKoordinatGps,
                                    icon: _isFetchingGps
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : Icon(
                                            Icons.gps_fixed_rounded,
                                            size: 18,
                                            color: bluePrimary,
                                          ),
                                    label: Text(
                                      _isFetchingGps
                                          ? 'Mengambil Koordinat GPS...'
                                          : 'Gunakan Koordinat GPS Saat Ini',
                                      style: TextStyle(
                                        color: bluePrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: BorderSide(
                                        color: bluePrimary.withValues(
                                          alpha: 0.35,
                                        ),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 16),
                                _buildLabel(
                                  'Radius Maksimal Absensi (Meter)',
                                  textSecondary,
                                ),
                                _buildInputField(
                                  controller: _radiusCtrl,
                                  hintText: '100',
                                  prefixIcon: Icons.track_changes_rounded,
                                  suffixText: 'meter',
                                  fillColor: fieldBg,
                                  borderColor: borderColor,
                                  textColor: textPrimary,
                                  hintColor: textSecondary,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                ),

                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _presetRadius.map((val) {
                                    final selected = activeRadius == val;
                                    return ChoiceChip(
                                      label: Text('${val}m'),
                                      selected: selected,
                                      selectedColor: bluePrimary,
                                      labelStyle: TextStyle(
                                        color: selected
                                            ? Colors.white
                                            : textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                      onSelected: (_) {
                                        setState(() {
                                          _radiusCtrl.text = '$val';
                                        });
                                      },
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),

                          SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: _isSaving ? null : _simpanLokasi,
                              icon: _isSaving
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.save_rounded,
                                      size: 20,
                                      color: Colors.white,
                                    ),
                              label: Text(
                                _isSaving
                                    ? 'Menyimpan...'
                                    : 'Simpan Pengaturan Lokasi',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: bluePrimary,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: AdminBottomNav(currentIndex: widget.bottomNavIndex),
    );
  }

  Widget _buildLabel(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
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
    String? suffixText,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      validator: validator,
      style: TextStyle(
        color: textColor,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(color: hintColor, fontWeight: FontWeight.w400),
        prefixIcon: Icon(prefixIcon, size: 20, color: hintColor),
        suffixText: suffixText,
        suffixStyle: TextStyle(
          color: hintColor,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
        filled: true,
        fillColor: fillColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF0B57D0), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD93025)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD93025), width: 1.5),
        ),
      ),
    );
  }
}
