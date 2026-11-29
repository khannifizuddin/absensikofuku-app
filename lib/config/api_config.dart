import 'package:flutter/foundation.dart';

class ApiConfig {
  static String get baseUrl {
    // Jika dijalankan di Chrome / Web / Windows Desktop
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows) {
      return 'http://127.0.0.1:8000/api';
    }
    // Jika dijalankan di Android Emulator (10.0.2.2 mengarah ke localhost laptop)
    // Catatan: Jika tes pakai HP Android fisik lewat Wi-Fi, ganti dengan IP Laptop Anda (misal http://192.168.1.10:8000/api)
    return 'http://10.0.2.2:8000/api';
  }
}