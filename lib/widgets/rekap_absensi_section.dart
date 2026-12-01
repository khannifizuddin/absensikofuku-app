import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../main.dart';
import '../services/absensi_service.dart';
import '../services/izin_service.dart';

class RekapAbsensiSection extends StatefulWidget {
  final VoidCallback? onLihatSelengkapnya;

  const RekapAbsensiSection({super.key, this.onLihatSelengkapnya});

  @override
  State<RekapAbsensiSection> createState() => _RekapAbsensiSectionState();
}

class _RekapAbsensiSectionState extends State<RekapAbsensiSection> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  bool _isLoading = true;
  bool _showAllDetails = false;

  int _hadir = 0;
  int _izin = 0;
  int _sakit = 0;
  int _cuti = 0;
  int _hariKerjaBerjalan = 0;
  int _totalHariKerjaBulan = 21;
  double _persentase = 0;
  List _detailList = [];

  static const _namaBulan = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const _namaHariSingkat = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  static const _namaBulanSingkat = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  @override
  void initState() {
    super.initState();
    _loadRekap();
  }

  /// Menghitung total hari kerja (Senin–Jumat) dalam 1 bulan penuh sesuai kalender bulan tersebut
  int _hitungTotalHariKerjaSebulan(int year, int month) {
    final daysInMonth = DateUtils.getDaysInMonth(year, month);
    int kerja = 0;
    for (int d = 1; d <= daysInMonth; d++) {
      final weekday = DateTime(year, month, d).weekday;
      if (weekday != DateTime.saturday && weekday != DateTime.sunday) {
        kerja++;
      }
    }
    return kerja;
  }

  /// Menghitung hari kerja (Senin–Jumat) yang sudah berjalan sampai hari ini
  /// untuk bulan berjalan, atau 1 bulan penuh jika memilih bulan sebelumnya.
  int _hitungHariKerjaBerjalan(int year, int month) {
    final now = DateTime.now();
    final daysInMonth = DateUtils.getDaysInMonth(year, month);
    final batasHari = (year == now.year && month == now.month)
        ? now.day
        : daysInMonth;

    int kerja = 0;
    for (int d = 1; d <= batasHari; d++) {
      final weekday = DateTime(year, month, d).weekday;
      if (weekday != DateTime.saturday && weekday != DateTime.sunday) {
        kerja++;
      }
    }
    return kerja;
  }

  bool _isHariKerja(DateTime dt) {
    return dt.weekday != DateTime.saturday && dt.weekday != DateTime.sunday;
  }

  List _extractList(dynamic raw) {
    if (raw is List) return raw;
    if (raw is Map) {
      if (raw['list'] is List) return raw['list'] as List;
      if (raw['riwayat'] is List) return raw['riwayat'] as List;
      if (raw['data'] is List) return raw['data'] as List;
      if (raw['data'] is Map && raw['data']['data'] is List) {
        return raw['data']['data'] as List;
      }
    }
    return [];
  }

  DateTime? _parseTanggalItem(Map item) {
    final candidates = [
      item['tanggal'],
      item['tanggal_absensi'],
      item['tgl_absensi'],
      item['waktu_masuk'],
      item['created_at'],
    ];
    for (final c in candidates) {
      if (c == null) continue;
      final str = c.toString().trim();
      if (str.isEmpty || str == 'null') continue;
      final parsed = DateTime.tryParse(str);
      if (parsed != null) return parsed;
      if (str.length >= 10) {
        final dateOnly = DateTime.tryParse(str.substring(0, 10));
        if (dateOnly != null) return dateOnly;
      }
    }
    return null;
  }

  Future<void> _loadRekap() async {
    setState(() => _isLoading = true);
    try {
      final resRiwayat = await AbsensiService.getRiwayat();
      final resIzin = await IzinService.getDaftarIzin();

      final rawRiwayat = _extractList(resRiwayat);
      final rawIzin = _extractList(resIzin);

      int hadirCount = 0;
      int hadirHariKerja = 0;
      int izinCount = 0;
      int sakitCount = 0;
      int cutiCount = 0;
      final List filteredDetail = [];

      for (final item in rawRiwayat) {
        if (item is! Map) continue;
        final dt = _parseTanggalItem(item);
        if (dt == null) continue;
        if (dt.year != _selectedMonth.year ||
            dt.month != _selectedMonth.month) {
          continue;
        }

        final status = (item['status'] ?? item['status_kehadiran'] ?? 'hadir')
            .toString()
            .toLowerCase();
        final isHadirStatus =
            status.contains('hadir') ||
            status.contains('tepat') ||
            status.contains('terlambat') ||
            status.contains('telat') ||
            (status.isEmpty &&
                (item['jam_masuk'] ?? item['waktu_masuk']) != null);

        if (isHadirStatus) {
          hadirCount++;
          if (_isHariKerja(dt)) {
            hadirHariKerja++;
          }
        } else if (status.contains('izin')) {
          izinCount++;
        } else if (status.contains('sakit')) {
          sakitCount++;
        } else if (status.contains('cuti')) {
          cutiCount++;
        } else if ((item['jam_masuk'] ?? item['waktu_masuk']) != null) {
          hadirCount++;
          if (_isHariKerja(dt)) {
            hadirHariKerja++;
          }
        }

        final normalized = Map<String, dynamic>.from(item);
        normalized['tanggal'] ??= dt.toIso8601String();
        filteredDetail.add(normalized);
      }

      for (final iz in rawIzin) {
        if (iz is! Map) continue;
        final statusApproval = (iz['status'] ?? iz['status_approval'] ?? '')
            .toString()
            .toLowerCase();
        if (statusApproval != 'disetujui' && statusApproval != 'approved') {
          continue;
        }

        final mulai = DateTime.tryParse(
          (iz['tgl_mulai'] ?? iz['tanggal_mulai'] ?? '').toString(),
        );
        final selesai =
            DateTime.tryParse(
              (iz['tgl_selesai'] ?? iz['tanggal_selesai'] ?? '').toString(),
            ) ??
            mulai;
        if (mulai == null) continue;

        final jenis = (iz['jenis_izin'] ?? iz['jenis'] ?? '')
            .toString()
            .toLowerCase();
        DateTime cursor = mulai;
        while (!cursor.isAfter(selesai!)) {
          if (cursor.year == _selectedMonth.year &&
              cursor.month == _selectedMonth.month &&
              _isHariKerja(cursor)) {
            if (jenis.contains('sakit')) {
              sakitCount++;
            } else if (jenis.contains('cuti')) {
              cutiCount++;
            } else {
              izinCount++;
            }
          }
          cursor = cursor.add(const Duration(days: 1));
        }
      }

      filteredDetail.sort((a, b) {
        final da = _parseTanggalItem(a) ?? DateTime(2000);
        final db = _parseTanggalItem(b) ?? DateTime(2000);
        return db.compareTo(da);
      });

      final totalBulanIni = _hitungTotalHariKerjaSebulan(
        _selectedMonth.year,
        _selectedMonth.month,
      );
      final berjalanSampaiHariIni = _hitungHariKerjaBerjalan(
        _selectedMonth.year,
        _selectedMonth.month,
      );
      final pembagi = math.max(1, totalBulanIni);

      final double persen = hadirHariKerja == 0
          ? 0.0
          : ((hadirHariKerja / pembagi) * 100).clamp(0.0, 100.0).toDouble();

      if (!mounted) return;
      setState(() {
        _hadir = hadirCount;
        _izin = izinCount;
        _sakit = sakitCount;
        _cuti = cutiCount;
        _hariKerjaBerjalan = berjalanSampaiHariIni;
        _totalHariKerjaBulan = totalBulanIni;
        _persentase = persen;
        _detailList = filteredDetail;
      });
    } catch (_) {
      // Abaikan jika gagal memuat
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Color _warnaPersentase(double persen, {required bool isDark}) {
    if (persen >= 90) {
      return isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);
    }
    if (persen >= 75) {
      return isDark ? const Color(0xFFFACC15) : const Color(0xFFCA8A04);
    }
    return isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
  }

  Future<void> _pilihBulan() async {
    final now = DateTime.now();
    final bulanAktif = DateTime(now.year, now.month, 1);
    final pilihan = List.generate(12, (i) {
      return DateTime(now.year, now.month - i, 1);
    });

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

    final selected = await showModalBottomSheet<DateTime>(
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
          child: SafeArea(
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
                              'Pilih Bulan Rekap',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Ringkasan kehadiran bulanan karyawan',
                              style: TextStyle(
                                fontSize: 12,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => Navigator.pop(sheetCtx, bulanAktif),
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
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    itemCount: pilihan.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final m = pilihan[idx];
                      final label = '${_namaBulan[m.month - 1]} ${m.year}';
                      final isSelected =
                          m.year == _selectedMonth.year &&
                          m.month == _selectedMonth.month;
                      final isCurrentMonth =
                          m.year == bulanAktif.year &&
                          m.month == bulanAktif.month;

                      return Material(
                        color: isSelected
                            ? (isDark
                                  ? const Color(0xFF1D4ED8)
                                        .withValues(alpha: 0.25)
                                  : const Color(0xFFEFF6FF))
                            : cardIdleBg,
                        borderRadius: BorderRadius.circular(15),
                        child: InkWell(
                          onTap: () => Navigator.pop(sheetCtx, m),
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
          ),
        );
      },
    );

    if (selected != null) {
      setState(() => _selectedMonth = selected);
      _loadRekap();
    }
  }

  String _formatTanggalItem(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    final hari = _namaHariSingkat[dt.weekday - 1];
    final bln = _namaBulanSingkat[dt.month - 1];
    return '$hari, ${dt.day.toString().padLeft(2, '0')} $bln ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AbsensiApp.isDark(context);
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
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final textMuted = isDark
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF475569);
    final accentBlue = isDark
        ? const Color(0xFF60A5FA)
        : const Color(0xFF1565D8);

    final labelBulan =
        '${_namaBulan[_selectedMonth.month - 1]} ${_selectedMonth.year}';
    final itemsToShow = _showAllDetails
        ? _detailList
        : _detailList.take(3).toList();
    final warnaStatus = _warnaPersentase(_persentase, isDark: isDark);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Judul & Pill Pemilih Bulan
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Rekap Absensi',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
            InkWell(
              onTap: _pilihBulan,
              borderRadius: BorderRadius.circular(24),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: borderColor),
                  boxShadow: isDark
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 15,
                      color: accentBlue,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      labelBulan,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: accentBlue,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (_isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          // Grid 4 Kartu Status (Hadir, Izin, Sakit, Cuti)
          Row(
            children: [
              Expanded(
                child: _buildStatusCard(
                  icon: Icons.event_available_rounded,
                  iconColor: isDark
                      ? const Color(0xFF4ADE80)
                      : const Color(0xFF16A34A),
                  bgColor: isDark
                      ? const Color(0xFF14532D)
                      : const Color(0xFFDCFCE7),
                  label: 'Hadir',
                  value: '$_hadir Hari',
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatusCard(
                  icon: Icons.access_time_filled_rounded,
                  iconColor: isDark
                      ? const Color(0xFFFACC15)
                      : const Color(0xFFCA8A04),
                  bgColor: isDark
                      ? const Color(0xFF713F12)
                      : const Color(0xFFFEF9C3),
                  label: 'Izin',
                  value: '$_izin Hari',
                  isDark: isDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildStatusCard(
                  icon: Icons.medical_services_rounded,
                  iconColor: isDark
                      ? const Color(0xFFF87171)
                      : const Color(0xFFDC2626),
                  bgColor: isDark
                      ? const Color(0xFF7F1D1D)
                      : const Color(0xFFFEE2E2),
                  label: 'Sakit',
                  value: '$_sakit Hari',
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatusCard(
                  icon: Icons.beach_access_rounded,
                  iconColor: isDark
                      ? const Color(0xFF4ADE80)
                      : const Color(0xFF16A34A),
                  bgColor: isDark
                      ? const Color(0xFF14532D)
                      : const Color(0xFFDCFCE7),
                  label: 'Cuti',
                  value: '$_cuti Hari',
                  isDark: isDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Kartu Total Kehadiran (%) + Progress Ring
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Kehadiran',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_persentase.round()}%',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$_hariKerjaBerjalan hari berjalan dari $_totalHariKerjaBulan hari total kerja bulan ini',
                        style: TextStyle(fontSize: 12, color: textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: 48,
                        height: 4,
                        decoration: BoxDecoration(
                          color: warnaStatus,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 74,
                  height: 74,
                  child: CustomPaint(
                    painter: _CircleProgressPainter(
                      progress: _persentase / 100,
                      activeColor: warnaStatus,
                      trackColor: isDark
                          ? const Color(0xFF334155)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Detail Kehadiran
          Text(
            'Detail Kehadiran',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
            child: itemsToShow.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Text(
                        'Belum ada data absensi pada bulan ini.',
                        style: TextStyle(color: textSecondary, fontSize: 13),
                      ),
                    ),
                  )
                : Column(
                    children: [
                      for (int i = 0; i < itemsToShow.length; i++) ...[
                        _buildDetailRow(
                          Map<String, dynamic>.from(itemsToShow[i]),
                          isDark: isDark,
                        ),
                        if (i < itemsToShow.length - 1)
                          Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                            color: dividerColor,
                          ),
                      ],
                      if (_detailList.length > 3) ...[
                        Divider(height: 1, color: dividerColor),
                        InkWell(
                          onTap: () {
                            if (widget.onLihatSelengkapnya != null) {
                              widget.onLihatSelengkapnya!();
                            } else {
                              setState(
                                () => _showAllDetails = !_showAllDetails,
                              );
                            }
                          },
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  _showAllDetails
                                      ? 'Sembunyikan'
                                      : 'Lihat Selengkapnya',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  _showAllDetails
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: accentBlue,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ],
    );
  }

  Widget _buildStatusCard({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String label,
    required String value,
    required bool isDark,
  }) {
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(Map<String, dynamic> item, {required bool isDark}) {
    final textPrimary = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final checkColor = isDark
        ? const Color(0xFF4ADE80)
        : const Color(0xFF16A34A);

    final tgl = _formatTanggalItem((item['tanggal'] ?? '').toString());
    final jamMasuk = AbsensiService.formatJamMenit(
      (item['jam_masuk'] ?? item['waktu_masuk'] ?? '--:--').toString(),
    );
    final jamKeluar = AbsensiService.formatJamMenit(
      (item['jam_keluar'] ?? item['waktu_keluar'] ?? '--:--').toString(),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline_rounded, color: checkColor, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tgl,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textPrimary,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Masuk $jamMasuk',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Keluar $jamKeluar',
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CircleProgressPainter extends CustomPainter {
  final double progress;
  final Color activeColor;
  final Color trackColor;

  _CircleProgressPainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 6;
    const strokeWidth = 9.0;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CircleProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor;
  }
}
