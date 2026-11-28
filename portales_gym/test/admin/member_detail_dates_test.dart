import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/admin/features/operations/admin_operations_providers.dart';
import 'package:portales_gym/admin/features/socios/member_detail_screen.dart';

String _iso(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).toIso8601String().substring(0, 10);

void main() {
  testWidgets('renovar propone el día siguiente y el fin sigue al inicio', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final today = DateTime.now();
    final currentEnd = DateTime.utc(today.year, today.month, today.day + 5);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminRowsProvider('membership_plans').overrideWith(
            (_) async => [
              {'id': 'mensual', 'name': 'Mensual', 'duration_days': 30},
            ],
          ),
          adminMemberRowsProvider((table: 'memberships', member: 'm1'))
              .overrideWith(
                (_) async => [
                  {
                    'starts_on': _iso(today.subtract(const Duration(days: 25))),
                    'ends_on': _iso(currentEnd),
                    'status': 'activa',
                  },
                ],
              ),
          adminMemberRowsProvider((table: 'profiles', member: 'm1'))
              .overrideWith(
                (_) async => [
                  {'full_name': 'Ana'},
                ],
              ),
          adminMemberRowsProvider((table: 'check_ins', member: 'm1'))
              .overrideWith(
                (_) async => [
                  {
                    'checked_in_at': '2026-11-28T02:10:00+00:00',
                    'method': 'qr_puerta',
                  },
                ],
              ),
        ],
        child: const MaterialApp(home: MemberDetailScreen(memberId: 'm1')),
      ),
    );
    await tester.pumpAndSettle();
    // La hora de entrada no se muestra en el formato crudo del servidor.
    expect(find.textContaining('T02:10'), findsNothing);

    await tester.tap(find.text('Plan de membresía'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mensual').last);
    await tester.pumpAndSettle();
    final start = currentEnd.add(const Duration(days: 1));
    expect(find.text(_iso(start)), findsOneWidget);
    expect(
      find.text(_iso(start.add(const Duration(days: 29)))),
      findsOneWidget,
    );

    // Cambiar el inicio recalcula el fin.
    await tester.enterText(
      find.widgetWithText(TextField, 'Inicio (AAAA-MM-DD)'),
      '2027-03-01',
    );
    await tester.pumpAndSettle();
    expect(find.text('2027-03-30'), findsOneWidget);
  });
}
