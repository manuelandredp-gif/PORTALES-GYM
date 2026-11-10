import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/data/local/local_database.dart';
import 'package:portales_gym/data/repositories/supabase_workout_summary_repository.dart';

void main() {
  late SupabaseClient client;
  late LocalDatabase db;
  late Future<http.Response> Function(http.Request) handle;
  WorkoutSummaryScope? scope;
  final start = DateTime.utc(2026, 11, 1, 5),
      end = DateTime.utc(2026, 12, 1, 5);
  setUp(() async {
    scope = (memberId: 'a', gymId: 'g');
    handle = (request) async => http.Response(
      '',
      200,
      headers: {
        'content-type': 'application/json',
        'content-range': request.url.queryParameters.containsKey('and')
            ? '*/12'
            : '*/128',
      },
    );
    client = SupabaseClient(
      'https://example.test',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((r) async {
        final response = await handle(r);
        return http.Response.bytes(
          response.bodyBytes,
          response.statusCode,
          headers: response.headers,
          request: r,
        );
      }),
    );
    db = LocalDatabase(NativeDatabase.memory());
    await client.auth.setInitialSession(
      jsonEncode({
        'access_token': 'test-token',
        'refresh_token': 'refresh',
        'token_type': 'bearer',
        'expires_in': 3600,
        'user': {
          'id': 'a',
          'aud': 'authenticated',
          'app_metadata': {},
          'user_metadata': {},
          'created_at': '2026-01-01T00:00:00Z',
        },
      }),
    );
  });
  tearDown(() async {
    await client.dispose();
    await db.close();
  });
  SupabaseWorkoutSummaryRepository repo() =>
      SupabaseWorkoutSummaryRepository(client, db, currentScope: () => scope);
  test(
    'exact completed counts scoped to member/gym and UTC month, no 100 row cap',
    () async {
      final requests = <http.Request>[];
      handle = (r) async {
        requests.add(r);
        final filters = r.url.queryParametersAll['finished_at'] ?? [];
        return http.Response(
          '',
          200,
          headers: {
            'content-type': 'application/json',
            'content-range': filters.any((f) => f.startsWith('gte.'))
                ? '*/12'
                : '*/128',
          },
        );
      };
      final result = await repo().load(start, end);
      expect(result.valorOnull?.total, 128);
      expect(result.valorOnull?.thisMonth, 12);
      expect(requests.length, 2);
      for (final r in requests) {
        expect(r.method, 'HEAD');
        expect(r.headers['prefer'], 'count=exact');
        expect(r.url.queryParameters['member_id'], 'eq.a');
        expect(r.url.queryParameters['gym_id'], 'eq.g');
        expect(
          r.url.queryParametersAll['finished_at'],
          contains('not.is.null'),
        );
        expect(r.url.queryParameters.containsKey('limit'), isFalse);
      }
      final month = requests.firstWhere(
        (r) => (r.url.queryParametersAll['finished_at'] ?? []).length > 1,
      );
      expect(
        month.url.queryParametersAll['finished_at'],
        containsAll([
          'gte.${start.toIso8601String()}',
          'lt.${end.toIso8601String()}',
        ]),
      );
    },
  );
  test('offline cache cannot cross a gym or reporting month', () async {
    expect((await repo().load(start, end)).esExito, isTrue);
    handle = (_) async => throw http.ClientException('offline');
    expect((await repo().load(start, end)).valorOnull?.fromCache, isTrue);
    scope = (memberId: 'a', gymId: 'other');
    expect((await repo().load(start, end)).falloOnull, isA<SinConexion>());
    scope = (memberId: 'a', gymId: 'g');
    expect(
      (await repo().load(end, DateTime.utc(2027, 1, 1, 5))).falloOnull,
      isA<SinConexion>(),
    );
  });
  test('denied access never exposes previously cached counts', () async {
    await repo().load(start, end);
    handle = (_) async => http.Response(
      jsonEncode({'code': '42501', 'message': 'denied'}),
      403,
      headers: {'content-type': 'application/json'},
    );
    expect((await repo().load(start, end)).falloOnull, isA<SesionNecesaria>());
  });
  test('a response finishing after gym switch is discarded', () async {
    final pending = Completer<http.Response>(), started = Completer<void>();
    handle = (_) {
      if (!started.isCompleted) started.complete();
      return pending.future;
    };
    final future = repo().load(start, end);
    await started.future;
    scope = (memberId: 'a', gymId: 'other');
    pending.complete(
      http.Response('', 200, headers: {'content-range': '*/100'}),
    );
    expect((await future).falloOnull, isA<SesionNecesaria>());
  });
}
