import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'auth_service.dart';

typedef AdminResult = Map<String, dynamic>;
typedef AdminList = List<dynamic>;

class AdminService {
  static AdminList _extractList(dynamic raw) {
    if (raw is Map && raw['data'] is AdminList) {
      return raw['data'] as AdminList;
    }
    return raw is AdminList ? raw : <dynamic>[];
  }

  /// Mengambil daftar absensi terbaru untuk dashboard admin
  static Future<List<dynamic>> getAbsensiTerbaru() async {
    try {
      final res = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/admin/absensi-terbaru'),
        headers: await AuthService.authHeaders(),
      );

      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        if (body is List) {
          return body;
        } else if (body is Map && body['data'] is List) {
          return body['data'];
        }
      }
      return []; // Kembalikan list kosong jika endpoint belum ada/error
    } catch (e) {
      return []; // Tangkap error koneksi agar UI dashboard tidak crash
    }
  }

  /// Statistik ringkas untuk Dashboard Super User
  static Future<AdminResult> getDashboardStats() async {
    final resUsers = await getPengguna();
    final resAbsen = await getAbsensi();
    final resIzin = await getIzin();

    final users = (resUsers['list'] as AdminList?) ?? [];
    final absensi = (resAbsen['list'] as AdminList?) ?? [];
    final izin = (resIzin['list'] as AdminList?) ?? [];

    final hadir = absensi
        .where((e) => e is Map && e['jam_masuk'] != null)
        .length;
    final terlambat = absensi
        .where(
          (e) =>
              e is Map &&
              (e['status'] ?? '').toString().toLowerCase() == 'terlambat',
        )
        .length;
    final izinAktif = izin
        .where(
          (e) =>
              e is Map &&
              (e['status'] ?? '').toString().toLowerCase() == 'disetujui',
        )
        .length;
    final alpha = (users.length - hadir - izinAktif).clamp(0, users.length);

    return {
      'success': true,
      'data': {
        'total_karyawan': users.length,
        'hadir_hari_ini': hadir,
        'izin_cuti': izinAktif,
        'terlambat': terlambat,
        'alpha': alpha,
      },
    };
  }

  // ==================== PENGGUNA / KARYAWAN ====================

  static Future<AdminResult> getPengguna() async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/admin/pengguna'),
      headers: await AuthService.authHeaders(),
    );
    final body = jsonDecode(res.body) as AdminResult;
    final list = _extractList(body['data']);
    return {
      'success': res.statusCode == 200,
      'list': list,
      'data': list,
      'message': body['message'],
    };
  }

  static Future<AdminResult> getAllKaryawan() => getPengguna();

  static Future<AdminResult> simpanPengguna(AdminResult payload) async {
    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/admin/pengguna'),
      headers: await AuthService.authHeaders(),
      body: jsonEncode(payload),
    );
    final body = jsonDecode(res.body) as AdminResult;
    return {
      'success': res.statusCode == 200 || res.statusCode == 201,
      'message': body['message'] ?? 'Pengguna berhasil ditambahkan.',
    };
  }

  static Future<AdminResult> createKaryawan(AdminResult payload) =>
      simpanPengguna(payload);

  static Future<AdminResult> ubahPengguna(int id, AdminResult payload) async {
    final res = await http.put(
      Uri.parse('${ApiConfig.baseUrl}/admin/pengguna/$id'),
      headers: await AuthService.authHeaders(),
      body: jsonEncode(payload),
    );
    final body = jsonDecode(res.body) as AdminResult;
    return {
      'success': res.statusCode == 200,
      'message': body['message'] ?? 'Pengguna berhasil diperbarui.',
    };
  }

  static Future<AdminResult> updateKaryawan(int id, AdminResult payload) =>
      ubahPengguna(id, payload);

  static Future<AdminResult> hapusPengguna(int id) async {
    final res = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/admin/pengguna/$id'),
      headers: await AuthService.authHeaders(),
    );
    final body = jsonDecode(res.body) as AdminResult;
    return {
      'success': res.statusCode == 200,
      'message': body['message'] ?? 'Pengguna berhasil dihapus.',
    };
  }

  static Future<AdminResult> deleteKaryawan(int id) => hapusPengguna(id);

  // ==================== IZIN & APPROVAL ====================

  static Future<AdminResult> getIzin() async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/admin/izin'),
      headers: await AuthService.authHeaders(),
    );
    final body = jsonDecode(res.body) as AdminResult;
    final list = _extractList(body['data']);
    return {
      'success': res.statusCode == 200,
      'list': list,
      'data': list,
      'message': body['message'],
    };
  }

  static Future<AdminResult> getAllIzin() => getIzin();

  static Future<AdminResult> prosesIzin(
    int id,
    String status, {
    String? catatan,
  }) async {
    final res = await http.patch(
      Uri.parse('${ApiConfig.baseUrl}/admin/izin/$id/status'),
      headers: await AuthService.authHeaders(),
      body: jsonEncode({
        'status': status,
        if (catatan != null && catatan.isNotEmpty) 'catatan_admin': catatan,
      }),
    );
    final body = jsonDecode(res.body) as AdminResult;
    return {
      'success': res.statusCode == 200,
      'message': body['message'] ?? 'Status izin berhasil diperbarui.',
    };
  }

  static Future<AdminResult> updateStatusIzin({
    required int id,
    required String status,
    String? catatanAdmin,
  }) => prosesIzin(id, status, catatan: catatanAdmin);

  // ==================== ABSENSI ====================

  static Future<AdminResult> getAbsensi({String? tanggal}) async {
    final query = (tanggal != null && tanggal.isNotEmpty)
        ? '?tanggal=$tanggal'
        : '';
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/admin/absensi$query'),
      headers: await AuthService.authHeaders(),
    );
    final body = jsonDecode(res.body) as AdminResult;
    final list = _extractList(body['data']);
    return {
      'success': res.statusCode == 200,
      'list': list,
      'data': list,
      'message': body['message'],
    };
  }

  // ==================== LOKASI KANTOR & MASTER DATA ====================

  static Future<AdminResult> getLokasiKantor() async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/admin/lokasi'),
      headers: await AuthService.authHeaders(),
    );
    final body = jsonDecode(res.body) as AdminResult;
    final list = _extractList(body['data']);
    return {
      'success': res.statusCode == 200,
      'list': list,
      'data': list.isNotEmpty ? list.first : body['data'],
      'message': body['message'],
    };
  }

  static Future<AdminResult> updateLokasiKantor(
    AdminResult payload, [
    int? id,
  ]) async {
    final targetId = id ?? payload['id'];
    final uri = targetId != null
        ? Uri.parse('${ApiConfig.baseUrl}/admin/lokasi/$targetId')
        : Uri.parse('${ApiConfig.baseUrl}/admin/lokasi');

    final res = targetId != null
        ? await http.put(
            uri,
            headers: await AuthService.authHeaders(),
            body: jsonEncode(payload),
          )
        : await http.post(
            uri,
            headers: await AuthService.authHeaders(),
            body: jsonEncode(payload),
          );

    final body = jsonDecode(res.body) as AdminResult;
    return {
      'success': res.statusCode == 200 || res.statusCode == 201,
      'message': body['message'] ?? 'Lokasi kantor berhasil diperbarui.',
    };
  }

  static Future<AdminResult> getMaster(String endpoint) async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/admin/$endpoint'),
      headers: await AuthService.authHeaders(),
    );
    final body = jsonDecode(res.body) as AdminResult;
    final list = _extractList(body['data']);
    return {
      'success': res.statusCode == 200,
      'list': list,
      'data': list,
      'message': body['message'],
    };
  }

  static Future<AdminResult> simpanMaster(
    String endpoint,
    AdminResult payload,
  ) async {
    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/admin/$endpoint'),
      headers: await AuthService.authHeaders(),
      body: jsonEncode(payload),
    );
    final body = jsonDecode(res.body) as AdminResult;
    return {
      'success': res.statusCode == 200 || res.statusCode == 201,
      'message': body['message'] ?? 'Data berhasil disimpan.',
    };
  }

  static Future<AdminResult> createMaster(
    String endpoint,
    AdminResult payload,
  ) => simpanMaster(endpoint, payload);

  static Future<AdminResult> updateMaster(
    String endpoint,
    AdminResult payload,
  ) async {
    final res = await http.put(
      Uri.parse('${ApiConfig.baseUrl}/admin/$endpoint'),
      headers: await AuthService.authHeaders(),
      body: jsonEncode(payload),
    );
    final body = res.body.isNotEmpty
        ? jsonDecode(res.body) as AdminResult
        : <String, dynamic>{};
    return {
      'success': res.statusCode == 200 || res.statusCode == 201,
      'message': body['message'] ?? 'Data berhasil diperbarui.',
    };
  }

  static Future<AdminResult> hapusMaster(String endpoint, int id) async {
    final res = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/admin/$endpoint/$id'),
      headers: await AuthService.authHeaders(),
    );
    final body = jsonDecode(res.body) as AdminResult;
    return {
      'success': res.statusCode == 200,
      'message': body['message'] ?? 'Data berhasil dihapus.',
    };
  }
}
