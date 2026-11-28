import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const phase7Url = 'https://fase7.example';

http.Response jsonResponse(Object? body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

/// MockClient que asocia cada respuesta a su petición, como el transporte real
/// (postgrest-dart lee `response.request`).
MockClient fakeHttp(Future<http.Response> Function(http.Request) handler) =>
    MockClient((request) async {
      final response = await handler(request);
      return http.Response(
        response.body,
        response.statusCode,
        headers: response.headers,
        request: request,
      );
    });

/// Cambia la sesión local a [uid] sin red (simula otro inicio de sesión).
Future<void> signInAs(SupabaseClient client, String uid) =>
    client.auth.setInitialSession(
      jsonEncode({
        'access_token': 'token-$uid',
        'refresh_token': 'refresh-$uid',
        'token_type': 'bearer',
        'expires_in': 3600,
        'user': {
          'id': uid,
          'app_metadata': {},
          'user_metadata': {},
          'aud': 'authenticated',
          'created_at': '2026-01-01T00:00:00Z',
        },
      }),
    );

/// Cliente Supabase real con transporte simulado y sesión de [uid].
Future<SupabaseClient> mockSupabase(
  MockClient http, {
  String uid = 'member-a',
}) async {
  final client = SupabaseClient(
    phase7Url,
    'test-key',
    httpClient: http,
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  await signInAs(client, uid);
  addTearDown(client.dispose);
  return client;
}
