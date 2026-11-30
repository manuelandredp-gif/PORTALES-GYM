import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/achievement.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/achievements/achievement_provider.dart';
import 'package:portales_gym/socio/features/achievements/achievements_screen.dart';

import '../support/achievement_catalog.dart';
import '../support/layout_previews.dart';

AchievementsState _state() => AchievementsState(
  all: migrationCatalog(),
  unlocked: {'primera-visita': DateTime.utc(2026, 10, 10)},
  progress: const {'tres-mejoras': 2},
);

Future<void> _mount(WidgetTester tester, {double textScale = 1}) async {
  tester.view.physicalSize = const Size(360, 2200);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      child: RepaintBoundary(
        key: const ValueKey('preview'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: TemaSocio.oscuro,
          home: Scaffold(body: AchievementsContent(data: _state())),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadPreviewFonts);

  testWidgets('insignia desbloqueada comunica texto e icono', (tester) async {
    await _mount(tester);
    expect(
      find.bySemanticsLabel(RegExp(r'Primera visita\. Desbloqueada\.')),
      findsOneWidget,
    );
    expect(find.text('Lista'), findsOneWidget);
  });

  testWidgets('insignia en progreso muestra porcentaje real', (tester) async {
    await _mount(tester);
    final achievement = migrationCatalog().firstWhere(
      (a) => a.id == 'tres-mejoras',
    );
    expect(
      find.bySemanticsLabel(
        RegExp('${RegExp.escape(achievement.title)}\\. En progreso'),
      ),
      findsOneWidget,
    );
    expect(find.text('2 / ${achievement.threshold}'), findsOneWidget);
  });

  testWidgets('insignia bloqueada comunica el candado por texto', (
    tester,
  ) async {
    await _mount(tester);
    final locked = migrationCatalog().firstWhere(
      (a) => a.id != 'primera-visita' && a.id != 'tres-mejoras',
    );
    expect(
      find.bySemanticsLabel(
        RegExp('${RegExp.escape(locked.title)}\\. Bloqueada\\.'),
      ),
      findsOneWidget,
    );
    expect(find.text('Bloqueada'), findsWidgets);
  });

  testWidgets('detalle muestra condición y fecha solo al desbloquear', (
    tester,
  ) async {
    await _mount(tester, textScale: 2);
    await tester.tap(find.text('Primera visita').first);
    await tester.pumpAndSettle();
    expect(find.text('Condición'), findsOneWidget);
    expect(find.textContaining('Meta registrada:'), findsOneWidget);
    expect(find.textContaining('Desbloqueada el'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureLayoutPreview(tester, 'fase6-logros-texto-200');
  });
}
