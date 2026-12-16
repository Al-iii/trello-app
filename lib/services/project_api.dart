part of '../procode_app.dart';

/// Request API untuk project, anggota project, dan profil pengguna.
class ProjectApi {
  Future<List<Map<String, dynamic>>> projects() async {
    late final http.Response r;
    try {
      r = await apiClient.get(
        apiUri('projects'),
        headers: await session.projectHeaders(),
      );
    } on http.ClientException catch (error) {
      throw Exception(
        'Request project diblokir browser setelah server mengalihkan ke '
        '/login. Detail: ${error.message}',
      );
    }
    if (r.statusCode < 200 || r.statusCode >= 300) {
      final detail = r.body.trim();
      throw Exception(
        'Board gagal dimuat (${r.statusCode})${detail.isEmpty ? '' : ': $detail'}',
      );
    }

    final contentType = r.headers['content-type'] ?? '';
    if (!contentType.toLowerCase().contains('application/json')) {
      throw Exception('Server mengembalikan halaman web, bukan data project.');
    }

    final decoded = r.body.isEmpty ? <dynamic>[] : jsonDecode(r.body);
    if (decoded is Map && decoded['success'] == false) {
      throw Exception('${decoded['message'] ?? 'Project gagal dimuat'}');
    }
    final dynamic raw = decoded is List
        ? decoded
        : decoded is Map
        ? (decoded['data'] ?? decoded['projects'] ?? <dynamic>[])
        : <dynamic>[];

    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<Map<String, dynamic>> createProject(String name) async {
    final r = await apiClient.post(
      apiUri('projects'),
      headers: await session.headers(),
      body: jsonEncode({'nama_project': name}),
    );
    final j = _json(r);
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('Board gagal dibuat');
    }
    return Map<String, dynamic>.from(j['project'] ?? j['data'] ?? j);
  }

