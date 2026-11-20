import 'mvp_example_catalog.dart';

/// Prepared once, reused while typing. Search accepts Spanish and MVP names.
class ExerciseLibraryIndex {
  ExerciseLibraryIndex([this.exercises = MvpExampleCatalog.exercises])
    : _terms = [
        for (final e in exercises)
          _normalize(
            '${e.name} ${e.sourceName} ${e.zone} ${e.equipment} ${e.muscles}',
          ),
      ];
  final List<MvpExerciseExample> exercises;
  final List<String> _terms;

  List<MvpExerciseExample> search(String query, {String? zone}) {
    final words = _normalize(query).split(' ').where((s) => s.isNotEmpty);
    return [
      for (var i = 0; i < exercises.length; i++)
        if ((zone == null || exercises[i].zone == zone) &&
            words.every(_terms[i].contains))
          exercises[i],
    ];
  }

  static String _normalize(String value) {
    var text = value.toLowerCase();
    const accents = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
    };
    for (final pair in accents.entries) {
      text = text.replaceAll(pair.key, pair.value);
    }
    return text.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  }
}
