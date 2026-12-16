part of '../../procode_app.dart';

/// Aksi pengguna di halaman daftar project: tambah/ubah/hapus project dan
/// task, pindah task, inbox, dan logout.
mixin _BoardsActions on _BoardsStateBase {
  Future<void> _saveProjectTasks(String projectId) =>
      localCache.saveCardCache(projectId, tasks[projectId] ?? []);

  Future<void> _newProject() async {
    final input = TextEditingController();
    final form = GlobalKey<FormState>();
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: const Text('Buat Project Baru'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Nama Project',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 7),
              TextFormField(
                controller: input,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Masukkan nama project',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nama project wajib diisi'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          DialogActionRow(
            onCancel: () => Navigator.pop(context),
            onSubmit: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, true);
              }
            },
            submitLabel: 'Buat Project',
          ),
        ],
      ),
    );
    if (created != true) return;
    Map<String, dynamic> project;
    try {
      project = await projectApi.createProject(input.text.trim());
    } catch (_) {
      project = {
        'id': 'local_${DateTime.now().microsecondsSinceEpoch}',
        'nama_project': input.text.trim(),
      };
    }
    project['semester'] = semesters[4];
    setState(() {
      boards.add(project);
      tasks[id(project)] = [];
    });
    await localCache.saveBoardCache(boards);
    _message('Project "${name(project)}" berhasil ditambahkan.');
  }

  Future<void> _newTask({String? defaultProject}) async {
    final title = TextEditingController();
    final description = TextEditingController();
    final form = GlobalKey<FormState>();
    String? project = defaultProject;
    String status = '1';
    DateTime? deadline;
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AppDialog(
          title: const Text('Buat Tugas Baru'),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: title,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Nama Tugas',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Nama tugas wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: description,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Deskripsi',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                      side: const BorderSide(color: Color(0xffcbd5e1)),
                    ),
                    leading: const Icon(Icons.event_outlined),
                    title: const Text('Tenggat tanggal dan waktu'),
                    subtitle: Text(
                      deadline == null
                          ? 'Belum ditentukan'
                          : taskDeadlineLabel(deadline!.toIso8601String()),
                    ),
                    trailing: deadline == null
                        ? const Icon(Icons.chevron_right)
                        : IconButton(
                            tooltip: 'Hapus tenggat',
                            onPressed: () => setDialog(() => deadline = null),
                            icon: const Icon(Icons.close),
                          ),
                    onTap: () async {
                      final selected = await pickTaskDeadline(
                        context,
                        deadline,
                      );
                      if (context.mounted) {
                        setDialog(() => deadline = selected);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: project,
                    decoration: const InputDecoration(
                      labelText: 'Project',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Tanpa project (Task List)'),
                      ),
                      ...boards.map(
                        (b) => DropdownMenuItem(
                          value: id(b),
                          child: Text(name(b), overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (v) => setDialog(() => project = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TaskFormActions(
              onCancel: () => Navigator.pop(context),
              onSubmit: () {
                if (form.currentState!.validate()) Navigator.pop(context, true);
              },
              submitLabel: 'Tambah',
            ),
          ],
        ),
      ),
    );
    if (created != true) return;
    var taskId = 'local_${DateTime.now().microsecondsSinceEpoch}';
    if (project != null) {
      try {
        taskId = await taskApi.createTask(
          title.text.trim(),
          project!,
          status: status,
          description: description.text.trim(),
          dueDate: deadline?.toIso8601String() ?? '',
        );
      } catch (error) {
        _message(error.toString().replaceFirst('Exception: ', ''));
        return;
      }
    }
    final task = CardItem(
      id: taskId,
      title: title.text.trim(),
      description: description.text.trim(),
      status: status,
      dueDate: deadline?.toIso8601String() ?? '',
    );
    if (project == null) {
      setState(() => inboxTasks.add(task));
      await localCache.saveInbox(inboxTasks);
    } else {
      setState(() => tasks.putIfAbsent(project!, () => []).add(task));
      await _saveProjectTasks(project!);
    }
    _message('Tugas "${task.title}" berhasil ditambahkan.');
  }

  Future<void> _editTask(String projectId, CardItem task) async {
    final input = TextEditingController(text: task.title);
    final description = TextEditingController(text: task.description);
    String status = task.status;
    DateTime? deadline = taskDeadlineFrom(task.dueDate);
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AppDialog(
          title: const Text('Edit tugas'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: input,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Nama tugas'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: description,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                    side: const BorderSide(color: Color(0xffcbd5e1)),
                  ),
                  leading: const Icon(Icons.event_outlined),
                  title: const Text('Tenggat'),
                  subtitle: Text(
                    deadline == null
                        ? 'Belum ditentukan'
                        : taskDeadlineLabel(deadline!.toIso8601String()),
                  ),
                  trailing: deadline == null
                      ? const Icon(Icons.chevron_right)
                      : IconButton(
                          onPressed: () => setDialog(() => deadline = null),
                          icon: const Icon(Icons.close),
                        ),
                  onTap: () async {
                    final selected = await pickTaskDeadline(context, deadline);
                    if (context.mounted) {
                      setDialog(() => deadline = selected);
                    }
                  },
                ),
                DropdownButton<String>(
                  value: status,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: '1', child: Text('To Do')),
                    DropdownMenuItem(value: '2', child: Text('In Progress')),
                    DropdownMenuItem(value: '3', child: Text('Done')),
                  ],
                  onChanged: (v) => setDialog(() => status = v!),
                ),
              ],
            ),
          ),
          actions: [
            TaskFormActions(
              onCancel: () => Navigator.pop(context),
              onSubmit: () =>
                  Navigator.pop(context, input.text.trim().isNotEmpty),
              submitLabel: 'Simpan',
            ),
          ],
        ),
      ),
    );
    if (changed != true) return;
    final previous = task.toCacheJson();
    setState(() {
      task.title = input.text.trim();
      task.description = description.text.trim();
      task.status = status;
      task.dueDate = deadline?.toIso8601String() ?? '';
    });
    try {
      await _saveTaskRemote(task, projectId);
      _message('Tugas "${task.title}" berhasil diperbarui.');
    } catch (error) {
      if (mounted) setState(() => _restoreTask(task, previous));
      _message(_failure('Tugas gagal diperbarui', error));
    }
  }

  /// Mengirim [task] ke server (project [projectId], `null` = inbox) lalu
  /// menyimpan cache. Melempar exception bila server menolak.
  Future<void> _saveTaskRemote(CardItem task, String? projectId) async {
    if (!task.id.startsWith('local_')) {
      await taskApi.updateTask(task, projectId);
    }
    if (projectId == null) {
      await localCache.saveInbox(inboxTasks);
    } else {
      await _saveProjectTasks(projectId);
    }
  }

  void _restoreTask(CardItem task, Map<String, dynamic> snapshot) {
    final old = CardItem.fromCacheJson(snapshot);
    task
      ..title = old.title
      ..description = old.description
      ..status = old.status
      ..dueDate = old.dueDate;
  }

  String _failure(String prefix, Object error) =>
      '$prefix. Perubahan dikembalikan. '
      '${error.toString().replaceFirst('Exception: ', '')}';

  Future<void> _editProject(Map<String, dynamic> board) async {
    final input = TextEditingController(text: name(board));
    final form = GlobalKey<FormState>();
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: const Text('Edit project'),
        content: Form(
          key: form,
          child: TextFormField(
            controller: input,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nama project'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Nama project wajib diisi'
                : null,
          ),
        ),
        actions: [
          DialogActionRow(
            onCancel: () => Navigator.pop(context, false),
            onSubmit: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
            submitLabel: 'Simpan',
          ),
        ],
      ),
    );
    if (changed != true) return;

    final projectId = id(board);
    final newName = input.text.trim();
    try {
      if (!projectId.startsWith('local_')) {
        await projectApi.updateProject(projectId, newName);
      }
      setState(() {
        if (board.containsKey('nama_project')) {
          board['nama_project'] = newName;
        } else {
          board['name'] = newName;
        }
      });
      await localCache.saveBoardCache(boards);
      _message('Project "$newName" berhasil diperbarui.');
    } catch (_) {
      _message('Project gagal diperbarui.');
    }
  }

  String? _ownerOf(CardItem task) {
    if (inboxTasks.any((item) => item.id == task.id)) return null;
    for (final entry in tasks.entries) {
      if (entry.value.any((item) => item.id == task.id)) return entry.key;
    }
    return null;
  }

  Future<void> _moveTask(
    CardItem task,
    String? targetProjectId,
    String status,
  ) async {
    final sourceProjectId = _ownerOf(task);
    final oldInbox = List<CardItem>.from(inboxTasks);
    final oldSource = sourceProjectId == null
        ? null
        : List<CardItem>.from(tasks[sourceProjectId] ?? []);
    final oldTarget = targetProjectId == null
        ? null
        : List<CardItem>.from(tasks[targetProjectId] ?? []);
    final oldStatus = task.status;
    setState(() {
      inboxTasks.removeWhere((item) => item.id == task.id);
      for (final list in tasks.values) {
        list.removeWhere((item) => item.id == task.id);
      }
      task.status = status;
      if (targetProjectId == null) {
        inboxTasks.add(task);
      } else {
        tasks.putIfAbsent(targetProjectId, () => []).add(task);
      }
    });
    try {
      if (!task.id.startsWith('local_')) {
        await taskApi.updateTask(task, targetProjectId);
      } else if (targetProjectId != null) {
        // Task lokal dari inbox baru dibuat di server saat masuk project.
        final newId = await taskApi.createTask(
          task.title,
          targetProjectId,
          status: task.status,
          description: task.description,
          dueDate: task.dueDate,
        );
        if (mounted) setState(() => task.id = newId);
      }
      await localCache.saveInbox(inboxTasks);
      if (sourceProjectId != null) await _saveProjectTasks(sourceProjectId);
      if (targetProjectId != null && targetProjectId != sourceProjectId) {
        await _saveProjectTasks(targetProjectId);
      }
    } catch (_) {
      setState(() {
        inboxTasks = oldInbox;
        task.status = oldStatus;
        if (sourceProjectId != null && oldSource != null) {
          tasks[sourceProjectId] = oldSource;
        }
        if (targetProjectId != null && oldTarget != null) {
          tasks[targetProjectId] = oldTarget;
        }
      });
      _message('Tugas gagal dipindahkan. Perubahan dikembalikan.');
    }
  }

  /// Menghapus task di server lalu dari tampilan ([projectId] `null` = inbox).
  /// Mengembalikan `true` bila berhasil.
  Future<bool> _deleteTask(
    String? projectId,
    CardItem task, {
    bool askConfirmation = true,
  }) async {
    if (askConfirmation && !await _confirmDelete('tugas', task.title)) {
      return false;
    }
    try {
      if (!task.id.startsWith('local_')) await taskApi.deleteTask(task.id);
    } catch (error) {
      _message(
        'Tugas gagal dihapus. '
        '${error.toString().replaceFirst('Exception: ', '')}',
      );
      return false;
    }
    if (!mounted) return true;
    setState(() {
      if (projectId == null) {
        inboxTasks.remove(task);
      } else {
        tasks[projectId]?.remove(task);
      }
    });
    if (projectId == null) {
      await localCache.saveInbox(inboxTasks);
    } else {
      await _saveProjectTasks(projectId);
    }
    _message('Tugas "${task.title}" dihapus.');
    return true;
  }

  Future<bool> _confirmDelete(String type, String name) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => AppDialog(
          title: Text('Hapus $type?'),
          content: Text('Yakin ingin menghapus "$name"?'),
          actions: [
            DialogActionRow(
              onCancel: () => Navigator.pop(context, false),
              onSubmit: () => Navigator.pop(context, true),
              submitLabel: 'Hapus',
              destructive: true,
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _deleteProject(Map<String, dynamic> board) async {
    if (!await _confirmDelete('project', name(board))) return;
    final projectId = id(board);
    try {
      if (!projectId.startsWith('local_')) {
        await projectApi.deleteProject(projectId);
      }
      setState(() {
        boards.remove(board);
        tasks.remove(projectId);
        openProjects.remove(projectId);
      });
      await localCache.saveBoardCache(boards);
      _message('Project "${name(board)}" dihapus.');
      // Server memindahkan task project ini ke Task List; tampilkan segera.
      requestSync();
    } catch (_) {
      _message('Project gagal dihapus.');
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AppDialog(
        title: const Text('Log out?'),
        content: const Text('Anda akan keluar dari sesi ini.'),
        actions: [
          DialogActionRow(
            onCancel: () => Navigator.pop(context, false),
            onSubmit: () => Navigator.pop(context, true),
            submitLabel: 'Log out',
          ),
        ],
      ),
    );
    if (ok != true) return;
    await authApi.logout();
    currentUser.value = null;
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (_) => false,
      );
    }
  }

  Future<void> _editInboxTask(CardItem task) async {
    final input = TextEditingController(text: task.title);
    final description = TextEditingController(text: task.description);
    DateTime? deadline = taskDeadlineFrom(task.dueDate);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AppDialog(
          title: const Text('Edit tugas'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: input, autofocus: true),
                const SizedBox(height: 12),
                TextField(
                  controller: description,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                    side: const BorderSide(color: Color(0xffcbd5e1)),
                  ),
                  leading: const Icon(Icons.event_outlined),
                  title: const Text('Tenggat'),
                  subtitle: Text(
                    deadline == null
                        ? 'Belum ditentukan'
                        : taskDeadlineLabel(deadline!.toIso8601String()),
                  ),
                  trailing: deadline == null
                      ? const Icon(Icons.chevron_right)
                      : IconButton(
                          onPressed: () => setDialog(() => deadline = null),
                          icon: const Icon(Icons.close),
                        ),
                  onTap: () async {
                    final selected = await pickTaskDeadline(context, deadline);
                    if (context.mounted) {
                      setDialog(() => deadline = selected);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TaskFormActions(
              onCancel: () => Navigator.pop(context),
              onSubmit: () =>
                  Navigator.pop(context, input.text.trim().isNotEmpty),
              submitLabel: 'Simpan',
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final previous = task.toCacheJson();
    setState(() {
      task.title = input.text.trim();
      task.description = description.text.trim();
      task.dueDate = deadline?.toIso8601String() ?? '';
    });
    try {
      await _saveTaskRemote(task, null);
      _message('Tugas "${task.title}" berhasil diperbarui.');
    } catch (error) {
      if (mounted) setState(() => _restoreTask(task, previous));
      _message(_failure('Tugas gagal diperbarui', error));
    }
  }

  Future<bool> _deleteInboxTask(CardItem task) => _deleteTask(null, task);
}
