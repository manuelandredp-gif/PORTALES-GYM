import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/core/models/workout_sync.dart';
import 'package:portales_gym/data/local/local_database.dart';
import 'package:portales_gym/data/repositories/supabase_training_repository.dart';

const _routine = {
  'id': 'routine-a',
  'title': 'Mi rutina privada',
  'source': 'basic',
  'routine_days': <Object>[],
};

Future<void> _session(SupabaseClient client, String id) =>
    client.auth.setInitialSession(
      jsonEncode({
        'access_token': 'test-token',
        'refresh_token': 'test-refresh',
        'token_type': 'bearer',
        'expires_in': 3600,
        'user': {
          'id': id,
          'app_metadata': {},
          'user_metadata': {},
          'aud': 'authenticated',
          'created_at': '2026-01-01T00:00:00Z',
        },
      }),
    );

http.Response _response(Object? data, {int status = 200}) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  late SupabaseClient client;
  late LocalDatabase db;
  late Future<http.Response> Function(http.Request) handle;
  setUp(() async {
    handle = (_) async => _response(_routine);
    client = SupabaseClient(
      'https://example.test',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        final response = await handle(request);
        return http.Response.bytes(
          response.bodyBytes,
          response.statusCode,
          headers: response.headers,
          request: request,
        );
      }),
    );
    db = LocalDatabase(NativeDatabase.memory());
    await _session(client, 'member-a');
  });
  tearDown(() async {
    await client.dispose();
    await db.close();
  });

  test('genera por RPC personalizada sin invocar proveedor externo', () async {
    final calls = <String>[];
    handle = (request) async {
      calls.add(request.url.path);
      expect(
        (jsonDecode(request.body) as Map<String, dynamic>)['p_member'],
        'member-a',
      );
      return _response('routine-personalized');
    };
    final repository = SupabaseTrainingRepository(client, db, gymId: 'gym-a');
    expect((await repository.generateRoutine()).esExito, isTrue);
    expect(calls, ['/rest/v1/rpc/generate_personalized_routine']);
  });

  test(
    'un rechazo clínico o de equipo no se salta usando la plantilla antigua',
    () async {
      final calls = <String>[];
      handle = (request) async {
        calls.add(request.url.path);
        return _response({
          'code': '22023',
          'message': 'Revisión del entrenador requerida',
          'details': null,
          'hint': null,
        }, status: 400);
      };
      final repository = SupabaseTrainingRepository(client, db, gymId: 'gym-a');
      expect(
        (await repository.generateRoutine()).falloOnull?.mensaje,
        'Revisión del entrenador requerida',
      );
      expect(calls, hasLength(1));
    },
  );

  test(
    'servidor anterior conserva compatibilidad solo si falta la RPC nueva',
    () async {
      final calls = <String>[];
      handle = (request) async {
        calls.add(request.url.path);
        if (request.url.path.endsWith('generate_personalized_routine')) {
          return _response({
            'code': 'PGRST202',
            'message': 'function missing',
            'details': null,
            'hint': null,
          }, status: 404);
        }
        return _response({'routine_id': 'legacy'});
      };
      final repository = SupabaseTrainingRepository(client, db, gymId: 'gym-a');
      expect((await repository.generateRoutine()).esExito, isTrue);
      expect(calls, [
        '/rest/v1/rpc/generate_personalized_routine',
        '/functions/v1/generar-rutina',
      ]);
    },
  );

  test('same account cannot reuse another gym routine while offline', () async {
    handle = (_) async => _response({..._routine, 'gym_id': 'gym-a'});
    final a = SupabaseTrainingRepository(client, db, gymId: 'gym-a');
    final b = SupabaseTrainingRepository(client, db, gymId: 'gym-b');
    expect((await a.loadRoutine()).esExito, isTrue);
    expect((await b.loadRoutine()).falloOnull, isA<SesionNecesaria>());
    handle = (_) async => throw http.ClientException('offline');
    expect((await a.loadRoutine()).valorOnull!.id, 'routine-a');
    expect((await b.loadRoutine()).falloOnull, isA<SinConexion>());
  });

  test(
    'legacy routine and session resume only when their gym and day match',
    () async {
      final legacy = {
        ..._routine,
        'gym_id': 'gym-a',
        'routine_days': [
          {
            'id': 'day-a',
            'name': 'Piernas',
            'day_index': 1,
            'routine_items': <Object>[],
          },
        ],
      };
      await db.write('member-a', 'routine', legacy);
      final log = WorkoutLog(
        id: 'session-a',
        dayId: 'day-a',
        startedAt: DateTime.utc(2026),
      );
      await db.write('member-a', 'workout:day-a', log.toJson());
      handle = (_) async => throw http.ClientException('offline');
      final a = SupabaseTrainingRepository(client, db, gymId: 'gym-a');
      final b = SupabaseTrainingRepository(client, db, gymId: 'gym-b');
      expect((await a.loadRoutine()).valorOnull!.id, 'routine-a');
      expect((await a.loadWorkout('day-a')).valorOnull!.id, 'session-a');
      expect((await b.loadRoutine()).falloOnull, isA<SinConexion>());
      expect((await b.loadWorkout('day-a')).valorOnull, isNull);
    },
  );

  test(
    'gym-scoped sessions stay separate and old queue remains recoverable',
    () async {
      handle = (_) async => throw http.ClientException('offline');
      final a = SupabaseTrainingRepository(client, db, gymId: 'gym-a');
      final b = SupabaseTrainingRepository(client, db, gymId: 'gym-b');
      final log = WorkoutLog(
        id: 'session-a',
        dayId: 'day-a',
        startedAt: DateTime.utc(2026),
      );
      await a.saveWorkout(log);
      await a.synchronize();
      expect((await a.loadWorkout('day-a')).valorOnull!.id, 'session-a');
      expect((await b.loadWorkout('day-a')).valorOnull, isNull);
      await db.enqueue('member-a', 'legacy', 'workout', {
        'p_member': 'member-a',
        'p_session': {'id': 'legacy'},
      });
      expect(await a.pendingCount(), 2);
      handle = (_) async => _response(null);
      await a.synchronize();
      expect(await a.pendingCount(), 0);
    },
  );

  test(
    'disposed repository cannot read or acknowledge a previous gym response',
    () async {
      var current = true;
      final pending = Completer<http.Response>(), started = Completer<void>();
      handle = (_) {
        started.complete();
        return pending.future;
      };
      final repo = SupabaseTrainingRepository(
        client,
        db,
        gymId: 'gym-a',
        isCurrent: () => current,
      );
      final result = repo.loadRoutine();
      await started.future;
      current = false;
      pending.complete(_response({..._routine, 'gym_id': 'gym-a'}));
      expect((await result).falloOnull, isA<SesionNecesaria>());
      expect(await db.read('member-a:gym-a', 'routine'), isNull);
    },
  );

  test(
    'routine recovers offline but a rejected request never uses private cache',
    () async {
      final repo = SupabaseTrainingRepository(client, db);
      expect((await repo.loadRoutine()).valorOnull!.id, 'routine-a');
      handle = (_) async => throw http.ClientException('offline');
      expect((await repo.loadRoutine()).valorOnull!.title, 'Mi rutina privada');
      handle = (_) async =>
          _response({'code': '42501', 'message': 'denied'}, status: 403);
      expect((await repo.loadRoutine()).falloOnull, isA<SesionNecesaria>());
    },
  );

  test(
    'history and records refuse cached data after permission denial',
    () async {
      for (final key in ['history', 'records']) {
        await db.write('member-a', key, {
          'rows': [
            {'id': 'private'},
          ],
        });
      }
      handle = (_) async =>
          _response({'code': '42501', 'message': 'denied'}, status: 403);
      final repo = SupabaseTrainingRepository(client, db);
      expect((await repo.history()).falloOnull, isA<SesionNecesaria>());
      expect((await repo.records()).falloOnull, isA<SesionNecesaria>());
      handle = (_) async => throw http.ClientException('offline');
      expect((await repo.history()).valorOnull!.single['id'], 'private');
      expect((await repo.records()).valorOnull!.single['id'], 'private');
    },
  );

  test(
    'invalid server response cannot poison the last valid routine',
    () async {
      final repo = SupabaseTrainingRepository(client, db);
      await repo.loadRoutine();
      handle = (_) async => _response({'id': 'broken'});
      expect((await repo.loadRoutine()).falloOnull, isA<FallaDesconocida>());
      handle = (_) async => throw http.ClientException('offline');
      expect((await repo.loadRoutine()).valorOnull!.id, 'routine-a');
    },
  );

  test(
    'timeout serves saved routine and late response cannot overwrite it',
    () async {
      await db.write('member-a', 'routine', _routine);
      final pending = Completer<http.Response>();
      handle = (_) => pending.future;
      final repo = SupabaseTrainingRepository(
        client,
        db,
        requestTimeout: const Duration(milliseconds: 30),
      );
      expect((await repo.loadRoutine()).valorOnull!.id, 'routine-a');
      pending.complete(_response({..._routine, 'id': 'late'}));
      await Future<void>.delayed(Duration.zero);
      expect((await db.read('member-a', 'routine'))!['id'], 'routine-a');
    },
  );

  test(
    'account switch discards old in-flight routine and does not cache it',
    () async {
      final pending = Completer<http.Response>(), started = Completer<void>();
      handle = (_) {
        started.complete();
        return pending.future;
      };
      final result = SupabaseTrainingRepository(client, db).loadRoutine();
      await started.future;
      await _session(client, 'member-b');
      pending.complete(_response(_routine));
      expect((await result).falloOnull, isA<SesionNecesaria>());
      expect(await db.read('member-a', 'routine'), isNull);
      expect(await db.read('member-b', 'routine'), isNull);
    },
  );

  test(
    'corrupt local data returns a failure instead of escaping as an exception',
    () async {
      await db.customStatement(
        'INSERT INTO cache(scope,key,payload) VALUES(?,?,?)',
        ['member-a', 'routine', '{invalid'],
      );
      handle = (_) async => throw http.ClientException('offline');
      expect(
        (await SupabaseTrainingRepository(client, db).loadRoutine()).falloOnull,
        isA<NoSePudoGuardar>(),
      );
    },
  );

  test('two synchronization callers await the same drain; a newer edit survives acknowledgement', () async {
    final pending = Completer<http.Response>(), started = Completer<void>();
    final received = <Map<String, dynamic>>[];
    handle = (request) {
      received.add(jsonDecode(request.body) as Map<String, dynamic>);
      if (received.length == 1) {
        started.complete();
        return pending.future;
      }
      return Future.value(_response(null));
    };
    await db.enqueue('member-a', 'session-a', 'workout', {
      'p_member': 'member-a',
      'p_session': {'id': 'session-a', 'sets': 1},
    });
    final repo = SupabaseTrainingRepository(client, db);
    final first = repo.synchronize();
    await started.future;
    var secondFinished = false;
    final second = repo.synchronize().then((_) => secondFinished = true);
    await Future<void>.delayed(Duration.zero);
    expect(secondFinished, isFalse);
    await db.enqueue('member-a', 'session-a', 'workout', {
      'p_member': 'member-a',
      'p_session': {'id': 'session-a', 'sets': 2},
    });
    pending.complete(_response(null));
    await Future.wait([first, second]);
    expect(received.map((x) => (x['p_session'] as Map)['sets']), [1, 2]);
    expect(await db.pending('member-a'), isEmpty);
  });

  test(
    'con rutina guardada y mala señal no espera el tiempo completo',
    () async {
      await db.write('member-a', 'routine', _routine);
      handle = (_) =>
          Completer<http.Response>().future; // el servidor no responde
      final repo = SupabaseTrainingRepository(
        client,
        db,
        savedDataTimeout: const Duration(milliseconds: 50),
      );
      final watch = Stopwatch()..start();
      final result = await repo.loadRoutine();
      expect(result.valorOnull?.title, 'Mi rutina privada');
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    },
  );

  test('un entrenamiento rechazado no bloquea a los siguientes', () async {
    await db.enqueue('member-a', 'session-a', 'workout', {
      'p_member': 'member-a',
      'p_session': {'id': 'session-a'},
    });
    await db.enqueue('member-a', 'session-b', 'workout', {
      'p_member': 'member-a',
      'p_session': {'id': 'session-b'},
    });
    final sent = <String>[];
    var accepted = false;
    handle = (request) async {
      final id =
          ((jsonDecode(request.body) as Map)['p_session'] as Map)['id']
              as String;
      sent.add(id);
      return id == 'session-a' && !accepted
          ? _response({
              'code': '22023',
              'message': 'Hora de inicio inválida',
            }, status: 400)
          : _response(null);
    };
    final repo = SupabaseTrainingRepository(client, db);
    await repo.synchronize();
    expect(sent, ['session-a', 'session-b']);
    expect((await db.pending('member-a')).map((x) => x.id), ['session-a']);
    expect(
      (await repo.watchPendingWorkouts().first).single.issue,
      WorkoutSyncIssue.invalid,
    );
    await repo.synchronize();
    expect(sent, ['session-a', 'session-b']);
    accepted = true;
    await repo.synchronize(retryRejected: true);
    expect(sent, ['session-a', 'session-b', 'session-a']);
    expect(await repo.pendingCount(), 0);
  });

  test(
    'distingue conflictos definitivos y conserva la copia sin reenviarla',
    () async {
      final repo = SupabaseTrainingRepository(client, db, gymId: 'gym-a');
      final log = WorkoutLog(
        id: 'closed',
        dayId: 'day-a',
        startedAt: DateTime.utc(2026),
      );
      final calls = <String>[];
      handle = (request) async {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        final id =
            (payload['p_session'] as Map<String, dynamic>)['id'] as String;
        calls.add(id);
        return _response({
          'code': id == 'closed' ? 'PW001' : 'PW002',
        }, status: 400);
      };
      await db.enqueue('member-a:gym-a', 'discarded', 'workout', {
        'p_member': 'member-a',
        'p_session': {'id': 'discarded'},
      });
      await repo.saveWorkout(log);
      await repo.synchronize();
      expect(
        (await repo.watchPendingWorkouts().first).map((entry) => entry.issue),
        [WorkoutSyncIssue.discarded, WorkoutSyncIssue.closed],
      );
      expect((await repo.loadWorkout('day-a')).valorOnull?.id, log.id);
      await repo.synchronize(retryRejected: true);
      expect(calls, ['discarded', 'closed']);
      await _session(client, 'member-b');
      expect(await repo.watchPendingWorkouts().first, isEmpty);
    },
  );

  test('la cola observada muestra el vencimiento y se vacía tras renovar el acceso', () async {
    final repo = SupabaseTrainingRepository(client, db, gymId: 'gym-a');
    final sawIssue = Completer<void>();
    final cleared = Completer<void>();
    final subscription = repo.watchPendingWorkouts().listen((current) {
      if (current.singleOrNull?.issue == WorkoutSyncIssue.signIn &&
          !sawIssue.isCompleted) {
        sawIssue.complete();
      }
      if (current.isEmpty && sawIssue.isCompleted && !cleared.isCompleted) {
        cleared.complete();
      }
    });
    addTearDown(subscription.cancel);
    await db.enqueue('member-a:gym-a', 'session-a', 'workout', {
      'p_member': 'member-a',
      'p_session': {'id': 'session-a'},
    });
    handle = (_) async => _response({'code': 'PGRST301'}, status: 401);
    await repo.synchronize();
    await sawIssue.future.timeout(const Duration(seconds: 3));
    await _session(client, 'member-a');
    handle = (_) async => _response(null);
    await repo.synchronize();
    await cleared.future.timeout(const Duration(seconds: 3));
  });

  test('membresía vencida muestra su propio mensaje', () async {
    handle = (_) async => _response({
      'code': '42501',
      'message': 'Membresía no vigente',
    }, status: 403);
    final result = await SupabaseTrainingRepository(client, db).loadRoutine();
    expect(result.falloOnull, isA<MembresiaNoVigente>());
  });

  test(
    'un cierre local pendiente sobrevive un guardado y un abandono atrasados',
    () async {
      handle = (_) async => throw http.ClientException('offline');
      final repo = SupabaseTrainingRepository(client, db, gymId: 'gym-a');
      final open = WorkoutLog(
        id: 'session-a',
        dayId: 'day-a',
        startedAt: DateTime.utc(2026),
      );
      final closed = open
          .withReflection(notes: 'Terminé')
          .finish(DateTime.utc(2026, 1, 1, 1));
      expect((await repo.saveWorkout(open)).esExito, isTrue);
      expect((await repo.saveWorkout(closed)).esExito, isTrue);
      expect((await repo.saveWorkout(open)).esExito, isFalse);
      expect((await repo.discardWorkout(open)).esExito, isFalse);
      expect((await repo.saveWorkout(closed)).esExito, isTrue);
      await repo.synchronize();
      expect(
        (await repo.loadWorkout(open.dayId)).valorOnull?.toJson(),
        closed.toJson(),
      );
      expect(
        (await db.pending('member-a:gym-a')).single.payload['p_session'],
        closed.toJson(),
      );
    },
  );

  test('failed synchronization preserves queued workout for retry', () async {
    await db.enqueue('member-a', 'session-a', 'workout', {
      'p_member': 'member-a',
      'p_session': {'id': 'session-a'},
    });
    handle = (_) async => throw http.ClientException('offline');
    final repo = SupabaseTrainingRepository(client, db);
    await repo.synchronize();
    expect(await repo.pendingCount(), 1);
    expect(
      (await repo.watchPendingWorkouts().first).single.issue,
      WorkoutSyncIssue.offline,
    );
    handle = (_) async => _response(null);
    await repo.synchronize();
    expect(await repo.pendingCount(), 0);
  });

  test('el abandono local oculta el borrador anterior y rechaza otro guardado del mismo UUID', () async {
    handle = (_) async => throw http.ClientException('offline');
    final repo = SupabaseTrainingRepository(client, db, gymId: 'gym-a');
    final open = WorkoutLog(
      id: 'session-a',
      dayId: 'day-a',
      startedAt: DateTime.utc(2026),
    );
    await db.write('member-a', 'routine', {
      ..._routine,
      'gym_id': 'gym-a',
      'routine_days': [
        {
          'id': 'day-a',
          'name': 'Piernas',
          'day_index': 1,
          'routine_items': <Object>[],
        },
      ],
    });
    await db.write('member-a', 'workout:day-a', open.toJson());
    expect((await repo.loadWorkout(open.dayId)).valorOnull?.id, open.id);
    expect((await repo.discardWorkout(open)).esExito, isTrue);
    expect((await repo.loadWorkout(open.dayId)).valorOnull, isNull);
    expect((await repo.saveWorkout(open)).esExito, isFalse);
    await repo.synchronize();
    final pending = (await repo.watchPendingWorkouts().first).single;
    expect(pending.discarding, isTrue);
    expect(pending.startedAt, open.startedAt);
  });
}
