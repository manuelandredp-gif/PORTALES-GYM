import '../../core/repositories/recipe_editing_repository.dart';

import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/repositories/admin_nutrition_repository.dart';

/// Implementación con Supabase. Lee la biblioteca global de recetas
/// (`recipe_nutrients`), el estado por gimnasio (`gym_recipe_settings`), las
/// políticas activas y la política elegida; escribe vía RPC (owner/admin).
class SupabaseAdminNutritionRepository
    implements AdminNutritionRepository, RecipeEditingRepository {
  SupabaseAdminNutritionRepository(this._client);

  final SupabaseClient _client;

  /// El servidor corta cada respuesta en 1000 filas (`max_rows`); el catálogo
  /// tiene más, así que se pide por páginas hasta la última.
  static Future<List<Map<String, dynamic>>> _allPages(
    Future<List<Map<String, dynamic>>> Function(int from, int to) page,
  ) async {
    const size = 1000;
    final rows = <Map<String, dynamic>>[];
    for (var from = 0; ; from += size) {
      final chunk = await page(from, from + size - 1);
      rows.addAll(chunk);
      if (chunk.length < size) return rows;
    }
  }

  @override
  Future<Result<NutricionAdminDatos>> cargar() async {
    // Captura la cuenta actual; si cambia durante los awaits, se descarta el
    // resultado para no mezclar los ajustes del gimnasio anterior.
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const Fallo(SesionNecesaria());
    try {
      final recetasRaw = await _allPages(
        (from, to) => _client
            .from('recipe_nutrients')
            .select(
              'id,name,meal_types,kcal,protein_g,carbs_g,fat_g,nutrients_complete',
            )
            .order('name')
            .order('id')
            .range(from, to),
      );
      if (_client.auth.currentUser?.id != uid) {
        return const Fallo(SesionNecesaria());
      }
      // Ajustes por gimnasio (RLS lo limita al gimnasio del usuario).
      final ajustes = await _allPages(
        (from, to) => _client
            .from('gym_recipe_settings')
            .select('recipe_id,enabled')
            .order('recipe_id')
            .range(from, to),
      );
      if (_client.auth.currentUser?.id != uid) {
        return const Fallo(SesionNecesaria());
      }
      final deshabilitadas = <String>{
        for (final a in ajustes)
          if (a['enabled'] == false) a['recipe_id'] as String,
      };
      final List<Map<String, dynamic>> politicasRaw = await _client
          .from('nutrition_policies')
          .select('id,label,version')
          .eq('active', true)
          .order('label');
      if (_client.auth.currentUser?.id != uid) {
        return const Fallo(SesionNecesaria());
      }
      final actual = await _client
          .from('gym_nutrition_settings')
          .select('policy_id')
          .maybeSingle();

      final recetas = [
        for (final r in recetasRaw)
          RecetaGimnasio(
            id: r['id'] as String,
            nombre: (r['name'] as String?) ?? 'Receta',
            tiposComida: _tipos(r['meal_types']),
            kcal: (r['kcal'] as num?) ?? 0,
            proteinaG: (r['protein_g'] as num?) ?? 0,
            carbohidratosG: (r['carbs_g'] as num?) ?? 0,
            grasaG: (r['fat_g'] as num?) ?? 0,
            nutrientesCompletos: (r['nutrients_complete'] as bool?) ?? false,
            // Por defecto habilitada salvo que el gimnasio la haya apagado.
            habilitada: !deshabilitadas.contains(r['id'] as String),
          ),
      ];
      final politicas = [
        for (final p in politicasRaw)
          PoliticaNutricion(
            id: p['id'] as String,
            etiqueta: (p['label'] as String?) ?? (p['id'] as String),
            version: (p['version'] as num?)?.toInt() ?? 1,
          ),
      ];

      // Si la cuenta cambió mientras se cargaba, no entregues estos datos.
      if (_client.auth.currentUser?.id != uid) {
        return const Fallo(SesionNecesaria());
      }
      return Exito(
        NutricionAdminDatos(
          politicas: politicas,
          politicaActual: actual?['policy_id'] as String?,
          recetas: recetas,
        ),
      );
    } on PostgrestException catch (e) {
      return Fallo(_mapear(e));
    } on SocketException {
      return const Fallo(SinConexion());
    } on TimeoutException {
      return const Fallo(SinConexion());
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<void>> habilitarReceta(
    String recetaId, {
    required bool habilitada,
  }) {
    return _rpc('admin_recipe_setting', {
      'p_recipe': recetaId,
      'p_enabled': habilitada,
    });
  }

  @override
  Future<Result<void>> fijarPolitica(String politicaId) {
    return _rpc('admin_set_nutrition_policy', {'p_policy': politicaId});
  }

  Future<Result<void>> _rpc(String name, Map<String, Object?> params) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const Fallo(SesionNecesaria());
    try {
      await _client
          .rpc(name, params: params)
          .timeout(const Duration(seconds: 15));
      if (_client.auth.currentUser?.id != uid) {
        return const Fallo(SesionNecesaria());
      }
      return Result.ok();
    } on PostgrestException catch (e) {
      return Fallo(_mapear(e));
    } on SocketException {
      return const Fallo(SinConexion());
    } on TimeoutException {
      return const Fallo(SinConexion());
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> editor(String? id) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const Fallo(SesionNecesaria());
    try {
      final foods = await _client
          .from('food_library')
          .select('id,name')
          .eq('ingredient_reviewed', true)
          .order('name')
          .timeout(const Duration(seconds: 12));
      final recipe = id == null
          ? null
          : await _client
                .rpc('recipe_with_ingredients', params: {'p_recipe': id})
                .timeout(const Duration(seconds: 12));
      if (_client.auth.currentUser?.id != uid) {
        return const Fallo(SesionNecesaria());
      }
      return Exito({'foods': foods, 'recipe': recipe});
    } on PostgrestException catch (e) {
      return Fallo(_mapear(e));
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<void>> saveRecipe(String? id, Map<String, Object?> data) =>
      _rpc('admin_upsert_recipe', {'p_recipe': id, 'p_data': data});

  /// Convierte el array JSON `meal_types` (dinámico) a una lista de textos.
  static List<String> _tipos(Object? valor) {
    if (valor is List) {
      return [for (final e in valor) '$e'];
    }
    return const [];
  }

  Failure _mapear(PostgrestException e) {
    if (e.code == 'PGRST202') {
      return const DatosInvalidos(
        'El editor de recetas aún no está habilitado en tu gimnasio.',
      );
    }
    if (e.code == '42501') {
      return const DatosInvalidos('No tienes permiso para esta operación.');
    }
    if (e.code == '22023') {
      return DatosInvalidos(e.message);
    }
    return const SinConexion();
  }
}
