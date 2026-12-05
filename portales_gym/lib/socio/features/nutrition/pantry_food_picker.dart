import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'nutrition_extras.dart';
import 'pantry_catalog_view.dart';

class PantryFoodPicker extends ConsumerStatefulWidget {
  const PantryFoodPicker({
    super.key,
    required this.selectedIds,
    required this.onToggle,
    this.enabled = true,
    this.options,
    this.error,
  });
  final Set<String> selectedIds;
  final void Function(String, bool) onToggle;
  final bool enabled;

  /// La pantalla de despensa ofrece opciones de guardado. El asistente de alta
  /// sigue usando el selector integrado en su formulario.
  final Widget? options;
  final String? error;
  @override
  ConsumerState<PantryFoodPicker> createState() => _PantryFoodPickerState();
}

class _PantryFoodPickerState extends ConsumerState<PantryFoodPicker> {
  final _search = TextEditingController();
  String _query = '', _group = '', _selectedKey = '';
  bool _selectedOnly = false;
  PantryCategory? _category;
  @override
  void initState() {
    super.initState();
    _updateKey();
  }

  @override
  void didUpdateWidget(covariant PantryFoodPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateKey();
  }

  void _updateKey() {
    final ids = widget.selectedIds.toList()..sort();
    _selectedKey = ids.join(',');
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(
      pantrySearchProvider((
        query: _query,
        group: _group,
        selected: _selectedOnly ? _selectedKey : null,
      )),
    );
    if (widget.options != null) {
      return PantryCatalogView(
        search: _search,
        query: _query,
        category: _category,
        group: _group,
        result: result,
        selectedIds: widget.selectedIds,
        selectedOnly: _selectedOnly,
        enabled: widget.enabled,
        options: widget.options!,
        error: widget.error,
        onToggleFood: widget.onToggle,
        onSearch: (query) => setState(() => _query = query),
        onCategory: (category) => setState(() {
          _category = category;
          _group = '';
        }),
        onGroup: (group) => setState(() {
          _group = group;
          _category = null;
        }),
        onShowMarked: () {
          _search.clear();
          setState(() {
            _selectedOnly = !_selectedOnly;
            _query = _group = '';
            _category = null;
          });
        },
        onRetry: () => ref.invalidate(pantryFoodsProvider),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          enabled: widget.enabled,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: 'Buscar alimentos que tienes',
            hintText: 'Busca uno: arroz, pollo o plátano',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Limpiar búsqueda',
              onPressed: widget.enabled
                  ? () {
                      _search.clear();
                      setState(() => _query = '');
                    }
                  : null,
              icon: const Icon(Icons.close),
            ),
          ),
          onChanged: (value) => setState(() => _query = value),
          onSubmitted: (_) => FocusScope.of(context).unfocus(),
        ),
        const SizedBox(height: 12),
        FilterChip(
          label: Text('Ver marcados (${widget.selectedIds.length})'),
          selected: _selectedOnly,
          onSelected: widget.enabled
              ? (value) => setState(() => _selectedOnly = value)
              : null,
        ),
        result.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(pantryFoodsProvider),
            child: const Text('Reintentar alimentos'),
          ),
          data: (data) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                key: ValueKey(_group),
                initialValue: _group,
                isExpanded: true,
                itemHeight: null,
                decoration: const InputDecoration(
                  labelText: 'Grupo de alimentos',
                ),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Todos los grupos'),
                  ),
                  for (final group in data.groups)
                    DropdownMenuItem(value: group, child: Text(group)),
                ],
                onChanged: widget.enabled
                    ? (value) => setState(() => _group = value ?? '')
                    : null,
              ),
              const SizedBox(height: 8),
              Text(
                '${data.total} alimentos disponibles · ${data.foods.length} resultados',
              ),
              const SizedBox(height: 8),
              if (data.total == 0)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Text(
                        'No pudimos cargar la lista de alimentos. Revisa tu conexión.',
                      ),
                      TextButton(
                        onPressed: () => ref.invalidate(pantryFoodsProvider),
                        child: const Text('Reintentar alimentos'),
                      ),
                    ],
                  ),
                )
              else if (data.foods.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    _selectedOnly && widget.selectedIds.isEmpty
                        ? 'Aún no marcaste alimentos.'
                        : 'No hay coincidencias. Prueba otro nombre o grupo.',
                  ),
                )
              else
                SizedBox(
                  height: 360,
                  child: ListView.builder(
                    key: ValueKey('$_query:$_group:$_selectedOnly'),
                    itemCount: data.foods.length,
                    itemBuilder: (context, index) {
                      final food = data.foods[index];
                      return CheckboxListTile(
                        key: ValueKey(food.id),
                        title: Text(food.name),
                        value: widget.selectedIds.contains(food.id),
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: widget.enabled
                            ? (value) => widget.onToggle(food.id, value == true)
                            : null,
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
