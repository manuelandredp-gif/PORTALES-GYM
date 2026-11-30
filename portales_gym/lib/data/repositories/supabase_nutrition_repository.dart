import 'dart:async';

import '../../core/repositories/nutrition_extras_repository.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';
import '../../core/models/achievement.dart';
import '../../core/models/nutrition.dart';
import '../../core/models/pantry.dart';
import '../../core/models/meal_extra.dart';
import '../../core/repositories/nutrition_repository.dart';
import '../local/local_database.dart';
import '../services/recipe_catalog_loader.dart';
import 'supabase_achievement_repository.dart';

part 'supabase_nutrition_extras.dart';

class SupabaseNutritionRepository
    with _NutritionExtras
    implements NutritionRepository, NutritionExtrasRepository {
  SupabaseNutritionRepository(this.client, this.database, {this.gymId});
  @override
  final String? gymId;
  @override
  String _scopeFor(String uid) => gymId == null ? uid : '$uid:$gymId';
  @override
  final SupabaseClient client;
  @override
  final LocalDatabase database;
  @override
  String get _uid => client.auth.currentUser?.id ?? '';
  @override
  Future<Result<NutritionPlan?>> loadPlan() async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      Object? value;
      try {
        value = await client
            .rpc('get_weekly_nutrition', params: {'p_member': uid})
            .timeout(const Duration(seconds: 12));
      } on PostgrestException catch (e) {
        if (e.code != 'PGRST202') rethrow;
        value = await client
            .rpc('get_recipe_plan', params: {'p_member': uid})
            .timeout(const Duration(seconds: 12));
      }
      if (_uid != uid) return const Fallo(SesionNecesaria());
      if (value == null) {
        await database.write(_scopeFor(uid), 'nutrition', {'empty': true});
        return const Exito(null);
      }
      final json = Map<String, dynamic>.from(value as Map);
      if (gymId != null && json['gym_id'] != gymId) {
        return const Fallo(SesionNecesaria());
      }
      final plan = _readPlan(json);
      await database.write(
        _scopeFor(uid),
        'nutrition',
        plan == null ? {'empty': true} : json,
      );
      return Exito(plan);
    } on PostgrestException catch (error) {
      return Fallo(_failure(error));
    } catch (_) {
      final cached = await database.read(_scopeFor(uid), 'nutrition');
      if (_uid != uid) return const Fallo(SesionNecesaria());
      if (cached == null) return const Fallo(SinConexion());
      return Exito(_readPlan(cached));
    }
  }

  @override
  Future<NutritionPlan?> cachedPlan() async {
    final uid = _uid;
    if (uid.isEmpty) return null;
    try {
      final cached = await database.read(_scopeFor(uid), 'nutrition');
      if (_uid != uid || cached == null) return null;
      return _readPlan(cached);
    } catch (_) {
      return null;
    }
  }

  NutritionPlan? _readPlan(Map<String, dynamic> json) {
    if (json['empty'] == true || (gymId != null && json['gym_id'] != gymId)) {
      return null;
    }
    final calculation = json['calculation'];
    if (calculation is Map && calculation['floor_applied'] == true) {
      final expenditure = calculation['tdee'];
      final target = json['kcal_target'];
      if (expenditure is num && target is num && target >= expenditure) {
        return null;
      }
    }
    return NutritionPlan.fromJson(json);
  }

  @override
  Future<Result<void>> generatePlan() => _write('generate_recipe_plan', {});
  @override
  Future<Result<void>> substitute({
    required String planId,
    required String mealId,
    required String currentRecipeId,
    required String recipeId,
    required DateTime date,
  }) => _write('substitute_current_plan_recipe', {
    'p_plan': planId,
    'p_meal': mealId,
    'p_current_recipe': currentRecipeId,
    'p_recipe': recipeId,
    'p_date': nutritionDateKey(date),
  });
  @override
  Future<Result<void>> _write(String rpc, Map<String, Object?> params) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      await client
          .rpc(rpc, params: {...params, 'p_member': uid})
          .timeout(const Duration(seconds: 20));
      if (_uid != uid) return const Fallo(SesionNecesaria());
      await database.invalidateNutritionForMember(
        uid,
        weightsChanged: rpc == 'record_member_weight',
      );
      return Result.ok();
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
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      final rows = await client
          .rpc(
            'recommend_recipes',
            params: {'p_member': uid, 'p_type': mealType},
          )
          .timeout(const Duration(seconds: 12));
      if (_uid != uid) return const Fallo(SesionNecesaria());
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
  Future<List<Recipe>?> cachedCatalog() async {
    final uid = _uid;
    if (uid.isEmpty) return null;
    try {
      final cached = await database.read(_scopeFor(uid), 'recipe_catalog');
      if (_uid != uid || cached == null) return null;
      final rows = (cached['rows'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      if (gymId != null &&
          rows.any((r) => r['gym_id'] != null && r['gym_id'] != gymId)) {
        return null;
      }
      return rows.map(Recipe.fromJson).toList();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Result<List<Recipe>>> catalog() async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      final rows = await RecipeCatalogLoader(
        // Páginas grandes: 3 consultas en paralelo en vez de 26 en 7 tandas.
        pageSize: 500,
        isCurrentSession: () => _uid == uid,
        fetch: (page) async {
          final payload = await client
              .rpc(
                'recipe_catalog_page',
                params: {'p_page': page, 'p_size': 500},
              )
              .timeout(const Duration(seconds: 12));
          final data = Map<String, dynamic>.from(payload as Map);
          return (
            total: (data['total'] as num).toInt(),
            rows: (data['recipes'] as List)
                .map((row) => Map<String, dynamic>.from(row as Map))
                .toList(),
          );
        },
      ).load();
      if (_uid != uid) return const Fallo(SesionNecesaria());
      if (gymId != null &&
          rows.any((r) => r['gym_id'] != null && r['gym_id'] != gymId)) {
        return const Fallo(SesionNecesaria());
      }
      await database.write(_scopeFor(uid), 'recipe_catalog', {'rows': rows});
      return Exito(rows.map(Recipe.fromJson).toList());
    } on PostgrestException catch (error) {
      return Fallo(_failure(error));
    } catch (_) {
      final cached = await database.read(_scopeFor(uid), 'recipe_catalog');
      if (_uid != uid) return const Fallo(SesionNecesaria());
      return cached == null
          ? const Fallo(SinConexion())
          : Exito(
              (cached['rows'] as List)
                  .map(
                    (e) => Recipe.fromJson(Map<String, dynamic>.from(e as Map)),
                  )
                  .toList(),
            );
    }
  }

  @override
  Future<Result<Recipe>> recipe(String id) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      final row = await client
          .rpc('get_recipe', params: {'p_recipe': id})
          .timeout(const Duration(seconds: 12));
      if (row == null) {
        return const Fallo(DatosInvalidos('Receta no disponible.'));
      }
      if (_uid != uid) return const Fallo(SesionNecesaria());
      final json = Map<String, dynamic>.from(row as Map);
      if (gymId != null && json['gym_id'] != null && json['gym_id'] != gymId) {
        return const Fallo(SesionNecesaria());
      }
      await database.write(_scopeFor(uid), 'recipe:$id', json);
      unawaited(
        SupabaseAchievementRepository(client).recordEvent(
          memberId: uid,
          event: AchievementEvent.recipeViewed,
          recipeId: id,
        ),
      );
      return Exito(Recipe.fromJson(json));
    } on PostgrestException catch (error) {
      return Fallo(_failure(error));
    } catch (_) {
      final cached = await database.read(_scopeFor(uid), 'recipe:$id');
      if (_uid != uid) return const Fallo(SesionNecesaria());
      return cached == null
          ? const Fallo(SinConexion())
          : Exito(Recipe.fromJson(cached));
    }
  }

  @override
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
