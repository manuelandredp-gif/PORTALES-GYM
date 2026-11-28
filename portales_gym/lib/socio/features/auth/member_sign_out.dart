import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/result.dart';
import '../../../data/providers.dart';
import '../notifications/notification_providers.dart';

/// Cierre de sesión del socio: primero libera el token de notificaciones en el
/// servidor (con la sesión aún válida) y después cierra la sesión. Si liberar
/// tarda o falla, se cierra igual: nunca bloquea al socio.
Future<Result<void>> signOutMember(WidgetRef ref) async {
  // PushLifecycle lo crea al abrir la app; si no existe, no hay nada que liberar.
  if (ref.exists(pushCoordinatorProvider)) {
    await _release(ref);
  }
  return ref.read(authRepositoryProvider).cerrarSesion();
}

Future<void> _release(WidgetRef ref) async {
  try {
    await ref
        .read(pushCoordinatorProvider)
        .releaseBeforeSignOut()
        .timeout(const Duration(seconds: 4));
  } catch (_) {
    // Se cierra la sesión de todas formas.
  }
}
