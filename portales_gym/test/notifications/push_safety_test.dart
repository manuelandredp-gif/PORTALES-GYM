import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/notification_preferences.dart';
import 'package:portales_gym/core/repositories/notification_repository.dart';
import 'package:portales_gym/shared/notifications/push_coordinator.dart';
import 'package:portales_gym/shared/notifications/push_device_service.dart';
import 'package:portales_gym/shared/privacy/public_documents.dart';
import 'package:portales_gym/shared/diagnostics/private_diagnostics.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

class FakeDevice implements PushDeviceService {
  bool ready = true;
  final calls = <String>[];
  Completer<void>? waiting;
  PushPermission authorization = PushPermission.granted;
  final updates = StreamController<String>.broadcast();
  @override
  bool get configured => ready;
  @override
  Stream<Map<String, dynamic>> get opened => const Stream.empty();
  @override
  Stream<Map<String, dynamic>> get foreground => const Stream.empty();
  @override
  Stream<String> get refreshed => updates.stream;
  @override
  Future<void> prepare() async {
    calls.add('prepare');
    await waiting?.future;
  }

  @override
  Future<PushPermission> permission({bool request = false}) async {
    calls.add(request ? 'ask' : 'query');
    return authorization;
  }

  @override
  Future<String?> token() async {
    calls.add('token');
    return 'opaque-token';
  }

  @override
  Future<void> reset() async {
    calls.add('reset');
  }

  @override
  Future<void> dispose() => updates.close();
}

class FakeRepository implements NotificationRepository {
  bool service = true;
  NotificationPreferences preferences = const NotificationPreferences(
    enabled: true,
  );
  final registered = <String>[];
  final removed = <String>[];
  bool failRegistration = false;
  @override
  Future<Result<NotificationPreferences>> load(String member) async =>
      Exito(preferences);
  @override
  Future<Result<NotificationPreferences>> save(
    String member,
    NotificationPreferences value,
  ) async => Exito(value);
  @override
  Future<bool> available() async => service;
  @override
  Future<Result<void>> register(
    String member,
    String token,
    String platform,
    String installation,
  ) async {
    registered.add(member);
    return failRegistration ? const Fallo(SinConexion()) : Result.ok();
  }

  @override
  Future<Result<void>> unregister(String member, String installation) async {
    removed.add(member);
    return Result.ok();
  }
}

