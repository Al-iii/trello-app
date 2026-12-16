part of '../procode_app.dart';

/// Cache lokal (SharedPreferences) per akun: project, card, anggota, dan
/// inbox, agar aplikasi tetap bisa dibuka saat offline.
class LocalCache {
  Future<String> _cacheScope() async {
    final p = await SharedPreferences.getInstance();
    final email = p.getString('profile_email') ?? 'anonymous';
    return email.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');
  }

  Future<void> saveBoardCache(List<Map<String, dynamic>> boards) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      'boards_cache_${await _cacheScope()}',
      jsonEncode(boards),
    );
  }

  Future<List<Map<String, dynamic>>> boardCache() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('boards_cache_${await _cacheScope()}');
    if (raw == null) return [];
    return List<Map<String, dynamic>>.from(
      (jsonDecode(raw) as List).map((e) => Map<String, dynamic>.from(e)),
    );
  }

  Future<void> saveMembers(String boardId, List<String> members) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      'members_${await _cacheScope()}_$boardId',
      jsonEncode(members),
    );
  }

  Future<List<String>> membersCache(String boardId) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('members_${await _cacheScope()}_$boardId');
    return raw == null ? [] : List<String>.from(jsonDecode(raw));
  }

  Future<void> saveCardCache(String boardId, List<CardItem> cards) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      'cards_${await _cacheScope()}_$boardId',
      jsonEncode(
        cards
            .map(
              (c) => {
                'id': c.id,
                'title': c.title,
                'description': c.description,
                'status': c.status,
                'dueDate': c.dueDate,
                'labels': c.labels,
                'members': c.members,
                'comments': c.comments,
              },
            )
            .toList(),
      ),
    );
  }

  Future<List<CardItem>> cardCache(String boardId) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('cards_${await _cacheScope()}_$boardId');
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map(
          (e) => CardItem(
            id: '${e['id']}',
            title: '${e['title']}',
            description: '${e['description'] ?? ''}',
            status: '${e['status'] ?? '1'}',
            dueDate: '${e['dueDate'] ?? ''}',
            labels: List<String>.from(e['labels'] ?? []),
            members: List<String>.from(e['members'] ?? []),
            comments: List<String>.from(e['comments'] ?? []),
          ),
        )
        .toList();
  }

  /// Tugas yang belum diberi proyek disimpan lokal sampai backend menyediakan
  /// endpoint inbox/backlog khusus.
  Future<void> saveInbox(List<CardItem> cards) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      'inbox_tasks_${await _cacheScope()}',
      jsonEncode(
        cards
            .map(
              (c) => {
                'id': c.id,
                'title': c.title,
                'description': c.description,
                'status': c.status,
                'dueDate': c.dueDate,
                'comments': c.comments,
              },
            )
            .toList(),
      ),
    );
  }

  Future<List<CardItem>> inbox() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('inbox_tasks_${await _cacheScope()}');
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map(
          (e) => CardItem(
            id: '${e['id']}',
            title: '${e['title']}',
            description: '${e['description'] ?? ''}',
            status: '${e['status'] ?? '1'}',
            dueDate: '${e['dueDate'] ?? ''}',
            comments: List<String>.from(e['comments'] ?? []),
          ),
        )
        .toList();
  }
}

final localCache = LocalCache();
