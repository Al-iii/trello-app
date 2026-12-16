part of '../procode_app.dart';

/// Request API untuk task (card), termasuk sinkronisasi dengan cache lokal.
class TaskApi {
  Future<List<Map<String, dynamic>>> tasks(String projectId) async {
    final r = await apiClient.get(
      apiUri('tasks', {'idproject': projectId}),
      headers: await session.headers(),
    );
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('Card gagal dimuat');
    }
    final j = jsonDecode(r.body);
    return List<Map<String, dynamic>>.from(
      (j is List ? j : j['data'] ?? []).map(
        (e) => Map<String, dynamic>.from(e),
      ),
    );
  }

  /// Menjadikan API sebagai sumber utama untuk task yang sudah tersimpan di
  /// server, sambil mempertahankan metadata yang saat ini masih lokal
  /// (komentar, label, member, deskripsi/tenggat bila backend belum mengirimnya).
  Future<List<CardItem>> syncedProjectCards(String projectId) async {
    final cached = await localCache.cardCache(projectId);
    final cachedById = {for (final card in cached) card.id: card};
    final remote = await tasks(projectId);

    String textFrom(
      Map<String, dynamic> row,
      List<String> keys,
      String fallback,
    ) {
      for (final key in keys) {
        final value = row[key];
        if (value != null) return '$value';
      }
      return fallback;
    }

    List<String> stringsFrom(
      Map<String, dynamic> row,
      String key,
      List<String> fallback,
    ) {
      final value = row[key];
      if (value is List && value.every((item) => item is String)) {
        return List<String>.from(value);
      }
      return List<String>.from(fallback);
    }

    final synced = <CardItem>[];
    for (final row in remote) {
      final taskId = textFrom(row, ['idtask', 'id'], '').trim();
      if (taskId.isEmpty) continue;
      final local = cachedById[taskId];
      synced.add(
        CardItem(
          id: taskId,
          title: textFrom(row, ['nama_task', 'title'], local?.title ?? 'Task'),
          description: textFrom(row, [
            'deskripsi',
            'description',
          ], local?.description ?? ''),
          status: textFrom(row, ['status'], local?.status ?? '1'),
          dueDate: textFrom(row, ['due_date', 'dueDate'], local?.dueDate ?? ''),
          labels: stringsFrom(row, 'labels', local?.labels ?? const []),
          members: stringsFrom(row, 'members', local?.members ?? const []),
          comments: stringsFrom(row, 'comments', local?.comments ?? const []),
        ),
      );
    }

    // Data lama ber-ID server yang tidak lagi dikirim API dianggap sudah
    // dihapus melalui web. Hanya task lokal yang belum tersinkron dipertahankan.
    synced.addAll(cached.where((card) => card.id.startsWith('local_')));
    await localCache.saveCardCache(projectId, synced);
    return synced;
  }

  /// Versi terbaru satu task dari server. [projectId] `null` berarti task
  /// di inbox. Mengembalikan `null` bila task sudah tidak ada di tempat itu
  /// (dihapus atau dipindah oleh pengguna lain).
  Future<CardItem?> fetchTask(String taskId, String? projectId) async {
    final rows = projectId == null
        ? await unassignedTasks()
        : await tasks(projectId);
    for (final row in rows) {
      if ('${row['idtask'] ?? row['id'] ?? ''}'.trim() == taskId) {
        return CardItem.fromApi(row);
      }
    }
    return null;
  }

  /// Komentar task dari server, sudah diubah ke format simpan lokal
  /// (lihat [serverCommentEntry]).
  Future<List<String>> comments(String taskId) async {
    final r = await apiClient.get(
      apiUri('tasks/${Uri.encodeComponent(taskId)}/comments'),
      headers: await session.headers(),
    );
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('Komentar gagal dimuat (${r.statusCode})');
    }
    final decoded = r.body.isEmpty ? <dynamic>[] : jsonDecode(r.body);
    final raw = decoded is List
        ? decoded
        : decoded is Map
        ? (decoded['data'] ?? decoded['comments'] ?? <dynamic>[])
        : <dynamic>[];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((item) => serverCommentEntry(Map<String, dynamic>.from(item)))
        .whereType<String>()
        .toList();
  }

  /// Mengirim komentar ke server (field `body`). [parentId] adalah ID
  /// komentar server yang dibalas. Mengembalikan komentar dalam format lokal,
  /// atau `null` bila tersimpan tetapi server tidak mengirim balik datanya.
  Future<String?> addComment(
    String taskId,
    String body, {
    String? parentId,
  }) async {
    final r = await apiClient.post(
      apiUri('tasks/${Uri.encodeComponent(taskId)}/comments'),
      headers: await session.headers(),
      body: jsonEncode({'body': body, 'parent_id': ?parentId}),
    );
    final j = _json(r);
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception(
        '${j['message'] ?? 'Komentar gagal dikirim'} (${r.statusCode})',
      );
    }
    final raw = j['comment'] ?? j['data'] ?? j;
    return raw is Map
        ? serverCommentEntry(
            Map<String, dynamic>.from(raw),
            fallbackAuthor: displayNameFor(currentUser.value),
            fallbackAuthorId: currentUser.value?.id,
            fallbackBody: body,
            fallbackParentId: parentId,
          )
        : null;
  }

  /// Menghapus komentar di server. [entry] adalah komentar format lokal.
  Future<void> deleteComment(String entry) async {
    final id = serverCommentId(entry);
    if (id == null) return;
    final r = await apiClient.delete(
      apiUri('comments/${Uri.encodeComponent(id)}'),
      headers: await session.headers(),
    );
    if (r.statusCode < 200 || r.statusCode >= 300) {
      final json = _json(r);
      throw Exception(
        '${json['message'] ?? 'Komentar gagal dihapus'} (${r.statusCode})',
      );
    }
  }

  /// Inbox dari server digabung dengan cache lokal: komentar lokal tetap
  /// dipertahankan dan task lokal yang belum tersinkron tidak hilang.
  Future<List<CardItem>> syncedInbox() async {
    final cached = await localCache.inbox();
    final cachedById = {for (final card in cached) card.id: card};
    final synced = <CardItem>[];
    for (final row in await unassignedTasks()) {
      final card = CardItem.fromApi(row);
      if (card.id.isEmpty || card.id == 'null') continue;
      final local = cachedById[card.id];
      if (local != null) {
        card
          ..labels = local.labels
          ..members = local.members
          ..comments = local.comments;
      }
      synced.add(card);
    }
    synced.addAll(cached.where((card) => card.id.startsWith('local_')));
    await localCache.saveInbox(synced);
    return synced;
  }

  Future<List<Map<String, dynamic>>> unassignedTasks() async {
    // Endpoint ini memang dipakai oleh web untuk memuat Task List/inbox.
    final r = await apiClient.get(
      apiUri('tasks', {'unassigned': '1'}),
      headers: await session.headers(),
    );
    if (r.statusCode < 200 || r.statusCode >= 300) {
      final detail = r.body.trim();
      throw Exception(
        'Task list gagal dimuat (${r.statusCode})${detail.isEmpty ? '' : ': $detail'}',
      );
    }

    final decoded = r.body.isEmpty ? <dynamic>[] : jsonDecode(r.body);
    final dynamic raw = decoded is List
        ? decoded
        : decoded is Map
        ? (decoded['data'] ?? decoded['tasks'] ?? <dynamic>[])
        : <dynamic>[];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<String> createTask(
    String name,
    String projectId, {
    String status = '1',
    String description = '',
    String dueDate = '',
  }) async {
    final r = await apiClient.post(
      apiUri('tasks'),
      headers: await session.headers(),
      body: jsonEncode({
        'nama_task': name,
        'status': status,
        'idproject': projectId,
        'deskripsi': description,
        'due_date': dueDate.isEmpty ? null : dueDate,
      }),
    );
    final j = _json(r);
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception(
        '${j['message'] ?? j['error'] ?? 'Task gagal dibuat'} '
        '(${r.statusCode})',
      );
    }
    final rawTask = j['task'] ?? j['data'] ?? j;
    final task = rawTask is Map
        ? Map<String, dynamic>.from(rawTask)
        : <String, dynamic>{};
    final id = '${task['idtask'] ?? task['id'] ?? ''}'.trim();
    if (id.isEmpty) {
      throw Exception('Server tidak mengembalikan ID task yang dibuat');
    }
    return id;
  }

  /// Menyimpan perubahan task ke server. [projectId] `null` berarti task
  /// tidak punya project (masuk Task List/inbox).
  Future<void> updateTask(CardItem c, String? projectId) async {
    final uri = apiUri('tasks/${Uri.encodeComponent(c.id)}');
    final body = jsonEncode({
      'nama_task': c.title,
      'status': c.status,
      'idproject': projectId,
      'deskripsi': c.description,
      'due_date': c.dueDate.isEmpty ? null : c.dueDate,
    });
    final h = await session.headers();
    var r = await apiClient.put(uri, headers: h, body: body);
    if (r.statusCode < 200 || r.statusCode >= 300) {
      r = await apiClient.patch(uri, headers: h, body: body);
    }
    if (r.statusCode < 200 || r.statusCode >= 300) {
      final detail = r.body.trim();
      throw Exception(
        'Card gagal diperbarui (${r.statusCode})${detail.isEmpty ? '' : ': $detail'}',
      );
    }
  }

  Future<void> deleteTask(String id) async {
    final r = await apiClient.delete(
      apiUri('tasks/${Uri.encodeComponent(id)}'),
      headers: await session.headers(),
    );
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('Card gagal dihapus (${r.statusCode})');
    }
  }
}

