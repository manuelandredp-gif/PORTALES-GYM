import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:portales_gym/data/local/local_database.dart';
import 'package:portales_gym/data/repositories/supabase_nutrition_repository.dart';
import 'package:portales_gym/core/models/meal_extra.dart';

import 'nutrition_cache_test.dart' show session;

void main() {
  test('saving extras caches server facts for offline totals and preserves other scopes', () async {
    var offline = false;
    Map<String, dynamic>? saved;
    final food = <String, dynamic>{
      'gym_id': 'gym-a',
      'id': 'oil',
      'name': 'Aceite',
      'food_group': 'Aceites',
      'preparation_state': 'Listo para consumir',
      'source_url': 'https://test.example',
      'kcal': 883,
      'protein_g': 0,
      'carbs_g': 0,
      'fat_g': 99.8,
    };
    final row = {
      'gym_id': 'gym-a',
      'plan_id': 'plan',
      'date': '2026-10-26',
      'meal_id': '1:2',
      'recipe_id': 'recipe',
      'grams': 10,
      'food': food,
    };
    final client = SupabaseClient(
      'https://example.test',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        if (offline) throw http.ClientException('offline');
        final writing = request.url.path.endsWith('set_member_meal_extras');
        if (writing) {
          saved = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
          row['grams'] = 13.25;
          row['kcal'] = 117.00;
        }
        return http.Response(
          jsonEncode(
            request.url.path.endsWith('get_recipe_extra_foods')
                ? [food]
                : [row],
          ),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    await session(client, 'member-a');
    final db = LocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = SupabaseNutritionRepository(client, db, gymId: 'gym-a');
    expect((await repo.mealExtras('2026-10-26')).valorOnull, hasLength(1));
    final ingredient = (await repo.extraFoods()).valorOnull!.single;
    await db.write('member-b:gym-a', 'meal_extras:2026-10-26', {
      'rows': ['other'],
    });
    expect(
      (await repo.saveMealExtras(
        planId: 'plan',
        date: '2026-10-26',
        mealId: '1:2',
        recipeId: 'recipe',
        extras: [MealExtra(food: ingredient, gramHundredths: 1325)],
      )).esExito,
      true,
    );
    expect(saved!['p_member'], 'member-a');
    expect(saved!['p_extras'], [
      {'food_id': 'oil', 'grams': 13.25},
    ]);
    final cachedRows =
        (await db.read('member-a:gym-a', 'meal_extras:2026-10-26'))!['rows']
            as List;
    expect(Map<String, dynamic>.from(cachedRows.single as Map)['grams'], 13.25);
    expect(await db.read('member-a:gym-a', 'extra_foods_v1'), isNotNull);
    expect(
      (await db.read('member-b:gym-a', 'meal_extras:2026-10-26'))!['rows'],
      ['other'],
    );
    offline = true;
    expect(
      (await repo.mealExtras('2026-10-26')).valorOnull!.single['grams'],
      13.25,
    );
  });
  test(
    'pantry fetches every page instead of cutting at REST row limits',
    () async {
      final offsets = <int>[];
      final client = SupabaseClient(
        'https://example.test',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          final offset = int.parse(request.url.queryParameters['offset']!);
          final limit = int.parse(request.url.queryParameters['limit']!);
          offsets.add(offset);
          expect(limit, 250);
          expect(
            request.url.queryParameters.containsKey('ingredient_reviewed'),
            isFalse,
          );
          final end = (offset + limit).clamp(0, 1125);
          return http.Response(
            jsonEncode([
              for (var i = offset; i < end; i++)
                {'id': '$i', 'name': 'Alimento $i', 'food_group': 'Cereales'},
            ]),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      await session(client, 'member-a');
      final db = LocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final result = await SupabaseNutritionRepository(client, db).foods();
      expect(result.esExito, true, reason: result.falloOnull?.mensaje);
      expect(result.valorOnull, hasLength(1125));
      expect(result.valorOnull!.last['id'], '1124');
      expect(offsets, [0, 250, 500, 750, 1000]);
    },
  );

  test('pantry cache recovers offline but never masks authorization or gym mismatch', () async {
    var offline = false, denied = false, otherGym = false;
    final client = SupabaseClient(
      'https://example.test',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        if (offline) throw http.ClientException('offline');
        return http.Response(
          jsonEncode(
            denied
                ? {'code': '42501', 'message': 'denied'}
                : {
                    'gym_id': otherGym ? 'gym-b' : 'gym-a',
                    'food_ids': ['rice'],
                    'strict': false,
                  },
          ),
          denied ? 403 : 200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    await session(client, 'member-a');
    final db = LocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = SupabaseNutritionRepository(client, db, gymId: 'gym-a');
    final initial = await repo.loadPantry();
    expect(initial.esExito, true, reason: initial.falloOnull?.mensaje);
    expect(initial.valorOnull!.foodIds, {'rice'});
    offline = true;
    expect((await repo.loadPantry()).valorOnull!.foodIds, {'rice'});
    await session(client, 'member-b');
    expect((await repo.loadPantry()).esExito, false);
    await session(client, 'member-a');
    offline = false;
    denied = true;
    expect((await repo.loadPantry()).esExito, false);
    denied = false;
    otherGym = true;
    expect((await repo.loadPantry()).esExito, false);
  });
}
