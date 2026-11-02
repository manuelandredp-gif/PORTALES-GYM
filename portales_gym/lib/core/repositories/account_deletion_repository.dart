import '../errors/result.dart';

/// Texto exacto que el socio escribe para confirmar; el servidor lo vuelve a exigir.
const accountDeletionConfirmation = 'ELIMINAR';

/// Resultado confirmado por el servidor para una cuenta concreta.
class AccountDeletionReceipt {
  const AccountDeletionReceipt({
    required this.memberId,
    required this.photosRemoved,
  });

  /// Identidad cuya sesión firmó la petición; puede no ser la sesión actual.
  final String memberId;
  final int photosRemoved;
}

/// Baja definitiva de la cuenta del socio con sesión (Edge `eliminar-cuenta`).
abstract interface class AccountDeletionRepository {
  /// [expectedMemberId] es la identidad que el socio confirmó en pantalla; si
  /// la sesión ya es otra, no se envía nada.
  Future<Result<AccountDeletionReceipt>> deleteMyAccount(
    String confirmation, {
    required String expectedMemberId,
  });
}
