import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:portales_gym/data/local/local_database.dart';
import 'package:portales_gym/data/repositories/supabase_nutrition_repository.dart';

Future<void> session(SupabaseClient client, String id) =>
    client.auth.setInitialSession(
      jsonEncode({
        'access_token': 'test-token',
        'refresh_token': 'test-refresh',
        'token_type': 'bearer',
        'expires_in': 3600,
        'user': {
          'id': id,
          'app_metadata': {},
          'user_metadata': {},
          'aud': 'authenticated',
          'created_at': '2026-01-01T00:00:00Z',
        },
      }),
    );
void main() {
  test('un plan antiguo incompatible tampoco se ofrece sin conexión', () async {
    final client = SupabaseClient(
      'https://example.test',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient(
        (_) async => throw http.ClientException('offline'),
      ),
    );
    addTearDown(client.dispose);
    await session(client, 'member-a');
    final db = LocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = SupabaseNutritionRepository(client, db, gymId: 'gym-a');
    final fixture = {
      'id': 'old',
      'gym_id': 'gym-a',
      'kcal_target': 1500,
      'calculation': {'tdee': 1269.3, 'floor_applied': true},
    };
    await db.write('member-a:gym-a', 'nutrition', fixture);
    expect(await repo.cachedPlan(), isNull);
    final offline = await repo.loadPlan();
    expect(offline.esExito, isTrue);
    expect(offline.valorOnull, isNull);

    await db.write('member-a:gym-a', 'nutrition', {
      ...fixture,
      'calculation': {'tdee': 1741.8, 'floor_applied': true},
    });
    expect((await repo.cachedPlan())?.targetKcal, 1500);
    expect((await repo.loadPlan()).valorOnull?.targetKcal, 1500);
  });

  test('la sustitución envía fecha, plan y receta visible al RPC', () async {
    final requests = <http.Request>[];
    final client = SupabaseClient(
      'https://example.test',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        requests.add(request);
        return http.Response('', 204, request: request);
      }),
    );
    addTearDown(client.dispose);
    await session(client, 'member-a');
    final db = LocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = SupabaseNutritionRepository(client, db);
    final result = await repo.substitute(
      planId: 'plan-a',
      mealId: '1:1',
      currentRecipeId: 'old',
      recipeId: 'new',
      date: DateTime(2026, 11, 30),
    );
    final request = requests.single;
    expect(request.url.pathSegments.last, 'substitute_current_plan_recipe');
    expect(jsonDecode(request.body), {
      'p_member': 'member-a',
      'p_plan': 'plan-a',
      'p_meal': '1:1',
      'p_current_recipe': 'old',
      'p_recipe': 'new',
      'p_date': '2026-11-30',
    });
    expect(result.esExito, isTrue, reason: result.falloOnull?.mensaje);
  });

  test(
    'catalog and detail recover offline, but reject authorization failure',
    () async {
      var offline = false, denied = false;
      final client = SupabaseClient(
        'https://example.test',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          if (offline) throw http.ClientException('offline');
          final recipe = {
            'id': 'r1',
            'name': 'Receta con foto',
            'kcal': 500,
            'image_url': 'https://example.test/dish.webp',
          };
          return http.Response(
            jsonEncode(
              denied
                  ? {'code': '42501', 'message': 'denied'}
                  : request.url.path.endsWith('recipe_catalog_page')
                  ? {
                      'total': 1,
                      'recipes': [recipe],
                    }
                  : recipe,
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
      final repo = SupabaseNutritionRepository(client, db);
      expect((await repo.catalog()).valorOnull!.single.name, 'Receta con foto');
      expect((await repo.recipe('r1')).valorOnull!.id, 'r1');
      offline = true;
      expect((await repo.catalog()).valorOnull!.single.id, 'r1');
      expect(
        (await repo.recipe('r1')).valorOnull!.imageUrl,
        'https://example.test/dish.webp',
      );
      offline = false;
      denied = true;
      expect((await repo.catalog()).esExito, false);
      expect((await repo.recipe('r1')).esExito, false);
    },
  );
  test(
    'concurrent favorites persist atomically and stay scoped to account',
    () async {
      final client = SupabaseClient(
        'https://example.test',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      addTearDown(client.dispose);
      await session(client, 'member-a');
      final db = LocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = SupabaseNutritionRepository(client, db);
      final saved = await Future.wait([
        repo.favorite('a', true),
        repo.favorite('b', true),
      ]);
      expect(saved.every((r) => r.esExito), true);
      expect((await repo.favorites()).valorOnull, {'a', 'b'});
      await session(client, 'member-b');
      expect((await repo.favorites()).valorOnull, isEmpty);
      await repo.favorite('c', true);
      await session(client, 'member-a');
      expect((await repo.favorites()).valorOnull, {'a', 'b'});
      await repo.completeMeal('2026-10-14', '1:1:r1', true);
      expect((await repo.completed('2026-10-14')).valorOnull, {'1:1:r1'});
      expect((await repo.completed('2026-10-15')).valorOnull, isEmpty);
    },
  );
  test('same account cache remains isolated across gyms', () async {
    final client = SupabaseClient(
      'https://example.test',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);
    await session(client, 'member-a');
    final db = LocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final a = SupabaseNutritionRepository(client, db, gymId: 'gym-a');
    final b = SupabaseNutritionRepository(client, db, gymId: 'gym-b');
    await a.favorite('private-recipe', true);
    expect((await b.favorites()).valorOnull, isEmpty);
    expect((await a.favorites()).valorOnull, {'private-recipe'});
  });
  test('known profile changes discard old plans without touching another account or favorites', () async {
    final db = LocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.write('member-a:gym-a', 'nutrition', {'id': 'old'});
    await db.write('member-a:gym-a', 'weights', {'rows': []});
    await db.write('member-a:gym-a', 'extra_foods_v1', {'rows': []});
    await db.write('member-a:gym-a', 'meal_extras:2026-10-26', {'rows': []});
    await db.write('member-b:gym-a', 'meal_extras:2026-10-26', {
      'rows': ['other'],
    });
    await db.write('member-b:gym-a', 'nutrition', {'id': 'other'});
    await db.write('member-a:gym-a', 'recipe_favorites', {
      'ids': ['r'],
    });
    await db.invalidateNutritionForMember('member-a', weightsChanged: true);
    expect(await db.read('member-a:gym-a', 'nutrition'), isNull);
    expect(await db.read('member-a:gym-a', 'weights'), isNull);
    expect(await db.read('member-a:gym-a', 'extra_foods_v1'), isNull);
    expect(await db.read('member-a:gym-a', 'meal_extras:2026-10-26'), isNull);
    expect(
      (await db.read('member-b:gym-a', 'meal_extras:2026-10-26'))!['rows'],
      ['other'],
    );
    expect((await db.read('member-b:gym-a', 'nutrition'))!['id'], 'other');
    expect((await db.read('member-a:gym-a', 'recipe_favorites'))!['ids'], [
      'r',
    ]);
  });
}
