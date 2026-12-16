/// Satu task (card) di papan project atau inbox.
class CardItem {
  String id, title, description, status, dueDate;
  List<String> labels, members, comments;

  CardItem({
    required this.id,
    required this.title,
    this.description = '',
    this.status = '1',
    this.dueDate = '',
    List<String>? labels,
    List<String>? members,
    List<String>? comments,
  }) : labels = labels ?? [],
       members = members ?? [],
       comments = comments ?? [];

  /// Membaca card dari cache lokal (format [toCacheJson]).
  factory CardItem.fromCacheJson(Map<String, dynamic> json) => CardItem(
    id: '${json['id']}',
    title: '${json['title']}',
    description: '${json['description'] ?? ''}',
    status: '${json['status'] ?? '1'}',
    dueDate: '${json['dueDate'] ?? ''}',
    labels: _strings(json['labels']),
    members: _strings(json['members']),
    comments: _strings(json['comments']),
  );

  /// Membaca task dari respons API (`idtask`, `nama_task`, `deskripsi`, ...),
  /// dengan cadangan nama field versi Inggris.
  factory CardItem.fromApi(Map<String, dynamic> row) => CardItem(
    id: '${row['idtask'] ?? row['id']}',
    title: '${row['nama_task'] ?? row['title'] ?? 'Task'}',
    description: '${row['deskripsi'] ?? row['description'] ?? ''}',
    status: '${row['status'] ?? '1'}',
    dueDate: '${row['due_date'] ?? row['dueDate'] ?? ''}',
  );

  /// Format penyimpanan card di cache lokal.
  Map<String, dynamic> toCacheJson() => {
    'id': id,
    'title': title,
    'description': description,
    'status': status,
    'dueDate': dueDate,
    'labels': labels,
    'members': members,
    'comments': comments,
  };

  static List<String> _strings(Object? value) =>
      value is List ? value.map((item) => '$item').toList() : [];
}
