import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import 'auth_service.dart';

typedef IzinResult = Map<String, dynamic>;
typedef DynamicList = List<dynamic>;

class IzinService {
  /// Mengambil daftar riwayat pengajuan izin dari GET /api/izin
  static Future<IzinResult> getDaftarIzin() async {
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/izin'),
      headers: await AuthService.authHeaders(),
    );

    final body = jsonDecode(response.body) as IzinResult;
    final rawData = body['data'];

    final DynamicList list = rawData is Map && rawData['data'] is DynamicList
        ? rawData['data'] as DynamicList
        : (rawData is DynamicList ? rawData : <dynamic>[]);

    return {
      'success': response.statusCode == 200,
      'list': list,
      'message': body['message'],
    };
  }

  /// Mengirim pengajuan izin baru ke POST /api/izin (mendukung lampiran opsional)
  static Future<IzinResult> ajukanIzin({
    required String jenisIzin, // 'cuti', 'izin', 'sakit'
    required String tanggalMulai, // yyyy-MM-dd
    required String tanggalSelesai, // yyyy-MM-dd
    required String alasan,
    XFile? lampiran,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/izin');
    final request = http.MultipartRequest('POST', uri);

    final headers = await AuthService.authHeaders(isJson: false);
    request.headers.addAll(headers);

    request.fields['jenis_izin'] = jenisIzin;
    request.fields['tgl_mulai'] = tanggalMulai;
    request.fields['tgl_selesai'] = tanggalSelesai;
    request.fields['alasan'] = alasan;

    if (lampiran != null) {
      final bytes = await lampiran.readAsBytes();
      request.files.add(
        http.MultipartFile.fromBytes(
          'lampiran',
          bytes,
          filename: lampiran.name.isNotEmpty ? lampiran.name : 'lampiran.jpg',
        ),
      );
    }

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final body = jsonDecode(response.body) as IzinResult;

    return {
      'success': response.statusCode == 200 || response.statusCode == 201,
      'data': body['data'],
      'message': body['message'] ?? 'Pengajuan berhasil dikirim.',
    };
  }

  /// Membatalkan pengajuan yang masih pending via DELETE /api/izin/{id}
  static Future<IzinResult> batalkanIzin(int id) async {
    final response = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/izin/$id'),
      headers: await AuthService.authHeaders(),
    );

    final body = jsonDecode(response.body) as IzinResult;
    return {
      'success': response.statusCode == 200,
      'message': body['message'] ?? 'Pengajuan berhasil dibatalkan.',
    };
  }
}
