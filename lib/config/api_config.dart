import 'package:flutter/foundation.dart';

class ApiConfig {
  static String get baseUrl {
    // Jika dijalankan di Chrome / Web / Windows Desktop
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows) {
      return 'https://ree-api.my.id/api';
    }
    // Jika dijalankan di Android Emulator (10.0.2.2 mengarah ke localhost laptop)
    // Catatan: Jika tes pakai HP Android fisik lewat Wi-Fi, ganti dengan IP Laptop Anda (misal https://ree-api.my.id/api)
    return 'https://ree-api.my.id/api';
  }
}