final taskApi = TaskApi();

/// Awalan ID komentar yang berasal dari server.
const serverCommentPrefix = 'srv_';

/// Mengubah komentar dari server menjadi format simpan lokal
/// `v3␟srv_<id>␟<parent>␟<id penulis>␟<penulis>␟<isi>`. Mengembalikan
/// `null` bila komentar tidak punya ID.
String? serverCommentEntry(
  Map<String, dynamic> comment, {
  String? fallbackAuthor,
  String? fallbackAuthorId,
  String? fallbackBody,
  String? fallbackParentId,
}) {
  String text(Object? value) =>
      value == null || '$value' == 'null' ? '' : '$value'.trim();
  final id = text(
    comment['id'] ?? comment['idcomment'] ?? comment['id_comment'],
  );
  if (id.isEmpty) return null;
  final parent = text(
    comment['parent_id'] ?? comment['parent'] ?? fallbackParentId,
  );
  final user = comment['user'];
  var authorId = text(
    comment['user_id'] ?? (user is Map ? user['id'] : null) ?? fallbackAuthorId,
  );
  var author = user is Map
      ? text(user['name'] ?? user['nama'] ?? user['email'])
      : text(comment['user_name'] ?? comment['name'] ?? comment['author']);
  if (author.isEmpty) author = fallbackAuthor ?? 'Pengguna';
  final body = text(comment['body'] ?? comment['isi'] ?? fallbackBody);
  const separator = '\u001f';
  return [
    'v3',
    '$serverCommentPrefix$id',
    parent.isEmpty ? '' : '$serverCommentPrefix$parent',
    authorId,
    author,
    body,
  ].join(separator);
}

/// `true` bila [entry] adalah komentar yang tersimpan di server.
bool isServerComment(String entry) => serverCommentId(entry) != null;

/// ID komentar di server untuk [entry], atau `null` bila komentar lokal.
String? serverCommentId(String entry) {
  final parts = entry.split('\u001f');
  if (parts.length < 2 || (parts.first != 'v2' && parts.first != 'v3')) {
    return null;
  }
  final id = parts[1];
  return id.startsWith(serverCommentPrefix)
      ? id.substring(serverCommentPrefix.length)
      : null;
}
