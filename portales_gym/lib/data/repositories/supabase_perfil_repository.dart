import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/repositories/perfil_repository.dart';

/// Implementación de [PerfilRepository] con Supabase.
///
/// Lee el rol directamente de la tabla `profiles` (no del token), para que el
/// control de acceso del panel funcione aunque el hook del token aún no esté
/// activado. La propia fila del usuario siempre es visible por RLS.
class SupabasePerfilRepository implements PerfilRepository {
  SupabasePerfilRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<Result<String?>> miRol() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const Exito<String?>(null);

    try {
      final fila = await _client
          .from('profiles')
          .select('role')
          .eq('id', uid)
          .maybeSingle();
      return Exito<String?>(fila?['role'] as String?);
    } on PostgrestException catch (e) {
      return Fallo(FallaDesconocida(e.message));
    } on SocketException {
      return const Fallo(SinConexion());
    } on TimeoutException {
      return const Fallo(SinConexion());
    } catch (e) {
      return Fallo(FallaDesconocida(e.toString()));
    }
  }
}
