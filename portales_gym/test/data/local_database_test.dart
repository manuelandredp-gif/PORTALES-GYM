import 'dart:io';

import 'package:drift/drift.dart' show MigrationStrategy;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/data/local/local_database.dart';

class _DatabaseV1 extends LocalDatabase {
  _DatabaseV1(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      await customStatement(
        'CREATE TABLE cache (scope TEXT, key TEXT, payload TEXT, PRIMARY KEY(scope,key))',
      );
      await customStatement(
        'CREATE TABLE outbox (scope TEXT, id TEXT, kind TEXT, payload TEXT, PRIMARY KEY(scope,id))',
      );
    },
  );
}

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

  test('SQLite migra desde v1 y conserva la causa al reiniciar', () async {
    final dir = await Directory.systemTemp.createTemp('portales-db-v1');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/local.sqlite');
    final old = _DatabaseV1(NativeDatabase(file));
    await old.customStatement('INSERT INTO outbox VALUES (?,?,?,?)', [
      'member',
      'session',
      'workout',
      '{"revision":1}',
    ]);
    await old.write('member', 'workout:day', {'revision': 1});
    await old.close();

    var db = LocalDatabase(NativeDatabase(file));
    final sent = (await db.pending('member')).single;
    expect(sent.syncError, isNull);
    expect(await db.read('member', 'workout:day'), {'revision': 1});
    await db.setSyncError('member', sent, 'invalid');
    await db.close();

    db = LocalDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect((await db.pending('member')).single.syncError, 'invalid');
    await db.enqueue('member', 'session', 'workout', {'revision': 2});
    // Una respuesta tardía pertenece al contenido enviado, no al ya editado.
    await db.setSyncError('member', sent, 'closed');
    final edited = (await db.pending('member')).single;
    expect(edited.payload, {'revision': 2});
    expect(edited.syncError, isNull);
  });
}
