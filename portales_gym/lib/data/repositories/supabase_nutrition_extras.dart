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
  Future<Result<List<Map<String, dynamic>>>> foods() => _cachedRows(
    'pantry_foods',
    () async => await client
        .from('food_library')
        .select('id,name,food_group,allergens')
        .eq('ingredient_reviewed', true)
        .order('food_group')
        .order('name'),
  );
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
