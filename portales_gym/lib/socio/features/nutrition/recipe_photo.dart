import 'package:flutter/material.dart';

import '../../../core/models/nutrition.dart';
import 'recipe_photo_catalog.dart';
import 'recipe_photo_credits.dart';
import 'nutrition_design.dart';

/// Explicit recipe binding; reviewed generated originals replace shared sources.
class RecipePhoto extends StatelessWidget {
  const RecipePhoto({super.key, required this.recipe, this.height = 180});
  final Recipe recipe;
  final double height;

  @override
  Widget build(BuildContext context) {
    // Keep a single original offline. The codec decodes it at the display size;
    // list rows and full views share the source without a second lossy image.
    final asset = RecipePhotoCatalog.asset(recipe.id, recipe.name);
    final uri = Uri.tryParse(
      (height < 220
              ? recipe.thumbnailUrl ?? recipe.imageUrl
              : recipe.imageUrl) ??
          '',
    );
    final reviewedOriginal = asset?.endsWith('-own.webp') == true;
    final remote =
        !reviewedOriginal &&
        uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty;
    final reference = RecipePhotoCatalog.reference(recipe.id, recipe.name);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          remote
              ? Image.network(
                  uri.toString(),
                  fit: BoxFit.cover,
                  cacheWidth: height < 220 ? 360 : 720,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => RecipePhotoFallback(
                    asset: asset,
                    decodeWidth: height < 220 ? 360 : 720,
                    compact: height < 80,
                  ),
                  loadingBuilder: (_, child, progress) => progress == null
                      ? child
                      : RecipePhotoFallback(
                          asset: asset,
                          decodeWidth: height < 220 ? 360 : 720,
                          compact: height < 80,
                        ),
                )
              : RecipePhotoFallback(
                  asset: asset,
                  decodeWidth: height < 220 ? 360 : 720,
                  compact: height < 80,
                ),
          if (reference != null)
            PositionedDirectional(
              top: 4,
              end: 4,
              child: RecipePhotoCreditButton(reference: reference),
            ),
        ],
      ),
    );
  }
}

class RecipePhotoFallback extends StatelessWidget {
  const RecipePhotoFallback({
    super.key,
    required this.asset,
    this.decodeWidth = 720,
    this.compact = false,
  });
  final int decodeWidth;
  final bool compact;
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
          child: Center(
            child: compact
                ? const Icon(
                    Icons.restaurant_outlined,
                    size: 26,
                    semanticLabel: 'Foto pendiente',
                  )
                : const Column(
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
    this.trailingAction,
  });
  final Recipe recipe;
  final String detail, caption;
  final VoidCallback? onTap;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 18),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: BorderSide(
        color: Theme.of(context).colorScheme.outline.withValues(alpha: .5),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              RecipePhoto(recipe: recipe, height: 210),
              const PositionedDirectional(
                bottom: 12,
                start: 12,
                child: NutritionBadge(
                  label: 'Receta Fitness',
                  icon: Icons.restaurant,
                  filled: true,
                ),
              ),
              if (trailingAction != null)
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  child: Material(
                    color: Colors.black.withValues(alpha: .68),
                    shape: const CircleBorder(),
                    child: trailingAction,
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        RecipePhotoCatalog.reference(recipe.id, recipe.name) ==
                                null
                            ? caption
                            : caption.replaceAll(
                                'Foto ilustrativa',
                                'Foto de referencia',
                              ),
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontSize: 11),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        recipe.name,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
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
                CircleAvatar(
                  radius: 17,
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  child: Icon(
                    Icons.arrow_forward,
                    size: 19,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
