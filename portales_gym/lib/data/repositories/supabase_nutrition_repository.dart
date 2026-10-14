import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/nutrition.dart';
import '../../core/repositories/nutrition_repository.dart';
import '../local/local_database.dart';

class SupabaseNutritionRepository implements NutritionRepository {
  SupabaseNutritionRepository(this.client, this.database);
  final SupabaseClient client;
  final LocalDatabase database;
  String get _uid => client.auth.currentUser?.id ?? '';
  @override
  Future<Result<NutritionPlan?>> loadPlan() async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      final value = await client
          .rpc('get_recipe_plan', params: {'p_member': uid})
          .timeout(const Duration(seconds: 12));
      if (_uid != uid) return const Fallo(SesionNecesaria());
      if (value == null) {
        await database.write(uid, 'nutrition', {'empty': true});
        return const Exito(null);
      }
      final json = Map<String, dynamic>.from(value as Map);
      await database.write(uid, 'nutrition', json);
      return Exito(NutritionPlan.fromJson(json));
    } on PostgrestException catch (error) {
      return Fallo(_failure(error));
    } catch (_) {
      final cached = await database.read(uid, 'nutrition');
      if (_uid != uid) return const Fallo(SesionNecesaria());
      if (cached == null) return const Fallo(SinConexion());
      return Exito(
        cached['empty'] == true ? null : NutritionPlan.fromJson(cached),
      );
    }
  }

  @override
  Future<Result<void>> generatePlan() => _write('generate_recipe_plan', {});
  @override
  Future<Result<void>> substitute(String mealId, String recipeId) =>
      _write('substitute_recipe', {'p_meal': mealId, 'p_recipe': recipeId});
  Future<Result<void>> _write(String rpc, Map<String, Object?> params) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      await client
          .rpc(rpc, params: {...params, 'p_member': uid})
          .timeout(const Duration(seconds: 20));
      return _uid == uid ? Result.ok() : const Fallo(SesionNecesaria());
    } on PostgrestException catch (error) {
      return Fallo(
        DatosInvalidos(
          error.code == '22023'
              ? error.message
              : error.code == 'PGRST202'
              ? 'El servicio de alimentación todavía no está habilitado en tu gimnasio.'
              : 'No se pudo preparar el plan. Revisa tu acceso y vuelve a intentarlo.',
        ),
      );
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<List<Recipe>>> recommendations(String mealType) async {
    try {
      final rows = await client
          .rpc(
            'recommend_recipes',
            params: {'p_member': _uid, 'p_type': mealType},
          )
          .timeout(const Duration(seconds: 12));
      return Exito(
        (rows as List)
            .map(
              (row) => Recipe.fromJson(Map<String, dynamic>.from(row as Map)),
            )
            .toList(),
      );
    } on PostgrestException catch (error) {
      return Fallo(_failure(error));
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<List<Recipe>>> catalog() async {
    try {
      final rows = await client
          .from('recipe_nutrients')
          .select()
          .eq('nutrients_complete', true)
          .order('name')
          .timeout(const Duration(seconds: 12));
      return Exito(rows.map(Recipe.fromJson).toList());
    } on PostgrestException catch (error) {
      return Fallo(_failure(error));
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  @override
  Future<Result<Recipe>> recipe(String id) async {
    try {
      final row = await client
          .rpc('get_recipe', params: {'p_recipe': id})
          .timeout(const Duration(seconds: 12));
      if (row == null) {
        return const Fallo(DatosInvalidos('Receta no disponible.'));
      }
      return Exito(Recipe.fromJson(Map<String, dynamic>.from(row as Map)));
    } on PostgrestException catch (error) {
      return Fallo(_failure(error));
    } catch (_) {
      return const Fallo(SinConexion());
    }
  }

  Failure _failure(PostgrestException error) => switch (error.code) {
    'PGRST202' || 'PGRST205' => const DatosInvalidos(
      'El servicio de alimentación todavía no está habilitado en tu gimnasio.',
    ),
    '42501' => const DatosInvalidos(
      'No pudimos autorizar esta consulta. Revisa tu sesión y tu membresía.',
    ),
    '22023' => DatosInvalidos(error.message),
    _ => const FallaDesconocida(),
  };
}
