import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

/// Caché y cola transaccionales, separadas por socio/gimnasio; sin secretos.
class LocalDatabase extends GeneratedDatabase {
  LocalDatabase(super.executor);
  LocalDatabase.defaults()
    : super(
        driftDatabase(
          name: 'portales_local',
          web: DriftWebOptions(
            sqlite3Wasm: Uri.parse('sqlite3.wasm'),
            driftWorker: Uri.parse('drift_worker.dart.js'),
          ),
        ),
      );

  @override
  int get schemaVersion => 2;
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => const [];
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      await customStatement(
        'CREATE TABLE cache (scope TEXT NOT NULL, key TEXT NOT NULL, payload TEXT NOT NULL, PRIMARY KEY(scope,key))',
      );
      await customStatement(
        'CREATE TABLE outbox (scope TEXT NOT NULL, id TEXT NOT NULL, kind TEXT NOT NULL, payload TEXT NOT NULL, sync_error TEXT, PRIMARY KEY(scope,id))',
      );
    },
    onUpgrade: (_, from, _) async {
      if (from < 2) {
        await customStatement('ALTER TABLE outbox ADD COLUMN sync_error TEXT');
      }
    },
  );

  Stream<void> get outboxChanges => Stream.multi((listener) {
    final changes = tableUpdates(const TableUpdateQuery.onTableName('outbox'))
        .listen((_) => listener.add(null), onDone: listener.close);
    listener.onCancel = changes.cancel;
    listener.add(null);
  });

  void _outboxChanged() => notifyUpdates({const TableUpdate('outbox')});

  Future<Map<String, dynamic>?> read(String scope, String key) async {
    final rows = await customSelect(
      'SELECT payload FROM cache WHERE scope=? AND key=?',
      variables: [Variable(scope), Variable(key)],
    ).get();
    return rows.isEmpty
        ? null
        : jsonDecode(rows.first.read<String>('payload'))
              as Map<String, dynamic>;
  }

  Future<void> write(String scope, String key, Map<String, Object?> value) =>
      customStatement(
        'INSERT INTO cache(scope,key,payload) VALUES(?,?,?) ON CONFLICT(scope,key) DO UPDATE SET payload=excluded.payload',
        [scope, key, jsonEncode(value)],
      );

  Future<void> enqueue(
    String scope,
    String id,
    String kind,
    Map<String, Object?> payload, {
    String? cacheKey,
    Map<String, Object?>? cached,
  }) => transaction(() async {
    await customStatement(
      'INSERT INTO outbox(scope,id,kind,payload) VALUES(?,?,?,?) ON CONFLICT(scope,id) DO UPDATE SET payload=excluded.payload, sync_error=NULL',
      [scope, id, kind, jsonEncode(payload)],
    );
    if (cacheKey != null && cached != null) {
      await write(scope, cacheKey, cached);
    }
    _outboxChanged();
  });

  Future<List<PendingWrite>> pending(String scope) async {
    final rows = await customSelect(
      'SELECT id,kind,payload,sync_error FROM outbox WHERE scope=? ORDER BY rowid',
      variables: [Variable(scope)],
    ).get();
    return rows
        .map(
          (row) => PendingWrite(
            row.read<String>('id'),
            row.read<String>('kind'),
            jsonDecode(row.read<String>('payload')) as Map<String, dynamic>,
            syncError: row.readNullable<String>('sync_error'),
          ),
        )
        .toList();
  }

  Future<void> acknowledge(
    String scope,
    String id, {
    Map<String, Object?>? expected,
  }) async {
    final changed = await customUpdate(
      'DELETE FROM outbox WHERE scope=? AND id=?'
      '${expected == null ? '' : ' AND payload=?'}',
      variables: [
        Variable(scope),
        Variable(id),
        if (expected != null) Variable(jsonEncode(expected)),
      ],
    );
    if (changed > 0) _outboxChanged();
  }

  Future<void> setSyncError(
    String scope,
    PendingWrite write,
    String error,
  ) async {
    final changed = await customUpdate(
      'UPDATE outbox SET sync_error=? WHERE scope=? AND id=? AND payload=? AND sync_error IS NOT ?',
      variables: [
        Variable(error),
        Variable(scope),
        Variable(write.id),
        Variable(jsonEncode(write.payload)),
        Variable(error),
      ],
    );
    if (changed > 0) _outboxChanged();
  }

  /// Known profile/plan changes must not replay an incompatible offline plan.
  Future<void> invalidateNutritionForMember(
    String uid, {
    bool weightsChanged = false,
  }) => customStatement(
    "DELETE FROM cache WHERE (key='nutrition' OR key='extra_foods_v1' OR substr(key,1,12)='meal_extras:' OR (?=1 AND key='weights')) AND (scope=? OR substr(scope,1,?)=?)",
    [weightsChanged ? 1 : 0, uid, uid.length + 1, '$uid:'],
  );

  Future<void> clearScope(String scope) => transaction(() async {
    await customStatement('DELETE FROM cache WHERE scope=?', [scope]);
    // Las escrituras no sincronizadas se conservan para el mismo usuario.
  });

  /// Cuenta eliminada en el servidor: su caché y su cola ya no pueden
  /// sincronizarse con nadie, así que se descartan todas sus copias locales.
  Future<void> forgetAccount(String uid) => transaction(() async {
    for (final table in ['cache', 'outbox']) {
      await customStatement(
        'DELETE FROM $table WHERE scope=? OR substr(scope,1,?)=?',
        [uid, uid.length + 1, '$uid:'],
      );
    }
    _outboxChanged();
  });

  /// Un reinicio confirmado por el servidor descarta solo el formulario antiguo.
  Future<void> resetOnboarding(String uid) => transaction(() async {
    await customStatement(
      "DELETE FROM cache WHERE scope=? AND key='onboarding'",
      [uid],
    );
    await customStatement(
      "DELETE FROM outbox WHERE scope=? AND id='onboarding' AND kind='draft'",
      [uid],
    );
    await invalidateNutritionForMember(uid);
  });
}

class PendingWrite {
  const PendingWrite(this.id, this.kind, this.payload, {this.syncError});
  final String id, kind;
  final Map<String, dynamic> payload;
  final String? syncError;
}
