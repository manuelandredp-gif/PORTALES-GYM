part of 'supabase_nutrition_repository.dart';

mixin _NutritionExtras implements NutritionExtrasRepository {
  SupabaseClient get client;
  LocalDatabase get database;
  String get _uid;
  String? get gymId;
  String _scopeFor(String uid);
  Future<Result<void>> _write(String rpc, Map<String, Object?> params);
  Failure _failure(PostgrestException error);
  @override
  Future<Result<List<ExtraFood>>> extraFoods() async {
    final result = await _cachedRows(
      'extra_foods_v1',
      () async => (await client.rpc(
        'get_recipe_extra_foods',
        params: {'p_member': _uid},
      ) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
    );
    if (result.falloOnull != null) return Fallo(result.falloOnull!);
    return Exito(result.valorOnull!.map(ExtraFood.fromJson).toList());
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> mealExtras(
    String weekStart,
  ) async {
    final result = await _cachedRows(
      'meal_extras:$weekStart',
      () async => (await client.rpc(
        'get_member_meal_extras',
        params: {'p_member': _uid, 'p_week_start': weekStart},
      ) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
    );
    if (!result.esExito) return result;
    try {
      for (final row in result.valorOnull!) {
        MealExtra.fromJson(row);
      }
    } catch (_) {
      return const Fallo(
        DatosInvalidos('No pudimos comprobar el cálculo de tus añadidos.'),
      );
    }
    return result;
  }

  @override
  Future<Result<void>> saveMealExtras({
    required String planId,
    required String date,
    required String mealId,
    required String recipeId,
    required List<MealExtra> extras,
  }) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      final rows =
          (await client
                      .rpc(
                        'set_member_meal_extras',
                        params: {
                          'p_member': uid,
                          'p_plan': planId,
                          'p_date': date,
                          'p_meal': mealId,
                          'p_recipe': recipeId,
                          'p_extras': extras
                              .map((e) => e.toWriteJson())
                              .toList(),
                        },
                      )
                      .timeout(const Duration(seconds: 20))
                  as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
      if (_uid != uid ||
          gymId != null && rows.any((row) => row['gym_id'] != gymId)) {
        return const Fallo(SesionNecesaria());
      }
      for (final row in rows) {
        MealExtra.fromJson(row);
      }
      final week = nutritionDateKey(nutritionWeekStart(DateTime.parse(date)));
      await database.write(_scopeFor(uid), 'meal_extras:$week', {'rows': rows});
      return _uid == uid ? Result.ok() : const Fallo(SesionNecesaria());
    } on PostgrestException catch (error) {
      return Fallo(_failure(error));
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> foods() =>
      _cachedRows('pantry_foods_v2', () async {
        final result = <Map<String, dynamic>>[];
        final seen = <String>{};
        for (var offset = 0; offset < 10000; offset += 250) {
          final page = await client
              .from('food_library')
              .select('id,name,food_group,allergens')
              .order('food_group')
              .order('name')
              .order('id')
              .range(offset, offset + 249);
          for (final food in page) {
            if (!seen.add(food['id'] as String)) {
              throw const FormatException('Duplicate pantry food');
            }
            result.add(food);
          }
          if (page.length < 250) return result;
        }
        throw const FormatException('Incomplete pantry catalog');
      });
  @override
  Future<Result<PantrySelection>> loadPantry() async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      final value = Map<String, dynamic>.from(
        await client
                .rpc('get_member_pantry', params: {'p_member': uid})
                .timeout(const Duration(seconds: 12))
            as Map,
      );
      if (_uid != uid || gymId != null && value['gym_id'] != gymId) {
        return const Fallo(SesionNecesaria());
      }
      await database.write(_scopeFor(uid), 'pantry_selection', value);
      return Exito(PantrySelection.fromJson(value));
    } on PostgrestException catch (error) {
      return Fallo(_failure(error));
    } catch (_) {
      final cached = await database.read(_scopeFor(uid), 'pantry_selection');
      if (_uid != uid) return const Fallo(SesionNecesaria());
      return cached == null
          ? const Fallo(SinConexion())
          : Exito(PantrySelection.fromJson(cached));
    }
  }

  @override
  Future<Result<void>> savePantry(PantrySelection selection) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    final result = await _write('update_member_pantry', {
      'p_food_ids': selection.foodIds.toList(),
      'p_strict': selection.strict,
      'p_expected_gym': gymId,
    });
    if (_uid != uid) return const Fallo(SesionNecesaria());
    if (result.esExito) {
      try {
        await database.write(_scopeFor(uid), 'pantry_selection', {
          'food_ids': selection.foodIds.toList(),
          'strict': selection.strict,
        });
      } catch (_) {
        return const Fallo(NoSePudoGuardar());
      }
    }
    return result;
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> weights() =>
      _cachedRows('weights', () async {
        final rows = await client
            .from('member_weight_history')
            .select()
            .eq('member_id', _uid)
            .order('measured_on', ascending: false)
            .limit(365);
        return rows.reversed.toList();
      });
  Future<Result<List<Map<String, dynamic>>>> _cachedRows(
    String key,
    Future<List<Map<String, dynamic>>> Function() fetch,
  ) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      final rows = await fetch().timeout(const Duration(seconds: 12));
      if (_uid != uid) return const Fallo(SesionNecesaria());
      if (gymId != null &&
          rows.any((r) => r['gym_id'] != null && r['gym_id'] != gymId)) {
        return const Fallo(SesionNecesaria());
      }
      await database.write(_scopeFor(uid), key, {'rows': rows});
      return Exito(rows);
    } on PostgrestException catch (e) {
      return Fallo(_failure(e));
    } catch (_) {
      final cache = await database.read(_scopeFor(uid), key);
      if (_uid != uid) return const Fallo(SesionNecesaria());
      return cache == null
          ? const Fallo(SinConexion())
          : Exito(
              (cache['rows'] as List)
                  .map((e) => Map<String, dynamic>.from(e as Map))
                  .toList(),
            );
    }
  }

  @override
  Future<Result<void>> recordWeight(String date, double kg) =>
      _write('record_member_weight', {'p_date': date, 'p_weight': kg});
  Future<Result<Set<String>>> _readSet(String key) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      final cached = await database.read(_scopeFor(uid), key);
      if (_uid != uid) return const Fallo(SesionNecesaria());
      return Exito(
        ((cached?['ids'] as List?) ?? []).whereType<String>().toSet(),
      );
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
  }

  Future<Result<void>> _toggle(String key, String id, bool selected) async {
    final uid = _uid;
    if (uid.isEmpty) return const Fallo(SesionNecesaria());
    try {
      return await database.transaction(() async {
        final old = await _readSet(key);
        if (!old.esExito) return Fallo<void>(old.falloOnull!);
        if (_uid != uid) return const Fallo<void>(SesionNecesaria());
        final ids = {...old.valorOnull!};
        if (selected) {
          ids.add(id);
        } else {
          ids.remove(id);
        }
        await database.write(_scopeFor(uid), key, {'ids': ids.toList()});
        return _uid == uid ? Result.ok() : const Fallo<void>(SesionNecesaria());
      });
    } catch (_) {
      return const Fallo(NoSePudoGuardar());
    }
  }

  @override
  Future<Result<Set<String>>> favorites() => _readSet('recipe_favorites');
  @override
  Future<Result<void>> favorite(String id, bool selected) =>
      _toggle('recipe_favorites', id, selected);
  @override
  Future<Result<Set<String>>> completed(String date) =>
      _readSet('meal_done:$date');
  @override
  Future<Result<void>> completeMeal(String date, String id, bool selected) =>
      _toggle('meal_done:$date', id, selected);
}
