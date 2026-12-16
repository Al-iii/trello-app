part of '../procode_app.dart';

class BoardsPage extends StatefulWidget {
  const BoardsPage({super.key});
  @override
  State<BoardsPage> createState() => _BoardsState();
}

class _BoardsState extends _BoardsStateBase
    with _BoardsActions, _BoardsSections {
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Image.asset('assets/procode_logo.png', height: 29),
      actions: [
        PopupMenuButton<String>(
          position: PopupMenuPosition.under,
          offset: const Offset(0, 16),
          onSelected: (value) {
            if (value == 'profile') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfilePage()),
              );
            }
            if (value == 'logout') _logout();
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'profile',
              child: Row(
                children: [
                  Icon(Icons.person_outline, size: 20),
                  SizedBox(width: 10),
                  Text('Profil'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'logout',
              child: Row(
                children: [
                  Icon(Icons.logout, size: 20, color: Colors.red),
                  SizedBox(width: 10),
                  Text('Log out', style: TextStyle(color: Colors.red)),
                ],
              ),
            ),
          ],
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: blue,
                  child: Text(
                    initialsFor(_displayName),
                    style: const TextStyle(fontSize: 10, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _displayName,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xff111827),
                  ),
                ),
                Icon(Icons.keyboard_arrow_down, color: Color(0xff111827)),
              ],
            ),
          ),
        ),
      ],
    ),
    floatingActionButton: _addMenu(),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Dashboard',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                ),
              ),
              SizedBox(
                width: 142,
                child: TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Cari project...',
                    prefixIcon: const Icon(Icons.search, size: 17),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Filter semester: $semester',
                icon: const Icon(Icons.filter_alt_outlined, color: blue),
                offset: const Offset(0, 8),
                color: Colors.white,
                surfaceTintColor: Colors.transparent,
                elevation: 8,
                constraints: const BoxConstraints(
                  minWidth: 190,
                  maxWidth: 210,
                  maxHeight: 248,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(color: Color(0xffe5e7eb)),
                ),
                onSelected: (value) => setState(() => semester = value),
                itemBuilder: (_) => semesters.map((item) {
                  final selected = item == semester;
                  return PopupMenuItem<String>(
                    value: item,
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xffeef4ff)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            item == semesters.first
                                ? Icons.format_list_bulleted_rounded
                                : Icons.school_outlined,
                            size: 16,
                            color: selected ? blue : const Color(0xff9ca3af),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: selected
                                    ? blue
                                    : const Color(0xff24324a),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Task List',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const Divider(height: 10),
          _inboxDropArea(),
          const SizedBox(height: 20),
          const Text(
            'Project List',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const Divider(height: 10),
          if (loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (loadError != null && filtered.isEmpty)
            _LoadError(message: loadError!, onRetry: _load)
          else if (filtered.isEmpty)
            const _EmptyState(label: 'Project tidak ditemukan')
          else
            ...filtered.map(_projectCard),
        ],
      ),
    ),
  );
}
