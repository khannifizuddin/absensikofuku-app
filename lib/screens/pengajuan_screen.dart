import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../main.dart';
import '../services/izin_service.dart';

typedef IzinItem = Map<String, dynamic>;
typedef IzinList = List<IzinItem>;

class PengajuanScreen extends StatefulWidget {
  const PengajuanScreen({super.key});

  @override
  State<PengajuanScreen> createState() => _PengajuanScreenState();
}

class _PengajuanScreenState extends State<PengajuanScreen> {
  String _jenisIzin = 'cuti'; // 'cuti', 'izin', 'sakit'
  DateTime? _tanggalMulai;
  DateTime? _tanggalSelesai;
  final _alasanController = TextEditingController();
  XFile? _lampiran;

  bool _isSubmitting = false;
  bool _isLoadingList = true;
  IzinList _daftarIzin = [];

  @override
  void initState() {
    super.initState();
    _muatDaftarIzin();
  }

  DateTime _hariIniTanpaJam() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  ({
    Color cardBg,
    Color border,
    Color accent,
    Color pillTrack,
    Color fieldBg,
    Color uploadBg,
  })
  _temaJenisIzin(String jenis, {required bool isDark}) {
    switch (jenis) {
      case 'izin':
        return isDark
            ? (
                cardBg: const Color(0xFF1E293B),
                border: const Color(0xFF92400E),
                accent: const Color(0xFFFBBF24),
                pillTrack: const Color(0xFF0F172A),
                fieldBg: const Color(0xFF0F172A),
                uploadBg: const Color(0xFF451A03),
              )
            : (
                cardBg: const Color(0xFFFFFBEB),
                border: const Color(0xFFFDE68A),
                accent: const Color(0xFFD97706),
                pillTrack: const Color(0xFFFEF3C7),
                fieldBg: const Color(0xFFFFFEFA),
                uploadBg: const Color(0xFFFEF3C7),
              );
      case 'sakit':
        return isDark
            ? (
                cardBg: const Color(0xFF1E293B),
                border: const Color(0xFF9F1239),
                accent: const Color(0xFFFB7185),
                pillTrack: const Color(0xFF0F172A),
                fieldBg: const Color(0xFF0F172A),
                uploadBg: const Color(0xFF4C0519),
              )
            : (
                cardBg: const Color(0xFFFFF1F2),
                border: const Color(0xFFFECDD3),
                accent: const Color(0xFFE11D48),
                pillTrack: const Color(0xFFFFE4E6),
                fieldBg: const Color(0xFFFFFAFA),
                uploadBg: const Color(0xFFFFE4E6),
              );
      case 'cuti':
      default:
        return isDark
            ? (
                cardBg: const Color(0xFF1E293B),
                border: const Color(0xFF1E40AF),
                accent: const Color(0xFF60A5FA),
                pillTrack: const Color(0xFF0F172A),
                fieldBg: const Color(0xFF0F172A),
                uploadBg: const Color(0xFF172554),
              )
            : (
                cardBg: const Color(0xFFEFF6FF),
                border: const Color(0xFFBFDBFE),
                accent: const Color(0xFF1565D8),
                pillTrack: const Color(0xFFDBEAFE),
                fieldBg: const Color(0xFFFAFCFF),
                uploadBg: const Color(0xFFDBEAFE),
              );
    }
  }

  ({Color bg, Color text}) _warnaStatus(String status, {required bool isDark}) {
    final s = status.trim().toLowerCase();
    if (s == 'disetujui' || s == 'approved') {
      return isDark
          ? (bg: const Color(0xFF14532D), text: const Color(0xFF4ADE80))
          : (bg: const Color(0xFFE6F6EC), text: const Color(0xFF16A34A));
    }
    if (s == 'ditolak' ||
        s == 'rejected' ||
        s == 'dibatalkan' ||
        s == 'cancelled') {
      return isDark
          ? (bg: const Color(0xFF7F1D1D), text: const Color(0xFFF87171))
          : (bg: const Color(0xFFFDECEC), text: const Color(0xFFDC2626));
    }
    return isDark
        ? (bg: const Color(0xFF713F12), text: const Color(0xFFFACC15))
        : (bg: const Color(0xFFFEF3C7), text: const Color(0xFFD97706));
  }

