import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/admin/features/machines/reception_code_screen.dart';
import 'package:portales_gym/admin/features/operations/admin_operations_providers.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/data/repositories/admin_operations_repository.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Operations extends AdminOperationsRepository {
  _Operations()
    : super(
        SupabaseClient(
          'https://x.invalid',
          'k',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );
  bool required = false;
  final calls = <String>[];
  @override
  Future<Result<Map<String, dynamic>>> entranceCode() async =>
      Exito({'slug': 'portales', 'code': 'AB12CD', 'required': required});
  @override
  Future<Result<void>> call(String name, Map<String, Object?> params) async {
    calls.add('$name:${params['p_required']}');
    required = params['p_required'] == true;
    return Result.ok();
  }
}

void main() {
  testWidgets('recepción muestra el código y permite exigirlo', (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final operations = _Operations();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [adminOperationsProvider.overrideWithValue(operations)],
        child: const MaterialApp(
          home: ReceptionCodeScreen(publicAppUrl: 'https://app.portales.pe'),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('AB12CD'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(
      receptionQrData('https://app.portales.pe', 'portales', 'AB12CD'),
      'https://app.portales.pe/entrada/portales?c=AB12CD',
    );
    expect(
      receptionQrData('', 'portales', 'AB12CD'),
      '/entrada/portales?c=AB12CD',
    );
    // Con subcarpeta, el enlace la conserva.
    expect(
      receptionQrData('https://portales.pe/app', 'portales', 'AB12CD'),
      'https://portales.pe/app/entrada/portales?c=AB12CD',
    );
    // Exigir el código pide confirmación: cancelar no cambia nada.
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(operations.calls, isEmpty);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exigir código'));
    await tester.pump();
    await tester.pump();
    expect(operations.calls, ['admin_set_entrance_code_required:true']);
    expect(find.textContaining('el QR impreso ya no registra'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
