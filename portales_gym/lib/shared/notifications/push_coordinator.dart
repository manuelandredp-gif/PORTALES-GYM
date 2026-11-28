import 'dart:async';

import '../../core/repositories/notification_repository.dart';
import 'push_device_service.dart';

enum PushStatus { unavailable, off, permissionRequired, registered, retry }

/// One queue owns all native token operations. A late operation from A must
/// finish before B can register, and must never delete B's freshly issued token.
class PushCoordinator {
  PushCoordinator({
    required this.device,
    required this.repository,
    required this.currentUser,
    required this.installation,
    required this.platform,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now {
    _refresh = device.refreshed.listen((_) {
      unawaited(synchronize());
    });
  }
  final PushDeviceService device;
  final NotificationRepository repository;
  final String? Function() currentUser;
  final Future<String> Function() installation;
  final String platform;
  final DateTime Function() now;

  /// Última cuenta registrada con éxito y cuándo: al volver a la app no se
  /// repiten las 3–4 consultas si nada cambió en las últimas horas.
  String? _registeredFor;
  DateTime? _registeredAt;
  static const _fresh = Duration(hours: 12);
  late final StreamSubscription<String> _refresh;
  Future<void> _tail = Future.value();
  String? _owner;
  bool _disposed = false;

  /// [onlyIfStale]: al volver a la app; omite la red si esta cuenta ya quedó
  /// registrada hace menos de 12 h. Token nuevo, cambio de cuenta o de
  /// preferencias siempre sincronizan (no usan esta opción).
  Future<PushStatus> synchronize({
    bool requestPermission = false,
    bool onlyIfStale = false,
  }) {
    final captured = currentUser();
    final result = Completer<PushStatus>();
    _tail = _tail.then((_) async {
      if (_disposed) {
        result.complete(PushStatus.off);
        return;
      }
      final at = _registeredAt;
      if (onlyIfStale &&
          !requestPermission &&
          captured != null &&
          captured == _registeredFor &&
          at != null &&
          now().difference(at) < _fresh) {
        result.complete(PushStatus.registered);
        return;
      }
      try {
        final status = await _synchronize(captured, requestPermission);
        if (status == PushStatus.registered) {
          _registeredFor = captured;
          _registeredAt = now();
        } else if (status != PushStatus.retry) {
          _registeredFor = null;
        }
        result.complete(status);
      } catch (_) {
        result.complete(PushStatus.retry);
      }
    });
    return result.future;
  }

  bool _same(String? user) => !_disposed && currentUser() == user;

  Future<PushStatus> _synchronize(String? user, bool request) async {
    if (!device.configured) return PushStatus.unavailable;
    if (_owner != null && _owner != user) {
      // Even if the server rejects an old account's unregister after logout,
      // invalidate the device token before registering another account.
      final previous = _owner!;
      await device.reset();
      _owner = null;
      await repository.unregister(previous, await installation());
    }
    if (!_same(user) || user == null) return PushStatus.off;
    final loaded = await repository.load(user);
    if (!_same(user)) return PushStatus.off;
    final preferences = loaded.valorOnull;
    if (preferences == null) return PushStatus.retry;
    if (!preferences.enabled) {
      await device.reset();
      await repository.unregister(user, await installation());
      _owner = null;
      return PushStatus.off;
    }
    if (!await repository.available()) return PushStatus.unavailable;
    if (!_same(user)) return PushStatus.off;
    // Set the owner before any await capable of creating a token. A session
    // transition can then invalidate that token even if registration fails.
    _owner = user;
    await device.prepare();
    if (!_same(user)) return PushStatus.off;
    final permission = await device.permission(request: request);
    if (!_same(user)) return PushStatus.off;
    if (permission != PushPermission.granted) {
      await device.reset();
      await repository.unregister(user, await installation());
      return PushStatus.permissionRequired;
    }
    final token = await device.token();
    if (!_same(user)) return PushStatus.off;
    if (token == null) return PushStatus.retry;
    final result = await repository.register(
      user,
      token,
      platform,
      await installation(),
    );
    return _same(user) && result.esExito
        ? PushStatus.registered
        : PushStatus.retry;
  }

  /// Antes de cerrar sesión: borra el token de esta cuenta en el servidor
  /// mientras la sesión todavía es válida (después el servidor lo rechaza) e
  /// invalida el del teléfono. Si falla, el cierre de sesión sigue igual.
  Future<void> releaseBeforeSignOut() {
    final done = Completer<void>();
    _tail = _tail.then((_) async {
      try {
        final user = currentUser();
        _registeredFor = null;
        if (_disposed || !device.configured || user == null) return;
        await device.reset();
        _owner = null;
        await repository.unregister(user, await installation());
      } catch (_) {
        // El servidor descarta tokens inválidos; no se bloquea el cierre.
      } finally {
        done.complete();
      }
    });
    return done.future;
  }

  Future<void> dispose() async {
    _disposed = true;
    await _refresh.cancel();
    await _tail;
    await device.dispose();
  }
}
