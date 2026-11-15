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
  for (final (words, tile) in _ingredientArtRules) {
    if (words.any((word) => _containsFoodWord(value, word))) return tile;
  }
  return null;
}

// Match the original ASCII word boundaries and optional plural without regex
// allocation or repeated regex engine calls for every ingredient row.
bool _containsFoodWord(String value, String word) {
  var start = value.indexOf(word);
  while (start >= 0) {
    final end = start + word.length;
    if ((start == 0 || !_isLetter(value.codeUnitAt(start - 1))) &&
        (end == value.length ||
            !_isLetter(value.codeUnitAt(end)) ||
            (value.codeUnitAt(end) == 115 &&
                (end + 1 == value.length ||
                    !_isLetter(value.codeUnitAt(end + 1)))))) {
      return true;
    }
    start = value.indexOf(word, start + 1);
  }
  return false;
}

bool _isLetter(int codeUnit) => codeUnit >= 97 && codeUnit <= 122;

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

const _ingredientArtRules = [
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
];
