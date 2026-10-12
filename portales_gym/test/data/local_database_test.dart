import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/data/local/local_database.dart';

void main() {
  test('SQLite conserva el borrador al reiniciar y separa usuarios', () async {
    final dir = await Directory.systemTemp.createTemp('portales-db-test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/local.sqlite');
    var db = LocalDatabase(NativeDatabase(file));
    await db.enqueue(
      'gym-a/member-a',
      'draft',
      'draft',
      {'revision': 1},
      cacheKey: 'onboarding',
      cached: {
        'step': 7,
        'answers': {'goal': 'grasa'},
      },
    );
    await db.write('gym-b/member-b', 'onboarding', {'step': 2});
    await db.close();
    db = LocalDatabase(NativeDatabase(file));
    expect((await db.read('gym-a/member-a', 'onboarding'))!['step'], 7);
    expect((await db.read('gym-b/member-b', 'onboarding'))!['step'], 2);
    expect(await db.read('gym-a/member-b', 'onboarding'), isNull);
    expect((await db.pending('gym-a/member-a')).length, 1);
    await db.close();
  });
  test('Confirmar una revisión antigua no borra la edición nueva', () async {
    final db = LocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.enqueue('member', 'session', 'workout', {'revision': 1});
    final sent = (await db.pending('member')).single;
    await db.enqueue('member', 'session', 'workout', {'revision': 2});
    await db.acknowledge('member', 'session', expected: sent.payload);
    expect((await db.pending('member')).single.payload['revision'], 2);
    await db.acknowledge('member', 'session', expected: {'revision': 2});
    expect(await db.pending('member'), isEmpty);
  });
}
