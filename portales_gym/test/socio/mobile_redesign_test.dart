import 'package:portales_gym/socio/features/nutrition/nutrition_extras.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';
import 'package:portales_gym/socio/features/onboarding/presentation/onboarding_visuals.dart';
import 'package:portales_gym/socio/features/onboarding/application/onboarding_controller.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:drift/native.dart';
import 'package:portales_gym/data/local/local_database.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/data/supabase/supabase_init.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/routing/socio_router.dart';
import 'package:portales_gym/socio/features/access/welcome_screen.dart';
import 'package:portales_gym/socio/features/access/access_screens.dart';
import 'package:portales_gym/socio/features/auth/presentation/login_screen.dart';
import 'package:portales_gym/socio/features/auth/presentation/recuperar_clave_screen.dart';
import 'package:portales_gym/socio/features/auth/presentation/nueva_clave_screen.dart';
import 'package:portales_gym/socio/features/machines/machine_training_screen.dart';
import 'package:portales_gym/socio/features/training/training_screens.dart';
import 'package:portales_gym/socio/features/training/workout_screen.dart';
import 'package:portales_gym/socio/features/training/exercise_library_screen.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_screen.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_controller.dart';
import 'package:portales_gym/socio/features/nutrition/recipe_catalog_screen.dart';
import 'package:portales_gym/socio/features/onboarding/presentation/onboarding_screen.dart';
import 'package:portales_gym/socio/features/machines/machine_screens.dart';

import '../support/achievement_catalog.dart';
import '../support/fake_auth_repository.dart';
import '../support/fake_member_repository.dart';
import '../support/preview_repositories.dart';
import '../support/layout_previews.dart';

Future<GoRouter> _mount(
  WidgetTester tester,
  String path, {
  double scale = 1,
  bool empty = false,
  bool extrasFail = false,
  String? sex = 'femenino',
  OnboardingDraft? draft,
}) async {
  tester.view.physicalSize = scale == 1
      ? const Size(360, 800)
      : const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 34);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final auth = FakeAuthRepository(sesionInicial: true);
  addTearDown(auth.dispose);
  final member = FakeMemberRepository(
    context: MemberContext(
      id: 'member-a',
      gymId: 'gym-a',
      name: 'Ana Flores',
      email: 'ana@test.example',
      role: 'socio',
      sex: sex,
      memberCode: '1428',
      gymName: 'Portales Gym',
      healthConsent: true,
      onboardingDone: true,
    ),
  );
  if (draft != null) member.draft = draft;
  final router = GoRouter(
    initialLocation: path,
    routes: [
      GoRoute(
        path: '/ejercicios',
        builder: (_, _) => const ExerciseLibraryScreen(),
      ),
      GoRoute(path: '/', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/consentimiento',
        builder: (_, _) => const HealthConsentScreen(),
      ),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(
        path: '/maquinas',
        builder: (_, _) => const MachineLookupScreen(),
      ),
      GoRoute(path: '/recetas', builder: (_, _) => const RecipeCatalogScreen()),
      GoRoute(
        path: '/recetas/recipe-preview',
        builder: (_, _) => const RecipeDetailScreen(recipeId: 'recipe-preview'),
      ),
      GoRoute(
        path: '/rutinas/dia/day-preview',
        builder: (_, _) => const TrainingDayScreen(dayId: 'day-preview'),
      ),
      GoRoute(
        path: '/rutinas/sesion/day-preview',
        builder: (_, _) => const WorkoutScreen(dayId: 'day-preview'),
      ),
      GoRoute(
        path: '/recuperar',
        builder: (_, _) => const RecuperarClaveScreen(),
      ),
      GoRoute(
        path: '/nueva-clave',
        builder: (_, _) => const NuevaClaveScreen(),
      ),
      GoRoute(
        path: '/nutricion/comida/meal-preview',
        builder: (_, state) => MealDetailScreen(
          mealId: 'meal-preview',
          date: DateTime.tryParse(state.uri.queryParameters['date'] ?? ''),
        ),
      ),
      GoRoute(path: '/records', builder: (_, _) => const RecordsScreen()),
      GoRoute(
        path: '/m/GYM-preview',
        builder: (_, _) => const MachineScreen(code: 'GYM-preview'),
      ),
      GoRoute(
        path: '/m/GYM-preview/entrenar',
        builder: (_, _) => const MachineTrainingScreen(code: 'GYM-preview'),
      ),
      GoRoute(
        path: '/entrada/portales',
        builder: (_, _) => const CheckInScreen(slug: 'portales'),
      ),
      memberShellRoute(),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (extrasFail)
          mealExtrasProvider('2026-10-12').overrideWith(
            (_) async => throw StateError('fallo sintético de extras'),
          ),
        pantryFoodsProvider.overrideWith(
          (ref) async => const [
            {
              'id': 'food-test-1',
              'name': 'Huevo de gallina',
              'food_group': 'Proteínas',
            },
            {
              'id': 'food-test-2',
              'name': 'Arroz cocido',
              'food_group': 'Carbohidratos',
            },
            {
              'id': 'food-test-3',
              'name': 'Zanahoria',
              'food_group': 'Verduras',
            },
          ],
        ),
        clockProvider.overrideWithValue(
          Clock.fixed(DateTime.utc(2026, 10, 13, 17)),
        ),
        machineProvider('GYM-preview').overrideWith(
          (ref) async => {
            'id': 'machine-preview',
            'gym_id': 'gym-a',
            'name': 'Prensa de piernas',
            'brand_model': 'Máquina de fuerza',
            'instructions':
                'Consulta al entrenador para ajustar el asiento y la carga.',
            'video_url': null,
            'status': 'operativa',
          },
        ),
        machineTargetsProvider('GYM-preview').overrideWith(
          (ref) async => [
            {
              'name': 'Prensa de piernas',
              'day_name': 'Tren inferior',
              'day_id': 'day-preview',
              'exercise_id': 'exercise-preview',
            },
          ],
        ),
        estadoConexionProvider.overrideWith(
          (ref) async => EstadoConexion.conectado,
        ),
        authRepositoryProvider.overrideWithValue(auth),
        memberRepositoryProvider.overrideWithValue(member),
        trainingRepositoryProvider.overrideWithValue(
          PreviewTrainingRepository(empty: empty),
        ),
        nutritionRepositoryProvider.overrideWithValue(
          PreviewNutritionRepository(empty: empty),
        ),
        achievementRepositoryProvider.overrideWithValue(
          PreviewAchievementRepository(),
        ),
        // Logros guarda su último resultado en la base local.
        localDatabaseProvider.overrideWith((ref) {
          final db = LocalDatabase(NativeDatabase.memory());
          ref.onDispose(db.close);
          return db;
        }),
      ],
      child: RepaintBoundary(
        key: const ValueKey('preview'),
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: TemaSocio.oscuro,
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (find.byType(Image).evaluate().isNotEmpty) {
    final images = tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => image.image)
        .toSet();
    final imageContext = tester.element(find.byType(Image).first);
    await tester.runAsync(
      () => Future.wait(
        images.map((provider) => precacheImage(provider, imageContext)),
      ),
    );
    await tester.pumpAndSettle();
  }
  return router;
}

