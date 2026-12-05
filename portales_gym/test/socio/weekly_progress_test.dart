import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/core/models/attendance_history.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/core/models/workout_summary.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/attendance/attendance_controller.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_extras.dart';
import 'package:portales_gym/socio/features/progress/progress_overview_providers.dart';
import 'package:portales_gym/socio/features/training/history_screen.dart';
import 'package:portales_gym/socio/features/training/weekly_training_screen.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';

import '../support/fake_member_repository.dart';
import '../support/layout_previews.dart';

const _member = MemberContext(
  id: 'member-a',
  gymId: 'gym-a',
  name: 'Ana',
  email: '',
  role: 'socio',
  healthConsent: true,
  onboardingDone: true,
  sex: 'femenino',
);
final _routine = TrainingRoutine(
  id: 'r',
  title: 'Plan',
  source: 'plantilla',
  days: [
    for (final (index, name) in const [
      (1, 'Empuje'),
      (2, 'Tirón'),
      (3, 'Pierna'),
      (4, 'Superior completo'),
      (5, 'Pierna completa'),
    ])
      TrainingDay(id: 'day-$index', name: name, index: index, items: const []),
  ],
);

class _Attendance extends AttendanceController {
  @override
  Future<AttendanceViewState> build() async => AttendanceViewState(
    history: AttendanceHistory(
      today: DateTime.utc(2026, 10, 14),
      days: [for (var i = 12; i <= 14; i++) DateTime.utc(2026, 10, i)],
    ),
  );
}

void main() {
  setUpAll(loadPreviewFonts);
  for (final scale in [1.0, 2.0]) {
    for (final training in [true, false]) {
      testWidgets(
        '${training ? 'weekly' : 'progress'} screen responsive/actions $scale',
        (tester) async {
          tester.view.physicalSize = Size(
            scale == 1 ? 390 : 320,
            scale == 1 ? 1540 : 740,
          );
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final repo = FakeMemberRepository(context: _member)
            ..draft = OnboardingDraft(
              step: 13,
              answers: {
                'goal': 'musculo',
                'level': 'intermedio',
                'days_per_week': 5,
                'target_weight_kg': 95,
                'training_schedule': {
                  '1': 'tarde',
                  '2': 'tarde',
                  '3': 'tarde',
                  '5': 'tarde',
                  '6': 'tarde',
                },
                'pantry': ['avena'],
              },
            );
          final router = GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => Scaffold(
                  appBar: AppBar(title: const Text('Portales Gym')),
                  body: RepaintBoundary(
                    key: const ValueKey('preview'),
                    child: training
                        ? const RoutinesScreen()
                        : const HistoryScreen(),
                  ),
                ),
              ),
              for (final route in [
                '/preferencias',
                '/records',
                '/progreso',
                '/logros',
                '/asistencia',
                '/rutinas/dia/day-1',
              ])
                GoRoute(
                  path: route,
                  builder: (_, _) => Scaffold(body: Text('Destino $route')),
                ),
            ],
          );
          addTearDown(router.dispose);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                identidadSesionProvider.overrideWith(
                  (_) => Stream.value('member-a'),
                ),
                memberContextProvider.overrideWith((_) async => _member),
                memberRepositoryProvider.overrideWithValue(repo),
                workoutSyncProvider.overrideWith((_) {}),
                routineProvider.overrideWith((_) async => _routine),
                attendanceControllerProvider.overrideWith(_Attendance.new),
                workoutSummaryProvider.overrideWith(
                  (_) async => const WorkoutSummary(total: 28, thisMonth: 12),
                ),
                weightHistoryProvider.overrideWith(
                  (_) async => [
                    {'measured_on': '2026-10-01', 'weight_kg': 125},
                    {'measured_on': '2026-10-07', 'weight_kg': 123},
                    {'measured_on': '2026-10-11', 'weight_kg': 120.5},
                    {'measured_on': '2026-10-14', 'weight_kg': 120},
                  ],
                ),
                workoutHistoryProvider.overrideWith((_) async => []),
              ],
              child: MaterialApp.router(
                theme: TemaSocio.oscuro,
                routerConfig: router,
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.runAsync(() async {
            final context = tester.element(find.byType(Scaffold).first);
            await Future.wait([
              for (final image in tester.widgetList<Image>(find.byType(Image)))
                precacheImage(image.image, context),
            ]);
          });
          await tester.pumpAndSettle();
          if (scale == 1) {
            await captureLayoutPreview(
              tester,
              training ? 'plan-semanal-portales' : 'progreso-portales',
            );
          }
          expect(tester.takeException(), isNull);
          if (training) {
            // La semana vive en la pestaña "Rutinas".
            await tester.tap(find.text('Rutinas'));
            await tester.pumpAndSettle();
          } else {
            expect(find.text('Tu evolución, en un solo lugar'), findsOneWidget);
            expect(find.text('esta semana'), findsOneWidget);
            expect(find.text('Tu peso'), findsOneWidget);
            expect(find.text('Meta de peso'), findsNothing);
            await tester.tap(find.text('Peso'));
            await tester.pumpAndSettle();
          }
          final target = training
              ? find.text('Empuje')
              : find.text('Meta de peso');
          await tester.scrollUntilVisible(
            target,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
          if (training) {
            expect(find.text('Destino /rutinas/dia/day-1'), findsOneWidget);
          } else {
            expect(find.text('Tu meta de peso'), findsOneWidget);
            await tester.enterText(find.byType(TextField), '90');
            await tester.tap(find.text('Guardar meta'));
            await tester.pumpAndSettle();
            expect(repo.draft.number('target_weight_kg'), 90);
            expect(repo.draft.list('pantry'), ['avena']);
            expect(repo.draft.step, 13);
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