  Future<Map<String, dynamic>> projectDetails(String projectId) async {
    final r = await apiClient.get(
      apiUri('projects/${Uri.encodeComponent(projectId)}'),
      headers: await session.headers(),
    );
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('Detail project gagal dimuat (${r.statusCode})');
    }
    final contentType = r.headers['content-type'] ?? '';
    if (!contentType.toLowerCase().contains('application/json')) {
      throw Exception(
        'Server mengembalikan halaman web, bukan detail project.',
      );
    }
    final decoded = r.body.isEmpty ? <String, dynamic>{} : jsonDecode(r.body);
    if (decoded is! Map) return {};
    final raw = decoded['project'] ?? decoded['data'] ?? decoded;
    return raw is Map ? Map<String, dynamic>.from(raw) : {};
  }

  Future<Map<String, dynamic>> userById(String userId) async {
    final r = await apiClient.get(
      apiUri('users/${Uri.encodeComponent(userId)}'),
      headers: await session.headers(),
    );
    if (r.statusCode < 200 || r.statusCode >= 300) return {};
    final contentType = r.headers['content-type'] ?? '';
    if (!contentType.toLowerCase().contains('application/json')) return {};

    final decoded = r.body.isEmpty ? <String, dynamic>{} : jsonDecode(r.body);
    if (decoded is! Map) return {};
    final raw = decoded['user'] ?? decoded['data'] ?? decoded;
    if (raw is! Map) return {};
    final user = Map<String, dynamic>.from(raw);
    final returnedId =
        '${user['id'] ?? user['iduser'] ?? user['user_id'] ?? ''}'.trim();

    // Jangan pernah memakai profil akun aktif sebagai pemilik bila endpoint
    // mengabaikan parameter ID seperti implementasi /users lama.
    return returnedId == userId ? user : {};
  }

  Map<String, dynamic> _userIdentity(Map<String, dynamic> raw) {
    final nested = raw['user'] is Map
        ? Map<String, dynamic>.from(raw['user'])
        : <String, dynamic>{};
    final id =
        '${nested['id'] ?? nested['iduser'] ?? raw['user_id'] ?? raw['iduser'] ?? raw['id'] ?? ''}'
            .trim();
    return {
      'id': id,
      'name':
          '${nested['name'] ?? nested['nama'] ?? nested['alias'] ?? raw['name'] ?? raw['nama'] ?? raw['alias'] ?? raw['username'] ?? ''}'
              .trim(),
      'email': '${nested['email'] ?? raw['email'] ?? ''}'.trim(),
    };
  }

  Future<void> rememberUsers(Iterable<Map<String, dynamic>> users) async {
    final p = await SharedPreferences.getInstance();
    final stored = p.getString('known_user_profiles');
    final directory = stored == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(stored));
    for (final raw in users) {
      final user = _userIdentity(raw);
      final id = '${user['id']}';
      if (id.isEmpty ||
          ('${user['name']}'.isEmpty && '${user['email']}'.isEmpty)) {
        continue;
      }
      directory[id] = user;
    }
    await p.setString('known_user_profiles', jsonEncode(directory));
  }

  Future<Map<String, dynamic>> resolveUserById(String userId) async {
    final p = await SharedPreferences.getInstance();
    final stored = p.getString('known_user_profiles');
    if (stored != null) {
      final directory = Map<String, dynamic>.from(jsonDecode(stored));
      if (directory[userId] is Map) {
        return Map<String, dynamic>.from(directory[userId]);
      }
    }

    final direct = await userById(userId);
    if (direct.isNotEmpty) {
      await rememberUsers([direct]);
      return _userIdentity(direct);
    }

    // API tidak menyediakan profil berdasarkan ID. Cari project lain tempat
    // user tersebut menjadi kolaborator, lalu gunakan daftar anggota resminya.
    for (final project in await localCache.boardCache()) {
      final collaborators = project['collaborators'];
      if (collaborators is! List ||
          !collaborators.whereType<Map>().any(
            (item) => '${item['user_id'] ?? ''}' == userId,
          )) {
        continue;
      }
      final id = '${project['idproject'] ?? project['id'] ?? ''}';
      if (id.isEmpty) continue;
      try {
        final users = await projectUsers(id);
        await rememberUsers(users);
        for (final raw in users) {
          final identity = _userIdentity(raw);
          if ('${identity['id']}' == userId) return identity;
        }
      } catch (_) {
        // Coba project kandidat berikutnya bila endpoint ini tidak tersedia.
      }
    }
    return {};
  }

  /// Daftar seluruh pengguna project. Backend memakai `project` (singular),
  /// sama seperti endpoint invite; route plural mengarah ke halaman web/HTML.
  Future<List<Map<String, dynamic>>> projectUsers(String projectId) async {
    final r = await apiClient.get(
      apiUri('project/${Uri.encodeComponent(projectId)}/users'),
      headers: await session.headers(),
    );
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('Anggota project gagal dimuat (${r.statusCode})');
    }
    final contentType = r.headers['content-type'] ?? '';
    if (!contentType.toLowerCase().contains('application/json')) {
      throw Exception('Server mengembalikan halaman web, bukan data anggota.');
    }
    final decoded = r.body.isEmpty ? <dynamic>[] : jsonDecode(r.body);
    dynamic list = decoded;
    // Backend mengembalikan {owner: {...}, users: [...]}; pemilik ikut
    // dimasukkan agar namanya tampil tanpa memanggil /users/{id}.
    final owner = decoded is Map && decoded['owner'] is Map
        ? {...Map<String, dynamic>.from(decoded['owner']), 'is_owner': true}
        : null;
    if (decoded is Map) {
      list =
          decoded['data'] ??
          decoded['users'] ??
          decoded['members'] ??
          decoded['collaborators'] ??
          <dynamic>[];
      if (list is Map) {
        list =
            list['users'] ??
            list['members'] ??
            list['collaborators'] ??
            <dynamic>[];
      }
    }
    if (list is! List) return [?owner];
    final users = list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((user) => owner == null || '${user['id']}' != '${owner['id']}');
    return [?owner, ...users];
  }

  /// Mengeluarkan kolaborator dari project (hanya pemilik project).
  Future<void> removeCollaborator(String projectId, String userId) async {
    final r = await apiClient.delete(
      apiUri(
        'project/${Uri.encodeComponent(projectId)}/remove/'
        '${Uri.encodeComponent(userId)}',
      ),
      headers: await session.headers(),
    );
    if (r.statusCode < 200 || r.statusCode >= 300) {
      final json = _json(r);
      throw Exception(
        '${json['message'] ?? 'Kolaborator gagal dihapus'} (${r.statusCode})',
      );
    }
  }

  /// Profil pengguna yang sudah pernah dimuat, per ID pengguna.
  Future<Map<String, Map<String, dynamic>>> knownUsers() async {
    final p = await SharedPreferences.getInstance();
    final stored = p.getString('known_user_profiles');
    if (stored == null) return {};
    final directory = Map<String, dynamic>.from(jsonDecode(stored));
    return {
      for (final entry in directory.entries)
        if (entry.value is Map)
          entry.key: Map<String, dynamic>.from(entry.value),
    };
  }

  /// ID pemilik dan kolaborator sebuah project dari data `/projects`.
  List<String> memberIds(Map<String, dynamic> project) => [
    '${project['iduser'] ?? ''}',
    if (project['collaborators'] is List)
      for (final item in project['collaborators'] as List)
        if (item is Map) '${item['user_id'] ?? ''}',
  ].where((id) => id.isNotEmpty && id != 'null').toList();

  /// Daftar anggota (pemilik dulu) beserta nama, untuk setiap project.
  /// Profil yang belum dikenal diambil sekali dari `/project/{id}/users`,
  /// sehingga sinkronisasi berikutnya tidak menambah request.
  Future<void> attachMembers(List<Map<String, dynamic>> projects) async {
    var known = await knownUsers();
    for (final project in projects) {
      final ids = memberIds(project);
      if (ids.any((id) => !known.containsKey(id))) {
        final projectId = '${project['idproject'] ?? project['id'] ?? ''}';
        try {
          await rememberUsers(await projectUsers(projectId));
          known = await knownUsers();
        } catch (_) {
          // Anggota yang belum dikenal dilewati sampai sinkronisasi berikutnya.
        }
      }
      final ownerId = ids.isEmpty ? '' : ids.first;
      project['_members'] = [
        for (final id in ids.toSet())
          if (known[id] != null) {...known[id]!, 'is_owner': id == ownerId},
      ];
    }
  }

  Future<Map<String, dynamic>> checkProjectEmail(
    String projectId,
    String email,
  ) async {
    final r = await apiClient.post(
      apiUri('check-email'),
      headers: await session.headers(),
      body: jsonEncode({'email': email, 'project_id': projectId}),
    );
    final json = _json(r);
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('${json['message'] ?? 'Email gagal diperiksa'}');
    }
    return json;
  }

  Future<Map<String, dynamic>> inviteProject(
    String projectId,
    String email,
  ) async {
    final r = await apiClient.post(
      apiUri('project/${Uri.encodeComponent(projectId)}/invite'),
      headers: await session.headers(),
      body: jsonEncode({'email': email}),
    );
    final json = _json(r);
    if (r.statusCode < 200 || r.statusCode >= 300) {
      if (r.statusCode == 405) {
        throw Exception(
          'Route invite belum menerima POST. Pastikan '
          'POST /api/projects/{project}/invite sudah aktif di server.',
        );
      }
      throw Exception(
        '${json['message'] ?? 'Undangan gagal dikirim'} (${r.statusCode})',
      );
    }
    return json;
  }

  Future<void> updateProject(String id, String name) async {
    final r = await apiClient.put(
      apiUri('projects/${Uri.encodeComponent(id)}'),
      headers: await session.headers(),
      body: jsonEncode({'nama_project': name}),
    );
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('Board gagal diperbarui');
    }
  }

  Future<void> deleteProject(String id) async {
    final r = await apiClient.delete(
      apiUri('projects/${Uri.encodeComponent(id)}'),
      headers: await session.headers(),
    );
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('Board gagal dihapus');
    }
  }
}

final projectApi = ProjectApi();
