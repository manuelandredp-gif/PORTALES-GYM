import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/data/repositories/machine_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('machine_by_qr traduce PGRL1 a un fallo tipado y accionable', () async {
    final client = SupabaseClient(
      'https://rate-limit.example',
      'test-key',
      httpClient: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'code': 'PGRL1',
            'message': 'Demasiadas solicitudes',
            'details': null,
            'hint': null,
          }),
          400,
          headers: {'content-type': 'application/json'},
          request: request,
        ),
      ),
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);

    final result = await MachineRepository(client).byCode('PORTALES-001');

    expect(result.falloOnull, isA<LimiteDeConsultasAlcanzado>());
    expect(
      result.falloOnull?.mensaje,
      'Demasiados intentos. Espera un minuto e inténtalo de nuevo.',
    );
  });
}