void main() {
  test(
    'default is opt-out; quiet period can cross midnight, invalid days fail',
    () {
      const preferences = NotificationPreferences();
      expect(preferences.enabled, false);
      expect(preferences.valid, true);
      expect(
        NotificationPreferences.fromJson(preferences.toJson()).toJson(),
        preferences.toJson(),
      );
      expect(preferences.copyWith(quiet: false).quietFrom, isNull);
      expect(preferences.copyWith(reminders: true, days: []).valid, false);
      expect(preferences.copyWith(days: [1, 1]).valid, false);
      expect(preferences.copyWith(days: [0, 8]).valid, false);
      expect(preferences.copyWith(quietTo: '22:00').valid, false);
      expect(preferences.copyWith(reminderAt: '24:00').valid, false);
    },
  );

  test('push destinations require current recipient and a fixed allowlist', () {
    const uuid = '12345678-1234-1234-1234-123456789abc';
    expect(
      notificationDestination({
        'recipient': 'a',
        'kind': 'notice',
        'notice_id': uuid,
      }, 'a'),
      '/avisos/$uuid',
    );
    expect(
      notificationDestination({'recipient': 'a', 'kind': 'plan'}, 'b'),
      isNull,
    );
    expect(
      notificationDestination({'recipient': 'a', 'kind': 'plan'}, null),
      isNull,
    );
    expect(
      notificationDestination({
        'recipient': 'a',
        'kind': 'reminder',
        'url': '/perfil/eliminar',
      }, 'a'),
      '/rutinas',
    );
    for (final kind in ['https://evil.test', '../perfil', 'delete', null]) {
      expect(
        notificationDestination({'recipient': 'a', 'kind': kind}, 'a'),
        isNull,
      );
    }
    for (final id in ['../perfil', 'https://evil.test', null, 12]) {
      expect(
        notificationDestination({
          'recipient': 'a',
          'kind': 'notice',
          'notice_id': id,
        }, 'a'),
        isNull,
      );
    }
  });

  test('configuration and server absence never initialize SDK or request permission', () async {
    final device = FakeDevice()..ready = false;
    final repo = FakeRepository();
    final coordinator = PushCoordinator(
      device: device,
      repository: repo,
      currentUser: () => 'a',
      installation: () async => 'installation',
      platform: 'android',
    );
    addTearDown(coordinator.dispose);
    expect(
      await coordinator.synchronize(requestPermission: true),
      PushStatus.unavailable,
    );
    device.ready = true;
    repo.service = false;
    expect(
      await coordinator.synchronize(requestPermission: true),
      PushStatus.unavailable,
    );
    expect(device.calls, isEmpty);
    expect(repo.registered, isEmpty);
  });

  test('resume queries permission; only explicit action can ask; denied removes token', () async {
    final device = FakeDevice()..authorization = PushPermission.denied;
    final repo = FakeRepository();
    final coordinator = PushCoordinator(
      device: device,
      repository: repo,
      currentUser: () => 'a',
      installation: () async => 'installation',
      platform: 'android',
    );
    addTearDown(coordinator.dispose);
    expect(await coordinator.synchronize(), PushStatus.permissionRequired);
    expect(device.calls, ['prepare', 'query', 'reset']);
    expect(repo.registered, isEmpty);
    device.authorization = PushPermission.granted;
    expect(
      await coordinator.synchronize(requestPermission: true),
      PushStatus.registered,
    );
    expect(device.calls, contains('ask'));
  });

  test(
    'late A SDK initialization cannot register A or reset B after B registers',
    () async {
      String? user = 'a';
      final device = FakeDevice()..waiting = Completer();
      final repo = FakeRepository();
      final coordinator = PushCoordinator(
        device: device,
        repository: repo,
        currentUser: () => user,
        installation: () async => 'installation',
        platform: 'android',
      );
      addTearDown(coordinator.dispose);
      final first = coordinator.synchronize(requestPermission: true);
      await Future<void>.delayed(Duration.zero);
      user = 'b';
      final second = coordinator.synchronize();
      device.waiting!.complete();
      expect(await first, PushStatus.off);
      expect(await second, PushStatus.registered);
      expect(repo.registered, ['b']);
      expect(repo.removed, ['a']);
      expect(device.calls, ['prepare', 'reset', 'prepare', 'query', 'token']);
      user = null;
      expect(await coordinator.synchronize(), PushStatus.off);
      expect(device.calls.last, 'reset');
      expect(repo.removed, ['a', 'b']);
    },
  );

  test('saved opt-out unregisters and registration failures are never shown as success', () async {
    final device = FakeDevice();
    final repo = FakeRepository()..failRegistration = true;
    final coordinator = PushCoordinator(
      device: device,
      repository: repo,
      currentUser: () => 'a',
      installation: () async => 'installation',
      platform: 'android',
    );
    addTearDown(coordinator.dispose);
    expect(await coordinator.synchronize(), PushStatus.retry);
    repo.preferences = const NotificationPreferences();
    expect(await coordinator.synchronize(), PushStatus.off);
    expect(device.calls.last, 'reset');
    expect(repo.removed, ['a']);
  });

  test(
    'public document URLs reject placeholders, credentials and local targets',
    () {
      for (final url in [
        '',
        'http://gym.pe/privacy',
        'https://user:pass@gym.pe',
        'https://127.0.0.1/p',
        'https://localhost/p',
        'https://gym.local/p',
        'https://TU-DOMINIO.pe/p',
        'https://example.com/p',
        'javascript:alert(1)',
      ]) {
        expect(PublicDocuments.safeUrl(url), isNull, reason: url);
      }
      expect(
        PublicDocuments.safeUrl('https://portalesgym.pe/privacidad')?.host,
        'portalesgym.pe',
      );
    },
  );

  test(
    'diagnostic allowlist discards secrets from every original event property',
    () {
      const sensitive = 'diego@example.com weight=81 jwt=secret';
      final original = SentryEvent(
        message: SentryMessage(sensitive),
        user: SentryUser(email: sensitive, id: sensitive),
        tags: {'component': 'flutter', 'token': sensitive},
        transaction: sensitive,
        serverName: sensitive,
        breadcrumbs: [Breadcrumb(message: sensitive)],
        exceptions: [SentryException(type: sensitive, value: sensitive)],
        request: SentryRequest(url: 'https://gym.pe/?token=$sensitive'),
      );
      final safe = minimalDiagnosticEvent(original).toJson();
      expect(safe.toString(), isNot(contains(sensitive)));
      expect(safe['user'], isNull);
      expect(safe['request'], isNull);
      expect(safe['exceptions'], isNull);
      expect(safe['tags'], {'component': 'flutter'});
      expect(validDiagnosticsDsn(''), false);
      expect(
        validDiagnosticsDsn('https://public@o1.ingest.sentry.io/42'),
        true,
      );
      expect(validDiagnosticsDsn('https://secret:password@evil.pe/42'), false);
    },
  );
}
