import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/notification_preferences.dart';
import '../../../core/repositories/notification_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/supabase_notification_repository.dart';
import '../../../shared/notifications/push_coordinator.dart';
import '../../../shared/notifications/push_device_service.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (_) => SupabaseNotificationRepository(Supabase.instance.client),
);
final pushDeviceProvider = Provider<PushDeviceService>(
  (_) => FirebasePushDeviceService(),
);
final pushCoordinatorProvider = Provider<PushCoordinator>((ref) {
  final db = ref.watch(localDatabaseProvider);
  Future<String>? installation;
  Future<String> loadInstallation() async {
    final cached = await db.read('_device', 'push_installation');
    final old = cached?['id'];
    if (old is String && Uuid.isValidUUID(fromString: old)) return old;
    final id = const Uuid().v4();
    await db.write('_device', 'push_installation', {'id': id});
    return id;
  }

  final coordinator = PushCoordinator(
    device: ref.watch(pushDeviceProvider),
    repository: ref.watch(notificationRepositoryProvider),
    currentUser: () => ref.read(authRepositoryProvider).userId,
    installation: () => installation ??= loadInstallation(),
    platform: defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
  );
  ref.onDispose(() => unawaited(coordinator.dispose()));
  return coordinator;
});

class NotificationSettings {
  const NotificationSettings(
    this.preferences, {
    this.busy = false,
    this.message,
    this.status = PushStatus.off,
  });
  final NotificationPreferences preferences;
  final bool busy;
  final String? message;
  final PushStatus status;
}

final notificationSettingsProvider =
    AsyncNotifierProvider.autoDispose<
      NotificationSettingsNotifier,
      NotificationSettings
    >(NotificationSettingsNotifier.new);

class NotificationSettingsNotifier extends AsyncNotifier<NotificationSettings> {
  String? _member;
  int _revision = 0;
  bool _alive = true;

  @override
  Future<NotificationSettings> build() async {
    _alive = true;
    ref.onDispose(() {
      _alive = false;
      _revision++;
    });
    final user = await ref.watch(identidadSesionProvider.future);
    if (user == null) throw StateError('Session required');
    _member = user;
    final result = await ref.watch(notificationRepositoryProvider).load(user);
    final preferences = result.valorOnull;
    if (preferences == null) throw StateError('Preferences unavailable');
    return NotificationSettings(preferences);
  }

  void edit(NotificationPreferences preferences) {
    final previous = state.value;
    if (previous == null || previous.busy) return;
    state = AsyncData(
      NotificationSettings(preferences, status: previous.status),
    );
  }

  Future<void> save({bool requestPermission = false}) async {
    final previous = state.value;
    final user = _member;
    if (previous == null || previous.busy || user == null) return;
    final revision = ++_revision;
    state = AsyncData(
      NotificationSettings(
        previous.preferences,
        busy: true,
        status: previous.status,
      ),
    );
    final repository = ref.read(notificationRepositoryProvider);
    final result = await repository.save(user, previous.preferences);
    if (!_alive || revision != _revision) return;
    if (result.falloOnull case final failure?) {
      state = AsyncData(
        NotificationSettings(
          previous.preferences,
          message: failure.mensaje,
          status: previous.status,
        ),
      );
      return;
    }
    final status = await ref
        .read(pushCoordinatorProvider)
        .synchronize(requestPermission: requestPermission);
    if (!_alive || revision != _revision) return;
    state = AsyncData(
      NotificationSettings(
        result.valorOnull!,
        status: status,
        message: switch (status) {
          PushStatus.unavailable => 'Preferencias guardadas. Tu gimnasio aún no ha habilitado los avisos en este dispositivo.',
          PushStatus.permissionRequired => 'Preferencias guardadas. Activa el permiso de notificaciones en los ajustes del celular.',
          PushStatus.registered => 'Preferencias guardadas. Este dispositivo está registrado para recibir avisos.',
          PushStatus.off =>
            'Preferencias guardadas. Las notificaciones están desactivadas.',
          PushStatus.retry => 'Preferencias guardadas. No se pudo registrar este dispositivo; vuelve a intentarlo.',
        },
      ),
    );
  }
}
