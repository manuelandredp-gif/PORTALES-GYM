// 1255 recetas; asociaciones explícitas por receta y procedencia revisada.
import 'recipe_photo_reference.dart';
part 'recipe_photo_catalog_part_1.dart';
part 'recipe_photo_catalog_part_2.dart';
part 'recipe_photo_catalog_part_3.dart';
part 'recipe_photo_catalog_part_4.dart';
part 'recipe_photo_catalog_part_5.dart';
part 'recipe_photo_catalog_part_6.dart';
part 'recipe_photo_catalog_part_7.dart';
part 'recipe_photo_catalog_part_8.dart';
part 'recipe_photo_catalog_part_9.dart';
part 'recipe_photo_catalog_part_10.dart';
part 'recipe_photo_catalog_part_11.dart';
part 'recipe_photo_catalog_part_12.dart';
part 'recipe_photo_catalog_part_13.dart';
part 'recipe_photo_references.dart';

abstract final class RecipePhotoCatalog {
  static const byId = <String, String>{
    ..._photoAssets1,
    ..._photoAssets2,
    ..._photoAssets3,
    ..._photoAssets4,
    ..._photoAssets5,
    ..._photoAssets6,
    ..._photoAssets7,
    ..._photoAssets8,
    ..._photoAssets9,
    ..._photoAssets10,
    ..._photoAssets11,
    ..._photoAssets12,
    ..._photoAssets13,
  };
  static const byName = <String, String>{
    ..._photoNames1,
    ..._photoNames2,
    ..._photoNames3,
    ..._photoNames4,
    ..._photoNames5,
    ..._photoNames6,
    ..._photoNames7,
    ..._photoNames8,
    ..._photoNames9,
    ..._photoNames10,
    ..._photoNames11,
    ..._photoNames12,
    ..._photoNames13,
  };
  static String? asset(String id, String name) =>
      byId[id] ?? byId[byName[name.trim().toLowerCase()]];
  static RecipePhotoReference? reference(String id, String name) {
    final resolved = byId.containsKey(id)
        ? id
        : byName[name.trim().toLowerCase()];
    return _photoReferences[_referenceFamilies[resolved]];
  }
}
