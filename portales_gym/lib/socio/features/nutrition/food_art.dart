import 'package:flutter/material.dart';

export 'food_art_lookup.dart' show ingredientArt, preparationArt;

/// One decoded atlas shared by every row; no extra download per ingredient.
class FoodArt extends StatelessWidget {
  const FoodArt({super.key, required this.tile, this.size = 56});
  final int? tile;
  final double size;
  static const asset = 'assets/images/nutrition-atlas-v1.webp';
  @override
  Widget build(BuildContext context) {
    final selected = tile;
    if (selected == null || selected < 0 || selected >= 54) {
      return SizedBox.square(
        dimension: size,
        child: Icon(
          Icons.restaurant_outlined,
          color: Theme.of(context).colorScheme.primary,
        ),
      );
    }
    final second = selected >= 30;
    final index = second ? selected - 30 : selected;
    final rows = second ? 4 : 5;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            maxWidth: size * 6,
            maxHeight: size * rows,
            child: Transform.translate(
              offset: Offset(-(index % 6) * size, -(index ~/ 6) * size),
              child: Image.asset(
                second ? 'assets/images/nutrition-atlas-v2.webp' : asset,
                width: size * 6,
                height: size * rows,
                cacheWidth: 1368,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
