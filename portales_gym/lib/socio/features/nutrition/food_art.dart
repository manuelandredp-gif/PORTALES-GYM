import 'package:flutter/material.dart';

/// Decorative category illustrations, never a claim about a food's weighed state.
int? ingredientArt(String name) {
  var value = name.toLowerCase();
  for (final pair in const [
    ('á', 'a'),
    ('é', 'e'),
    ('í', 'i'),
    ('ó', 'o'),
    ('ú', 'u'),
  ]) {
    value = value.replaceAll(pair.$1, pair.$2);
  }
  for (final (words, tile) in const [
    (['culantro', 'cilantro', 'perejil'], 0),
    (['camote'], 1),
    (['beterraga', 'remolacha'], 2),
    (['tomate'], 3),
    (['aceite de oliva', 'oliva'], 4),
    (['bonito', 'atun'], 5),
    (['pollo', 'pechuga'], 6),
    (['huevo'], 7),
    (['arroz'], 8),
    (['quinua', 'quinoa'], 9),
    (['avena'], 10),
    (['papa'], 11),
    (['zanahoria'], 12),
    (['brocoli'], 13),
    (['espinaca'], 14),
    (['palta', 'aguacate'], 15),
    (['cebolla'], 16),
    (['pimiento'], 17),
    (['leche'], 18),
    (['yogur'], 19),
    (['lenteja'], 20),
    (['almendra', 'nuez', 'nueces', 'mani'], 21),
    (['platano', 'banana'], 22),
    (['fresa', 'arandano'], 23),
    (['mango'], 30),
    (['papaya'], 31),
    (['naranja', 'mandarina'], 32),
    (['limon amarillo'], 33),
    (['manzana'], 34),
    (['pera'], 35),
    (['durazno', 'melocoton'], 36),
    (['piña', 'pina'], 37),
    (['melon'], 38),
    (['uva'], 39),
    (['sandia'], 40),
    (['limon', 'lima'], 41),
    (['ajo'], 42),
    (['sal'], 43),
    (['pimienta'], 44),
    (['comino'], 45),
    (['champiñon', 'champiñones', 'champinon', 'hongos'], 46),
    (['queso'], 47),
    (['res', 'vacuno', 'ternera'], 48),
    (['tofu'], 49),
    (['garbanzo'], 50),
    (['frijol', 'frijoles', 'frejol'], 51),
    (['yuca'], 52),
    (['maiz', 'choclo'], 53),
  ]) {
    if (words.any(
      (word) =>
          RegExp('(^|[^a-z])${RegExp.escape(word)}s?([^a-z]|\$)')
              .hasMatch(value),
    )) {
      return tile;
    }
  }
  return null;
}

int preparationArt(String instruction) {
  final value = instruction.toLowerCase();
  if (value.startsWith('pesa') || value.startsWith('mide')) return 24;
  if (value.contains('licu') || value.contains('batid')) return 29;
  if (value.startsWith('corta') ||
      value.startsWith('pela') ||
      value.startsWith('pica') ||
      value.startsWith('lava')) {
    return 26;
  }
  if (value.startsWith('hierve') ||
      value.startsWith('cuece') ||
      value.contains('olla')) {
    return 28;
  }
  if (value.contains('cocina') ||
      value.contains('saltea') ||
      value.contains('calienta')) {
    return 27;
  }
  return 25;
}

/// One decoded atlas shared by every row; no extra download per ingredient.
class FoodArt extends StatelessWidget {
  const FoodArt({super.key, required this.tile, this.size = 56});
  final int? tile;
  final double size;
  static const asset = 'assets/images/nutrition-atlas-v1.png';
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
                second ? 'assets/images/nutrition-atlas-v2.png' : asset,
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
