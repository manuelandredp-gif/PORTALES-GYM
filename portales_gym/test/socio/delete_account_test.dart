import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/local/local_database.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/profile/delete_account_screen.dart';

import '../support/fake_auth_repository.dart';
import '../support/layout_previews.dart';
import '../support/phase7_fakes.dart';

Future<(FakeAccountDeletionRepository, FakeAuthRepository, LocalDatabase)>
_mount(WidgetTester tester, {double textScale = 1, Failure? failure}) async {
  phoneView(tester, textScale: textScale);
  final repo = FakeAccountDeletionRepository()..failure = failure;
  final auth = FakeAuthRepository(sesionInicial: true);
  addTearDown(auth.dispose);
  final db = LocalDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  await tester.runAsync(() async {
    await db.write('member-a', 'notices', {'rows': []});
    await db.write('member-a:gym-a', 'nutrition', {'x': 1});
    await db.enqueue('member-a', 'w1', 'workout', {'sets': 3});
    await db.write('member-b', 'notices', {'rows': []});
  });
  final router = GoRouter(
    initialLocation: '/perfil',
    routes: [
      GoRoute(
        path: '/perfil',
        builder: (context, _) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => context.push('/perfil/eliminar'),
              child: const Text('Ir a eliminar'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/perfil/eliminar',
        builder: (_, _) => const DeleteAccountScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, _) => const Scaffold(body: Text('Pantalla de login')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        accountDeletionRepositoryProvider.overrideWithValue(repo),
        authRepositoryProvider.overrideWithValue(auth),
        localDatabaseProvider.overrideWithValue(db),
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
  await tester.tap(find.text('Ir a eliminar'));
  await tester.pumpAndSettle();
  return (repo, auth, db);
}

ButtonStyleButton _deleteButton(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Eliminar mi cuenta').last,
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );

Future<void> _confirm(WidgetTester tester, {String word = 'ELIMINAR'}) async {
  await tester.ensureVisible(find.byType(CheckboxListTile));
  await tester.tap(find.byType(CheckboxListTile));
  await tester.enterText(find.byType(TextField), word);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadPreviewFonts);

  testWidgets('el botón exige casilla y la palabra exacta', (tester) async {
    final (repo, auth, _) = await _mount(tester);
    expect(find.textContaining('Tus fotos de progreso'), findsOneWidget);
    await captureLayoutPreview(tester, 'fase7-eliminar-cuenta');
    expect(_deleteButton(tester).onPressed, isNull);
    await _confirm(tester, word: 'eliminar ya');
    expect(_deleteButton(tester).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'ELIMINAR');
    await tester.pumpAndSettle();
    expect(_deleteButton(tester).onPressed, isNotNull);
    expect(repo.confirmations, isEmpty);
    expect(auth.haySesion, isTrue);
  });

  testWidgets('cancelar en la última confirmación no llama al servidor', (
    tester,
  ) async {
    final (repo, auth, _) = await _mount(tester);
    await _confirm(tester);
    await tester.ensureVisible(find.text('Eliminar mi cuenta').last);
    await tester.tap(find.text('Eliminar mi cuenta').last);
    await tester.pumpAndSettle();
    await captureLayoutPreview(tester, 'fase7-eliminar-confirmacion');
    await tester.tap(find.text('Conservar mi cuenta'));
    await tester.pumpAndSettle();
    expect(repo.confirmations, isEmpty);
    expect(auth.haySesion, isTrue);
  });

  testWidgets('éxito: cierra sesión, limpia solo los datos locales del socio y va al login', (
    tester,
  ) async {
    final (repo, auth, db) = await _mount(tester);
    await _confirm(tester);
    await tester.ensureVisible(find.text('Eliminar mi cuenta').last);
    await tester.tap(find.text('Eliminar mi cuenta').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar definitivamente'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(repo.confirmations, ['ELIMINAR']);
    expect(auth.haySesion, isFalse);
    expect(find.text('Pantalla de login'), findsOneWidget);
    await tester.runAsync(() async {
      expect(await db.read('member-a', 'notices'), isNull);
      expect(await db.read('member-a:gym-a', 'nutrition'), isNull);
      expect(await db.pending('member-a'), isEmpty);
      expect(await db.read('member-b', 'notices'), isNotNull);
    });
  });

  testWidgets('error del servidor: conserva sesión y muestra el motivo', (
    tester,
  ) async {
    final (repo, auth, db) = await _mount(
      tester,
      failure: const DatosInvalidos(
        'Las cuentas del personal se gestionan con el dueño del gimnasio',
      ),
    );
    await _confirm(tester);
    await tester.ensureVisible(find.text('Eliminar mi cuenta').last);
    await tester.tap(find.text('Eliminar mi cuenta').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar definitivamente'));
    await tester.pumpAndSettle();
    expect(repo.confirmations, ['ELIMINAR']);
    expect(auth.haySesion, isTrue);
    expect(find.textContaining('personal se gestionan'), findsOneWidget);
    await tester.runAsync(() async {
      expect(await db.read('member-a', 'notices'), isNotNull);
    });
  });

  testWidgets('letra al 200 % sin desbordes', (tester) async {
    await _mount(tester, textScale: 2);
    await captureLayoutPreview(tester, 'fase7-eliminar-200');
    await scrollWholePage(tester);
  });
}
