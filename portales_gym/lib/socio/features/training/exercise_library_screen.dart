import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/training_catalog_exercise.dart';
import 'exercise_library_index.dart';
import 'exercise_visuals.dart';
import 'training_catalog_provider.dart';

class ExerciseLibraryScreen extends StatelessWidget {
  const ExerciseLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Biblioteca de ejercicios')),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 660),
          child: const ExerciseLibraryTab(),
        ),
      ),
    ),
  );
}

class ExerciseLibraryTab extends ConsumerStatefulWidget {
  const ExerciseLibraryTab({super.key});

  @override
  ConsumerState<ExerciseLibraryTab> createState() => _ExerciseLibraryTabState();
}

class _ExerciseLibraryTabState extends ConsumerState<ExerciseLibraryTab> {
  final _search = TextEditingController();
  List<TrainingCatalogExercise>? _catalog;
  ExerciseLibraryIndex _index = ExerciseLibraryIndex();
  String? _zone, _equipment;
  int? _skill;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(trainingCatalogProvider);
    final canRetry = ref.watch(trainingCatalogRepositoryProvider) != null;
    if (!identical(catalog.value, _catalog)) {
      _catalog = catalog.value;
      _index = ExerciseLibraryIndex(catalog: _catalog ?? const []);
    }
    final results = _index.search(
      _search.text,
      zone: _zone,
      equipment: _equipment,
      skill: _skill,
    );
    final zones = {
      'Pecho',
      'Espalda',
      'Piernas',
      'Hombros',
      'Brazos',
      'Core',
      for (final entry in _index.entries)
        if (entry.zone.isNotEmpty) entry.zone,
    };
    final equipment = {
      for (final entry in _index.entries)
        if (entry.equipment.isNotEmpty) entry.equipment,
    }.toList()..sort();
    final colors = Theme.of(context).colorScheme;
    final selectedFilters =
        _zone != null ||
        _equipment != null ||
        _skill != null ||
        _search.text.isNotEmpty;

    return CustomScrollView(
      key: const PageStorageKey('training-library-scroll'),
      primary: false,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Buscar ejercicio…',
                    prefixIcon: const Icon(Icons.search_rounded, size: 21),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(26)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(26),
                      borderSide: BorderSide(color: colors.outlineVariant),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(26),
                      borderSide: BorderSide(color: colors.primary),
                    ),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Borrar búsqueda',
                            onPressed: () => setState(_search.clear),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 0,
                  children: [
                    for (final zone in <String?>[null, ...zones])
                      ChoiceChip(
                        label: Text(zone ?? 'Todos'),
                        selected: _zone == zone,
                        showCheckmark: false,
                        shape: const StadiumBorder(),
                        padding: EdgeInsets.zero,
                        labelStyle: TextStyle(
                          color: _zone == zone
                              ? colors.onPrimary
                              : colors.onSurface,
                        ),
                        onSelected: (_) => setState(() => _zone = zone),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 7,
                  runSpacing: 4,
                  children: [
                    _LibraryFilter<String>(
                      icon: Icons.tune_rounded,
                      title: 'Equipo',
                      value: _equipment,
                      options: {for (final label in equipment) label: label},
                      onChanged: (value) => setState(() => _equipment = value),
                    ),
                    _LibraryFilter<int>(
                      icon: Icons.signal_cellular_alt_rounded,
                      title: 'Nivel',
                      value: _skill,
                      options: exerciseSkillLabels,
                      onChanged: (value) => setState(() => _skill = value),
                    ),
                  ],
                ),
                if (canRetry && catalog.isLoading) ...[
                  const SizedBox(height: 6),
                  const LinearProgressIndicator(
                    semanticsLabel: 'Cargando catálogo del gimnasio',
                  ),
                ],
                if (canRetry && catalog.hasError)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      icon: const Icon(Icons.refresh, size: 18),
                      onPressed: () => ref.invalidate(trainingCatalogProvider),
                      label: const Text('Reintentar catálogo del gimnasio'),
                    ),
                  ),
                if (selectedFilters || results.isEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${results.length} de ${_index.entries.length} ejercicios',
                    style: Theme.of(context).textTheme.bodySmall,
                    semanticsLabel: '${results.length} ejercicios encontrados',
                  ),
                ],
              ],
            ),
          ),
        ),
        if (results.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.search_off_rounded),
                  const SizedBox(height: 8),
                  const Text('No hay ejercicios con esos filtros.'),
                  TextButton(
                    onPressed: () => setState(() {
                      _search.clear();
                      _zone = null;
                      _equipment = null;
                      _skill = null;
                    }),
                    child: const Text('Limpiar filtros'),
                  ),
                ],
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
            sliver: SliverList.builder(
              itemCount: results.length,
              itemBuilder: (_, index) {
                final entry = results[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: TrainingExerciseTile(
                    name: entry.name,
                    subtitle: [
                      entry.mainMuscle,
                      entry.equipment,
                    ].where((part) => part.isNotEmpty).join(' · '),
                    visual: entry.visual,
                    onTap: () => context.push(
                      '/ejercicios/${Uri.encodeComponent(entry.id)}',
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _LibraryFilter<T extends Object> extends StatelessWidget {
  const _LibraryFilter({
    required this.icon,
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) => PopupMenuButton<int>(
    tooltip: 'Filtrar por ${title.toLowerCase()}',
    padding: EdgeInsets.zero,
    requestFocus: true,
    onSelected: (index) =>
        onChanged(index == 0 ? null : options.keys.elementAt(index - 1)),
    itemBuilder: (_) => [
      CheckedPopupMenuItem(
        value: 0,
        checked: value == null,
        child: const Text('Todos'),
      ),
      for (final (index, option) in options.entries.indexed)
        CheckedPopupMenuItem(
          value: index + 1,
          checked: value == option.key,
          child: Text(option.value),
        ),
    ],
    child: TrainingPanel(
      radius: 24,
      active: value != null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '$title: ${options[value] ?? 'Todos'}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more_rounded, size: 17),
          ],
        ),
      ),
    ),
  );
}
