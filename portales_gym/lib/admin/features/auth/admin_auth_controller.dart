import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../data/providers.dart';
import 'rol_panel.dart';

/// Estado del formulario de login del panel: si está enviando y el último error.
class AdminLoginEstado {
  const AdminLoginEstado({this.cargando = false, this.error});

  final bool cargando;
  final Failure? error;

  AdminLoginEstado copiarCon({
    bool? cargando,
    Failure? error,
    bool limpiarError = false,
  }) {
    return AdminLoginEstado(
      cargando: cargando ?? this.cargando,
      error: limpiarError ? null : (error ?? this.error),
    );
  }
}

/// Login del panel admin: además de iniciar sesión, **verifica el rol**. Si la
/// cuenta no es staff (owner/admin/coach) cierra la sesión y muestra el aviso;
/// así un socio no puede colarse al panel aunque sus credenciales sean válidas.
class AdminAuthController extends Notifier<AdminLoginEstado> {
  @override
  AdminLoginEstado build() => const AdminLoginEstado();

  /// Intenta entrar. Devuelve `true` solo si la cuenta es staff y quedó dentro.
  Future<bool> entrar({
    required String correo,
    required String password,
  }) async {
    state = const AdminLoginEstado(cargando: true);

    final auth = ref.read(authRepositoryProvider);
    final login = await auth.iniciarSesion(correo: correo, password: password);
    if (login case Fallo(:final failure)) {
      state = AdminLoginEstado(error: failure);
      return false;
    }

    // Sesión iniciada: ahora comprobar que el rol tenga acceso al panel.
    final rol = await ref.read(perfilRepositoryProvider).miRol();
    if (rol case Fallo(:final failure)) {
      await auth.cerrarSesion();
      state = AdminLoginEstado(error: failure);
      return false;
    }

    if (RolPanel.desdeTexto(rol.valorOnull) == null) {
      await auth.cerrarSesion();
      state = const AdminLoginEstado(error: SinAccesoAlPanel());
      return false;
    }

    state = const AdminLoginEstado();
    return true;
  }

  /// Borra el error visible (al volver a escribir en un campo).
  void limpiarError() {
    if (state.error != null) state = state.copiarCon(limpiarError: true);
  }
}

final adminAuthControllerProvider =
    NotifierProvider<AdminAuthController, AdminLoginEstado>(
      AdminAuthController.new,
    );