  String _hitungDurasiHari(String mulaiStr, String selesaiStr) {
    final dMulai = DateTime.tryParse(mulaiStr);
    final dSelesai = DateTime.tryParse(selesaiStr);
    if (dMulai == null || dSelesai == null) return '-';
    final start = DateTime(dMulai.year, dMulai.month, dMulai.day);
    final end = DateTime(dSelesai.year, dSelesai.month, dSelesai.day);
    if (end.isBefore(start)) return '-';
    final hari = end.difference(start).inDays + 1;
    return '$hari Hari';
  }

  Future<void> _muatDaftarIzin() async {
    setState(() => _isLoadingList = true);
    try {
      final res = await IzinService.getDaftarIzin();
      if (!mounted) return;
      if (res['success'] == true && res['list'] is List) {
        final IzinList items = [];
        for (final row in res['list'] as List) {
          if (row is Map) {
            items.add(IzinItem.from(row));
          }
        }
        setState(() => _daftarIzin = items);
      }
    } catch (_) {
      // Abaikan jika gagal memuat daftar
    } finally {
      if (mounted) setState(() => _isLoadingList = false);
    }
  }

  Future<void> _pilihTanggal({required bool isMulai}) async {
    final today = _hariIniTanpaJam();
    final maxDate = DateTime(today.year + 1, today.month, today.day);
    final isDark = AbsensiApp.isDark(context);

    final minDate = isMulai
        ? today
        : ((_tanggalMulai != null && !_tanggalMulai!.isBefore(today))
              ? DateTime(
                  _tanggalMulai!.year,
                  _tanggalMulai!.month,
                  _tanggalMulai!.day,
                )
              : today);

    final rawInitial = isMulai
        ? (_tanggalMulai ?? minDate)
        : (_tanggalSelesai ?? _tanggalMulai ?? minDate);

    final normalizedInitial = DateTime(
      rawInitial.year,
      rawInitial.month,
      rawInitial.day,
    );

    final initial = normalizedInitial.isBefore(minDate)
        ? minDate
        : (normalizedInitial.isAfter(maxDate) ? maxDate : normalizedInitial);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDate,
      lastDate: maxDate,
      helpText: isMulai ? 'Pilih Tanggal Mulai' : 'Pilih Tanggal Selesai',
      builder: (pickerCtx, child) {
        final base = Theme.of(pickerCtx);
        return Theme(
          data: base.copyWith(
            colorScheme: base.colorScheme.copyWith(
              primary: isDark
                  ? const Color(0xFF3B82F6)
                  : const Color(0xFF1565D8),
              onPrimary: Colors.white,
              surface: isDark ? const Color(0xFF1E293B) : Colors.white,
              onSurface: isDark
                  ? const Color(0xFFF8FAFC)
                  : const Color(0xFF0F172A),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      final cleanPicked = DateTime(picked.year, picked.month, picked.day);
      if (cleanPicked.isBefore(minDate)) {
        _tampilkanPesan(
          isMulai
              ? 'Tanggal mulai tidak boleh sebelum hari ini.'
              : 'Tanggal selesai tidak boleh sebelum tanggal mulai.',
          isError: true,
        );
        return;
      }

      setState(() {
        if (isMulai) {
          _tanggalMulai = cleanPicked;
          if (_tanggalSelesai != null &&
              _tanggalSelesai!.isBefore(cleanPicked)) {
            _tanggalSelesai = cleanPicked;
          }
        } else {
          _tanggalSelesai = cleanPicked;
        }
      });
    }
  }

  Future<void> _pilihFileLampiran() async {
    final picker = ImagePicker();
    final XFile? file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );

    if (file != null) {
      setState(() => _lampiran = file);
    }
  }

  Future<void> _kirimPengajuan() async {
    final alasan = _alasanController.text.trim();
    final today = _hariIniTanpaJam();

    if (_tanggalMulai == null || _tanggalSelesai == null || alasan.isEmpty) {
      _tampilkanPesan(
        'Tanggal mulai, tanggal selesai, dan alasan wajib diisi.',
        isError: true,
      );
      return;
    }

    final cleanMulai = DateTime(
      _tanggalMulai!.year,
      _tanggalMulai!.month,
      _tanggalMulai!.day,
    );
    final cleanSelesai = DateTime(
      _tanggalSelesai!.year,
      _tanggalSelesai!.month,
      _tanggalSelesai!.day,
    );

    if (cleanMulai.isBefore(today)) {
      _tampilkanPesan(
        'Pengajuan tidak bisa backdate (tanggal mulai minimal hari ini).',
        isError: true,
      );
      return;
    }

    if (cleanSelesai.isBefore(cleanMulai)) {
      _tampilkanPesan(
        'Tanggal selesai tidak boleh lebih awal dari tanggal mulai.',
        isError: true,
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final fmt = DateFormat('yyyy-MM-dd');
      final res = await IzinService.ajukanIzin(
        jenisIzin: _jenisIzin,
        tanggalMulai: fmt.format(cleanMulai),
        tanggalSelesai: fmt.format(cleanSelesai),
        alasan: alasan,
        lampiran: _lampiran,
      );

      if (!mounted) return;

      if (res['success'] == true) {
        _tampilkanPesan(res['message'] ?? 'Pengajuan berhasil dikirim!');
        setState(() {
          _tanggalMulai = null;
          _tanggalSelesai = null;
          _lampiran = null;
          _alasanController.clear();
        });
        await _muatDaftarIzin();
      } else {
        _tampilkanPesan(
          res['message'] ?? 'Gagal mengirim pengajuan.',
          isError: true,
        );
      }
    } catch (e) {
      if (!mounted) return;
      _tampilkanPesan('Terjadi kesalahan: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _batalkan(int id) async {
    final res = await IzinService.batalkanIzin(id);
    if (!mounted) return;
    _tampilkanPesan(
      res['message'] ?? 'Status diperbarui',
      isError: res['success'] != true,
    );
    if (res['success'] == true) {
      await _muatDaftarIzin();
    }
  }

  void _tampilkanDetailPengajuan(IzinItem item) {
    final isDark = AbsensiApp.isDark(context);
    final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final textMuted = isDark
        ? const Color(0xFFE2E8F0)
        : const Color(0xFF1E293B);
    final noteColor = isDark
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF334155);

    final idRaw = item['id'];
    final int? id = idRaw is int
        ? idRaw
        : int.tryParse(idRaw?.toString() ?? '');

    final jenisRaw = (item['jenis_izin'] ?? item['jenis'] ?? '-')
        .toString()
        .toLowerCase();
    final jenisLabel = jenisRaw.isEmpty ? '-' : jenisRaw.toUpperCase();

    final mulai = (item['tgl_mulai'] ?? item['tanggal_mulai'] ?? '-')
        .toString();
    final selesai = (item['tgl_selesai'] ?? item['tanggal_selesai'] ?? '-')
        .toString();
    final durasi = _hitungDurasiHari(mulai, selesai);

    final alasan = (item['alasan'] ?? '-').toString().trim();
    final status = (item['status_persetujuan'] ?? item['status'] ?? 'menunggu')
        .toString();
    final catatan =
        (item['catatan_admin'] ??
                item['catatan'] ??
                item['keterangan_persetujuan'] ??
                '')
            .toString()
            .trim();
    final lampiranRaw =
        (item['lampiran'] ?? item['file_lampiran'] ?? item['bukti'] ?? '')
            .toString()
            .trim();

    final temaJenis = _temaJenisIzin(jenisRaw, isDark: isDark);
    final badge = _warnaStatus(status, isDark: isDark);

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: dialogBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: temaJenis.uploadBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: temaJenis.border),
                ),
                child: Text(
                  jenisLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: temaJenis.accent,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badge.bg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: badge.text,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Detail Pengajuan',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                _buildDetailBaris(
                  'Periode',
                  '$mulai s/d $selesai',
                  labelColor: textSecondary,
                  valueColor: textPrimary,
                ),
                const SizedBox(height: 8),
                _buildDetailBaris(
                  'Durasi',
                  durasi,
                  labelColor: textSecondary,
                  valueColor: textPrimary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Alasan',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: temaJenis.fieldBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: temaJenis.border),
                  ),
                  child: Text(
                    alasan.isEmpty ? '-' : alasan,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: textMuted,
                      height: 1.4,
                    ),
                  ),
                ),
                if (lampiranRaw.isNotEmpty && lampiranRaw != 'null') ...[
                  const SizedBox(height: 12),
                  _buildDetailBaris(
                    'Lampiran',
                    lampiranRaw.split('/').last,
                    labelColor: textSecondary,
                    valueColor: textPrimary,
                  ),
                ],
                if (catatan.isNotEmpty && catatan != 'null') ...[
                  const SizedBox(height: 12),
                  Text(
                    'Catatan Persetujuan',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    catatan,
                    style: TextStyle(fontSize: 13, color: noteColor),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            if (status.toLowerCase() == 'menunggu' && id != null)
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogCtx);
                  _batalkan(id);
                },
                style: TextButton.styleFrom(
                  foregroundColor: isDark
                      ? const Color(0xFFF87171)
                      : const Color(0xFFDC2626),
                ),
                child: const Text(
                  'Batalkan Pengajuan',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogCtx),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1565D8),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Tutup',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailBaris(
    String label,
    String nilai, {
    required Color labelColor,
    required Color valueColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: labelColor,
            ),
          ),
        ),
        Text(': ', style: TextStyle(fontSize: 12.5, color: labelColor)),
        Expanded(
          child: Text(
            nilai,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }

  void _tampilkanPesan(String pesan, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pesan),
        backgroundColor: isError
            ? Colors.red.shade600
            : const Color(0xFF16A34A),
      ),
    );
  }

  @override
  void dispose() {
    _alasanController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
    final pageBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF4F7FB);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final fieldLabelColor = isDark
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF334155);
    final hintColor = isDark
        ? const Color(0xFF64748B)
        : const Color(0xFF94A3B8);

    final displayFmt = DateFormat('dd MMM yyyy');
    final tema = _temaJenisIzin(_jenisIzin, isDark: isDark);

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: pageBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Pengajuan Cuti/Izin/Sakit',
          style: TextStyle(
            color: textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _muatDaftarIzin,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Kartu Form Pengajuan dengan Latar Berbeda per Jenis
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: tema.cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: tema.border, width: 1.2),
                      boxShadow: isDark
                          ? null
                          : const [
                              BoxShadow(
                                color: Color(0x0A000000),
                                blurRadius: 10,
                                offset: Offset(0, 3),
                              ),
                            ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Segmented Pill: Cuti | Izin | Sakit
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: tema.pillTrack,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Row(
                            children: [
                              _buildJenisTab(
                                'Cuti',
                                'cuti',
                                tema.accent,
                                isDark: isDark,
                              ),
                              _buildJenisTab(
                                'Izin',
                                'izin',
                                tema.accent,
                                isDark: isDark,
                              ),
                              _buildJenisTab(
                                'Sakit',
                                'sakit',
                                tema.accent,
                                isDark: isDark,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Tanggal Mulai
                        Text(
                          'Tanggal Mulai *',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: fieldLabelColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _buildDateSelector(
                          text: _tanggalMulai != null
                              ? displayFmt.format(_tanggalMulai!)
                              : 'Pilih Tanggal',
                          hasValue: _tanggalMulai != null,
                          fillColor: tema.fieldBg,
                          borderColor: tema.border,
                          iconColor: tema.accent,
                          textColor: _tanggalMulai != null
                              ? textPrimary
                              : hintColor,
                          onTap: () => _pilihTanggal(isMulai: true),
                        ),
                        const SizedBox(height: 14),

                        // Tanggal Selesai
                        Text(
                          'Tanggal Selesai *',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: fieldLabelColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _buildDateSelector(
                          text: _tanggalSelesai != null
                              ? displayFmt.format(_tanggalSelesai!)
                              : 'Pilih Tanggal',
                          hasValue: _tanggalSelesai != null,
                          fillColor: tema.fieldBg,
                          borderColor: tema.border,
                          iconColor: tema.accent,
                          textColor: _tanggalSelesai != null
                              ? textPrimary
                              : hintColor,
                          onTap: () => _pilihTanggal(isMulai: false),
                        ),
                        const SizedBox(height: 14),

                        // Alasan
                        Text(
                          'Alasan *',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: fieldLabelColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _alasanController,
                          maxLines: 3,
                          style: TextStyle(color: textPrimary, fontSize: 13.5),
                          decoration: InputDecoration(
                            hintText: 'Tuliskan alasan pengajuan...',
                            hintStyle: TextStyle(
                              color: hintColor,
                              fontSize: 13.5,
                            ),
                            filled: true,
                            fillColor: tema.fieldBg,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: tema.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: tema.accent,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Lampiran Opsional
                        Text(
                          'Lampiran (Opsional)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: fieldLabelColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: _pilihFileLampiran,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 16,
                              horizontal: 14,
                            ),
                            decoration: BoxDecoration(
                              color: tema.uploadBg.withValues(
                                alpha: isDark ? 0.65 : 0.55,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: tema.border),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  _lampiran != null
                                      ? Icons.insert_drive_file_rounded
                                      : Icons.cloud_upload_rounded,
                                  color: tema.accent,
                                  size: 28,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _lampiran != null
                                      ? _lampiran!.name
                                      : 'Unggah File (PDF/JPG/PNG)',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: tema.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Tombol Kirim Pengajuan
                        SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            onPressed: _isSubmitting ? null : _kirimPengajuan,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: tema.accent,
                              foregroundColor: isDark
                                  ? const Color(0xFF0B1120)
                                  : Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _isSubmitting
                                ? SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: isDark
                                          ? const Color(0xFF0B1120)
                                          : Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Kirim Pengajuan',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 2. Daftar Riwayat Pengajuan Saya
                  Text(
                    'Riwayat Pengajuan Saya',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_isLoadingList)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_daftarIzin.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'Belum ada riwayat pengajuan izin.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: textSecondary),
                      ),
                    )
                  else
                    ..._daftarIzin.map(
                      (item) => _buildKartuRiwayatIzin(item, isDark: isDark),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildJenisTab(
    String label,
    String value,
    Color activeColor, {
    required bool isDark,
  }) {
    final active = _jenisIzin == value;
    final inactiveColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _jenisIzin = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? activeColor : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: active
                  ? (isDark ? const Color(0xFF0B1120) : Colors.white)
                  : inactiveColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDateSelector({
    required String text,
    required bool hasValue,
    required Color fillColor,
    required Color borderColor,
    required Color iconColor,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today_outlined, size: 18, color: iconColor),
            const SizedBox(width: 10),
            Text(text, style: TextStyle(fontSize: 14, color: textColor)),
          ],
        ),
      ),
    );
  }

  Widget _buildKartuRiwayatIzin(IzinItem item, {required bool isDark}) {
    final id = item['id'];
    final jenisRaw = (item['jenis_izin'] ?? item['jenis'] ?? '-')
        .toString()
        .toLowerCase();
    final jenis = jenisRaw.toUpperCase();
    final mulai = (item['tgl_mulai'] ?? item['tanggal_mulai'] ?? '').toString();
    final selesai = (item['tgl_selesai'] ?? item['tanggal_selesai'] ?? '')
        .toString();
    final alasan = (item['alasan'] ?? '-').toString();
    final status = (item['status_persetujuan'] ?? item['status'] ?? 'menunggu')
        .toString();

    final temaJenis = _temaJenisIzin(jenisRaw, isDark: isDark);
    final badge = _warnaStatus(status, isDark: isDark);
    final dateColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final alasanColor = isDark
        ? const Color(0xFFE2E8F0)
        : const Color(0xFF334155);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: temaJenis.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: temaJenis.border),
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x08000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      child: InkWell(
        onTap: () => _tampilkanDetailPengajuan(item),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    jenis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: temaJenis.accent,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badge.bg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      status.toUpperCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: badge.text,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '$mulai s/d $selesai',
                style: TextStyle(fontSize: 12.5, color: dateColor),
              ),
              const SizedBox(height: 4),
              Text(
                alasan,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: alasanColor),
              ),
              if (status.toLowerCase() == 'menunggu' && id is int) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => _batalkan(id),
                    style: TextButton.styleFrom(
                      foregroundColor: isDark
                          ? const Color(0xFFF87171)
                          : const Color(0xFFDC2626),
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(60, 28),
                    ),
                    child: const Text(
                      'Batalkan Pengajuan',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
