part of '../procode_app.dart';

final apiClient = createHttpClient();

/// Menyimpan token login dan menyusun header untuk setiap request API.
class ApiSession {
  static const storage = FlutterSecureStorage();

  Future<String?> token() async {
    final p = await SharedPreferences.getInstance();
    if (kIsWeb) {
      // Flutter Web memakai SharedPreferences (localStorage) karena secure
      // storage di browser tidak selalu persisten.
      final webToken = p.getString('access_token');
      if (webToken != null && webToken.isNotEmpty) return webToken;
      return storage.read(key: 'access_token');
    }

    // Android/iOS: token hanya disimpan di secure storage. Token lama yang
    // masih tersimpan di SharedPreferences dipindahkan lalu dihapus.
    final legacyToken = p.getString('access_token');
    if (legacyToken != null && legacyToken.isNotEmpty) {
      await storage.write(key: 'access_token', value: legacyToken);
      await p.remove('access_token');
      return legacyToken;
    }
    return storage.read(key: 'access_token');
  }

  Future<Map<String, String>> headers() async {
    final t = await token();
    if (t == null) throw Exception('Sesi login tidak ditemukan');
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer ${t.trim()}',
      'X-Requested-With': 'XMLHttpRequest',
    };
  }

  /// Header yang sama persis dengan request GET /api/projects di project.js
  /// milik web. Dipisahkan agar percobaan ini tidak memengaruhi endpoint lain.
  Future<Map<String, String>> projectHeaders() async {
    final t = await token();
    if (t == null || t.trim().isEmpty) {
      throw Exception('Sesi login tidak ditemukan');
    }
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${t.trim()}',
    };
  }

  /// Menyimpan token hasil login.
  Future<void> saveToken(String token) async {
    await storage.write(key: 'access_token', value: token);
    if (kIsWeb) {
      // Secure storage di browser tidak selalu persisten, jadi build web
      // juga menyimpan token di SharedPreferences (localStorage).
      final p = await SharedPreferences.getInstance();
      await p.setString('access_token', token);
    }
  }

  /// Menghapus token dari semua tempat penyimpanan.
  Future<void> clearToken() async {
    await storage.delete(key: 'access_token');
    final p = await SharedPreferences.getInstance();
    await p.remove('access_token');
  }
}

final session = ApiSession();
final currentUser = ValueNotifier<UserProfile?>(null);

/// Mengurai body respons sebagai objek JSON. Respons kosong, list, atau
/// non-JSON (mis. halaman error HTML) tidak membuat aplikasi crash.
Map<String, dynamic> _json(http.Response r) => parseJsonObject(r.body);

/// Mengurai [body] menjadi objek JSON. List dibungkus sebagai `data`,
/// sedangkan teks non-JSON dikembalikan sebagai `message`.
Map<String, dynamic> parseJsonObject(String body) {
  if (body.trim().isEmpty) return {};
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    return {'data': decoded};
  } on FormatException {
    final text = body.trim();
    return {'message': text.length > 200 ? '${text.substring(0, 200)}…' : text};
  }
}
