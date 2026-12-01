import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../config/api_config.dart';
import '../main.dart';
import '../services/absensi_service.dart';
import '../services/auth_service.dart';

typedef RiwayatItem = Map<String, dynamic>;

class _BadgeStyle {
  final String text;
  final Color bg;
  final Color fg;
  final Color border;
  final Color accent;

  const _BadgeStyle({
    required this.text,
    required this.bg,
    required this.fg,
    required this.border,
    required this.accent,
  });
}

class RiwayatScreen extends StatefulWidget {
  const RiwayatScreen({super.key});

  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  String _filter = 'semua'; // 'semua', 'masuk', 'keluar'
  DateTime _selectedMonth = DateTime.now();
  List<RiwayatItem> _logs = [];
  final Map<String, Uint8List> _fotoCache = {};

  late final AnimationController _refreshController;

  @override
  void initState() {
    super.initState();
    _refreshController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _muatRiwayat();
  }

  @override
  void dispose() {
    _refreshController.dispose();
    super.dispose();
  }

  String _formatJamTanpaDetik(String? rawJam) {
    if (rawJam == null) return '--:--';
    final trimmed = rawJam.trim();
    if (trimmed.isEmpty || trimmed == 'null') return '--:--';
    final formatted = AbsensiService.formatJamMenit(trimmed);
    if (formatted.length >= 5 && formatted.contains(':')) {
      return formatted.substring(0, 5);
    }
    return trimmed;
  }

  String _formatTanggal(String raw) {
    try {
      final dt = DateTime.parse(raw);
      return DateFormat('EEEE, dd MMM yyyy', 'id_ID').format(dt);
    } catch (_) {
      return raw;
    }
  }

  String _bulanKey(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    return '${dt.year}-$m';
  }

  String? _ekstrakBulanKeyDariTanggal(String rawTanggal) {
    final clean = rawTanggal.trim();
    if (clean.isEmpty || clean == 'null') return null;
    try {
      final dt = DateTime.parse(clean);
      return _bulanKey(dt);
    } catch (_) {
      final match = RegExp(r'(\d{4})[-/](\d{1,2})').firstMatch(clean);
      if (match != null) {
        final year = match.group(1)!;
        final month = match.group(2)!.padLeft(2, '0');
        return '$year-$month';
      }
      return null;
    }
  }

