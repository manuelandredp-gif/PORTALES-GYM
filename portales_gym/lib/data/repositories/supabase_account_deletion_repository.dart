import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/repositories/account_deletion_repository.dart';

/// Llama a la Edge Function `eliminar-cuenta`: el cliente no borra nada por
/// sí mismo ni recibe credenciales de servicio.
class SupabaseAccountDeletionRepository implements AccountDeletionRepository {
  SupabaseAccountDeletionRepository(this.client);
  final SupabaseClient client;

  @override
  Future<Result<int>> deleteMyAccount(String confirmation) async {
    if (client.auth.currentUser == null) return const Fallo(SesionNecesaria());
    if (confirmation != accountDeletionConfirmation) {
      return const Fallo(
        DatosInvalidos('Escribe ELIMINAR para confirmar la eliminación.'),
      );
    }
    try {
      final response = await client.functions
          .invoke('eliminar-cuenta', body: {'confirmation': confirmation})
          .timeout(const Duration(seconds: 45));
      final data = response.data;
      if (data is Map && data['deleted'] == true) {
        return Exito((data['photos_removed'] as num? ?? 0).toInt());
      }
      return const Fallo(
        DatosInvalidos('Respuesta inesperada. Tu cuenta no se modificó.'),
      );
    } on FunctionException catch (error) {
      final details = error.details;
      final message = details is Map ? details['error'] : null;
      return Fallo(switch (error.status) {
        401 => const SesionNecesaria(),
        400 || 403 || 404 || 502 when message is String => DatosInvalidos(
          message,
        ),
        _ => const DatosInvalidos(
          'No se pudo eliminar la cuenta. Inténtalo de nuevo más tarde.',
        ),
      });
    } on Error {
      rethrow;
    } catch (_) {
      // Un timeout no prueba que el servidor no actuara: el reintento es idempotente.
      return const Fallo(
        DatosInvalidos(
          'Sin respuesta del servidor. Revisa tu conexión y vuelve a intentarlo; si la cuenta ya se eliminó no podrás volver a entrar.',
        ),
      );
    }
  }
}
