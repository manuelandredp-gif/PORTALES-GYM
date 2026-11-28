import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';
import 'package:portales_gym/socio/features/training/training_screens.dart';

void main() {
  testWidgets('cada récord muestra el nombre de su ejercicio', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          recordsProvider.overrideWith(
            (_) async => [
              {
                'id': 'r1',
                'weight_kg': 40,
                'reps': 8,
                'achieved_on': '2026-11-20',
                'exercise': {'name': 'Press de banca'},
              },
            ],
          ),
        ],
        child: MaterialApp(
          theme: TemaSocio.oscuro,
          home: const RecordsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Press de banca'), findsOneWidget);
  });
}
