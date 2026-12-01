import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import 'auth_service.dart';

typedef AbsensiResult = Map<String, dynamic>;

class AbsensiService {
  /// Mengambil data profil pengguna aktif dari GET /api/me
  static Future<AbsensiResult> getProfil() async {
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/me'),
      headers: await AuthService.authHeaders(),
    );

    final body = jsonDecode(response.body) as AbsensiResult;
    return {
      'success': response.statusCode == 200,
      'data': body['data'] ?? body,
    };
  }

  /// Mengambil status absensi & jadwal shift hari ini dari GET /api/absensi/hari-ini
  static Future<AbsensiResult> getHariIni() async {
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/absensi/hari-ini'),
      headers: await AuthService.authHeaders(),
    );

    final body = jsonDecode(response.body) as AbsensiResult;
    return {
      'success': response.statusCode == 200,
      'data': body['data'] ?? body,
    };
  }

  /// Mengambil koordinat dan radius lokasi kantor dari GET /api/lokasi
  static Future<AbsensiResult> getLokasiKantor() async {
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/lokasi'),
      headers: await AuthService.authHeaders(),
    );

    final body = jsonDecode(response.body) as AbsensiResult;
    return {
      'success': response.statusCode == 200,
      'data': body['data'] ?? body,
    };
  }

  /// Mengirim absen masuk atau keluar (GPS + foto selfie) ke backend Laravel
  static Future<AbsensiResult> kirimAbsensi({
    required String tipe, // 'masuk' atau 'keluar'
    required double latitude,
    required double longitude,
    required XFile foto,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/absensi/$tipe');
    final request = http.MultipartRequest('POST', uri);

    final headers = await AuthService.authHeaders(isJson: false);
    request.headers.addAll(headers);

    request.fields['latitude'] = latitude.toString();
    request.fields['longitude'] = longitude.toString();

    final bytes = await foto.readAsBytes();
    request.files.add(
      http.MultipartFile.fromBytes(
        'foto',
        bytes,
        filename: foto.name.isNotEmpty ? foto.name : 'selfie_$tipe.jpg',
      ),
    );

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final body = jsonDecode(response.body) as AbsensiResult;

    return {
      'success': response.statusCode == 200 || response.statusCode == 201,
      'data': body['data'],
      'message': body['message'] ?? 'Absensi $tipe berhasil!',
    };
  }

  /// Mengambil daftar riwayat absensi dari GET /api/absensi/riwayat
  static Future<AbsensiResult> getRiwayat() async {
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/absensi/riwayat'),
      headers: await AuthService.authHeaders(),
    );

    final body = jsonDecode(response.body) as AbsensiResult;
    final rawData = body['data'];

    final List<dynamic> list = rawData is Map && rawData['data'] is List
        ? rawData['data'] as List<dynamic>
        : (rawData is List ? rawData : <dynamic>[]);

    return {
      'success': response.statusCode == 200,
      'list': list,
      'message': body['message'],
    };
  }

  /// Mengubah format waktu "HH:mm:ss" atau timestamp menjadi "HH:mm"
  static String formatJamMenit(dynamic waktu) {
    if (waktu == null) return '--:--';
    final str = waktu.toString().trim();
    if (str.isEmpty || str == '-' || str == 'null') return '--:--';

    final bagianWaktu = str.contains(' ')
        ? str.split(' ').last
        : (str.contains('T') ? str.split('T').last : str);

    final parts = bagianWaktu.split(':');
    if (parts.length >= 2) {
      return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
    }
    return str;
  }

  /// Mengambil ringkasan dan detail kehadiran per bulan & tahun
  static Future<AbsensiResult> getRekapBulanan({
    required int bulan,
    required int tahun,
  }) async {
    try {
      final headers = await AuthService.authHeaders();
      final resAbsensi = await http.get(
        Uri.parse(
          '${ApiConfig.baseUrl}/absensi/riwayat?bulan=$bulan&tahun=$tahun',
        ),
        headers: headers,
      );
      final resIzin = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/izin?bulan=$bulan&tahun=$tahun'),
        headers: headers,
      );

      List<dynamic> listAbsensi = [];
      List<dynamic> listIzin = [];

      if (resAbsensi.statusCode == 200) {
        final body = jsonDecode(resAbsensi.body) as AbsensiResult;
        final rawData = body['data'];
        listAbsensi = rawData is Map && rawData['data'] is List
            ? rawData['data'] as List<dynamic>
            : (rawData is List ? rawData : <dynamic>[]);
      }

      if (resIzin.statusCode == 200) {
        final body = jsonDecode(resIzin.body) as AbsensiResult;
        final rawData = body['data'];
        listIzin = rawData is Map && rawData['data'] is List
            ? rawData['data'] as List<dynamic>
            : (rawData is List ? rawData : <dynamic>[]);
      }

      final filteredAbsensi = listAbsensi.where((item) {
        final tglStr =
            (item['tanggal'] ?? item['waktu_masuk'] ?? item['jam_masuk'] ?? '')
                .toString();
        final dt = DateTime.tryParse(tglStr);
        return dt != null && dt.month == bulan && dt.year == tahun;
      }).toList();

      final filteredIzin = listIzin.where((item) {
        final status = (item['status'] ?? '').toString().toLowerCase();
        if (status != 'disetujui' && status != 'approved') return false;
        final tglStr = (item['tanggal_mulai'] ?? item['created_at'] ?? '')
            .toString();
        final dt = DateTime.tryParse(tglStr);
        return dt != null && dt.month == bulan && dt.year == tahun;
      }).toList();

      int hadir = filteredAbsensi.length;
      int izin = 0;
      int sakit = 0;
      int cuti = 0;

      for (var item in filteredIzin) {
        final jenis =
            (item['jenis'] ?? item['kategori'] ?? item['jenis_izin'] ?? '')
                .toString()
                .toLowerCase();
        final jumlahHari =
            int.tryParse(item['jumlah_hari']?.toString() ?? '1') ?? 1;
        if (jenis.contains('sakit')) {
          sakit += jumlahHari;
        } else if (jenis.contains('cuti')) {
          cuti += jumlahHari;
        } else {
          izin += jumlahHari;
        }
      }

      return {
        'success': true,
        'hadir': hadir,
        'izin': izin,
        'sakit': sakit,
        'cuti': cuti,
        'detail': filteredAbsensi,
      };
    } catch (e) {
      return {'success': false, 'message': 'Gagal memuat rekap: $e'};
    }
  }
}
