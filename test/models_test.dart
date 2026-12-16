import 'package:flutter_test/flutter_test.dart';
import 'package:procode_trello/main.dart';
import 'package:procode_trello/models/user_profile.dart';

void main() {
  group('UserProfile.fromJson', () {
    test('membaca field di level atas', () {
      final user = UserProfile.fromJson({
        'id': 7,
        'name': 'Budi',
        'email': 'budi@contoh.id',
      });
      expect(user.id, '7');
      expect(user.name, 'Budi');
      expect(user.email, 'budi@contoh.id');
    });

    test('membaca iduser dan objek user bersarang', () {
      final user = UserProfile.fromJson({
        'user': {'id': 3, 'name': 'Sari', 'email': 'sari@contoh.id'},
      });
      expect(user.id, '3');
      expect(user.name, 'Sari');
      expect(user.email, 'sari@contoh.id');
      expect(UserProfile.fromJson({'iduser': 9}).id, '9');
    });
  });

  group('displayNameFor', () {
    test('memakai nama, lalu email, lalu "Profil"', () {
      expect(displayNameFor(UserProfile(name: ' Ani ', email: 'a@b.c')), 'Ani');
      expect(displayNameFor(UserProfile(name: '', email: 'a@b.c')), 'a@b.c');
      expect(displayNameFor(null), 'Profil');
    });
  });

  group('initialsFor', () {
    test('mengambil huruf awal kata pertama dan terakhir', () {
      expect(initialsFor('ali nur hakim'), 'AH');
      expect(initialsFor('budi'), 'B');
      expect(initialsFor('   '), '?');
    });
  });

  group('parseJsonObject', () {
    test('body kosong menjadi map kosong', () {
      expect(parseJsonObject(''), isEmpty);
      expect(parseJsonObject('   '), isEmpty);
    });

    test('objek JSON dikembalikan apa adanya', () {
      expect(parseJsonObject('{"message":"ok","id":1}'), {
        'message': 'ok',
        'id': 1,
      });
    });

    test('list JSON dibungkus dalam data', () {
      expect(parseJsonObject('[1,2]'), {
        'data': [1, 2],
      });
    });

    test('halaman non-JSON tidak crash dan menjadi message', () {
      final result = parseJsonObject('<html>Server Error</html>');
      expect(result['message'], '<html>Server Error</html>');
    });
  });
}
