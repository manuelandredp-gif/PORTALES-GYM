import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/data/repositories/supabase_account_deletion_repository.dart';

import '../support/phase7_client.dart';

void main() {
  test(
    'el comprobante nombra a A aunque la sesión pase a B durante la espera',
    () async {
      final release = Completer<void>();
      final tokens = <String?>[];
      final client = await mockSupabase(
        fakeHttp((request) async {
          expect(request.url.path, '/functions/v1/eliminar-cuenta');
          tokens.add(request.headers['Authorization']);
          await release.future;
          return jsonResponse({'deleted': true, 'photos_removed': 2});
        }),
      );
      final repo = SupabaseAccountDeletionRepository(client);
      final pending = repo.deleteMyAccount(
        'ELIMINAR',
        expectedMemberId: 'member-a',
      );
      await Future<void>.delayed(Duration.zero);
      await signInAs(client, 'member-b');
      release.complete();
      final receipt = (await pending).valorOnull!;
      expect(receipt.memberId, 'member-a');
      expect(receipt.photosRemoved, 2);
      expect(tokens.single, 'Bearer token-member-a');
    },
  );

  test('no envía nada si la sesión ya no es la confirmada', () async {
    var calls = 0;
    final client = await mockSupabase(
      fakeHttp((_) async {
        calls++;
        return jsonResponse({'deleted': true});
      }),
      uid: 'member-b',
    );
    final result = await SupabaseAccountDeletionRepository(client)
        .deleteMyAccount('ELIMINAR', expectedMemberId: 'member-a');
    expect(
      result.falloOnull?.mensaje,
      contains('No se eliminó ninguna cuenta'),
    );
    expect(calls, 0);
  });

  test(
    'respuestas sin confirmación o sin red no afirman que la cuenta no cambió',
    () async {
      for (final handler in <Future<http.Response> Function(http.Request)>[
        (_) async => jsonResponse({'ok': true}),
        (_) async => throw http.ClientException('conexión cortada'),
        (_) async => jsonResponse({'error': 'interno'}, status: 500),
      ]) {
        final client = await mockSupabase(fakeHttp(handler));
        final failure =
            (await SupabaseAccountDeletionRepository(client).deleteMyAccount(
              'ELIMINAR',
              expectedMemberId: 'member-a',
            )).falloOnull!;
        expect(failure.mensaje, contains('No pudimos confirmar'));
        expect(failure.mensaje, isNot(contains('no se modificó')));
      }
    },
  );

  test('el rechazo explícito del servidor se muestra tal cual', () async {
    final client = await mockSupabase(
      fakeHttp(
        (_) async => jsonResponse({
          'error': 'Tu cuenta quedó bloqueada, pero faltan fotos por borrar.',
          'retry': true,
        }, status: 502),
      ),
    );
    final failure = (await SupabaseAccountDeletionRepository(
      client,
    ).deleteMyAccount('ELIMINAR', expectedMemberId: 'member-a')).falloOnull;
    expect(failure, isA<DatosInvalidos>());
    expect(failure!.mensaje, contains('faltan fotos'));
  });
}
