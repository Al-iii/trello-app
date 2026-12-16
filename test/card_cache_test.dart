import 'package:flutter_test/flutter_test.dart';
import 'package:procode_trello/main.dart';
import 'package:procode_trello/models/card_item.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('CardItem', () {
    test('toCacheJson lalu fromCacheJson menghasilkan data yang sama', () {
      final card = CardItem(
        id: '12',
        title: 'Desain halaman',
        description: 'Buat mockup',
        status: '2',
        dueDate: '2026-12-31',
        labels: ['UI'],
        members: ['Budi'],
        comments: ['Siap'],
      );
      final copy = CardItem.fromCacheJson(card.toCacheJson());
      expect(copy.toCacheJson(), card.toCacheJson());
    });

    test('fromCacheJson memberi nilai bawaan untuk field yang hilang', () {
      final card = CardItem.fromCacheJson({'id': 1, 'title': 'A'});
      expect(card.id, '1');
      expect(card.status, '1');
      expect(card.description, '');
      expect(card.labels, isEmpty);
      expect(card.comments, isEmpty);
    });

    test('fromApi membaca nama field dari server', () {
      final card = CardItem.fromApi({
        'idtask': 5,
        'nama_task': 'Laporan',
        'deskripsi': 'Bab 1',
        'status': 3,
        'due_date': '2026-11-01',
      });
      expect(card.id, '5');
      expect(card.title, 'Laporan');
      expect(card.description, 'Bab 1');
      expect(card.status, '3');
      expect(card.dueDate, '2026-11-01');
    });

    test('fromApi memakai field cadangan dan judul bawaan', () {
      final card = CardItem.fromApi({'id': 8});
      expect(card.id, '8');
      expect(card.title, 'Task');
      expect(card.status, '1');
    });
  });

  group('LocalCache', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({
        'profile_email': 'budi@contoh.id',
      });
    });

    test('menyimpan dan membaca card per project', () async {
      await localCache.saveCardCache('p1', [
        CardItem(id: 'a', title: 'Satu', labels: ['L']),
      ]);
      final cards = await localCache.cardCache('p1');
      expect(cards.single.title, 'Satu');
      expect(cards.single.labels, ['L']);
      expect(await localCache.cardCache('p2'), isEmpty);
    });

    test('menyimpan dan membaca inbox', () async {
      await localCache.saveInbox([CardItem(id: 'x', title: 'Inbox')]);
      expect((await localCache.inbox()).single.title, 'Inbox');
    });

    test('cache terpisah untuk tiap akun', () async {
      await localCache.saveBoardCache([
        {'idproject': 1, 'nama_project': 'Skripsi'},
      ]);
      expect(await localCache.boardCache(), hasLength(1));

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('profile_email', 'sari@contoh.id');
      expect(await localCache.boardCache(), isEmpty);
    });
  });
}
