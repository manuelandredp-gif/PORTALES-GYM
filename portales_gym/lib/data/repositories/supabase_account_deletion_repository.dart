import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/repositories/account_deletion_repository.dart';

/// Llama a la Edge Function `eliminar-cuenta`: el cliente no borra nada por
/// sí mismo ni recibe credenciales de servicio. El token se toma de la sesión
/// en el momento de enviar, así que el comprobante nombra esa identidad aunque
/// la sesión cambie mientras se espera la respuesta.
class SupabaseAccountDeletionRepository implements AccountDeletionRepository {
  SupabaseAccountDeletionRepository(this.client);
  final SupabaseClient client;

  static const _uncertain = DatosInvalidos(
    'No pudimos confirmar si la cuenta se eliminó. Revisa tu conexión y vuelve a intentarlo; si ya se eliminó, no podrás volver a entrar.',
  );

  @override
  Future<Result<AccountDeletionReceipt>> deleteMyAccount(
    String confirmation, {
    required String expectedMemberId,
  }) async {
    // Identidad y token se leen juntos y sin esperas: el token va fijo en la
    // cabecera para que un cambio de sesión no firme la baja con otra cuenta.
    final session = client.auth.currentSession;
    final uid = session?.user.id;
    if (session == null || uid == null) return const Fallo(SesionNecesaria());
    if (uid != expectedMemberId) {
      return const Fallo(
        DatosInvalidos(
          'La sesión cambió antes de confirmar. No se eliminó ninguna cuenta.',
        ),
      );
    }
    if (confirmation != accountDeletionConfirmation) {
      return const Fallo(
        DatosInvalidos('Escribe ELIMINAR para confirmar la eliminación.'),
      );
    }
    try {
      final response = await client.functions
          .invoke(
            'eliminar-cuenta',
            headers: {'Authorization': 'Bearer ${session.accessToken}'},
            body: {'confirmation': confirmation},
          )
          .timeout(const Duration(seconds: 45));
      final data = response.data;
      if (data is Map && data['deleted'] == true) {
        return Exito(
          AccountDeletionReceipt(
            memberId: uid,
            photosRemoved: (data['photos_removed'] as num? ?? 0).toInt(),
          ),
        );
      }
      // Un 2xx sin confirmación no prueba que el servidor no actuara.
      return const Fallo(_uncertain);
    } on FunctionException catch (error) {
      final details = error.details;
      final message = details is Map ? details['error'] : null;
      return Fallo(switch (error.status) {
        401 => const SesionNecesaria(),
        400 ||
        403 ||
        404 ||
        502 when message is String => DatosInvalidos(message),
        _ => _uncertain,
      });
    } on Error {
      rethrow;
    } catch (_) {
      // Un timeout no prueba que el servidor no actuara: el reintento es idempotente.
      return const Fallo(_uncertain);
    }
  }
}
