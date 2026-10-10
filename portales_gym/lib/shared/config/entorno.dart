/// Entornos en los que puede correr la app (ARQUITECTURA.md, sección 2.4).
enum Entorno {
  dev,
  prod;

  static Entorno desdeTexto(String valor) =>
      valor.toLowerCase() == 'prod' ? Entorno.prod : Entorno.dev;
}
