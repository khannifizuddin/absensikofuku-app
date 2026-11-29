import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

typedef JsonMap = Map<String, dynamic>;
typedef HeaderMap = Map<String, String>;
typedef AuthResult = Map<String, dynamic>;

class AuthService {
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'auth_user';

  /// Login ke POST /api/login
  static Future<JsonMap> login(
    String username,
    String password,
  ) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/login'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({
        'username': username,
        'password': password,
      }),
    );

    final body = jsonDecode(response.body) as JsonMap;

    if (response.statusCode == 200) {
      final token = body['token'] ?? body['data']?['token'];
      final user = body['user'] ?? body['data']?['user'] ?? body['data'];

      final prefs = await SharedPreferences.getInstance();
      if (token != null) {
        await prefs.setString(_tokenKey, token.toString());
      }
      if (user != null) {
        await prefs.setString(_userKey, jsonEncode(user));
      }
      return {'success': true, 'data': body};
    }

    return {
      'success': false,
      'message': body['message'] ?? 'Login gagal. Periksa kembali akun Anda.',
    };
  }

  /// Ambil token tersimpan
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  /// Ambil data user tersimpan
  static Future<JsonMap?> getSavedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_userKey);
    if (raw == null) return null;
    return jsonDecode(raw) as JsonMap;
  }

  /// Header standar dengan Bearer Token
  static Future<HeaderMap> authHeaders({bool isJson = true}) async {
    final token = await getToken();
    return {
      'Accept': 'application/json',
      if (isJson) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  /// Logout ke POST /api/logout dan hapus sesi lokal
  static Future<void> logout() async {
    final token = await getToken();
    if (token != null) {
      try {
        await http.post(
          Uri.parse('${ApiConfig.baseUrl}/logout'),
          headers: await authHeaders(),
        );
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
  }
  /// Mengubah password pengguna melalui POST /api/ubah-password
  static Future<AuthResult> ubahPassword({
    required String passwordLama,
    required String passwordBaru,
    required String konfirmasiPassword,
  }) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/ubah-password'),
      headers: await authHeaders(),
      body: jsonEncode({
        'password_lama': passwordLama,
        'password_baru': passwordBaru,
        'password_baru_confirmation': konfirmasiPassword,
      }),
    );

    final body = jsonDecode(response.body) as AuthResult;
    return {
      'success': response.statusCode == 200,
      'message': body['message'] ??
          (response.statusCode == 200
              ? 'Password berhasil diperbarui.'
              : 'Gagal mengubah password.'),
    };
  }
}