void main() {
  setUpAll(loadPreviewFonts);
  for (final empty in [false, true]) {
    testWidgets('biblioteca accesible con plan vacío=$empty', (tester) async {
      await _mount(tester, '/rutinas', empty: empty);
      await tester.tap(find.text('Ejercicios'));
      await tester.pumpAndSettle();
      final library = find.text('Biblioteca de ejercicios');
      await tester.scrollUntilVisible(
        library,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(library);
      await tester.pumpAndSettle();
      await tester.tap(library);
      await tester.pumpAndSettle();
      expect(find.byType(ExerciseLibraryScreen), findsOneWidget);
      expect(find.text('26 de 26 ejercicios'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  for (final (path, name) in [
    ('/', 'bienvenida'),
    ('/login', 'login'),
    ('/consentimiento', 'consentimiento'),
    ('/recuperar', 'recuperar'),
    ('/nueva-clave', 'nueva-clave'),
    ('/nutricion/comida/meal-preview', 'comida-detalle'),
    ('/recetas/recipe-preview', 'receta-detalle'),
    ('/records', 'records'),
    ('/m/GYM-preview', 'maquina-detalle'),
    ('/m/GYM-preview/entrenar', 'maquina-ejercicios'),
    ('/entrada/portales', 'asistencia'),
    ('/onboarding', 'cuestionario'),
    ('/inicio', 'inicio'),
    ('/logros', 'logros'),
    ('/rutinas', 'rutinas'),
    ('/nutricion', 'comidas'),
    ('/progreso', 'progreso'),
    ('/perfil', 'perfil'),
    ('/maquinas', 'maquinas'),
    ('/recetas', 'recetas'),
    ('/rutinas/dia/day-preview', 'ejercicios'),
    ('/rutinas/sesion/day-preview', 'sesion'),
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('vista móvil $name, texto $scale sin desbordar', (
        tester,
      ) async {
        await _mount(tester, path, scale: scale);
        expect(tester.takeException(), isNull);
        await captureLayoutPreview(
          tester,
          scale == 1 ? 'movil-$name' : 'movil-$name-letra-grande',
        );
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
  for (final path in ['/inicio', '/rutinas']) {
    testWidgets('referencia masculina funcional $path', (tester) async {
      await _mount(tester, path, sex: 'masculino');
      expect(tester.takeException(), isNull);
      await captureLayoutPreview(
        tester,
        path == '/inicio' ? 'movil-inicio-hombre' : 'movil-rutinas-hombre',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('seleccionar día consulta el plan vigente y su comida real', (
    tester,
  ) async {
    await _mount(tester, '/nutricion');
    expect(find.textContaining('Semana actual'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '14'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.textContaining('Semana actual')).data,
      contains('14'),
    );
    expect(find.text('520'), findsOneWidget);
    final meal = find.text('Pollo con arroz y verduras', skipOffstage: false);
    await tester.ensureVisible(meal);
    await tester.pumpAndSettle();
    await tester.tap(meal);
    await tester.pumpAndSettle();
    expect(find.byType(MealDetailScreen), findsOneWidget);
    expect(find.text('Ingredientes'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('el fallo de extras deja el plan y la receta navegables', (
    tester,
  ) async {
    await _mount(tester, '/nutricion', extrasFail: true);
    expect(find.text('Reintentar extras'), findsOneWidget);
    final meal = find.text('Pollo con arroz y verduras', skipOffstage: false);
    await tester.scrollUntilVisible(
      meal,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(meal);
    await tester.pumpAndSettle();
    expect(find.text('Ingredientes'), findsOneWidget);
    final extras = find.text('Ingredientes extra', skipOffstage: false);
    await tester.ensureVisible(extras);
    await tester.pumpAndSettle();
    await tester.tap(extras);
    await tester.pumpAndSettle();
    expect(find.text('Reintentar extras'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('un enlace de otra semana no abre el editor de recetas', (
    tester,
  ) async {
    await _mount(tester, '/nutricion/comida/meal-preview?date=2026-10-06');
    expect(find.textContaining('fuera de la semana actual'), findsOneWidget);
    expect(find.text('Cambiar receta del plan vigente'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'QR del perfil contiene identificación real y no una credencial de acceso',
    (tester) async {
      await _mount(tester, '/perfil');
      await tester.tap(find.byTooltip('Mostrar mi QR de socio'));
      await tester.pumpAndSettle();
      final actual =
          tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) => w is CustomPaint && w.painter is QrPainter,
                    ),
                  )
                  .painter
              as QrPainter;
      final expected = QrPainter(
        data: jsonEncode({
          'type': 'member_identity',
          'gym_id': 'gym-a',
          'member_code': '1428',
        }),
        version: QrVersions.auto,
        gapless: true,
      );
      await tester.runAsync(() async {
        final rendered = await actual.toImageData(200);
        final correct = await expected.toImageData(200);
        expect(
          rendered!.buffer.asUint8List(),
          orderedEquals(correct!.buffer.asUint8List()),
        );
      });
      expect(find.textContaining('Recepción verifica'), findsOneWidget);
      await captureLayoutPreview(tester, 'movil-perfil-qr');
      await tester.tap(find.text('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'tarjeta de inicio abre rutinas y el botón sumar muestra Registrar',
    (tester) async {
      final router = await _mount(tester, '/inicio');
      await tester.tap(find.text('Entrenamiento'));
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/rutinas');
      await tester.tap(find.bySemanticsLabel('Hoy'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Más opciones'));
      // El panel puede conservar su animación mientras el shell de navegación
      // cambia de pestaña; basta un frame para comprobar sus acciones.
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Registrar'),
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('sin planes no se inventan entrenamiento ni calorías', (
    tester,
  ) async {
    await _mount(tester, '/inicio', empty: true);
    expect(find.text('Tu progreso, nuestra motivación.'), findsOneWidget);
    expect(find.text('Entrenamiento'), findsOneWidget);
    expect(find.textContaining('Plan activo'), findsNothing);
    expect(find.textContaining('kcal'), findsNothing);
    await captureLayoutPreview(tester, 'movil-inicio-sin-plan');
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final path in ['/inicio', '/nutricion', '/perfil']) {
    testWidgets(
      'contenido y controles con contraste y tamaño accesibles $path',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await _mount(tester, path);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        semantics.dispose();
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  testWidgets('login permite alcanzar entrar con teclado y texto grande', (
    tester,
  ) async {
    await _mount(tester, '/login', scale: 2);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, 'Entrar');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(308));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final scale in [1.0, 2.0]) {
    for (var step = 0; step < 14; step++) {
      testWidgets('cuestionario visual paso $step escala $scale', (
        tester,
      ) async {
        final draft = OnboardingDraft(
          step: step == 13 ? 12 : step,
          answers: {
            'goal': 'musculo',
            'weight_kg': 80,
            'height_cm': 180,
            'age': 30,
            'sex': 'masculino',
            'train_mode': 'full_body',
            'level': 'intermedio',
            'days_per_week': 4,
            'workflow_version': 2,
            'activity_factor': 1.55,
            'training_schedule': {
              '1': 'manana',
              '2': 'tarde',
              '4': 'noche',
              '6': 'manana',
            },
            'pantry_food_ids': ['food-test-1', 'food-test-2'],
            'focus_zones': ['pecho', 'espalda'],
            'diet_mode': 'omnivora',
            'allergies_confirmed': true,
          },
        );
        await _mount(tester, '/onboarding', scale: scale, draft: draft);
        if (step == 13) {
          final scope = ProviderScope.containerOf(
            tester.element(find.byType(OnboardingScreen)),
          );
          await scope.read(onboardingControllerProvider.notifier).finish();
          await tester.pumpAndSettle();
        }
        expect(find.text(questionCopy[step].title), findsOneWidget);
        expect(tester.takeException(), isNull);
        await captureLayoutPreview(
          tester,
          'cuestionario-$step-${scale == 1 ? 'normal' : 'grande'}',
        );
      });
    }
  }
  testWidgets(
    'cuestionario conserva peso con teclado y controles alcanzables',
    (tester) async {
      await _mount(
        tester,
        '/onboarding',
        scale: 2,
        draft: OnboardingDraft(step: 2),
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await tester.pump();
      final field = find.byKey(const ValueKey('2:weight_kg'));
      await tester.scrollUntilVisible(
        field,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(field, '75');
      await tester.pump();
      final scope = ProviderScope.containerOf(
        tester.element(find.byType(OnboardingScreen)),
      );
      expect(
        scope.read(onboardingControllerProvider).value!.draft.text('weight_kg'),
        '75',
      );
      final next = find.widgetWithText(FilledButton, 'Continuar');
      expect(tester.getRect(next).bottom, lessThanOrEqualTo(368));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'unidades imperiales guardan kg y cm; cambiar unidad conserva medidas',
    (tester) async {
      await _mount(
        tester,
        '/onboarding',
        draft: OnboardingDraft(
          step: 2,
          answers: {'weight_kg': 80, 'height_cm': 180},
        ),
      );
      await tester.scrollUntilVisible(
        find.text('lb / pulgadas'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('lb / pulgadas'));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('2:weight_kg:imperial'));
      await tester.scrollUntilVisible(
        field,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(field, '220.4623');
      await tester.pumpAndSettle();
      final scope = ProviderScope.containerOf(
        tester.element(find.byType(OnboardingScreen)),
      );
      expect(
        scope
            .read(onboardingControllerProvider)
            .value!
            .draft
            .number('weight_kg'),
        closeTo(100, .001),
      );
      await tester.scrollUntilVisible(
        find.text('kg / cm'),
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.ensureVisible(find.text('kg / cm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('kg / cm'));
      await tester.pumpAndSettle();
      expect(
        scope
            .read(onboardingControllerProvider)
            .value!
            .draft
            .number('weight_kg'),
        closeTo(100, .001),
      );
      expect(
        scope.read(onboardingControllerProvider).value!.draft.text('units'),
        'metric',
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('calendario impide avanzar cuando faltan días elegidos', (
    tester,
  ) async {
    await _mount(
      tester,
      '/onboarding',
      draft: OnboardingDraft(
        step: 5,
        answers: {
          'workflow_version': 2,
          'days_per_week': 2,
          'training_schedule': {'1': 'manana'},
        },
      ),
    );
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(OnboardingScreen)),
    );
    await scope.read(onboardingControllerProvider.notifier).move(1);
    await tester.pumpAndSettle();
    expect(scope.read(onboardingControllerProvider).value!.draft.step, 5);
    expect(
      scope.read(onboardingControllerProvider).value!.error,
      contains('exactamente 2'),
    );
    await scope.read(onboardingControllerProvider.notifier).move(-1);
    await tester.pumpAndSettle();
    expect(scope.read(onboardingControllerProvider).value!.draft.step, 4);
    expect(tester.takeException(), isNull);
  });
}
