import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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
    final now = DateTime.now();
    final initial = isMulai
        ? (_tanggalMulai ?? now)
        : (_tanggalSelesai ?? _tanggalMulai ?? now);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );

    if (picked != null) {
      setState(() {
        if (isMulai) {
          _tanggalMulai = picked;
          if (_tanggalSelesai != null && _tanggalSelesai!.isBefore(picked)) {
            _tanggalSelesai = picked;
          }
        } else {
          _tanggalSelesai = picked;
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

    if (_tanggalMulai == null || _tanggalSelesai == null || alasan.isEmpty) {
      _tampilkanPesan(
        'Tanggal mulai, tanggal selesai, dan alasan wajib diisi.',
        isError: true,
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final fmt = DateFormat('yyyy-MM-dd');
      final res = await IzinService.ajukanIzin(
        jenisIzin: _jenisIzin,
        tanggalMulai: fmt.format(_tanggalMulai!),
        tanggalSelesai: fmt.format(_tanggalSelesai!),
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
    _alasanController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayFmt = DateFormat('dd MMM yyyy');

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF4F7FB),
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Pengajuan Cuti/Izin/Sakit',
          style: TextStyle(
            color: Color(0xFF0F172A),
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
                  // 1. Kartu Form Pengajuan
                  Container(
                    padding: const EdgeInsets.all(18),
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Segmented Pill: Cuti | Izin | Sakit
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Row(
                            children: [
                              _buildJenisTab('Cuti', 'cuti'),
                              _buildJenisTab('Izin', 'izin'),
                              _buildJenisTab('Sakit', 'sakit'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Tanggal Mulai
                        const Text(
                          'Tanggal Mulai *',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                        ),
                        const SizedBox(height: 6),
                        _buildDateSelector(
                          text: _tanggalMulai != null
                              ? displayFmt.format(_tanggalMulai!)
                              : 'Pilih Tanggal',
                          hasValue: _tanggalMulai != null,
                          onTap: () => _pilihTanggal(isMulai: true),
                        ),
                        const SizedBox(height: 14),

                        // Tanggal Selesai
                        const Text(
                          'Tanggal Selesai *',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                        ),
                        const SizedBox(height: 6),
                        _buildDateSelector(
                          text: _tanggalSelesai != null
                              ? displayFmt.format(_tanggalSelesai!)
                              : 'Pilih Tanggal',
                          hasValue: _tanggalSelesai != null,
                          onTap: () => _pilihTanggal(isMulai: false),
                        ),
                        const SizedBox(height: 14),

                        // Alasan
                        const Text(
                          'Alasan *',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _alasanController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText: 'Tuliskan alasan pengajuan...',
                            hintStyle: const TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 13.5,
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFF1565D8),
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Lampiran Opsional
                        const Text(
                          'Lampiran (Opsional)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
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
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  _lampiran != null
                                      ? Icons.insert_drive_file_rounded
                                      : Icons.cloud_upload_rounded,
                                  color: const Color(0xFF1565D8),
                                  size: 28,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _lampiran != null
                                      ? _lampiran!.name
                                      : 'Unggah File (PDF/JPG/PNG)',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1565D8),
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
                              backgroundColor: const Color(0xFF1565D8),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _isSubmitting
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Kirim Pengajuan',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 2. Daftar Riwayat Pengajuan Saya
                  const Text(
                    'Riwayat Pengajuan Saya',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_isLoadingList)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_daftarIzin.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'Belum ada riwayat pengajuan izin.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF64748B)),
                      ),
                    )
                  else
                    ..._daftarIzin.map((item) => _buildKartuRiwayatIzin(item)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildJenisTab(String label, String value) {
    final active = _jenisIzin == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _jenisIzin = value),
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

  Widget _buildDateSelector({
    required String text,
    required bool hasValue,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: Color(0xFF64748B),
            ),
            const SizedBox(width: 10),
            Text(
              text,
              style: TextStyle(
                fontSize: 14,
                color: hasValue
                    ? const Color(0xFF0F172A)
                    : const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKartuRiwayatIzin(IzinItem item) {
    final id = item['id'];
    final jenis = (item['jenis_izin'] ?? '-').toString().toUpperCase();
    final mulai = (item['tgl_mulai'] ?? item['tanggal_mulai'] ?? '').toString();
    final selesai = (item['tgl_selesai'] ?? item['tanggal_selesai'] ?? '').toString();
    final alasan = (item['alasan'] ?? '-').toString();
    final status = (item['status_persetujuan'] ?? 'menunggu').toString();

    Color badgeBg = const Color(0xFFFEF3C7);
    Color badgeText = const Color(0xFFD97706);
    if (status == 'disetujui') {
      badgeBg = const Color(0xFFE6F6EC);
      badgeText = const Color(0xFF16A34A);
    } else if (status == 'ditolak' || status == 'dibatalkan') {
      badgeBg = const Color(0xFFFDECEC);
      badgeText = const Color(0xFFDC2626);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                jenis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: Color(0xFF0F172A),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: badgeText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$mulai s/d $selesai',
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 4),
          Text(
            alasan,
            style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
          ),
          if (status == 'menunggu' && id is int) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _batalkan(id),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(60, 28),
                ),
                child: const Text(
                  'Batalkan Pengajuan',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}