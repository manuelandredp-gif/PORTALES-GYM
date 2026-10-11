import 'failure.dart';

/// Resultado de una operación que puede fallar, sin lanzar excepciones.
///
/// Es un tipo sellado: o es [Exito] (con un valor) o [Fallo] (con un [Failure]).
/// Se usa con `switch` para obligar a manejar ambos casos.
sealed class Result<T> {
  const Result();

  /// Atajo para operaciones sin valor de retorno.
  static Exito<void> ok() => const Exito<void>(null);

  bool get esExito => this is Exito<T>;

  /// El valor si fue éxito; `null` si fue fallo.
  T? get valorOnull => switch (this) {
        Exito<T>(:final valor) => valor,
        Fallo<T>() => null,
      };

  /// El fallo si lo hubo; `null` si fue éxito.
  Failure? get falloOnull => switch (this) {
        Exito<T>() => null,
        Fallo<T>(:final failure) => failure,
      };
}

class Exito<T> extends Result<T> {
  const Exito(this.valor);
  final T valor;
}

class Fallo<T> extends Result<T> {
  const Fallo(this.failure);
  final Failure failure;
}
