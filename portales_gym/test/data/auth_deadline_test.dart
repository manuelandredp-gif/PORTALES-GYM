import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/data/repositories/supabase_auth_repository.dart';
import 'package:portales_gym/data/supabase/auth_deadline_client.dart';

Map<String, Object> _session() => {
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
};

void main() {
  test(
    'late login cannot create a session after a transport timeout',
    () async {
      final pending = Completer<http.Response>();
      final transport = AuthDeadlineClient(
        MockClient((_) => pending.future),
        timeout: const Duration(milliseconds: 30),
      );
      final client = SupabaseClient(
        'https://example.test',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: transport,
      );
      addTearDown(() async {
        await client.dispose();
        transport.close();
      });
      final result = await SupabaseAuthRepository(client)
          .iniciarSesion(correo: 'a@test.example', password: 'test-password');
      expect(result.falloOnull, isA<SinConexion>());
      expect(client.auth.currentSession, isNull);
      pending.complete(
        http.Response(
          jsonEncode(_session()),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(client.auth.currentSession, isNull);
    },
  );

  test(
    'deadline also covers response body and signals transport abortion',
    () async {
      final body = StreamController<List<int>>();
      final aborted = Completer<void>();
      final inner = _Client((request) async {
        expect(request, isA<http.Abortable>());
        unawaited(
          (request as http.Abortable).abortTrigger!.then(
            (_) => aborted.complete(),
          ),
        );
        return http.StreamedResponse(body.stream, 200, request: request);
      });
      final transport = AuthDeadlineClient(
        inner,
        timeout: const Duration(milliseconds: 30),
      );
      addTearDown(transport.close);
      await expectLater(
        transport.get(Uri.parse('https://example.test/auth/v1/user')),
        throwsA(isA<TimeoutException>()),
      );
      // Observe the actual abort event; elapsed wall time is not a signal that
      // the request's continuation has run under a busy concurrent test suite.
      await aborted.future.timeout(const Duration(seconds: 1));
      body.add(utf8.encode('{}'));
      await body.close();
    },
  );

  test(
    'normal login preserves request data and accepts a timely response',
    () async {
      final transport = AuthDeadlineClient(
        MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/auth/v1/token');
          final sent = jsonDecode(request.body) as Map;
          expect(sent['email'], 'a@test.example');
          expect(sent['password'], 'test-password');
          return http.Response(
            jsonEncode(_session()),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      final client = SupabaseClient(
        'https://example.test',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: transport,
      );
      addTearDown(() async {
        await client.dispose();
        transport.close();
      });
      expect(
        (await SupabaseAuthRepository(client).iniciarSesion(
          correo: ' a@test.example ',
          password: 'test-password',
        )).esExito,
        isTrue,
      );
      expect(client.auth.currentUser!.id, 'member-a');
    },
  );

  test(
    'non-auth storage and function responses retain streaming behavior',
    () async {
      final body = StreamController<List<int>>();
      final transport = AuthDeadlineClient(
        _Client(
          (request) async =>
              http.StreamedResponse(body.stream, 200, request: request),
        ),
        timeout: const Duration(milliseconds: 10),
      );
      addTearDown(transport.close);
      final response = await transport.send(
        http.Request(
          'GET',
          Uri.parse('https://example.test/storage/v1/object/video.mp4'),
        ),
      );
      final data = response.stream.toBytes();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      body.add([1, 2, 3]);
      await body.close();
      expect(await data, [1, 2, 3]);
    },
  );
}

class _Client extends http.BaseClient {
  _Client(this.handle);
  final Future<http.StreamedResponse> Function(http.BaseRequest) handle;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handle(request);
}
