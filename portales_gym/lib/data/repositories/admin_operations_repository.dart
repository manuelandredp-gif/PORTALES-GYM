import 'package:supabase_flutter/supabase_flutter.dart';

import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';

class AdminOperationsRepository {
  AdminOperationsRepository(this.client);
  final SupabaseClient client;
  Future<Result<List<Map<String, dynamic>>>> machineExercises(
    String machineId,
  ) async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) return const Fallo(SesionNecesaria());
    try {
      final Object? rows = await client.rpc(
        'admin_machine_exercise_options',
        params: {'p_machine': machineId},
      );
      if (client.auth.currentUser?.id != uid) {
        return const Fallo(SesionNecesaria());
      }
      return Exito((rows as List).cast<Map<String, dynamic>>());
    } catch (_) {
      return const Fallo(
        DatosInvalidos(
          'No se pudieron consultar los ejercicios de esta máquina.',
        ),
      );
    }
  }

  Future<Result<String>> uploadVideo(Uint8List bytes) async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) return const Fallo(SesionNecesaria());
    if (bytes.length < 12 ||
        bytes.length > 20971520 ||
        String.fromCharCodes(bytes.sublist(4, 8)) != 'ftyp') {
      return const Fallo(
        DatosInvalidos('Selecciona un MP4 válido de hasta 20 MB.'),
      );
    }
    try {
      final profile = await client
          .from('profiles')
          .select('gym_id,role')
          .eq('id', uid)
          .single();
      if (!['admin', 'owner'].contains(profile['role'])) {
        return const Fallo(
          DatosInvalidos('Solo administración puede subir videos.'),
        );
      }
      final path = '${profile['gym_id']}/${const Uuid().v4()}.mp4';
      await client.storage
          .from('machine-videos')
          .uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(contentType: 'video/mp4'),
          );
      if (client.auth.currentUser?.id != uid) {
        return const Fallo(SesionNecesaria());
      }
      return Exito(client.storage.from('machine-videos').getPublicUrl(path));
    } catch (_) {
      return const Fallo(
        DatosInvalidos(
          'No se pudo subir el video. Revisa conexión, permisos y formato.',
        ),
      );
    }
  }

  /// Lista hasta 100 filas de [table]. Ordena por [orderBy] (por defecto
  /// `created_at`); pásalo como `null` para tablas/vistas que no tengan esa
  /// columna (p. ej. vistas de nutrientes o políticas), evitando un error de
  /// "columna inexistente".
  Future<Result<List<Map<String, dynamic>>>> list(
    String table, {
    String? memberId,
    String? orderBy = 'created_at',
    bool ascending = false,
  }) async {
    try {
      var query = client.from(table).select();
      if (memberId != null) {
        query = query.eq(table == 'profiles' ? 'id' : 'member_id', memberId);
      }
      final ordenada = orderBy == null
          ? query
          : query.order(orderBy, ascending: ascending);
      return Exito(await ordenada.limit(100));
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  Future<Result<void>> call(String name, Map<String, Object?> params) async {
    try {
      await client.rpc(name, params: params);
      return Result.ok();
    } on PostgrestException catch (e) {
      return Fallo(
        DatosInvalidos(
          e.code == '22023'
              ? e.message
              : e.code == '23505'
              ? 'Este código ya existe.'
              : 'Operación no autorizada o datos inválidos.',
        ),
      );
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  /// Código de entrada vigente para la pantalla de recepción.
  Future<Result<Map<String, dynamic>>> entranceCode() async {
    try {
      final value = await client.rpc('admin_entrance_code');
      return Exito(Map<String, dynamic>.from(value as Map));
    } on PostgrestException {
      return const Fallo(
        DatosInvalidos(
          'Solo la administración puede ver el código de entrada.',
        ),
      );
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  Future<Result<void>> invite(Map<String, Object?> params) async {
    try {
      final response = await client.functions.invoke(
        'alta-socio',
        body: params,
      );
      return response.status == 200
          ? Result.ok()
          : const Fallo(DatosInvalidos('No se pudo crear el socio.'));
    } on FunctionException catch (error) {
      // La función responde en español qué pasó (límite, datos, permisos).
      final details = error.details;
      final message = details is Map ? details['error'] : null;
      return Fallo(
        DatosInvalidos(
          message is String && message.isNotEmpty
              ? message
              : 'No se pudo crear el socio.',
        ),
      );
    } catch (_) {
      return const Fallo(
        DatosInvalidos(
          'No se pudo completar el alta. Comprueba que la función esté configurada.',
        ),
      );
    }
  }
}
