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
}