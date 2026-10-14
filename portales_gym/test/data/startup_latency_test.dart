import 'package:portales_gym/data/repositories/supabase_nutrition_repository.dart';

import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:portales_gym/data/local/local_database.dart';
import 'package:portales_gym/data/repositories/supabase_member_repository.dart';
import 'package:portales_gym/data/supabase/supabase_init.dart';
import 'package:portales_gym/shared/config/app_config.dart';
import 'package:portales_gym/shared/config/entorno.dart';

const _config = AppConfig(
  entorno: Entorno.dev,
  supabaseUrl: 'https://startup.example',
  supabasePublishableKey: 'test-key',
  sentryDsn: '',
);
final _profile = <String, Object?>{
  'id': 'member-a',
  'gym_id': 'gym-a',
  'full_name': 'Ana',
  'role': 'socio',
};
http.Response _json(Object body, {int status = 200, http.Request? request}) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
      request: request,
    );

Future<SupabaseClient> _client(MockClient httpClient) async {
  final client = SupabaseClient(
    _config.supabaseUrl,
    'test-key',
    httpClient: httpClient,
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  await client.auth.setInitialSession(
    jsonEncode({
      'access_token': 'test-token',
      'refresh_token': 'test-refresh',
      'token_type': 'bearer',
      'expires_in': 3600,
      'user': {
        'id': 'member-a',
        'app_metadata': {},
        'user_metadata': {},
        'aud': 'authenticated',
        'created_at': '2026-01-01T00:00:00Z',
      },
    }),
  );
  addTearDown(client.dispose);
  return client;
}

void main() {
  test(
    'el arranque termina al restaurar el cliente, sin esperar la red',
    () async {
      final localReady = Completer<void>();
      final startup = iniciarSupabase(
        _config,
        inicializarCliente: (_) => localReady.future,
      );
      localReady.complete();
      expect(
        await startup.timeout(const Duration(milliseconds: 100)),
        EstadoConexion.conectado,
      );
    },
  );

  test('un fallo al inicializar no habilita una sesión inválida', () async {
    expect(
      await iniciarSupabase(
        _config,
        inicializarCliente: (_) async => throw StateError('storage'),
      ),
      EstadoConexion.sinConfigurar,
    );
  });

  test('perfil y membresías se solicitan sin esperar una a la otra', () async {
    final profileReply = Completer<http.Response>();
    late http.Request profileRequest;
    final bothStarted = Completer<void>();
    final requests = <String>[];
    final client = await _client(
      MockClient((request) async {
        final table = request.url.pathSegments.last;
        requests.add(table);
        if (table == 'profiles') profileRequest = request;
        if (requests.contains('profiles') && requests.contains('memberships')) {
          if (!bothStarted.isCompleted) bothStarted.complete();
        }
        return switch (table) {
          'profiles' => profileReply.future,
          'memberships' => _json([], request: request),
          'gyms' => _json({
            'name': 'Gym A',
            'slug': 'gym-a',
            'timezone': 'America/Lima',
          }, request: request),
          _ => throw StateError('Unexpected request'),
        };
      }),
    );
    final db = LocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final load = SupabaseMemberRepository(
      client,
      db,
      const Clock(),
    ).loadContext();
    await bothStarted.future.timeout(const Duration(seconds: 2));
    expect(requests, ['profiles', 'memberships']);
    profileReply.complete(_json(_profile, request: profileRequest));
    final result = await load;
    expect(result.valorOnull?.name, 'Ana');
    expect(requests, ['profiles', 'memberships', 'gyms']);
  });

  test(
    'error de autorización no permite recuperar un perfil en caché',
    () async {
      final client = await _client(
        MockClient(
          (request) async => _json(
            {'code': '42501', 'message': 'denied'},
            status: 403,
            request: request,
          ),
        ),
      );
      final db = LocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.write('member-a', 'context', _profile);
      final result = await SupabaseMemberRepository(
        client,
        db,
        const Clock(),
      ).loadContext();
      expect(result.esExito, false);
    },
  );
  test('red bloqueada recupera caché y descarta la respuesta tardía', () async {
    final delayed = Completer<http.Response>();
    final gymRequested = Completer<void>();
    late http.Request profileRequest;
    final client = await _client(
      MockClient((request) async {
        switch (request.url.pathSegments.last) {
          case 'profiles':
            profileRequest = request;
            return delayed.future;
          case 'memberships':
            return _json([], request: request);
          case 'gyms':
            gymRequested.complete();
            return _json({
              'name': 'Gym A',
              'slug': 'gym-a',
              'timezone': 'America/Lima',
            }, request: request);
          default:
            throw StateError('Unexpected request');
        }
      }),
    );
    final db = LocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.write('member-a', 'context', {
      ..._profile,
      'full_name': 'Guardado',
    });
    final result = await SupabaseMemberRepository(
      client,
      db,
      const Clock(),
    ).loadContext();
    expect(result.valorOnull?.name, 'Guardado');
    delayed.complete(_json(_profile, request: profileRequest));
    await gymRequested.future;
    await Future<void>.delayed(Duration.zero);
    expect((await db.read('member-a', 'context'))?['full_name'], 'Guardado');
  });
  for (final (status, code, message) in [
    (404, 'PGRST202', 'habilitado'),
    (403, '42501', 'autorizar'),
  ]) {
    test(
      'comidas distingue error $code de fallo de red y no usa cache rechazada',
      () async {
        final client = await _client(
          MockClient(
            (request) async => _json(
              {
                'code': code,
                'message': 'rejected',
                'details': null,
                'hint': null,
              },
              status: status,
              request: request,
            ),
          ),
        );
        final db = LocalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await db.write('member-a', 'nutrition', {'empty': true});
        final result = await SupabaseNutritionRepository(client, db).loadPlan();
        expect(result.esExito, isFalse);
        expect(result.falloOnull!.mensaje, contains(message));
      },
    );
  }
}
