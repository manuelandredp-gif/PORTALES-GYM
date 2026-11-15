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
    return NutritionTheme(
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Mi despensa')),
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
            data: (data) => NutritionPage(
              children: [
                const MobileHeading(
                  title: '¿Qué tienes en casa?',
                  description: 'Marca tus alimentos para combinar más recetas. Puedes actualizar esta selección cuando hagas compras.',
                ),
                SwitchListTile(
                  title: const Text('Usar solo lo que tengo'),
                  subtitle: const Text(
                    'Incluye aceites y condimentos. Si lo desactivas, tu lista de compras incluirá lo que falte.',
                  ),
                  value: data.selection.strict,
                  onChanged: data.saving
                      ? null
                      : ref.read(pantryControllerProvider.notifier).strict,
                ),
                PantryFoodPicker(
                  selectedIds: data.selection.foodIds,
                  enabled: !data.saving,
                  onToggle: ref.read(pantryControllerProvider.notifier).toggle,
                ),
                if (data.error != null) CajaError(mensaje: data.error),
              ],
            ),
          ),
          bottomNavigationBar: current == null
              ? null
              : SafeArea(
                  minimum: const EdgeInsets.all(16),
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
                          : Icons.kitchen_outlined,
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
    );
  }
}
