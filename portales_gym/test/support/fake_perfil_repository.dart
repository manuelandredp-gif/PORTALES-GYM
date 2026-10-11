import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/repositories/perfil_repository.dart';

/// Perfil falso para pruebas: devuelve el rol que se le configure.
class FakePerfilRepository implements PerfilRepository {
  FakePerfilRepository({this.resultado = const Exito<String?>('admin')});

  /// Lo que devolverá [miRol].
  Result<String?> resultado;

  int llamadas = 0;

  @override
  Future<Result<String?>> miRol() async {
    llamadas++;
    return resultado;
  }
}
