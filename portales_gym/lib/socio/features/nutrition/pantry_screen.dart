import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../design_system/design_system.dart';
import 'pantry_controller.dart';
import 'nutrition_design.dart';
import 'pantry_food_picker.dart';

class PantryScreen extends ConsumerWidget {
  const PantryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(pantryControllerProvider);
    final current = state.value;
    return Theme(
      data: TemaSocio.oscuro,
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: Text(
              'Mi despensa',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            actions: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 16),
                child: Icon(
                  Icons.shopping_basket_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
          body: state.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => NutritionPage(
              children: [
                CajaError(
                  mensaje: error is Failure
                      ? error.mensaje
                      : 'No pudimos cargar tu despensa.',
                ),
                TextButton(
                  onPressed: () => ref.invalidate(pantryControllerProvider),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
            data: (data) => PantryFoodPicker(
              selectedIds: data.selection.foodIds,
              enabled: !data.saving,
              onToggle: ref.read(pantryControllerProvider.notifier).toggle,
              error: data.error,
              options: SwitchListTile.adaptive(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                title: const Text('Usar solo lo que tengo'),
                subtitle: const Text(
                  'Si lo desactivas, la lista de compras incluirá lo que falte.',
                ),
                value: data.selection.strict,
                onChanged: data.saving
                    ? null
                    : ref.read(pantryControllerProvider.notifier).strict,
              ),
            ),
          ),
          bottomNavigationBar: current == null
              ? null
              : SafeArea(
                  minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: current.saving
                              ? null
                              : () async {
                                  final saved = await ref
                                      .read(pantryControllerProvider.notifier)
                                      .save();
                                  if (!context.mounted || !saved) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Despensa guardada.'),
                                    ),
                                  );
                                  Navigator.of(context).pop();
                                },
                          icon: Icon(
                            current.saving
                                ? Icons.hourglass_top
                                : Icons.save_outlined,
                          ),
                          label: Text(
                            current.saving
                                ? 'Preparando tus comidas…'
                                : 'Guardar y actualizar mi plan',
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
