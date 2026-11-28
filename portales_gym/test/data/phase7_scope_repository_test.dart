import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/models/progress.dart';
import 'package:portales_gym/data/local/local_database.dart';
import 'package:portales_gym/data/repositories/rpc_failures.dart';
import 'package:portales_gym/data/repositories/supabase_notice_repository.dart';
import 'package:portales_gym/data/repositories/supabase_progress_repository.dart';

import '../support/phase7_client.dart';

const _a = (memberId: 'member-a', gymId: 'gym-a');

Map<String, Object?> _snapshot(String gym, {List<String> paths = const []}) => {
  'gym_id': gym,
  'measurements': [
    {'measured_on': '2026-11-01', 'waist_cm': 81.5},
  ],
  'photos': [
    for (final (i, p) in paths.indexed)
      {'id': 'p$i', 'taken_on': '2026-11-02', 'storage_path': p},
  ],
  'photo_limit': 60,
};

http.Response _pgError(String code, String message) => jsonResponse({
  'code': code,
  'message': message,
  'details': null,
  'hint': null,
}, status: 400);

/// Registro de peticiones para comprobar qué se envió y qué no.
class _Log {
  final requests = <String>[];
  bool deleted(String path) =>
      requests.any((r) => r.startsWith('DELETE') && r.contains(path));
  int rpc(String name) =>
      requests.where((r) => r.endsWith('/rpc/$name')).length;
}

