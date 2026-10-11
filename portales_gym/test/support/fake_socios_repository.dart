import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/socio_resumen.dart';
import 'package:portales_gym/core/repositories/socios_repository.dart';

/// Repositorio de socios falso para pruebas: devuelve lo que se le configure y
/// recuerda la última búsqueda recibida.
class FakeSociosRepository implements SociosRepository {
  FakeSociosRepository({this.resultado = const Exito<List<SocioResumen>>([])});

  Result<List<SocioResumen>> resultado;

  int llamadas = 0;
  String? ultimaBusqueda;

  @override
  Future<Result<List<SocioResumen>>> listarSocios({String? busqueda}) async {
    llamadas++;
    ultimaBusqueda = busqueda;
    return resultado;
  }
}
