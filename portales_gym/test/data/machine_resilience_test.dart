import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/data/repositories/machine_repository.dart';

void main() {
  test('machine lookup, workout targets and check-in time out without automatic resubmission', () async {
    final requests = <Completer<http.Response>>[];
    final client = SupabaseClient(
      'https://example.test',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((_) {
        final pending = Completer<http.Response>();
        requests.add(pending);
        return pending.future;
      }),
    );
    addTearDown(client.dispose);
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
    final repo = MachineRepository(
      client,
      requestTimeout: const Duration(milliseconds: 30),
    );
    expect((await repo.byCode('PORTALES-001')).falloOnull, isA<SinConexion>());
    expect(
      (await repo.workoutTargets('PORTALES-001')).falloOnull,
      isA<SinConexion>(),
    );
    expect((await repo.checkIn('portales')).falloOnull, isA<SinConexion>());
    expect(requests, hasLength(3));
    for (final request in requests) {
      request.complete(
        http.Response('[]', 200, headers: {'content-type': 'application/json'}),
      );
    }
    await Future<void>.delayed(Duration.zero);
    expect(requests, hasLength(3));
  });
}
