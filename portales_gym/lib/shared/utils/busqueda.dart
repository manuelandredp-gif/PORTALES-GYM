/// Utilidades para construir búsquedas seguras contra PostgREST/Supabase.
abstract final class Busqueda {
  /// Caracteres con significado especial en el filtro `or=(...)` de PostgREST
  /// (`,` `(` `)` `"` `*` `:` `\`) y comodines de LIKE (`%` `_`).
  static final _especiales = RegExp(r'''[,()"*:\\%_]''');

  /// Construye un patrón `ilike` seguro (`%texto%`) a partir de lo que escribe
  /// el usuario, o `null` si no hay nada que filtrar.
  ///
  /// Reemplaza los caracteres especiales por espacios para que una coma, comilla
  /// o paréntesis no rompan el filtro del servidor ni permitan inyección. El
  /// resultado nunca contiene esos caracteres, así que es seguro interpolarlo.
  static String? patronIlikeSeguro(String? entrada) {
    final texto = entrada?.trim() ?? '';
    if (texto.isEmpty) return null;
    final limpio = texto.replaceAll(_especiales, ' ').trim();
    if (limpio.isEmpty) return null;
    return '%$limpio%';
  }
}
