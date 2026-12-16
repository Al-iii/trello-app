part of '../../procode_app.dart';

/// Bagian-bagian tampilan halaman daftar project: kartu project, papan
/// status, kartu task, inbox, dan menu tambah.
mixin _BoardsSections on _BoardsStateBase, _BoardsActions {
  Widget _inboxDropArea() => DragTarget<CardItem>(
    onWillAcceptWithDetails: (details) => _ownerOf(details.data) != null,
    onAcceptWithDetails: (details) => _moveTask(details.data, null, '1'),
    builder: (context, candidates, _) => Container(
      decoration: BoxDecoration(
        color: candidates.isNotEmpty ? const Color(0xffeff6ff) : null,
        borderRadius: BorderRadius.circular(7),
        border: candidates.isNotEmpty ? Border.all(color: blue) : null,
      ),
      child: inboxTasks.isEmpty
          ? const _EmptyState(label: 'Belum ada task')
          : Column(children: inboxTasks.map(_inboxTaskCard).toList()),
    ),
  );

  Widget _inboxTaskCard(CardItem task) => LongPressDraggable<CardItem>(
    data: task,
    onDragStarted: beginInteraction,
    onDragEnd: (_) => endInteraction(),
    feedback: Material(
      color: Colors.transparent,
      child: SizedBox(width: 280, child: _taskVisual(task, elevated: true)),
    ),
    childWhenDragging: Opacity(opacity: .35, child: _taskVisual(task)),
    child: _taskVisual(
      task,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TaskDetailPage(
            card: task,
            onChanged: () async {
              if (mounted) setState(() {});
              await localCache.saveInbox(inboxTasks);
            },
            onEdited: () async {
              await _saveTaskRemote(task, null);
              if (mounted) setState(() {});
            },
            onDelete: () => _deleteTask(null, task, askConfirmation: false),
            fetchLatest: () => taskApi.fetchTask(task.id, null),
          ),
        ),
      ),
      trailing: _taskMenu(
        onEdit: () => _editInboxTask(task),
        onDelete: () => _deleteInboxTask(task),
      ),
    ),
  );

  Widget _taskVisual(
    CardItem task, {
    bool elevated = false,
    VoidCallback? onTap,
    Widget? trailing,
  }) => Card(
    margin: const EdgeInsets.only(bottom: 7),
    elevation: elevated ? 7 : 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(6),
      side: const BorderSide(color: Color(0xffe2e8f0)),
    ),
    child: ListTile(
      dense: true,
      contentPadding: const EdgeInsets.only(left: 16, right: 10),
      leading: const Icon(Icons.assignment_outlined, color: blue),
      title: Text(task.title),
      subtitle: _taskSubtitle(task, includeDragHint: true),
      onTap: onTap,
      trailing:
          trailing ??
          const Icon(Icons.drag_indicator, color: Color(0xff94a3b8)),
    ),
  );

  Widget _taskMenu({
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) => PopupMenuButton<String>(
    tooltip: 'Aksi tugas',
    position: PopupMenuPosition.under,
    offset: const Offset(10, 19),
    onSelected: (value) {
      if (value == 'edit') onEdit();
      if (value == 'delete') onDelete();
    },
    itemBuilder: (_) => const [
      PopupMenuItem(
        value: 'edit',
        child: Row(
          children: [
            Icon(Icons.edit_outlined, color: Colors.black87),
            SizedBox(width: 10),
            Text('Edit', style: TextStyle(color: Colors.black87)),
          ],
        ),
      ),
      PopupMenuItem(
        value: 'delete',
        child: Row(
          children: [
            Icon(Icons.delete_outline, color: Colors.red),
            SizedBox(width: 10),
            Text('Hapus', style: TextStyle(color: Colors.red)),
          ],
        ),
      ),
    ],
  );

  Widget _addMenu() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      if (addOpen) ...[
        FloatingActionButton.extended(
          heroTag: 'task',
          backgroundColor: blue,
          foregroundColor: Colors.white,
          onPressed: () {
            setState(() => addOpen = false);
            _newTask();
          },
          icon: const Icon(Icons.note_add_outlined),
          label: const Text('Tugas'),
        ),
        const SizedBox(height: 8),
        FloatingActionButton.extended(
          heroTag: 'project',
          backgroundColor: blue,
          foregroundColor: Colors.white,
          onPressed: () {
            setState(() => addOpen = false);
            _newProject();
          },
          icon: const Icon(Icons.create_new_folder_outlined),
          label: const Text('Project'),
        ),
        const SizedBox(height: 10),
      ],
      FloatingActionButton(
        heroTag: 'main',
        backgroundColor: blue,
        foregroundColor: Colors.white,
        onPressed: () => setState(() => addOpen = !addOpen),
        child: Icon(addOpen ? Icons.close : Icons.add),
      ),
    ],
  );

  /// Anggota project (pemilik dulu) yang namanya sudah diketahui.
  List<Map<String, dynamic>> _membersOf(Map<String, dynamic> board) {
    final raw = board['_members'];
    if (raw is! List) return [];
    final members = raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) => _memberLabel(item).isNotEmpty)
        .toList();
    members.sort((a, b) {
      final ownerA = a['is_owner'] == true, ownerB = b['is_owner'] == true;
      return ownerA == ownerB ? 0 : (ownerA ? -1 : 1);
    });
    return members;
  }

  String _memberLabel(Map<String, dynamic> member) =>
      '${member['name'] ?? ''}'.trim().isNotEmpty
      ? '${member['name']}'.trim()
      : '${member['email'] ?? ''}'.trim();

  Widget _memberBubble(Map<String, dynamic> member, {double radius = 11}) {
    final isOwner = member['is_owner'] == true;
    final label = _memberLabel(member);
    return Tooltip(
      message: isOwner ? '$label (Pemilik)' : label,
      child: CircleAvatar(
        radius: radius,
        backgroundColor: isOwner ? const Color(0xffffb020) : Colors.white,
        child: CircleAvatar(
          radius: radius - 1.5,
          backgroundColor: const Color(0xffc997ed),
          child: Text(
            initialsFor(label),
            style: TextStyle(
              fontSize: radius * .7,
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  /// Deretan avatar anggota + jumlahnya; ketuk untuk melihat daftar lengkap.
  Widget _memberSummary(
    Map<String, dynamic> board,
    List<Map<String, dynamic>> members,
  ) {
    final visible = members.take(4).toList();
    final extra = members.length - visible.length;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _showMembers(board, members),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 22 + (visible.length - 1) * 15.0,
            height: 22,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var index = 0; index < visible.length; index++)
                  Positioned(
                    left: index * 15.0,
                    child: _memberBubble(visible[index]),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            extra > 0
                ? '+$extra · ${members.length} anggota'
                : '${members.length} anggota',
            style: const TextStyle(fontSize: 12, color: Color(0xff64748b)),
          ),
        ],
      ),
    );
  }

  void _showMembers(
    Map<String, dynamic> board,
    List<Map<String, dynamic>> members,
  ) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Anggota ${name(board)}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final member in members)
                  ListTile(
                    leading: _memberBubble(member, radius: 18),
                    title: Text(_memberLabel(member)),
                    subtitle: Text(
                      member['is_owner'] == true
                          ? 'Pemilik project'
                          : '${member['email'] ?? 'Kolaborator'}',
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(sheetContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => BoardPage(project: board)),
                ).then((_) => requestSync());
              },
              icon: const Icon(Icons.group_outlined),
              label: const Text('Kelola di halaman project'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _projectCard(Map<String, dynamic> board) {
    final projectId = id(board), open = openProjects.contains(projectId);
    final rawCreated =
        board['created_at'] ?? board['createdAt'] ?? board['tanggal_dibuat'];
    final parsedCreated = rawCreated == null
        ? null
        : DateTime.tryParse('$rawCreated');
    final createdLabel = rawCreated == null || '$rawCreated'.trim().isEmpty
        ? 'Tanggal pembuatan tidak tersedia'
        : parsedCreated == null
        ? '$rawCreated'
        : '${parsedCreated.day.toString().padLeft(2, '0')}/${parsedCreated.month.toString().padLeft(2, '0')}/${parsedCreated.year}';
    final members = _membersOf(board);
    return DragTarget<CardItem>(
      onWillAcceptWithDetails: (_) => false,
      onAcceptWithDetails: (details) => _moveTask(details.data, projectId, '1'),
      builder: (context, candidates, _) => Card(
        color: candidates.isNotEmpty ? const Color(0xffeff6ff) : null,
        margin: const EdgeInsets.only(bottom: 10),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
          side: BorderSide(
            color: candidates.isNotEmpty ? blue : const Color(0xffdbe3f0),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() {
                        if (open) {
                          openProjects.remove(projectId);
                        } else {
                          openProjects.add(projectId);
                        }
                      }),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name(board),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Dibuat: $createdLabel',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xff64748b),
                            ),
                          ),
                          if (members.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            _memberSummary(board, members),
                          ],
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Buka halaman project',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BoardPage(project: board),
                      ),
                    ).then((_) => requestSync()),
                    icon: const Icon(
                      Icons.arrow_circle_right,
                      color: blue,
                      size: 29,
                    ),
                  ),
                  PopupMenuButton<String>(
                    position: PopupMenuPosition.under,
                    offset: const Offset(10, 24),
                    onSelected: (value) {
                      if (value == 'edit') _editProject(board);
                      if (value == 'delete') _deleteProject(board);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, color: Colors.black87),
                            SizedBox(width: 10),
                            Text(
                              'Edit',
                              style: TextStyle(color: Colors.black87),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline, color: Colors.red),
                            SizedBox(width: 10),
                            Text('Hapus', style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (open) ...[const SizedBox(height: 10), _board(projectId)],
            ],
          ),
        ),
      ),
    );
  }

  Widget _board(String projectId) => Column(
    children: [
      '1',
      '2',
      '3',
    ].map((status) => _statusSection(projectId, status)).toList(),
  );
  Widget _statusSection(String projectId, String status) {
    final list =
        tasks[projectId]?.where((task) => task.status == status).toList() ?? [];
    return DragTarget<CardItem>(
      onWillAcceptWithDetails: (details) =>
          _ownerOf(details.data) != projectId || details.data.status != status,
      onAcceptWithDetails: (details) =>
          _moveTask(details.data, projectId, status),
      builder: (context, candidates, _) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: candidates.isNotEmpty ? const Color(0xffeff6ff) : null,
          border: Border.all(
            color: candidates.isNotEmpty ? blue : _tone(status),
          ),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: _tone(status),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(6),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    status == '1'
                        ? Icons.view_list
                        : status == '2'
                        ? Icons.schedule
                        : Icons.check_circle,
                    color: _ink(status),
                    size: 19,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _label(status),
                    style: TextStyle(
                      color: _ink(status),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  CircleAvatar(
                    radius: 10,
                    backgroundColor: Colors.white,
                    child: Text(
                      '${list.length}',
                      style: TextStyle(
                        color: _ink(status),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: list.isEmpty
                  ? const _EmptyState(label: 'Tidak ada task', compact: true)
                  : Column(
                      children: list
                          .map(
                            (task) => _taskCard(projectId, task, inBoard: true),
                          )
                          .toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _taskCard(String projectId, CardItem task, {bool inBoard = false}) =>
      LongPressDraggable<CardItem>(
        data: task,
        onDragStarted: beginInteraction,
        onDragEnd: (_) => endInteraction(),
        feedback: Material(
          color: Colors.transparent,
          child: SizedBox(
            width: 280,
            child: _taskSurface(task, elevated: true),
          ),
        ),
        childWhenDragging: Opacity(opacity: .35, child: _taskSurface(task)),
        child: Card(
          margin: const EdgeInsets.only(bottom: 7),
          elevation: 0,
          color: const Color(0xfff8fafc),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: const BorderSide(color: Color(0xffe2e8f0)),
          ),
          child: ListTile(
            dense: true,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TaskDetailPage(
                  card: task,
                  onChanged: () async {
                    if (mounted) setState(() {});
                    await _saveProjectTasks(projectId);
                  },
                  onEdited: () async {
                    await _saveTaskRemote(task, projectId);
                    if (mounted) setState(() {});
                  },
                  onDelete: () =>
                      _deleteTask(projectId, task, askConfirmation: false),
                  fetchLatest: () => taskApi.fetchTask(task.id, projectId),
                ),
              ),
            ),
            title: Text(task.title),
            subtitle: _taskSubtitle(task),
            trailing: _taskMenu(
              onEdit: () => _editTask(projectId, task),
              onDelete: () => _deleteTask(projectId, task),
            ),
          ),
        ),
      );

  Widget _taskSurface(CardItem task, {bool elevated = false}) => Card(
    margin: const EdgeInsets.only(bottom: 7),
    elevation: elevated ? 7 : 0,
    color: const Color(0xfff8fafc),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(6),
      side: const BorderSide(color: Color(0xffe2e8f0)),
    ),
    child: ListTile(
      dense: true,
      title: Text(task.title),
      subtitle: _taskSubtitle(task),
    ),
  );

  Widget? _taskSubtitle(CardItem task, {bool includeDragHint = false}) {
    if (task.dueDate.isEmpty && !includeDragHint) {
      return null;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (task.dueDate.isNotEmpty) ...[
          const SizedBox(height: 3),
          Row(
            children: [
              const Icon(Icons.schedule, size: 13, color: Color(0xff64748b)),
              const SizedBox(width: 4),
              Text(
                taskDeadlineLabel(task.dueDate),
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
        ],
        if (includeDragHint)
          const Text('Tahan untuk memindahkan', style: TextStyle(fontSize: 10)),
      ],
    );
  }
}