  Future<void> _pilihBulan() async {
    final now = DateTime.now();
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

    final List<DateTime> daftarBulan = List.generate(
      12,
      (i) => DateTime(now.year, now.month - i, 1),
    );

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetCtx).size.height * 0.68,
          ),
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A0F172A),
                blurRadius: 24,
                offset: Offset(0, -6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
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
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 14, 12),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1E3A8A).withValues(alpha: 0.45)
                            : const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF3B82F6).withValues(alpha: 0.4)
                              : const Color(0xFFBFDBFE),
                        ),
                      ),
                      child: const Icon(
                        Icons.calendar_month_rounded,
                        color: Color(0xFF3B82F6),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pilih Bulan Riwayat',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Saring data kehadiran berdasarkan periode',
                            style: TextStyle(
                              fontSize: 12,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        if (mounted) {
                          setState(() {
                            _selectedMonth = DateTime(now.year, now.month, 1);
                          });
                        }
                        Navigator.pop(sheetCtx);
                      },
                      icon: const Icon(Icons.today_rounded, size: 16),
                      label: const Text(
                        'Bulan Ini',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF3B82F6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderColor),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
                  itemCount: daftarBulan.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final dt = daftarBulan[index];
                    final isSelected =
                        dt.year == _selectedMonth.year &&
                        dt.month == _selectedMonth.month;
                    final isCurrentMonth =
                        dt.year == now.year && dt.month == now.month;
                    final label = DateFormat('MMMM yyyy', 'id_ID').format(dt);

                    return Material(
                      color: isSelected
                          ? (isDark
                                ? const Color(0xFF1D4ED8)
                                      .withValues(alpha: 0.25)
                                : const Color(0xFFEFF6FF))
                          : cardIdleBg,
                      borderRadius: BorderRadius.circular(15),
                      child: InkWell(
                        onTap: () {
                          if (mounted) {
                            setState(() => _selectedMonth = dt);
                          }
                          Navigator.pop(sheetCtx);
                        },
                        borderRadius: BorderRadius.circular(15),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFF3B82F6)
                                  : borderColor,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                        color: isSelected
                                            ? (isDark
                                                  ? const Color(0xFF60A5FA)
                                                  : const Color(0xFF1565D8))
                                            : textPrimary,
                                      ),
                                    ),
                                    if (isCurrentMonth) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? const Color(0xFF16A34A)
                                                    .withValues(alpha: 0.22)
                                              : const Color(0xFFDCFCE7),
                                          borderRadius: BorderRadius.circular(
                                            99,
                                          ),
                                        ),
                                        child: Text(
                                          'Aktif',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? const Color(0xFF4ADE80)
                                                : const Color(0xFF15803D),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (isSelected)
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
                                )
                              else
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: textSecondary,
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String? _ekstrakUrlFoto(Map row, {required bool isMasuk}) {
    final mapsToCheck = [
      row,
      if (row['absensi'] is Map) row['absensi'] as Map,
      if (row['detail'] is Map) row['detail'] as Map,
      if (row['data'] is Map) row['data'] as Map,
    ];

    final keys = isMasuk
        ? const [
            'foto_masuk_url',
            'foto_masuk',
            'foto_absen_masuk_url',
            'foto_absen_masuk',
            'foto',
            'foto_url',
          ]
        : const [
            'foto_keluar_url',
            'foto_keluar',
            'foto_absen_keluar_url',
            'foto_absen_keluar',
            'foto',
            'foto_url',
          ];

    for (final m in mapsToCheck) {
      for (final k in keys) {
        final val = m[k];
        if (val == null) continue;
        final str = val.toString().trim();
        if (str.isNotEmpty && str != 'null') {
          return str;
        }
      }
    }

    final absensiId = row['absensi_id'] ?? row['id'];
    if (absensiId != null && absensiId.toString().trim().isNotEmpty) {
      final tipe = isMasuk ? 'masuk' : 'keluar';
      return '${ApiConfig.baseUrl}/absensi/${absensiId.toString().trim()}/foto/$tipe';
    }

    return null;
  }

  String? _normalisasiUrlFoto(String? rawUrl) {
    if (rawUrl == null) return null;
    final clean = rawUrl.trim();
    if (clean.isEmpty || clean == 'null') return null;
    if (clean.startsWith('data:image')) return clean;

    final rootUrl = ApiConfig.baseUrl.replaceFirst(RegExp(r'/api/?$'), '');

    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      try {
        final parsed = Uri.parse(clean);
        final apiUri = Uri.parse(ApiConfig.baseUrl);
        if (parsed.path.startsWith('/api/') ||
            (apiUri.host.isNotEmpty && parsed.host == apiUri.host)) {
          return '$rootUrl${parsed.path}${parsed.hasQuery ? '?${parsed.query}' : ''}';
        }
      } catch (_) {}
      return clean;
    }

    final noLeadingSlash = clean.replaceFirst(RegExp(r'^/+'), '');
    if (noLeadingSlash.startsWith('api/') ||
        noLeadingSlash.startsWith('storage/')) {
      return '$rootUrl/$noLeadingSlash';
    }
    return '${ApiConfig.baseUrl}/$noLeadingSlash';
  }

  Uint8List? _cobaDecodeBase64(String raw) {
    try {
      final cleaned = raw.contains(',') ? raw.split(',').last.trim() : raw;
      if (cleaned.length < 64) return null;
      final bytes = base64Decode(cleaned);
      return bytes.isNotEmpty ? Uint8List.fromList(bytes) : null;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> _ambilBytesFoto(String? rawUrl) async {
    final normalized = _normalisasiUrlFoto(rawUrl);
    if (normalized == null || normalized.isEmpty) return null;

    if (_fotoCache.containsKey(normalized)) {
      return _fotoCache[normalized];
    }

    if (normalized.startsWith('data:image')) {
      final decoded = _cobaDecodeBase64(normalized);
      if (decoded != null) _fotoCache[normalized] = decoded;
      return decoded;
    }

    final sep = normalized.contains('?') ? '&' : '?';
    final uri = Uri.parse(
      '$normalized${sep}t=${DateTime.now().millisecondsSinceEpoch}',
    );

    try {
      final rawHeaders = await AuthService.authHeaders(isJson: false);
      final headers = Map<String, String>.from(rawHeaders)
        ..remove('Content-Type')
        ..['Accept'] = 'image/*,*/*';

      final res = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 8));
      final contentType = (res.headers['content-type'] ?? '').toLowerCase();
      final isNotErrorDoc =
          !contentType.contains('application/json') &&
          !contentType.contains('text/html');

      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty && isNotErrorDoc) {
        final bytes = Uint8List.fromList(res.bodyBytes);
        _fotoCache[normalized] = bytes;
        return bytes;
      }
    } catch (_) {
      // Abaikan jika gagal memuat foto
    }
    return null;
  }

  List<RiwayatItem> _parseRiwayat(Map<String, dynamic> res) {
    final List<RiwayatItem> parsed = [];
    if (res['success'] == true && res['list'] is List) {
      for (final row in res['list'] as List) {
        if (row is! Map) continue;
        final rowMap = Map<String, dynamic>.from(row);

        final tanggalRaw = rowMap['tanggal']?.toString() ?? '';
        final tanggalFormat = _formatTanggal(tanggalRaw);
        final bulanKey = _ekstrakBulanKeyDariTanggal(tanggalRaw);
        final status =
            rowMap['status_kehadiran']?.toString() ??
            rowMap['status']?.toString() ??
            'hadir';

        final shiftNama = rowMap['shift'] is Map
            ? (rowMap['shift']['nama_shift'] ?? '').toString().trim()
            : '';

        final jamKeluar = rowMap['jam_keluar']?.toString();
        if (jamKeluar != null &&
            jamKeluar.trim().isNotEmpty &&
            jamKeluar.trim() != 'null') {
          parsed.add({
            'tipe': 'keluar',
            'tanggal': tanggalFormat,
            'tanggal_raw': tanggalRaw,
            'bulan_key': bulanKey,
            'jam': _formatJamTanpaDetik(jamKeluar),
            'status': 'selesai',
            'foto_url': _ekstrakUrlFoto(rowMap, isMasuk: false),
            'shift': shiftNama,
          });
        }

        final jamMasuk = rowMap['jam_masuk']?.toString();
        if (jamMasuk != null &&
            jamMasuk.trim().isNotEmpty &&
            jamMasuk.trim() != 'null') {
          parsed.add({
            'tipe': 'masuk',
            'tanggal': tanggalFormat,
            'tanggal_raw': tanggalRaw,
            'bulan_key': bulanKey,
            'jam': _formatJamTanpaDetik(jamMasuk),
            'status': status,
            'foto_url': _ekstrakUrlFoto(rowMap, isMasuk: true),
            'shift': shiftNama,
          });
        }
      }
    }
    return parsed;
  }

  Future<void> _muatRiwayat({bool clearCache = false}) async {
    if (clearCache) _fotoCache.clear();
    setState(() => _isLoading = true);
    _refreshController.repeat();

    try {
      final res = await AbsensiService.getRiwayat();
      if (!mounted) return;
      setState(() => _logs = _parseRiwayat(res));
    } catch (_) {
      // Abaikan jika gagal memuat
    } finally {
      _refreshController
        ..stop()
        ..reset();
      if (mounted) setState(() => _isLoading = false);
    }
  }

  _BadgeStyle _styleStatus({
    required bool isMasuk,
    required String rawStatus,
    required bool isDark,
  }) {
    if (!isMasuk) {
      return _BadgeStyle(
        text: 'SELESAI',
        bg: isDark ? const Color(0xFF0C4A6E) : const Color(0xFFE0F2FE),
        fg: isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1),
        border: isDark ? const Color(0xFF0369A1) : const Color(0xFFBAE6FD),
        accent: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
      );
    }

    final normalized = rawStatus.trim().toLowerCase();
    final label = normalized.isEmpty ? 'HADIR' : rawStatus.trim().toUpperCase();

    if (normalized.contains('telat') || normalized.contains('terlambat')) {
      return _BadgeStyle(
        text: label,
        bg: isDark ? const Color(0xFF713F12) : const Color(0xFFFEF3C7),
        fg: isDark ? const Color(0xFFFDE047) : const Color(0xFFB45309),
        border: isDark ? const Color(0xFFA16207) : const Color(0xFFFDE68A),
        accent: isDark ? const Color(0xFFFACC15) : const Color(0xFFD97706),
      );
    }

    if (normalized.contains('izin') ||
        normalized.contains('sakit') ||
        normalized.contains('cuti')) {
      return _BadgeStyle(
        text: label,
        bg: isDark ? const Color(0xFF4C1D95) : const Color(0xFFEDE9FE),
        fg: isDark ? const Color(0xFFC4B5FD) : const Color(0xFF6D28D9),
        border: isDark ? const Color(0xFF5B21B6) : const Color(0xFFDDD6FE),
        accent: isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED),
      );
    }

    if (normalized.contains('alpha') ||
        normalized.contains('mangkir') ||
        normalized.contains('ditolak') ||
        normalized.contains('boloz') ||
        normalized.contains('bolos')) {
      return _BadgeStyle(
        text: label,
        bg: isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFEE2E2),
        fg: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
        border: isDark ? const Color(0xFF991B1B) : const Color(0xFFFECACA),
        accent: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
      );
    }

    return _BadgeStyle(
      text: label,
      bg: isDark ? const Color(0xFF14532D) : const Color(0xFFDCFCE7),
      fg: isDark ? const Color(0xFF86EFAC) : const Color(0xFF15803D),
      border: isDark ? const Color(0xFF166534) : const Color(0xFFBBF7D0),
      accent: isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A),
    );
  }

  void _bukaFotoPenuh(Uint8List bytes, String judul) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF0F172A),
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460, maxHeight: 540),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.photo_camera_rounded,
                      color: Colors.white70,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        judul,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: InteractiveViewer(
                      child: Image.memory(bytes, fit: BoxFit.contain),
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

  void _tampilkanDetailRiwayat(RiwayatItem item) {
    final isDark = AbsensiApp.isDark(context);
    final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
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

    final isMasuk = item['tipe'] == 'masuk';
    final badge = _styleStatus(
      isMasuk: isMasuk,
      rawStatus: item['status']?.toString() ?? '',
      isDark: isDark,
    );
    final fotoUrl = item['foto_url']?.toString();
    final shiftNama = (item['shift'] ?? '').toString().trim();
    final futureFoto = _ambilBytesFoto(fotoUrl);
    final judulDetail = isMasuk ? 'Detail Absen Masuk' : 'Detail Absen Keluar';

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return Dialog(
          backgroundColor: dialogBg,
          surfaceTintColor: dialogBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380, maxHeight: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Strip Berwarna
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                  decoration: BoxDecoration(
                    color: badge.bg.withValues(alpha: isDark ? 0.5 : 0.55),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    border: Border(
                      bottom: BorderSide(
                        color: badge.border.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: dialogBg,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: badge.border),
                        ),
                        child: Icon(
                          isMasuk ? Icons.login_rounded : Icons.logout_rounded,
                          color: badge.accent,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          judulDetail,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: dialogBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: badge.border),
                        ),
                        child: Text(
                          badge.text,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: badge.fg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Konten Foto & Metadata
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FutureBuilder<Uint8List?>(
                          future: futureFoto,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return Container(
                                height: 195,
                                decoration: BoxDecoration(
                                  color: boxBg,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Center(
                                  child: SizedBox(
                                    width: 26,
                                    height: 26,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                    ),
                                  ),
                                ),
                              );
                            }

                            final bytes = snapshot.data;
                            if (bytes != null && bytes.isNotEmpty) {
                              return Stack(
                                children: [
                                  GestureDetector(
                                    onTap: () =>
                                        _bukaFotoPenuh(bytes, judulDetail),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: Image.memory(
                                        bytes,
                                        height: 195,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    right: 10,
                                    bottom: 10,
                                    child: InkWell(
                                      onTap: () =>
                                          _bukaFotoPenuh(bytes, judulDetail),
                                      borderRadius: BorderRadius.circular(20),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xB30F172A),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.zoom_in_rounded,
                                              color: Colors.white,
                                              size: 14,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'Perbesar',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }

                            return Container(
                              height: 165,
                              decoration: BoxDecoration(
                                color: boxBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.no_photography_outlined,
                                    size: 34,
                                    color: textSecondary,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Foto absensi tidak tersedia',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: boxBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            children: [
                              _buildInfoRow(
                                Icons.calendar_today_rounded,
                                'Tanggal',
                                '${item['tanggal']}',
                                isDark: isDark,
                              ),
                              Divider(height: 14, color: borderColor),
                              _buildInfoRow(
                                Icons.schedule_rounded,
                                'Jam',
                                '${item['jam']}',
                                isDark: isDark,
                                tabular: true,
                              ),
                              if (shiftNama.isNotEmpty) ...[
                                Divider(height: 14, color: borderColor),
                                _buildInfoRow(
                                  Icons.badge_outlined,
                                  'Shift',
                                  shiftNama,
                                  isDark: isDark,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 44,
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(dialogCtx),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1565D8),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Tutup',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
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
    String nilai, {
    required bool isDark,
    bool tabular = false,
  }) {
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);

    return Row(
      children: [
        Icon(icon, size: 16, color: textSecondary),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: textSecondary,
          ),
        ),
        const Spacer(),
        Text(
          nilai,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: textPrimary,
            fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
          ),
        ),
      ],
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
    final segmentBg = isDark
        ? const Color(0xFF1E293B)
        : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final textMuted = isDark
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF475569);
    final accentBlue = isDark
        ? const Color(0xFF60A5FA)
        : const Color(0xFF1565D8);

    final targetBulanKey = _bulanKey(_selectedMonth);
    final labelBulan = DateFormat('MMMM yyyy', 'id_ID').format(_selectedMonth);

    final monthlyLogs = _logs
        .where((e) => e['bulan_key'] == targetBulanKey)
        .toList();

    final totalMasuk = monthlyLogs.where((e) => e['tipe'] == 'masuk').length;
    final totalKeluar = monthlyLogs.where((e) => e['tipe'] == 'keluar').length;

    final filteredLogs = _filter == 'semua'
        ? monthlyLogs
        : monthlyLogs.where((item) => item['tipe'] == _filter).toList();

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: pageBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Riwayat Absensi',
          style: TextStyle(
            color: textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 18,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              onPressed: () => _muatRiwayat(clearCache: true),
              tooltip: 'Muat ulang',
              icon: RotationTransition(
                turns: _refreshController,
                child: Icon(Icons.refresh_rounded, color: accentBlue),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            children: [
              // Pemilih Bulan Otomatis (Default Bulan Aktif)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Row(
                  children: [
                    InkWell(
                      onTap: _pilihBulan,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_month_rounded,
                              size: 16,
                              color: accentBlue,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              labelBulan,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 17,
                              color: textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Filter per bulan',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              // Ringkasan Stat Pill (Sesuai Bulan Terpilih)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    _buildSummaryChip(
                      label: 'Total',
                      count: monthlyLogs.length,
                      color: accentBlue,
                      filterKey: 'semua',
                      isDark: isDark,
                    ),
                    const SizedBox(width: 8),
                    _buildSummaryChip(
                      label: 'Masuk',
                      count: totalMasuk,
                      color: isDark
                          ? const Color(0xFF4ADE80)
                          : const Color(0xFF16A34A),
                      filterKey: 'masuk',
                      isDark: isDark,
                    ),
                    const SizedBox(width: 8),
                    _buildSummaryChip(
                      label: 'Keluar',
                      count: totalKeluar,
                      color: isDark
                          ? const Color(0xFF38BDF8)
                          : const Color(0xFF0284C7),
                      filterKey: 'keluar',
                      isDark: isDark,
                    ),
                  ],
                ),
              ),

              // Filter Segmented Pill: Semua | Masuk | Keluar
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: segmentBg,
                    borderRadius: BorderRadius.circular(24),
                    border: isDark ? Border.all(color: borderColor) : null,
                  ),
                  child: Row(
                    children: [
                      _buildFilterTab('Semua', 'semua', isDark: isDark),
                      _buildFilterTab('Masuk', 'masuk', isDark: isDark),
                      _buildFilterTab('Keluar', 'keluar', isDark: isDark),
                    ],
                  ),
                ),
              ),

              // Daftar Log Absensi
              Expanded(
                child: _isLoading && _logs.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : filteredLogs.isEmpty
                    ? RefreshIndicator(
                        onRefresh: () => _muatRiwayat(clearCache: true),
                        child: ListView(
                          children: [
                            const SizedBox(height: 110),
                            Center(
                              child: Column(
                                children: [
                                  Container(
                                    width: 56,
                                    height: 56,
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: Icon(
                                      Icons.history_toggle_off_rounded,
                                      color: textSecondary,
                                      size: 28,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Belum ada riwayat absensi di $labelBulan.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: textSecondary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => _muatRiwayat(clearCache: true),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 2, 20, 24),
                          itemCount: filteredLogs.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = filteredLogs[index];
                            final isMasuk = item['tipe'] == 'masuk';
                            final badge = _styleStatus(
                              isMasuk: isMasuk,
                              rawStatus: item['status']?.toString() ?? '',
                              isDark: isDark,
                            );

                            return Container(
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: borderColor),
                                boxShadow: isDark
                                    ? null
                                    : const [
                                        BoxShadow(
                                          color: Color(0x070F172A),
                                          blurRadius: 10,
                                          offset: Offset(0, 3),
                                        ),
                                      ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () => _tampilkanDetailRiwayat(item),
                                    child: IntrinsicHeight(
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Container(
                                            width: 4,
                                            color: badge.accent,
                                          ),
                                          Expanded(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    12,
                                                    14,
                                                    14,
                                                    14,
                                                  ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 42,
                                                    height: 42,
                                                    decoration: BoxDecoration(
                                                      color: badge.bg,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            13,
                                                          ),
                                                    ),
                                                    child: Icon(
                                                      isMasuk
                                                          ? Icons
                                                                .arrow_upward_rounded
                                                          : Icons
                                                                .arrow_downward_rounded,
                                                      color: badge.accent,
                                                      size: 20,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          '${item['tanggal']}',
                                                          style: TextStyle(
                                                            fontSize: 13.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: textPrimary,
                                                            letterSpacing: -0.2,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          height: 4,
                                                        ),
                                                        Row(
                                                          children: [
                                                            Text(
                                                              isMasuk
                                                                  ? 'Absen Masuk'
                                                                  : 'Absen Keluar',
                                                              style: TextStyle(
                                                                fontSize: 12.5,
                                                                color:
                                                                    textMuted,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w500,
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              width: 6,
                                                            ),
                                                            Icon(
                                                              Icons
                                                                  .chevron_right_rounded,
                                                              size: 16,
                                                              color:
                                                                  textSecondary,
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.end,
                                                    children: [
                                                      Text(
                                                        '${item['jam']}',
                                                        style: TextStyle(
                                                          fontSize: 14,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: textPrimary,
                                                          fontFeatures: const [
                                                            FontFeature.tabularFigures(),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(height: 5),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 10,
                                                              vertical: 4,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: badge.bg,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                20,
                                                              ),
                                                          border: Border.all(
                                                            color: badge.border,
                                                            width: 1,
                                                          ),
                                                        ),
                                                        child: Text(
                                                          badge.text,
                                                          style: TextStyle(
                                                            fontSize: 10.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            letterSpacing: 0.4,
                                                            color: badge.fg,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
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
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryChip({
    required String label,
    required int count,
    required Color color,
    required String filterKey,
    required bool isDark,
  }) {
    final selected = _filter == filterKey;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final unselectedBg = isDark
        ? const Color(0xFF1E293B).withValues(alpha: 0.55)
        : Colors.white.withValues(alpha: 0.7);
    final borderColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _filter = filterKey),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? cardBg : unselectedBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? color.withValues(alpha: 0.55) : borderColor,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                '$label ',
                style: TextStyle(
                  fontSize: 11.5,
                  color: textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 12.5,
                  color: textPrimary,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterTab(String label, String value, {required bool isDark}) {
    final active = _filter == value;
    final inactiveColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _filter = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF1565D8) : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            boxShadow: active
                ? const [
                    BoxShadow(
                      color: Color(0x261565D8),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: active ? Colors.white : inactiveColor,
            ),
          ),
        ),
      ),
    );
  }
}
