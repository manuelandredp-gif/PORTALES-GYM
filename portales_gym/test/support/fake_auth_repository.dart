import 'dart:async';

import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/repositories/auth_repository.dart';

/// Repositorio de autenticación falso para pruebas: no toca Supabase.
/// Se configura qué debe devolver cada acción con [siguienteResultado].
class FakeAuthRepository implements AuthRepository {
  @override
  String? get userId => _haySesion ? 'member-a' : null;
  FakeAuthRepository({
    this.siguienteResultado = const Exito<void>(null),
    bool sesionInicial = false,
    this.correoActual,
  }) : _haySesion = sesionInicial;

  /// Lo que devolverá la próxima llamada a cualquier acción.
  Result<void> siguienteResultado;

  bool _haySesion;
  final _cambios = StreamController<bool>.broadcast();

  // Registro de llamadas, por si una prueba quiere verificarlas.
  int llamadasIniciarSesion = 0;
  String? ultimoCorreo;

  @override
  String? correoActual;

  @override
  bool get haySesion => _haySesion;

  @override
  Stream<bool> get cambiosSesion => _cambios.stream;

  @override
  Future<Result<void>> iniciarSesion({
    required String correo,
    required String password,
  }) async {
    llamadasIniciarSesion++;
    ultimoCorreo = correo;
    if (siguienteResultado.esExito) {
      _haySesion = true;
      correoActual = correo;
      _cambios.add(true);
    }
    return siguienteResultado;
  }

  @override
  Future<Result<void>> cerrarSesion() async {
    _haySesion = false;
    _cambios.add(false);
    return Result.ok();
  }

  @override
  Future<Result<void>> enviarCorreoRecuperacion(String correo) async =>
      siguienteResultado;

  @override
  Future<Result<void>> definirNuevaPassword(String nuevaPassword) async =>
      siguienteResultado;

  void dispose() => _cambios.close();
}
