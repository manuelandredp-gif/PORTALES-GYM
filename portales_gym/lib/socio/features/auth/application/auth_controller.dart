import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/repositories/auth_repository.dart';
import '../../../../data/providers.dart';

/// Estado de un formulario de autenticación: si está cargando y el último error.
class AuthEstado {
  const AuthEstado({this.cargando = false, this.error});

  final bool cargando;
  final Failure? error;

  AuthEstado copiarCon({
    bool? cargando,
    Failure? error,
    bool limpiarError = false,
  }) {
    return AuthEstado(
      cargando: cargando ?? this.cargando,
      error: limpiarError ? null : (error ?? this.error),
    );
  }
}

/// Orquesta las acciones de autenticación (login, recuperar clave, nueva clave)
/// y expone su estado a las pantallas. No conoce Supabase: usa [AuthRepository].
class AuthController extends Notifier<AuthEstado> {
  @override
  AuthEstado build() => const AuthEstado();

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  /// Inicia sesión. Devuelve `true` si entró; si no, deja el error en el estado.
  Future<bool> iniciarSesion({
    required String correo,
    required String password,
  }) {
    return _correr(
      () => _repo.iniciarSesion(correo: correo, password: password),
    );
  }

  /// Envía el correo de recuperación. `true` si se envió.
  Future<bool> enviarRecuperacion(String correo) {
    return _correr(() => _repo.enviarCorreoRecuperacion(correo));
  }

  /// Define la nueva contraseña. `true` si se guardó.
  Future<bool> definirNuevaPassword(String nuevaPassword) {
    return _correr(() => _repo.definirNuevaPassword(nuevaPassword));
  }

  Future<void> cerrarSesion() => _repo.cerrarSesion();

  /// Borra el error visible (p. ej. al volver a escribir en un campo).
  void limpiarError() {
    if (state.error != null) state = state.copiarCon(limpiarError: true);
  }

  Future<bool> _correr(Future<Result<void>> Function() accion) async {
    state = const AuthEstado(cargando: true);
    final resultado = await accion();
    switch (resultado) {
      case Exito<void>():
        state = const AuthEstado();
        return true;
      case Fallo<void>(:final failure):
        state = AuthEstado(error: failure);
        return false;
    }
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthEstado>(
  AuthController.new,
);
