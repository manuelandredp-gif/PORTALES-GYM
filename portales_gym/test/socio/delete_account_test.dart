import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'dart:async';

import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/local/local_database.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/profile/delete_account_screen.dart';

import '../support/fake_auth_repository.dart';
import '../support/layout_previews.dart';
import '../support/phase7_fakes.dart';

/// Sesión que la prueba puede pasar de una cuenta a otra (A → B).
class _SwitchingAuth extends FakeAuthRepository {
  _SwitchingAuth() : super(sesionInicial: true);
  String current = 'member-a';
  int signOuts = 0;
  @override
  String? get userId => haySesion ? current : null;
  @override
  Future<Result<void>> cerrarSesion() {
    signOuts++;
    return super.cerrarSesion();
  }
}

Future<(FakeAccountDeletionRepository, _SwitchingAuth, LocalDatabase)> _mount(
  WidgetTester tester, {
  double textScale = 1,
  Failure? failure,
}) async {
  phoneView(tester, textScale: textScale);
  final repo = FakeAccountDeletionRepository()..failure = failure;
  final auth = _SwitchingAuth();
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

  for (final switchAccount in [false, true]) {
    testWidgets(
      'confirmed deletion cleans A after leaving the screen; switch=$switchAccount',
      (tester) async {
        final (repo, auth, db) = await _mount(tester);
        repo.hold = Completer<void>();
        await _confirm(tester);
        await tester.ensureVisible(find.text('Eliminar mi cuenta').last);
        await tester.tap(find.text('Eliminar mi cuenta').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Eliminar definitivamente'));
        await tester.pump();
        final router = GoRouter.of(
          tester.element(find.byType(DeleteAccountScreen)),
        );
        router.pop();
        await tester.pumpAndSettle();
        if (switchAccount) auth.current = 'member-b';
        repo.hold!.complete();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          expect(await db.read('member-a', 'notices'), isNull);
          expect(await db.pending('member-a'), isEmpty);
          expect(await db.read('member-b', 'notices'), isNotNull);
        });
        expect(auth.signOuts, switchAccount ? 0 : 1);
        if (switchAccount) expect(auth.userId, 'member-b');
        expect(tester.takeException(), isNull);
      },
    );
  }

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

  testWidgets(
    'éxito: cierra sesión, limpia solo los datos locales del socio y va al login',
    (tester) async {
      final (repo, auth, db) = await _mount(tester);
      await _confirm(tester);
      await tester.ensureVisible(find.text('Eliminar mi cuenta').last);
      await tester.tap(find.text('Eliminar mi cuenta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar definitivamente'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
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
    },
  );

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

  testWidgets(
    'R2: respuesta retenida, cambio A→B y éxito de A: B no se cierra ni se limpia',
    (tester) async {
      final (repo, auth, db) = await _mount(tester);
      repo.hold = Completer<void>();
      await _confirm(tester);
      await tester.ensureVisible(find.text('Eliminar mi cuenta').last);
      await tester.tap(find.text('Eliminar mi cuenta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar definitivamente'));
      await tester.pump();
      expect(repo.expected, ['member-a']);
      auth.current = 'member-b';
      repo.hold!.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(auth.signOuts, 0);
      expect(auth.userId, 'member-b');
      expect(find.text('Pantalla de login'), findsNothing);
      expect(find.text('Tu cuenta fue eliminada.'), findsNothing);
      expect(
        find.textContaining('La sesión actual es de otra cuenta'),
        findsOneWidget,
      );
      await tester.runAsync(() async {
        expect(await db.read('member-a', 'notices'), isNull);
        expect(await db.read('member-a:gym-a', 'nutrition'), isNull);
        expect(await db.read('member-b', 'notices'), isNotNull);
      });
    },
  );

  testWidgets(
    'R2: si la sesión cambia durante la confirmación no se envía nada',
    (tester) async {
      final (repo, auth, _) = await _mount(tester);
      await _confirm(tester);
      await tester.ensureVisible(find.text('Eliminar mi cuenta').last);
      await tester.tap(find.text('Eliminar mi cuenta').last);
      await tester.pumpAndSettle();
      auth.current = 'member-b';
      await tester.tap(find.text('Eliminar definitivamente'));
      await tester.pumpAndSettle();
      expect(repo.confirmations, isEmpty);
      expect(auth.signOuts, 0);
      expect(
        find.textContaining('La sesión cambió mientras confirmabas'),
        findsOneWidget,
      );
    },
  );

  testWidgets('letra al 200 % sin desbordes', (tester) async {
    await _mount(tester, textScale: 2);
    await captureLayoutPreview(tester, 'fase7-eliminar-200');
    await scrollWholePage(tester);
  });
}
