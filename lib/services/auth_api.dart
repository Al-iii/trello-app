part of '../procode_app.dart';

/// Login, pendaftaran, logout, dan profil akun yang sedang masuk.
class AuthApi {
  Future<UserProfile?> currentProfile() async {
    final r = await apiClient.get(
      apiUri('auth/me'),
      headers: await session.headers(),
    );
    if (r.statusCode == 401 || r.statusCode == 403) return null;
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('Profil gagal dimuat (${r.statusCode})');
    }
    final profile = UserProfile.fromJson(_json(r));
    if (profile.name.trim().isEmpty && profile.email.trim().isEmpty) {
      return null;
    }
    return profile;
  }

  Future<UserProfile> login(String email, String password) async {
    final r = await apiClient.post(
      apiUri('auth/login'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({'email': email, 'password': password}),
    );
    final j = _json(r);
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('${j['error'] ?? j['message'] ?? 'Login gagal'}');
    }
    final t = '${j['access_token'] ?? ''}';
    if (t.isEmpty) throw Exception('Token login tidak ditemukan');
    await session.saveToken(t);
    var u = UserProfile.fromJson(
      j['user'] is Map ? Map<String, dynamic>.from(j['user']) : j,
    );
    // The verified login response contains only access_token/token_type/
    // expires_in. Resolve the human-readable profile from /users when the
    // endpoint is available, while keeping the login usable if it is not.
    if (u.name.trim().isEmpty || u.email.trim().isEmpty) {
      try {
        final r = await apiClient.get(
          apiUri('users'),
          headers: await session.headers(),
        );
        if (r.statusCode >= 200 && r.statusCode < 300) {
          final decoded = r.body.isEmpty ? <dynamic>[] : jsonDecode(r.body);
          // Backend web /api/users mengembalikan profil sederhana:
          // {"name": "..."}. Dukungan array tetap dipertahankan untuk
          // response API versi lama.
          if (decoded is Map && decoded['name'] != null) {
            u = UserProfile.fromJson({
              ...Map<String, dynamic>.from(decoded),
              'email': decoded['email'] ?? email,
            });
          }
          final raw = decoded is List
              ? decoded
              : (decoded is Map
                    ? (decoded['data'] ?? decoded['users'] ?? <dynamic>[])
                    : <dynamic>[]);
          final users = (raw as List).whereType<Map>().map(
            (item) => Map<String, dynamic>.from(item),
          );
          final match = users.cast<Map<String, dynamic>?>().firstWhere(
            (item) =>
                '${item?['email'] ?? ''}'.toLowerCase() == email.toLowerCase(),
            orElse: () => null,
          );
          if (match != null) u = UserProfile.fromJson(match);
        }
      } catch (_) {
        // Profile lookup is supplementary; token login remains valid.
      }
    }
    final p = await SharedPreferences.getInstance();
    await p.setString(
      'profile_name',
      u.name.isEmpty ? email.split('@').first : u.name,
    );
    await p.setString('profile_email', u.email.isEmpty ? email : u.email);
    await p.setString('profile_id', u.id);
    return UserProfile(
      id: u.id,
      name: u.name.isEmpty ? email.split('@').first : u.name,
      email: u.email.isEmpty ? email : u.email,
    );
  }

  Future<void> register(String name, String email, String password) async {
    final r = await apiClient.post(
      apiUri('auth/register'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({
        'name': name,
        'email': email,
        'password': password,
        'password_confirmation': password,
      }),
    );
    final j = _json(r);
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('${j['error'] ?? j['message'] ?? 'Pendaftaran gagal'}');
    }
  }

  Future<void> logout() async {
    try {
      await apiClient.post(
        apiUri('auth/logout'),
        headers: await session.headers(),
      );
    } catch (_) {
      // Session lokal tetap dihapus walaupun server tidak dapat dihubungi.
    }
    await session.clearToken();
    final p = await SharedPreferences.getInstance();
    // Cache workspace dipertahankan agar data lokal tetap tersedia setelah
    // pengguna masuk kembali. Hanya data yang mengidentifikasi sesi dihapus.
    await p.remove('profile_name');
    await p.remove('profile_email');
    await p.remove('profile_id');
  }
}

final authApi = AuthApi();
