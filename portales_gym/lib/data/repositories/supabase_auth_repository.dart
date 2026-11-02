import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/repositories/auth_repository.dart';

/// Implementación de [AuthRepository] con Supabase Auth.
///
/// Traduce las [AuthException] y errores de red a [Failure] del negocio; nunca
/// deja escapar una excepción hacia la UI.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client, {this.recoveryRedirect});

  final SupabaseClient _client;
  final String? recoveryRedirect;

  GoTrueClient get _auth => _client.auth;
  @override
  String? get userId => _auth.currentUser?.id;

  @override
  String? get correoActual => _auth.currentUser?.email;

  @override
  bool get haySesion => _auth.currentSession != null;

  @override
  Stream<bool> get cambiosSesion =>
      _auth.onAuthStateChange.map((estado) => estado.session != null);

  @override
  Future<Result<void>> iniciarSesion({
    required String correo,
    required String password,
  }) {
    return _ejecutar(() async {
      await _auth.signInWithPassword(email: correo.trim(), password: password);
    });
  }

  @override
  Future<Result<void>> cerrarSesion() {
    return _ejecutar(() async => _auth.signOut());
  }

  @override
  Future<Result<void>> enviarCorreoRecuperacion(String correo) {
    return _ejecutar(
      () async => _auth.resetPasswordForEmail(
        correo.trim(),
        redirectTo: recoveryRedirect,
      ),
    );
  }

  @override
  Future<Result<void>> definirNuevaPassword(String nuevaPassword) {
    return _ejecutar(() async {
      await _auth.updateUser(UserAttributes(password: nuevaPassword));
    });
  }

  /// Corre [accion] y convierte cualquier excepción en un [Failure].
  Future<Result<void>> _ejecutar(Future<void> Function() accion) async {
    try {
      await accion();
      return Result.ok();
    } on AuthException catch (e) {
      return Fallo(_traducir(e));
    } on SocketException {
      return const Fallo(SinConexion());
    } on TimeoutException {
      return const Fallo(SinConexion());
    } on http.ClientException {
      return const Fallo(SinConexion());
    } catch (e) {
      return Fallo(FallaDesconocida(e.toString()));
    }
  }

  /// Mapea el error de Supabase al [Failure] correspondiente.
  Failure _traducir(AuthException e) {
    if (e is AuthRetryableFetchException) return const SinConexion();
    final codigo = e.code;
    final mensaje = e.message.toLowerCase();

    if (codigo == 'invalid_credentials' ||
        mensaje.contains('invalid login credentials')) {
      return const CredencialesInvalidas();
    }
    if (codigo == 'email_not_confirmed' ||
        mensaje.contains('email not confirmed')) {
      return const CorreoNoVerificado();
    }
    if (codigo == 'over_request_rate_limit' ||
        e.statusCode == '429' ||
        mensaje.contains('rate limit')) {
      return const DemasiadosIntentos();
    }
    return FallaDesconocida(e.message);
  }
}
