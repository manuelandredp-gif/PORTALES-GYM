import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:portales_gym/data/repositories/supabase_attendance_repository.dart';

Future<void> session(SupabaseClient client, String id) =>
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

void main() {
  final first = DateTime.utc(2025, 11, 1), last = DateTime.utc(2026, 10, 15);
  test(
    'pagina más de 500 filas con filtros de cuenta y gimnasio en cada petición',
    () async {
      var calls = 0;
      final requests = <http.Request>[];
      final client = SupabaseClient(
        'https://attendance.example',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          calls++;
          requests.add(request);
          return http.Response(
            jsonEncode(
              List.generate(
                calls == 1 ? 500 : 1,
                (n) => {
                  'id': 'entry-$calls-$n',
                  'checked_in_at': '2026-10-14T10:00:00Z',
                },
              ),
            ),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      await session(client, 'member-a');
      final result = await SupabaseAttendanceRepository(
        client,
      ).visits(memberId: 'member-a', gymId: 'gym-a', since: first, until: last);
      expect(result.esExito, isTrue);
      expect(result.valorOnull!.length, 501);
      expect(calls, 2);
      for (var index = 0; index < requests.length; index++) {
        final uri = requests[index].url;
        expect(uri.path, '/rest/v1/check_ins');
        expect(uri.queryParameters['member_id'], 'eq.member-a');
        expect(uri.queryParameters['gym_id'], 'eq.gym-a');
        expect(uri.queryParameters['limit'], '500');
        expect(uri.queryParameters['offset'], index == 0 ? '0' : '500');
      }
    },
  );
  test(
    'una respuesta pendiente de otra cuenta se descarta al cambiar sesión',
    () async {
      late SupabaseClient client;
      client = SupabaseClient(
        'https://attendance.example',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          await session(client, 'member-b');
          return http.Response(
            '[{"id":"a","checked_in_at":"2026-10-14T10:00:00Z"}]',
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      await session(client, 'member-a');
      final result = await SupabaseAttendanceRepository(
        client,
      ).visits(memberId: 'member-a', gymId: 'gym-a', since: first, until: last);
      expect(result.esExito, isFalse);
      expect(result.valorOnull, isNull);
    },
  );
  test('sin sesión no consulta datos y un rechazo RLS no se convierte en historial vacío', () async {
    var calls = 0;
    final client = SupabaseClient(
      'https://attendance.example',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        calls++;
        return http.Response(
          '{"code":"42501","message":"denied","details":null,"hint":null}',
          403,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final repository = SupabaseAttendanceRepository(client);
    final anonymous = await repository.visits(
      memberId: 'member-a',
      gymId: 'gym-a',
      since: first,
      until: last,
    );
    expect(anonymous.esExito, isFalse);
    expect(calls, 0);
    await session(client, 'member-a');
    final denied = await repository.visits(
      memberId: 'member-a',
      gymId: 'gym-a',
      since: first,
      until: last,
    );
    expect(denied.esExito, isFalse);
    expect(denied.valorOnull, isNull);
    expect(
      denied.falloOnull?.mensaje,
      contains('verificar el acceso'),
    );
    expect(calls, 1);
  });
}
