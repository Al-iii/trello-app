import 'package:flutter_test/flutter_test.dart';
import 'package:procode_trello/main.dart';

void main() {
  group('serverCommentEntry', () {
    test('membaca id, isi, penulis dari objek user, dan parent', () {
      final entry = serverCommentEntry({
        'id': 9,
        'body': 'Sudah dikerjakan',
        'parent_id': 4,
        'user': {'name': 'Budi'},
      });
      expect(entry, 'v2\u001fsrv_9\u001fsrv_4\u001fBudi\u001fSudah dikerjakan');
      expect(isServerComment(entry!), isTrue);
    });

    test('memakai nilai cadangan bila server tidak mengirimnya', () {
      final entry = serverCommentEntry(
        {'id': 3},
        fallbackAuthor: 'Sari',
        fallbackBody: 'Halo',
      );
      expect(entry, 'v2\u001fsrv_3\u001f\u001fSari\u001fHalo');
    });

    test('parent_id null dianggap komentar utama', () {
      final entry = serverCommentEntry({
        'id': 1,
        'body': 'A',
        'parent_id': null,
        'user_name': 'Ani',
      });
      expect(entry, 'v2\u001fsrv_1\u001f\u001fAni\u001fA');
    });

    test('komentar tanpa ID diabaikan', () {
      expect(serverCommentEntry({'body': 'tanpa id'}), isNull);
    });
  });

  test('komentar lokal bukan komentar server', () {
    expect(isServerComment('v2\u001f123\u001f\u001fBudi\u001fHalo'), isFalse);
    expect(isServerComment('Budi\u001fkomentar lama'), isFalse);
  });
}
