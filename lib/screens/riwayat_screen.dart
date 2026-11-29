import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/absensi_service.dart';

typedef RiwayatItem = Map<String, dynamic>;

class RiwayatScreen extends StatefulWidget {
  const RiwayatScreen({super.key});

  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen> {
  bool _isLoading = true;
  String _filter = 'semua'; // 'semua', 'masuk', 'keluar'
  List<RiwayatItem> _logs = [];

  @override
  void initState() {
    super.initState();
    _muatRiwayat();
  }

  Future<void> _muatRiwayat() async {
    setState(() => _isLoading = true);

    try {
      final res = await AbsensiService.getRiwayat();
      if (!mounted) return;

      final List<RiwayatItem> parsed = [];
      if (res['success'] == true && res['list'] is List) {
        for (final row in res['list'] as List) {
          if (row is! Map) continue;
          final tanggalRaw = row['tanggal']?.toString() ?? '';
          final tanggalFormat = _formatTanggal(tanggalRaw);
          final status = row['status_kehadiran']?.toString() ?? 'hadir';

          final jamKeluar = row['jam_keluar']?.toString();
          if (jamKeluar != null && jamKeluar.isNotEmpty) {
            parsed.add({
              'tipe': 'keluar',
              'tanggal': tanggalFormat,
              'jam': jamKeluar,
              'status': status,
            });
          }

          final jamMasuk = row['jam_masuk']?.toString();
          if (jamMasuk != null && jamMasuk.isNotEmpty) {
            parsed.add({
              'tipe': 'masuk',
              'tanggal': tanggalFormat,
              'jam': jamMasuk,
              'status': status,
            });
          }
        }
      }

      setState(() => _logs = parsed);
    } catch (_) {
      // Abaikan jika gagal memuat
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatTanggal(String raw) {
    try {
      final dt = DateTime.parse(raw);
      return DateFormat('dd MMM yyyy').format(dt);
    } catch (_) {
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredLogs = _filter == 'semua'
        ? _logs
        : _logs.where((item) => item['tipe'] == _filter).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF4F7FB),
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Riwayat Absensi',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _muatRiwayat,
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF1565D8)),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            children: [
              // Filter Segmented Pill: Semua | Masuk | Keluar
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    children: [
                      _buildFilterTab('Semua', 'semua'),
                      _buildFilterTab('Masuk', 'masuk'),
                      _buildFilterTab('Keluar', 'keluar'),
                    ],
                  ),
                ),
              ),

              // Daftar Log Absensi
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : filteredLogs.isEmpty
                        ? RefreshIndicator(
                            onRefresh: _muatRiwayat,
                            child: ListView(
                              children: const [
                                SizedBox(height: 120),
                                Center(
                                  child: Text(
                                    'Belum ada data riwayat absensi.',
                                    style: TextStyle(
                                      color: Color(0xFF64748B),
                                      fontSize: 14.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _muatRiwayat,
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                              itemCount: filteredLogs.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final item = filteredLogs[index];
                                final isMasuk = item['tipe'] == 'masuk';

                                return Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x08000000),
                                        blurRadius: 8,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: isMasuk
                                              ? const Color(0xFFE6F6EC)
                                              : const Color(0xFFFDECEC),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          isMasuk
                                              ? Icons.arrow_upward_rounded
                                              : Icons.arrow_downward_rounded,
                                          color: isMasuk
                                              ? const Color(0xFF16A34A)
                                              : const Color(0xFFDC2626),
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${item['tanggal']} • ${item['jam']}',
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              isMasuk
                                                  ? 'Absen Masuk'
                                                  : 'Absen Keluar',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Color(0xFF475569),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEFF6FF),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          item['status']
                                              .toString()
                                              .toUpperCase(),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF1565D8),
                                          ),
                                        ),
                                      ),
                                    ],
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

  Widget _buildFilterTab(String label, String value) {
    final active = _filter == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _filter = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF1565D8) : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: active ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}