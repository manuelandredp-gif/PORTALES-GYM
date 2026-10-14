// Catálogo generado: 250 fotos, asociación exacta por ID y nombre.
part 'recipe_photo_catalog_part_1.dart';
part 'recipe_photo_catalog_part_2.dart';
part 'recipe_photo_catalog_part_3.dart';
part 'recipe_photo_catalog_part_4.dart';
part 'recipe_photo_catalog_part_5.dart';

abstract final class RecipePhotoCatalog {
  static const byId = <String, String>{
    ..._photoAssets1,
    ..._photoAssets2,
    ..._photoAssets3,
    ..._photoAssets4,
    ..._photoAssets5,
  };
  static const byName = <String, String>{
    ..._photoNames1,
    ..._photoNames2,
    ..._photoNames3,
    ..._photoNames4,
    ..._photoNames5,
  };
  static String? asset(String id, String name) =>
      byId[id] ?? byId[byName[name.trim().toLowerCase()]];
}
