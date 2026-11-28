import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:portales_gym/data/repositories/admin_operations_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('el alta muestra el motivo que da la función (límite)', () async {
    final client = SupabaseClient(
      'https://invite.example',
      'test-key',
      httpClient: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'error':
                'Demasiadas solicitudes. Espera antes de volver a intentar.',
          }),
          429,
          headers: {'content-type': 'application/json'},
          request: request,
        ),
      ),
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);
    final result = await AdminOperationsRepository(client)
        .invite({'email': 'a@portales.test'});
    expect(
      result.falloOnull?.mensaje,
      'Demasiadas solicitudes. Espera antes de volver a intentar.',
    );
  });
}
