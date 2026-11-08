import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/notification_preferences.dart';
import '../../core/repositories/notification_repository.dart';

class SupabaseNotificationRepository implements NotificationRepository {
  SupabaseNotificationRepository(this.client);
  final SupabaseClient client;

  Future<Result<T>> _call<T>(
    String member,
    Future<T> Function() operation,
  ) async {
    if (client.auth.currentUser?.id != member) {
      return const Fallo(SesionNecesaria());
    }
    try {
      final value = await operation().timeout(const Duration(seconds: 12));
      if (client.auth.currentUser?.id != member) {
        return const Fallo(SesionNecesaria());
      }
      return Exito(value);
    } on PostgrestException {
      return const Fallo(
        DatosInvalidos(
          'No se pudieron confirmar los cambios. Reintenta más tarde.',
        ),
      );
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<NotificationPreferences>> load(String member) => _call(
    member,
    () async => NotificationPreferences.fromJson(
      Map<String, dynamic>.from(
        await client.rpc(
          'get_my_notification_preferences',
          params: {'p_member': member},
        ) as Map,
      ),
    ),
  );

  @override
  Future<Result<NotificationPreferences>> save(
    String member,
    NotificationPreferences preferences,
  ) {
    if (!preferences.valid) {
      return Future.value(
        const Fallo(
          DatosInvalidos(
            'Revisa las horas y elige al menos un día para los recordatorios.',
          ),
        ),
      );
    }
    return _call(
      member,
      () async => NotificationPreferences.fromJson(
        Map<String, dynamic>.from(
          await client.rpc(
            'save_my_notification_preferences',
            params: {'p_member': member, 'p_values': preferences.toJson()},
          ) as Map,
        ),
      ),
    );
  }

  @override
  Future<bool> available() async {
    try {
      final response = await client.functions
          .invoke('enviar-push', body: {'action': 'status'})
          .timeout(const Duration(seconds: 12));
      return response.status == 200 &&
          response.data is Map &&
          (response.data as Map)['available'] == true;
    } catch (_) {
      // Availability is informational; a false result never confirms delivery.
      return false;
    }
  }

  @override
  Future<Result<void>> register(
    String member,
    String token,
    String platform,
    String installation,
  ) => _call(member, () async {
    await client.rpc(
      'register_my_push_token',
      params: {
        'p_member': member,
        'p_token': token,
        'p_platform': platform,
        'p_installation_id': installation,
      },
    );
  });

  @override
  Future<Result<void>> unregister(String member, String installation) =>
      _call(member, () async {
        await client.rpc(
          'unregister_my_push_token',
          params: {'p_member': member, 'p_installation_id': installation},
        );
      });
}
