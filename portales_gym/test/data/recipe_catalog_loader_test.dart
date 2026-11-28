import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/data/services/recipe_catalog_loader.dart';

void main() {
  test(
    '1200 recipes load once, in order, with at most four concurrent pages',
    () async {
      var active = 0;
      var maximum = 0;
      final requested = <int>[];
      final loader = RecipeCatalogLoader(
        isCurrentSession: () => true,
        fetch: (page) async {
          requested.add(page);
          active++;
          if (active > maximum) maximum = active;
          await Future<void>.delayed(const Duration(milliseconds: 1));
          active--;
          return (
            total: 1200,
            rows: List.generate(50, (i) => {'id': '${page * 50 + i}'}),
          );
        },
      );
      final rows = await loader.load();
      expect(rows.length, 1200);
      expect(rows.first['id'], '0');
      expect(rows.last['id'], '1199');
      expect(maximum, lessThanOrEqualTo(4));
      expect(requested.toSet().length, 24);
    },
  );

  test('con páginas de 500, 1255 recetas llegan en 3 consultas', () async {
    final requested = <int>[];
    final loader = RecipeCatalogLoader(
      pageSize: 500,
      isCurrentSession: () => true,
      fetch: (page) async {
        requested.add(page);
        final count = page == 2 ? 255 : 500;
        return (
          total: 1255,
          rows: List.generate(count, (i) => {'id': '${page * 500 + i}'}),
        );
      },
    );
    expect((await loader.load()).length, 1255);
    expect(requested, [0, 1, 2]);
  });

  test('Session change stops reads and rejects stale results', () async {
    var current = true;
    var calls = 0;
    final loader = RecipeCatalogLoader(
      isCurrentSession: () => current,
      fetch: (page) async {
        calls++;
        current = false;
        return (total: 1200, rows: <Map<String, dynamic>>[]);
      },
    );
    await expectLater(loader.load(), throwsStateError);
    expect(calls, 1);
  });

  test(
    'Duplicate, missing and changing pages are never saved as a full catalog',
    () async {
      for (final mode in ['duplicate', 'missing', 'changing']) {
        final loader = RecipeCatalogLoader(
          isCurrentSession: () => true,
          fetch: (page) async {
            return (
              total: mode == 'changing' && page == 1 ? 101 : 100,
              rows: List.generate(
                mode == 'missing' ? 49 : 50,
                (i) => {'id': mode == 'duplicate' ? '$i' : '${page * 50 + i}'},
              ),
            );
          },
        );
        await expectLater(loader.load(), throwsFormatException);
      }
    },
  );
}
