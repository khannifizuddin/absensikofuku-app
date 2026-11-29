import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../services/absensi_service.dart';

typedef KameraResult = Map<String, dynamic>;

class AbsenCameraScreen extends StatefulWidget {
  final String tipe; // 'masuk' atau 'keluar'

  const AbsenCameraScreen({super.key, required this.tipe});

  @override
  State<AbsenCameraScreen> createState() => _AbsenCameraScreenState();
}

class _AbsenCameraScreenState extends State<AbsenCameraScreen> {
  CameraController? _cameraController;
  bool _isCameraReady = false;
  String? _cameraError;

  Position? _posisiUser;
  double? _jarakMeter;
  double _radiusMaksimal = 100.0;
  bool _dalamRadius = false;
  bool _isLoadingLokasi = true;
  String _pesanLokasi = 'Mendeteksi lokasi GPS Anda...';

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _inisialisasiKamera();
    _cekLokasiDanRadius();
  }

  Future<void> _inisialisasiKamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() => _cameraError = 'Perangkat kamera tidak ditemukan.');
        }
        return;
      }

      // Pilih kamera depan jika tersedia
      CameraDescription kameraDipilih = cameras.first;
      for (final cam in cameras) {
        if (cam.lensDirection == CameraLensDirection.front) {
          kameraDipilih = cam;
          break;
        }
      }

      final controller = CameraController(
        kameraDipilih,
        ResolutionPreset.medium,
        enableAudio: false,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _isCameraReady = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _cameraError = 'Izin kamera ditolak atau tidak tersedia.');
      }
    }
  }

  Future<void> _cekLokasiDanRadius() async {
    setState(() => _isLoadingLokasi = true);
    try {
      LocationPermission izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) {
        izin = await Geolocator.requestPermission();
      }
      if (izin == LocationPermission.denied ||
          izin == LocationPermission.deniedForever) {
        if (mounted) {
          setState(() {
            _isLoadingLokasi = false;
            _pesanLokasi = 'Izin lokasi GPS ditolak.';
          });
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      // Ambil titik koordinat kantor dari backend
      double? latKantor;
      double? lngKantor;
      double radius = 100.0;

      try {
        final resLokasi = await AbsensiService.getLokasiKantor();
        if (resLokasi['success'] == true && resLokasi['data'] != null) {
          final raw = resLokasi['data'];
          final Map lokasiMap = raw is List && raw.isNotEmpty
              ? raw.first as Map
              : (raw is Map ? raw : {});

          latKantor = double.tryParse(
            (lokasiMap['latitude'] ?? lokasiMap['lintang'] ?? '').toString(),
          );
          lngKantor = double.tryParse(
            (lokasiMap['longitude'] ?? lokasiMap['garis_bujur'] ?? '').toString(),
          );
          radius = double.tryParse(
                (lokasiMap['radius'] ?? lokasiMap['radius_meter'] ?? 100)
                    .toString(),
              ) ??
              100.0;
        }
      } catch (_) {
        // Fallback jika endpoint lokasi tidak mengembalikan data
      }

      if (!mounted) return;

      if (latKantor != null && lngKantor != null) {
        final jarak = Geolocator.distanceBetween(
          pos.latitude,
          pos.longitude,
          latKantor,
          lngKantor,
        );
        setState(() {
          _posisiUser = pos;
          _jarakMeter = jarak;
          _radiusMaksimal = radius;
          _dalamRadius = jarak <= radius;
          _isLoadingLokasi = false;
          _pesanLokasi = _dalamRadius
              ? 'Dalam radius ${radius.toInt()} meter'
              : 'Di luar radius (${jarak.toInt()}m dari ${radius.toInt()}m)';
        });
      } else {
        setState(() {
          _posisiUser = pos;
          _dalamRadius = true;
          _isLoadingLokasi = false;
          _pesanLokasi =
              'GPS aktif (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingLokasi = false;
          _pesanLokasi = 'Gagal mendapatkan lokasi GPS.';
        });
      }
    }
  }

  Future<void> _ambilFotoDanKirim() async {
    if (_isSubmitting) return;

    if (!_isCameraReady || _cameraController == null) {
      _tampilkanPesan('Kamera belum siap.', isError: true);
      return;
    }

    if (_posisiUser == null) {
      _tampilkanPesan('Lokasi GPS belum terdeteksi.', isError: true);
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final XFile fotoSelfie = await _cameraController!.takePicture();

      final KameraResult res = await AbsensiService.kirimAbsensi(
        tipe: widget.tipe,
        latitude: _posisiUser!.latitude,
        longitude: _posisiUser!.longitude,
        foto: fotoSelfie,
      );

      if (!mounted) return;

      if (res['success'] == true) {
        Navigator.pop(context, res);
      } else {
        setState(() => _isSubmitting = false);
        _tampilkanPesan(
          res['message'] ?? 'Gagal melakukan absensi.',
          isError: true,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _tampilkanPesan('Terjadi kesalahan: $e', isError: true);
    }
  }

  void _tampilkanPesan(String pesan, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pesan),
        backgroundColor: isError ? Colors.red.shade600 : const Color(0xFF16A34A),
      ),
    );
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMasuk = widget.tipe == 'masuk';
    final judul = isMasuk ? 'Absen Masuk' : 'Absen Keluar';

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF4F7FB),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Color(0xFF0F172A),
            size: 20,
          ),
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
        ),
        title: Text(
          judul,
          style: const TextStyle(
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Arahkan wajah Anda\nke dalam area kamera',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.4,
                      color: Color(0xFF334155),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 1. Kotak Live Camera Preview + Bingkai Sudut Biru
                  AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x14000000),
                            blurRadius: 14,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (_isCameraReady && _cameraController != null)
                              FittedBox(
                                fit: BoxFit.cover,
                                child: SizedBox(
                                  width: _cameraController!
                                          .value.previewSize?.height ??
                                      300,
                                  height: _cameraController!
                                          .value.previewSize?.width ??
                                      300,
                                  child: CameraPreview(_cameraController!),
                                ),
                              )
                            else if (_cameraError != null)
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Text(
                                    _cameraError!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                              )
                            else
                              const Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                ),
                              ),

                            // Overlay Bingkai Sudut Wajah
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _FaceFramePainter(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 2. Kartu Status Lokasi Anda
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0A000000),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _dalamRadius
                                ? const Color(0xFFE6F6EC)
                                : const Color(0xFFFEF3C7),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _dalamRadius
                                ? Icons.verified_user_rounded
                                : Icons.location_on_rounded,
                            color: _dalamRadius
                                ? const Color(0xFF16A34A)
                                : const Color(0xFFD97706),
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Lokasi Anda',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _pesanLokasi,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF475569),
                                ),
                              ),
                              if (!_isLoadingLokasi && _jarakMeter != null) ...[
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Text(
                                      _dalamRadius
                                          ? 'dari titik absensi '
                                          : 'maksimal ${_radiusMaksimal.toInt()} meter ',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: _dalamRadius
                                            ? const Color(0xFF16A34A)
                                            : const Color(0xFFDC2626),
                                      ),
                                    ),
                                    if (_dalamRadius)
                                      const Icon(
                                        Icons.check_rounded,
                                        size: 16,
                                        color: Color(0xFF16A34A),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed:
                              _isLoadingLokasi ? null : _cekLokasiDanRadius,
                          icon: const Icon(
                            Icons.refresh_rounded,
                            color: Color(0xFF64748B),
                          ),
                          tooltip: 'Perbarui GPS',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 3. Tombol Selfie & Kirim Absensi
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: (_isSubmitting ||
                              !_isCameraReady ||
                              _posisiUser == null)
                          ? null
                          : _ambilFotoDanKirim,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.center_focus_strong_rounded),
                      label: Text(
                        _isSubmitting ? 'Memproses...' : 'Ambil Foto & $judul',
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2B6CB0),
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: const Color(0xFF93C5FD),
                        disabledForegroundColor: Colors.white,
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
      ),
    );
  }
}

