import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/achievement.dart';
import 'package:portales_gym/core/models/attendance_history.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/achievements/achievement_provider.dart';
import 'package:portales_gym/socio/features/achievements/achievements_screen.dart';
import 'package:portales_gym/socio/features/attendance/attendance_screen.dart';

import '../support/achievement_catalog.dart';
import '../support/layout_previews.dart';

AchievementsState _state({AchievementCategory? category}) => AchievementsState(
  all: migrationCatalog(),
  unlocked: {for (final id in previewUnlocked) id: DateTime.utc(2026, 10, 10)},
  progress: previewProgress,
  selectedCategory: category,
);

Widget _frame(String title, Widget body, IconData icon) => RepaintBoundary(
  key: const ValueKey('preview'),
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: TemaSocio.oscuro,
    home: Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: BackButton(onPressed: () {}),
        actions: [AppBarBadge(icon: icon)],
      ),
      body: body,
    ),
  ),
);

void _viewport(WidgetTester tester, double height, double scale) {
  tester.view.physicalSize = Size(360, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  setUpAll(loadPreviewFonts);

  test('compara la semana y el mes con el periodo anterior', () {
    final data = AttendanceViewState(
      history: AttendanceHistory(
        days: [
          DateTime.utc(2026, 9, 30),
          DateTime.utc(2026, 10, 7),
          DateTime.utc(2026, 10, 12),
          DateTime.utc(2026, 10, 13),
        ],
        today: DateTime.utc(2026, 10, 14),
      ),
    );
    expect(data.weekVisits, 2);
    expect(data.lastWeekVisits, 1);
    expect(data.monthVisits, 3);
    expect(data.previousMonthVisits, 1);
    expect(data.isRecordStreak, isTrue);
    expect(data.nextGoal, 3);
    expect(nextStreakGoal(8), 14);
    expect(nextStreakGoal(400), 401);
  });

  test('el progreso por categoría cuenta solo lo desbloqueado', () {
    final state = _state();
    expect(state.countFor(AchievementCategory.social), (4, 5));
    expect(state.totalUnlocked, previewUnlocked.length);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('logros a 360 px con letra $scale sin desbordes', (
      tester,
    ) async {
      _viewport(tester, 2400, scale);

      await tester.pumpWidget(
        ProviderScope(
          child: _frame(
            'Mis logros',
            AchievementsContent(data: _state()),
            Icons.emoji_events,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Primera visita'), findsOneWidget);
      await captureLayoutPreview(tester, 'logros-$scale');

      await tester.tap(find.text('Primera visita'));
      await tester.pumpAndSettle();
      expect(find.text('Primera visita'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await captureLayoutPreview(tester, 'logros-detalle-$scale');
      await tester.tapAt(const Offset(180, 80));
      await tester.pumpAndSettle();

      await tester.tap(find.text('PROGRESO GENERAL'));
      await tester.pumpAndSettle();
      expect(find.text('Progreso por categoría'), findsOneWidget);
      expect(find.text('4/5'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await captureLayoutPreview(tester, 'logros-categorias-$scale');
      await tester.tapAt(const Offset(180, 80));
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        ProviderScope(
          child: _frame(
            'Mis logros',
            AchievementsContent(
              key: const ValueKey('fuerza'),
              data: _state(category: AchievementCategory.fuerza),
            ),
            Icons.emoji_events,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Primera subida de peso'), findsOneWidget);
      expect(
        find.text('En progreso'),
        scale == 1 ? findsNWidgets(3) : findsWidgets,
      );
      expect(find.text('2/3'), findsOneWidget);
      await captureLayoutPreview(tester, 'logros-fuerza-$scale');
    });

    testWidgets('racha a 360 px con letra $scale sin desbordes', (
      tester,
    ) async {
      _viewport(tester, scale == 1 ? 1700 : 3400, scale);
      final history = AttendanceHistory(
        days: [
          for (final day in [
            1,
            2,
            4,
            6,
            7,
            8,
            9,
            11,
            12,
            13,
            14,
            15,
            16,
            17,
            18,
          ])
            DateTime.utc(2026, 10, day),
          for (final day in [3, 10, 17, 24]) DateTime.utc(2026, 9, day),
        ],
        today: DateTime.utc(2026, 10, 18),
      );
      await tester.pumpWidget(
        _frame(
          'Mi constancia',
          AttendanceContent(
            data: AttendanceViewState(history: history),
            previous: () {},
            next: () {},
            refresh: () {},
            select: (_) {},
          ),
          Icons.local_fire_department_rounded,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Ver mis logros'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_upward_rounded), findsNWidgets(3));
      await captureLayoutPreview(tester, 'racha-$scale');
    });
  }
}
