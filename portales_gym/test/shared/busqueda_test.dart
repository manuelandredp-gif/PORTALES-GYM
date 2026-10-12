import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/shared/utils/busqueda.dart';

void main() {
  group('Busqueda.patronIlikeSeguro', () {
    test('texto normal produce %texto%', () {
      expect(Busqueda.patronIlikeSeguro('Diego'), '%Diego%');
    });

    test('vacío o solo espacios → null (no filtra)', () {
      expect(Busqueda.patronIlikeSeguro(''), isNull);
      expect(Busqueda.patronIlikeSeguro('   '), isNull);
      expect(Busqueda.patronIlikeSeguro(null), isNull);
    });

    test('neutraliza caracteres especiales de PostgREST y LIKE', () {
      // El patrón se envuelve en % (comodín ilike), pero el CONTENIDO interno no
      // debe contener ningún carácter que rompa el filtro `or` o LIKE.
      final patron = Busqueda.patronIlikeSeguro('a,b)(c"*%_d');
      expect(patron, isNotNull);
      expect(patron!.startsWith('%'), isTrue);
      expect(patron.endsWith('%'), isTrue);
      final interior = patron.substring(1, patron.length - 1);
      for (final c in [',', '(', ')', '"', '*', '%', '_', r'\', ':']) {
        expect(
          interior.contains(c),
          isFalse,
          reason: 'el interior no debe contener "$c"',
        );
      }
    });

    test('un texto que es solo caracteres especiales → null', () {
      expect(Busqueda.patronIlikeSeguro(',,,'), isNull);
      expect(Busqueda.patronIlikeSeguro('%%%'), isNull);
    });
  });
}
