import 'package:flutter/material.dart';

import '../../../core/models/nutrition.dart';
import 'recipe_photo_catalog.dart';

/// Each catalog dish has its own bundled photograph, available offline.
class RecipePhoto extends StatelessWidget {
  const RecipePhoto({super.key, required this.recipe, this.height = 180});
  final Recipe recipe;
  final double height;

  @override
  Widget build(BuildContext context) {
    final original = RecipePhotoCatalog.asset(recipe.id, recipe.name);
    final asset = height < 220
        ? original?.replaceFirst('recipes/', 'recipes/thumbs/')
        : original;
    final uri = Uri.tryParse(
      (height < 220
              ? recipe.thumbnailUrl ?? recipe.imageUrl
              : recipe.imageUrl) ??
          '',
    );
    final remote = uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: remote
          ? Image.network(
              uri.toString(),
              fit: BoxFit.cover,
              cacheWidth: height < 220 ? 360 : 720,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => RecipePhotoFallback(
                asset: asset,
                decodeWidth: height < 220 ? 360 : 720,
              ),
              loadingBuilder: (_, child, progress) => progress == null
                  ? child
                  : RecipePhotoFallback(
                      asset: asset,
                      decodeWidth: height < 220 ? 360 : 720,
                    ),
            )
          : RecipePhotoFallback(
              asset: asset,
              decodeWidth: height < 220 ? 360 : 720,
            ),
    );
  }
}

class RecipePhotoFallback extends StatelessWidget {
  const RecipePhotoFallback({
    super.key,
    required this.asset,
    this.decodeWidth = 720,
  });
  final int decodeWidth;
  final String? asset;
  @override
  Widget build(BuildContext context) => asset != null
      ? Image.asset(
          asset!,
          fit: BoxFit.cover,
          cacheWidth: decodeWidth,
          excludeFromSemantics: true,
        )
      : ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.restaurant_outlined, size: 40),
                SizedBox(height: 8),
                Text('Foto pendiente'),
              ],
            ),
          ),
        );
}

class RecipePhotoCard extends StatelessWidget {
  const RecipePhotoCard({
    super.key,
    required this.recipe,
    required this.detail,
    required this.onTap,
    this.caption = 'Foto ilustrativa',
  });
  final Recipe recipe;
  final String detail, caption;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RecipePhoto(recipe: recipe),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        caption,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        recipe.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        detail,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  Icons.arrow_forward,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
