import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/core/models/notification_preferences.dart';
import 'package:portales_gym/core/repositories/notification_repository.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/routing/member_redirect.dart';
import 'package:portales_gym/shared/privacy/privacy_screen.dart';
import 'package:portales_gym/shared/privacy/public_documents.dart';
import 'package:portales_gym/socio/features/notifications/notification_providers.dart';
import 'package:portales_gym/socio/features/notifications/notification_settings_screen.dart';

class OfflineNotificationRepository implements NotificationRepository {
  @override
  Future<Result<NotificationPreferences>> load(String member) async =>
      const Exito(NotificationPreferences(enabled: true, reminders: true));
  @override
  Future<Result<NotificationPreferences>> save(
    String member,
    NotificationPreferences preferences,
  ) async => const Fallo(SinConexion());
  @override
  Future<bool> available() async => false;
  @override
  Future<Result<void>> register(
    String member,
    String token,
    String platform,
    String installation,
  ) async => const Fallo(SinConexion());
  @override
  Future<Result<void>> unregister(String member, String installation) async =>
      const Fallo(SinConexion());
}

const _member = MemberContext(
  id: 'a',
  gymId: 'g',
  name: 'Ana',
  email: '',
  role: 'socio',
);

void main() {
  test(
    'privacy rights stay accessible before consent, onboarding, or paid access',
    () {
      String? go(
        String path, {
        bool signedIn = true,
        MemberContext? member = _member,
      }) => memberRedirect(
        path: path,
        connected: true,
        signedIn: signedIn,
        member: member,
        today: DateTime(2026, 11, 2),
      );
      expect(go('/perfil/eliminar', member: null), isNull);
      expect(go('/perfil/eliminar'), isNull);
      expect(go('/notificaciones'), isNull);
      expect(go('/perfil/eliminar', signedIn: false), '/login');
      expect(go('/notificaciones', signedIn: false), '/login');
      expect(go('/rutinas'), '/membresia-vencida');
      expect(go('/informacion', signedIn: false, member: null), isNull);
      expect(go('/informacion/private', signedIn: false), '/login');
    },
  );

  testWidgets(
    'preferences at 200 percent fit a small phone and preserve offline failure',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final container = ProviderContainer(
        overrides: [
          identidadSesionProvider.overrideWith((ref) => Stream.value('a')),
          memberContextProvider.overrideWith((ref) async => _member),
          notificationRepositoryProvider.overrideWithValue(
            OfflineNotificationRepository(),
          ),
          // A failing save must never initialize the native coordinator.
          pushCoordinatorProvider.overrideWith(
            (ref) => throw StateError('Native must not start'),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: TemaSocio.oscuro,
            home: const NotificationSettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('A tu ritmo.'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Guardar preferencias'), 300);
      await tester.ensureVisible(find.text('Guardar preferencias'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Save itself must not initialize any device service on a network failure.
      await tester.tap(find.text('Guardar preferencias'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sin conexión'), findsOneWidget);
      expect(find.textContaining('Preferencias guardadas'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('missing legal documents are honest, public and never launched', (
    tester,
  ) async {
    int opens = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sesionProvider.overrideWith((ref) => Stream.value(false)),
          publicDocumentsProvider.overrideWithValue(const PublicDocuments()),
          externalDocumentOpenerProvider.overrideWithValue((_) async {
            opens++;
            return true;
          }),
        ],
        child: MaterialApp(
          theme: TemaSocio.oscuro,
          home: const PrivacyScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pendiente de publicación'), findsWidgets);
    await tester.tap(find.text('Política de privacidad'));
    expect(opens, 0);
    expect(tester.takeException(), isNull);
  });
}
