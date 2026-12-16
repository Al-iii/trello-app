import 'package:flutter_test/flutter_test.dart';
import 'package:procode_trello/main.dart';

void main() {
  group('serverCommentEntry', () {
    test('membaca id, isi, penulis, id penulis, dan parent', () {
      final entry = serverCommentEntry({
        'idcomment': 9,
        'body': 'Sudah dikerjakan',
        'parent_id': 4,
        'user_id': 81,
        'user': {'id': 81, 'name': 'Budi'},
      });
      expect(
        entry,
        'v3\u001fsrv_9\u001fsrv_4\u001f81\u001fBudi\u001fSudah dikerjakan',
      );
      expect(isServerComment(entry!), isTrue);
      expect(serverCommentId(entry), '9');
    });

    test('memakai nilai cadangan bila server tidak mengirimnya', () {
      final entry = serverCommentEntry(
        {'id': 3},
        fallbackAuthor: 'Sari',
        fallbackAuthorId: '7',
        fallbackBody: 'Halo',
      );
      expect(entry, 'v3\u001fsrv_3\u001f\u001f7\u001fSari\u001fHalo');
    });

    test('parent_id null dianggap komentar utama', () {
      final entry = serverCommentEntry({
        'id': 1,
        'body': 'A',
        'parent_id': null,
        'user_name': 'Ani',
      });
      expect(entry, 'v3\u001fsrv_1\u001f\u001f\u001fAni\u001fA');
    });

    test('komentar tanpa ID diabaikan', () {
      expect(serverCommentEntry({'body': 'tanpa id'}), isNull);
    });
  });

  group('serverCommentId', () {
    test('mengenali format server lama (v2)', () {
      expect(serverCommentId('v2\u001fsrv_2\u001f\u001fAli\u001ftes'), '2');
    });

    test('komentar lokal tidak punya ID server', () {
      expect(serverCommentId('v2\u001f123\u001f\u001fBudi\u001fHalo'), isNull);
      expect(serverCommentId('Budi\u001fkomentar lama'), isNull);
      expect(isServerComment('Budi\u001fkomentar lama'), isFalse);
    });
  });

  group('ProjectApi.memberIds', () {
    test('pemilik lebih dulu, lalu kolaborator', () {
      expect(
        projectApi.memberIds({
          'iduser': 81,
          'collaborators': [
            {'id': 71, 'user_id': 79},
            {'id': 83, 'user_id': 80},
          ],
        }),
        ['81', '79', '80'],
      );
    });

    test('project tanpa kolaborator', () {
      expect(projectApi.memberIds({'iduser': 5}), ['5']);
      expect(projectApi.memberIds({}), isEmpty);
    });
  });
}
