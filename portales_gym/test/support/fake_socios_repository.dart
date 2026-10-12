import 'dart:async';

import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/socio_resumen.dart';
import 'package:portales_gym/core/repositories/socios_repository.dart';

/// Repositorio de socios falso para pruebas.
///
/// Por defecto responde de inmediato con [resultado]. En modo [manual] guarda un
/// [Completer] por llamada en [pendientes], para que la prueba controle el orden
/// en que se resuelven (p. ej. para verificar que una respuesta vieja no pisa a
/// una búsqueda más nueva).
class FakeSociosRepository implements SociosRepository {
  FakeSociosRepository({this.resultado, this.manual = false});

  /// Respuesta inmediata por defecto (si [manual] es false).
  Result<PaginaSocios>? resultado;

  /// Si es true, cada llamada devuelve un future que la prueba resuelve.
  final bool manual;

  final List<Completer<Result<PaginaSocios>>> pendientes = [];
  final List<String?> busquedas = [];
  final List<int> paginas = [];
  int llamadas = 0;

  @override
  Future<Result<PaginaSocios>> listarSocios({
    String? busqueda,
    int pagina = 0,
    int porPagina = 20,
  }) {
    llamadas++;
    busquedas.add(busqueda);
    paginas.add(pagina);

    if (manual) {
      final c = Completer<Result<PaginaSocios>>();
      pendientes.add(c);
      return c.future;
    }

    final base = resultado;
    if (base is Exito<PaginaSocios>) {
      // Refleja la página pedida (como lo haría el servidor), conservando
      // la lista y el total configurados.
      return Future.value(
        Exito<PaginaSocios>(
          PaginaSocios(
            socios: base.valor.socios,
            total: base.valor.total,
            pagina: pagina,
            porPagina: porPagina,
          ),
        ),
      );
    }

    return Future.value(
      base ??
          Exito<PaginaSocios>(
            PaginaSocios(
              socios: const [],
              total: 0,
              pagina: pagina,
              porPagina: porPagina,
            ),
          ),
    );
  }

  /// Atajo para construir una página de prueba.
  static Result<PaginaSocios> pagina(
    List<SocioResumen> socios, {
    int? total,
    int paginaNum = 0,
    int porPagina = 20,
  }) {
    return Exito<PaginaSocios>(
      PaginaSocios(
        socios: socios,
        total: total ?? socios.length,
        pagina: paginaNum,
        porPagina: porPagina,
      ),
    );
  }
}