/// Menggambar 4 sudut bingkai biru + lingkaran target halus di tengah kamera
class _FaceFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF2563EB)
      ..strokeWidth = 4.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final guidePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    const margin = 34.0;
    const cornerLen = 36.0;
    const radius = 16.0;

    final left = margin;
    final top = margin;
    final right = size.width - margin;
    final bottom = size.height - margin;

    // Sudut Kiri Atas
    final tl = Path()
      ..moveTo(left, top + cornerLen)
      ..lineTo(left, top + radius)
      ..quadraticBezierTo(left, top, left + radius, top)
      ..lineTo(left + cornerLen, top);

    // Sudut Kanan Atas
    final tr = Path()
      ..moveTo(right - cornerLen, top)
      ..lineTo(right - radius, top)
      ..quadraticBezierTo(right, top, right, top + radius)
      ..lineTo(right, top + cornerLen);

    // Sudut Kiri Bawah
    final bl = Path()
      ..moveTo(left, bottom - cornerLen)
      ..lineTo(left, bottom - radius)
      ..quadraticBezierTo(left, bottom, left + radius, bottom)
      ..lineTo(left + cornerLen, bottom);

    // Sudut Kanan Bawah
    final br = Path()
      ..moveTo(right - cornerLen, bottom)
      ..lineTo(right - radius, bottom)
      ..quadraticBezierTo(right, bottom, right, bottom - radius)
      ..lineTo(right, bottom - cornerLen);

    canvas.drawPath(tl, paint);
    canvas.drawPath(tr, paint);
    canvas.drawPath(bl, paint);
    canvas.drawPath(br, paint);

    // Garis bantu tengah halus
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(center, size.width * 0.25, guidePaint);
    canvas.drawLine(
      Offset(left + 12, center.dy),
      Offset(right - 12, center.dy),
      guidePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}