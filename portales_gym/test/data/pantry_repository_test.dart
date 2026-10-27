import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:portales_gym/data/local/local_database.dart';
import 'package:portales_gym/data/repositories/supabase_nutrition_repository.dart';

import 'nutrition_cache_test.dart' show session;

void main() {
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
