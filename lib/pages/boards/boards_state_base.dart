part of '../../procode_app.dart';

/// Pilihan filter semester pada halaman daftar project.
const _boardSemesters = [
  'Semua Semester',
  '2027/2028 - Genap',
  '2027/2028 - Ganjil',
  '2026/2027 - Genap',
  '2026/2027 - Ganjil',
  '2025/2026 - Genap',
];

/// State bersama halaman daftar project: data, pemuatan dari API/cache,
/// filter, dan helper tampilan status.
abstract class _BoardsStateBase extends State<BoardsPage>
    with _AutoSync<BoardsPage> {
  final Map<String, List<CardItem>> tasks = {};
  final Set<String> openProjects = {};
  final search = TextEditingController();
  String semester = 'Semua Semester';
  bool loading = true, addOpen = false;
  String? loadError;
  List<Map<String, dynamic>> boards = [];
  List<CardItem> inboxTasks = [];

  List<String> get semesters => _boardSemesters;

  @override
  void initState() {
    super.initState();
    _load();
    startAutoSync();
  }

  /// Sinkronisasi diam-diam (tanpa indikator loading): inbox, daftar
  /// project, dan task tiap project diambil dulu, lalu diterapkan sekaligus.
  @override
  Future<void> syncFromServer(bool Function() isStale) async {
    final freshInbox = await taskApi.syncedInbox();
    final freshBoards = await projectApi.projects();
    final freshTasks = <String, List<CardItem>>{};
    for (final board in freshBoards) {
      final projectId = id(board);
      freshTasks[projectId] = await taskApi.syncedProjectCards(projectId);
      if (board['users'] is List) board['_serverMembers'] = board['users'];
    }
    if (isStale()) return;
    setState(() {
      inboxTasks = freshInbox;
      boards = freshBoards;
      tasks
        ..clear()
        ..addAll(freshTasks);
      loadError = null;
    });
    await localCache.saveBoardCache(boards);
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  String id(Map<String, dynamic> board) =>
      '${board['idproject'] ?? board['id'] ?? ''}';
  String name(Map<String, dynamic> board) =>
      '${board['nama_project'] ?? board['name'] ?? 'Project'}';

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        loading = true;
        loadError = null;
      });
    }
    boards = await localCache.boardCache();
    inboxTasks = await localCache.inbox();
    try {
      inboxTasks = await taskApi.syncedInbox();
    } catch (_) {}
    try {
      boards = await projectApi.projects();
      await localCache.saveBoardCache(boards);
    } catch (error) {
      loadError = error.toString().replaceFirst('Exception: ', '');
    }
    for (final board in boards) {
      final projectId = id(board);
      List<CardItem> cards;
      try {
        cards = await taskApi.syncedProjectCards(projectId);
      } catch (_) {
        cards = await localCache.cardCache(projectId);
      }
      tasks[projectId] = cards;
      // GET /projects sudah menyertakan `users`. Hindari satu request anggota
      // tambahan per project; endpoint khusus dipakai saat daftar perlu di-refresh.
      if (board['users'] is List) {
        board['_serverMembers'] = board['users'];
      }
    }
    await localCache.saveBoardCache(boards);
    if (mounted) setState(() => loading = false);
  }

  List<Map<String, dynamic>> get filtered => boards.where((b) {
    final matchesName = name(
      b,
    ).toLowerCase().contains(search.text.toLowerCase());
    final matchesSemester =
        semester == semesters.first ||
        '${b['semester'] ?? semesters[4]}' == semester;
    return matchesName && matchesSemester;
  }).toList();

  String _label(String status) => status == '2'
      ? 'In Progress'
      : status == '3'
      ? 'Done'
      : 'To Do';
  Color _tone(String status) => status == '2'
      ? const Color(0xfffff6bf)
      : status == '3'
      ? const Color(0xffd8f5e1)
      : const Color(0xffdceaff);
  Color _ink(String status) => status == '2'
      ? const Color(0xff8a6415)
      : status == '3'
      ? const Color(0xff16805b)
      : const Color(0xff315d9c);

  void _message(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));
  String get _displayName {
    final user = currentUser.value;
    final name = user?.name.trim() ?? '';
    return name.isNotEmpty
        ? name
        : (user?.email.trim().isNotEmpty == true ? user!.email : 'Profil');
  }
}
