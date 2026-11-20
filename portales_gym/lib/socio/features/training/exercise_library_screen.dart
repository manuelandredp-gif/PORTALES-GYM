import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'exercise_library_index.dart';
import 'mvp_example_catalog.dart';

class ExerciseLibraryScreen extends StatefulWidget {
  const ExerciseLibraryScreen({super.key});
  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  final _search = TextEditingController();
  final _index = ExerciseLibraryIndex();
  String? _zone;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = _index.search(_search.text, zone: _zone);
    return Scaffold(
      appBar: AppBar(title: const Text('Biblioteca de ejercicios')),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Entrena con técnica',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Equipo, músculos y técnica. Consulta las fichas sin cambiar tu rutina.',
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Buscar',
                        hintText: 'Nombre, músculo o equipo',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Borrar búsqueda',
                                onPressed: () => setState(_search.clear),
                                icon: const Icon(Icons.close),
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        ChoiceChip(
                          label: const Text('Todos'),
                          selected: _zone == null,
                          labelStyle: TextStyle(
                            color: _zone == null ? Colors.black : null,
                          ),
                          onSelected: (_) => setState(() => _zone = null),
                        ),
                        for (final zone in const [
                          'Pecho',
                          'Espalda',
                          'Hombros',
                          'Brazos',
                          'Piernas',
                          'Core',
                        ])
                          ChoiceChip(
                            label: Text(zone),
                            selected: _zone == zone,
                            labelStyle: TextStyle(
                              color: _zone == zone ? Colors.black : null,
                            ),
                            onSelected: (selected) =>
                                setState(() => _zone = selected ? zone : null),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${results.length} de ${MvpExampleCatalog.exercises.length} ejercicios',
                      semanticsLabel:
                          '${results.length} ejercicios encontrados',
                    ),
                  ],
                ),
              ),
            ),
            if (results.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(Icons.search_off, size: 40),
                      const SizedBox(height: 12),
                      const Text('No hay ejercicios con esos filtros.'),
                      TextButton(
                        onPressed: () => setState(() {
                          _search.clear();
                          _zone = null;
                        }),
                        child: const Text('Limpiar filtros'),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverList.builder(
                  itemCount: results.length,
                  itemBuilder: (_, index) =>
                      _ExerciseLibraryTile(exercise: results[index]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseLibraryTile extends StatelessWidget {
  const _ExerciseLibraryTile({required this.exercise});
  final MvpExerciseExample exercise;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      leading: Icon(
        exercise.id == 'machine-shoulder-press'
            ? Icons.play_circle_outline
            : Icons.fitness_center,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(exercise.name),
      subtitle: Text('${exercise.zone} · ${exercise.equipment}'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push('/ejercicios/${exercise.id}'),
    ),
  );
}
