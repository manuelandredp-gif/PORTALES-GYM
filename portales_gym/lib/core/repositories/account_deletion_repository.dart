import '../errors/result.dart';

/// Texto exacto que el socio escribe para confirmar; el servidor lo vuelve a exigir.
const accountDeletionConfirmation = 'ELIMINAR';

/// Baja definitiva de la cuenta del socio con sesión (Edge `eliminar-cuenta`).
abstract interface class AccountDeletionRepository {
  /// Devuelve el número de fotos borradas del Storage.
  Future<Result<int>> deleteMyAccount(String confirmation);
}