LocalDatabase _db() {
  final db = LocalDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

void main() {
  group('progreso (R3/R4)', () {
    test(
      'la copia local es por socio y gimnasio; otro gimnasio no la reutiliza',
      () async {
        var online = true;
        final client = await mockSupabase(
          fakeHttp((request) async {
            if (!online) throw http.ClientException('sin red');
            return jsonResponse(_snapshot('gym-a'));
          }),
        );
        final db = _db();
        MemberScope? scope = _a;
        final repo = SupabaseProgressRepository(
          client,
          db,
          currentScope: () => scope,
        );
        expect((await repo.load()).valorOnull!.fromCache, isFalse);
        expect(await db.read('member-a:gym-a', 'progress'), isNotNull);
        expect(await db.read('member-a', 'progress'), isNull);

        online = false;
        expect((await repo.load()).valorOnull!.fromCache, isTrue);
        scope = (memberId: 'member-a', gymId: 'gym-b');
        expect((await repo.load()).falloOnull, isA<SinConexion>());
      },
    );

    test(
      'descarta la respuesta si el servidor ubica al socio en otro gimnasio',
      () async {
        final client = await mockSupabase(
          fakeHttp((_) async => jsonResponse(_snapshot('gym-b'))),
        );
        final db = _db();
        final repo = SupabaseProgressRepository(
          client,
          db,
          currentScope: () => _a,
        );
        expect((await repo.load()).falloOnull, isA<SesionNecesaria>());
        expect(await db.read('member-a:gym-a', 'progress'), isNull);
        expect(await db.read('member-a:gym-b', 'progress'), isNull);
      },
    );

    test(
      'mismo uid con otro gimnasio durante la espera: se descarta',
      () async {
        MemberScope? scope = _a;
        final client = await mockSupabase(
          fakeHttp((_) async {
            scope = (memberId: 'member-a', gymId: 'gym-b');
            return jsonResponse(_snapshot('gym-a'));
          }),
        );
        final db = _db();
        final repo = SupabaseProgressRepository(
          client,
          db,
          currentScope: () => scope,
        );
        expect((await repo.load()).falloOnull, isA<SesionNecesaria>());
        expect(await db.read('member-a:gym-a', 'progress'), isNull);
      },
    );

    test(
      'firma todas las fotos en una petición y omite las fallidas',
      () async {
        var requests = 0;
        final client = await mockSupabase(
          fakeHttp((request) async {
            requests++;
            return jsonResponse([
              {
                'path': 'gym-a/member-a/1.png',
                'signedURL': '/object/sign/progress-photos/1?token=a',
              },
              {'path': 'gym-a/member-a/2.png', 'error': 'not found'},
            ]);
          }),
        );
        final repo = SupabaseProgressRepository(
          client,
          _db(),
          currentScope: () => _a,
        );
        ProgressPhoto photo(String id) => ProgressPhoto(
          id: id,
          takenOn: DateTime.utc(2026, 11, 2),
          storagePath: 'gym-a/member-a/$id.png',
        );
        final urls = (await repo.photoUrls([photo('1'), photo('2')]))
            .valorOnull!;
        expect(requests, 1);
        expect(urls.keys, ['1']);
        expect(urls['1'], contains('/object/sign/progress-photos/1?token=a'));
      },
    );

    test('URL firmada retenida y cambio de cuenta: no se entrega', () async {
      final release = Completer<void>();
      final client = await mockSupabase(
        fakeHttp((request) async {
          expect(
            request.url.path,
            endsWith('/storage/v1/object/sign/progress-photos'),
          );
          await release.future;
          return jsonResponse([
            {
              'path': 'gym-a/member-a/1.png',
              'signedURL': '/object/sign/progress-photos/x?token=t',
            },
          ]);
        }),
      );
      final repo = SupabaseProgressRepository(
        client,
        _db(),
        currentScope: () => _a,
      );
      final photo = ProgressPhoto(
        id: 'p1',
        takenOn: DateTime.utc(2026, 11, 2),
        storagePath: 'gym-a/member-a/1.png',
      );
      final pending = repo.photoUrls([photo]);
      await Future<void>.delayed(Duration.zero);
      await signInAs(client, 'member-b');
      release.complete();
      expect((await pending).falloOnull, isA<SesionNecesaria>());
    });

    test(
      'no pide URL ni borra fotos fuera de la carpeta del contexto',
      () async {
        final log = _Log();
        final client = await mockSupabase(
          fakeHttp((request) async {
            log.requests.add('${request.method} ${request.url.path}');
            return jsonResponse({});
          }),
        );
        final repo = SupabaseProgressRepository(
          client,
          _db(),
          currentScope: () => _a,
        );
        final foreign = ProgressPhoto(
          id: 'p9',
          takenOn: DateTime.utc(2026, 11, 2),
          storagePath: 'gym-b/member-a/9.png',
        );
        expect(
          (await repo.photoUrls([foreign])).falloOnull,
          isA<SesionNecesaria>(),
        );
        expect(
          (await repo.deletePhoto(foreign)).falloOnull,
          isA<SesionNecesaria>(),
        );
        expect(log.requests, isEmpty);
      },
    );

    test('R3: registro sin respuesta conserva el archivo y una confirmación tardía lo reconcilia', () async {
      final log = _Log();
      String? uploaded;
      var registered = false;
      final client = await mockSupabase(
        fakeHttp((request) async {
          log.requests.add('${request.method} ${request.url.path}');
          final path = request.url.path;
          if (request.method == 'POST' &&
              path.startsWith('/storage/v1/object/progress-photos/')) {
            uploaded = path.substring(
              '/storage/v1/object/progress-photos/'.length,
            );
            return jsonResponse({'Key': 'progress-photos/$uploaded'});
          }
          if (path.endsWith('/rpc/register_progress_photo')) {
            registered =
                true; // El servidor lo guardó, pero la respuesta se pierde.
            throw http.ClientException('conexión cortada');
          }
          if (path.endsWith('/rpc/get_my_progress')) {
            return jsonResponse(
              _snapshot('gym-a', paths: [if (registered) uploaded!]),
            );
          }
          fail('Petición inesperada $path');
        }),
      );
      final db = _db();
      final repo = SupabaseProgressRepository(
        client,
        db,
        currentScope: () => _a,
      );
      final result = await repo.addPhoto(
        Uint8List.fromList([1, 2, 3]),
        DateTime.utc(2026, 11, 2),
      );
      expect(result.falloOnull?.mensaje, contains('No pudimos confirmar'));
      expect(uploaded, startsWith('gym-a/member-a/'));
      expect(uploaded, endsWith('.webp'));
      expect(log.deleted(uploaded!), isFalse);
      expect(
        jsonEncode(await db.read('member-a:gym-a', 'progress_pending_photos')),
        contains(uploaded),
      );

      final loaded = (await repo.load()).valorOnull!;
      expect(loaded.photos.single.storagePath, uploaded);
      expect(log.rpc('register_progress_photo'), 1);
      expect(log.deleted(uploaded!), isFalse);
      expect(
        (await db.read('member-a:gym-a', 'progress_pending_photos'))!['items'],
        isEmpty,
      );
    });

    test(
      'R3: si el registro no llegó, se reintenta con la misma ruta',
      () async {
        final log = _Log();
        String? uploaded;
        var attempts = 0;
        final client = await mockSupabase(
          fakeHttp((request) async {
            log.requests.add('${request.method} ${request.url.path}');
            final path = request.url.path;
            if (request.method == 'POST' &&
                path.startsWith('/storage/v1/object/progress-photos/')) {
              uploaded = path.substring(
                '/storage/v1/object/progress-photos/'.length,
              );
              return jsonResponse({'Key': 'progress-photos/$uploaded'});
            }
            if (path.endsWith('/rpc/register_progress_photo')) {
              final body = jsonDecode(request.body) as Map;
              expect(body['p_path'], uploaded);
              if (++attempts == 1) throw TimeoutException('lento');
              return jsonResponse(_snapshot('gym-a', paths: [uploaded!]));
            }
            return jsonResponse(_snapshot('gym-a'));
          }),
        );
        final db = _db();
        final repo = SupabaseProgressRepository(
          client,
          db,
          currentScope: () => _a,
        );
        await repo.addPhoto(Uint8List.fromList([1]), DateTime.utc(2026, 11, 2));
        final loaded = (await repo.load()).valorOnull!;
        expect(attempts, 2);
        expect(uploaded, endsWith('.webp'));
        expect(loaded.photos.single.storagePath, uploaded);
        expect(log.deleted(uploaded!), isFalse);
      },
    );

    test(
      'R3: un rechazo explícito retira el archivo y la entrada pendiente',
      () async {
        final log = _Log();
        String? uploaded;
        final client = await mockSupabase(
          fakeHttp((request) async {
            log.requests.add(
              '${request.method} ${request.url.path} ${request.body}',
            );
            final path = request.url.path;
            if (request.method == 'POST' &&
                path.startsWith('/storage/v1/object/progress-photos/')) {
              uploaded = path.substring(
                '/storage/v1/object/progress-photos/'.length,
              );
              return jsonResponse({'Key': 'progress-photos/$uploaded'});
            }
            if (path.endsWith('/rpc/register_progress_photo')) {
              return _pgError(
                '22023',
                'Llegaste al máximo de 60 fotos; elimina alguna antes de subir otra',
              );
            }
            return jsonResponse([]);
          }),
        );
        final db = _db();
        final repo = SupabaseProgressRepository(
          client,
          db,
          currentScope: () => _a,
        );
        final result = await repo.addPhoto(
          Uint8List.fromList([1]),
          DateTime.utc(2026, 11, 2),
        );
        expect(result.falloOnull?.mensaje, contains('máximo de 60'));
        expect(log.deleted(uploaded!), isTrue);
        expect(
          (await db.read(
            'member-a:gym-a',
            'progress_pending_photos',
          ))!['items'],
          isEmpty,
        );
      },
    );
  });

  group('avisos (R4)', () {
    Map<String, Object?> notice(String gym) => {
      'id': 'n1',
      'gym_id': gym,
      'type': 'aviso',
      'title': 'Horario feriado',
      'body': null,
      'image_url': null,
      'publish_at': '2026-11-01T14:00:00Z',
      'starts_at': null,
      'ends_at': null,
      'read_at': null,
    };

    test('copia sin conexión por socio y gimnasio', () async {
      var online = true;
      final client = await mockSupabase(
        fakeHttp((_) async {
          if (!online) throw http.ClientException('sin red');
          return jsonResponse([notice('gym-a')]);
        }),
      );
      final db = _db();
      MemberScope? scope = _a;
      final repo = SupabaseNoticeRepository(
        client,
        db,
        currentScope: () => scope,
      );
      expect((await repo.myNotices()).valorOnull!.fromCache, isFalse);
      expect(await db.read('member-a', 'notices'), isNull);
      online = false;
      expect(
        (await repo.myNotices()).valorOnull!.notices.single.gymId,
        'gym-a',
      );
      scope = (memberId: 'member-a', gymId: 'gym-b');
      expect((await repo.myNotices()).falloOnull, isA<SinConexion>());
    });

    test(
      'avisos de otro gimnasio invalidan la respuesta y no se guardan',
      () async {
        final client = await mockSupabase(
          fakeHttp((_) async => jsonResponse([notice('gym-b')])),
        );
        final db = _db();
        final repo = SupabaseNoticeRepository(
          client,
          db,
          currentScope: () => _a,
        );
        expect((await repo.myNotices()).falloOnull, isA<SesionNecesaria>());
        expect(await db.read('member-a:gym-a', 'notices'), isNull);
      },
    );

    test('marcar leído retenido y cambio de cuenta: se descarta', () async {
      final release = Completer<void>();
      final client = await mockSupabase(
        fakeHttp((_) async {
          await release.future;
          return jsonResponse('2026-11-02T15:00:00+00:00');
        }),
      );
      final repo = SupabaseNoticeRepository(
        client,
        _db(),
        currentScope: () => _a,
      );
      final pending = repo.markRead('n1');
      await Future<void>.delayed(Duration.zero);
      await signInAs(client, 'member-b');
      release.complete();
      expect((await pending).falloOnull, isA<SesionNecesaria>());
    });
  });
}
