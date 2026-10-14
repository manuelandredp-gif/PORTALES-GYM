import 'recipe_editor_dialog.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/repositories/admin_nutrition_repository.dart';
import '../../../design_system/design_system.dart';
import '../auth/rol_panel.dart';
import 'nutrition_admin_controller.dart';

/// Administración nutricional del gimnasio: elegir la política vigente y
/// habilitar/deshabilitar recetas de la biblioteca global. Solo owner/admin
/// pueden editar; el coach ve todo en modo lectura (y el backend también lo
/// rechaza si lo intentara).
class NutritionAdminScreen extends ConsumerWidget {
  const NutritionAdminScreen({super.key, required this.rol});

  final RolPanel rol;

  bool get _puedeEditar => rol != RolPanel.coach;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(nutricionAdminControllerProvider);
    final ctrl = ref.read(nutricionAdminControllerProvider.notifier);
    final textos = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(AppEspaciado.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Nutrición del gimnasio', style: textos.headlineSmall),
          const SizedBox(height: AppEspaciado.xs),
          Text(
            _puedeEditar
                ? 'Gestiona las recetas de tu gimnasio con el cálculo compartido de la app.'
                : 'Solo lectura: la configuración nutricional la cambian el administrador o el dueño.',
            style: textos.bodySmall,
          ),
          if (_puedeEditar)
            TextButton.icon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const RecipeEditorDialog(),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Agregar receta'),
            ),
          const SizedBox(height: AppEspaciado.l),
          CajaError(mensaje: estado.error?.mensaje),
          Expanded(
            child: _Contenido(
              estado: estado,
              puedeEditar: _puedeEditar,
              ctrl: ctrl,
            ),
          ),
        ],
      ),
    );
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido({
    required this.estado,
    required this.puedeEditar,
    required this.ctrl,
  });

  final NutricionAdminEstado estado;
  final bool puedeEditar;
  final NutricionAdminController ctrl;

  @override
  Widget build(BuildContext context) {
    if (estado.cargando && estado.datos == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final datos = estado.datos;
    if (datos == null) {
      return const Center(child: Text('No se pudo cargar la nutrición.'));
    }
    return ListView(
      children: [
        const _FormulaPolicy(),
        const SizedBox(height: AppEspaciado.l),
        Text(
          'Recetas (${datos.recetas.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppEspaciado.s),
        for (final receta in datos.recetas)
          _FilaReceta(
            receta: receta,
            habilitado: puedeEditar && !estado.guardando,
            onAlternar: (v) => ctrl.alternarReceta(receta.id, v),
          ),
      ],
    );
  }
}

class _FormulaPolicy extends StatelessWidget {
  const _FormulaPolicy();
  @override
  Widget build(BuildContext context) => const Card(
    child: Padding(
      padding: EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Cálculo compartido con el socio'),
          Text(
            'Mifflin–St Jeor · Bajar grasa: −500 kcal · Ganar músculo: +300 kcal · Mantener y tonificar: sin ajuste.',
          ),
          Text(
            'Mínimos configurados: 1500 kcal mujeres / 1800 kcal hombres. Los casos de revisión profesional conservan ese control.',
          ),
        ],
      ),
    ),
  );
}

class _FilaReceta extends StatelessWidget {
  const _FilaReceta({
    required this.receta,
    required this.habilitado,
    required this.onAlternar,
  });

  final RecetaGimnasio receta;
  final bool habilitado;
  final ValueChanged<bool> onAlternar;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: AppEspaciado.s),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppEspaciado.l,
          vertical: AppEspaciado.s,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(receta.nombre, style: textos.titleSmall),
                  Text(
                    '${receta.kcal.round()} kcal · P ${receta.proteinaG.round()} · '
                    'C ${receta.carbohidratosG.round()} · G ${receta.grasaG.round()}'
                    '${receta.tiposComida.isEmpty ? '' : ' · ${receta.tiposComida.join(', ')}'}',
                    style: textos.bodySmall,
                  ),
                  if (!receta.nutrientesCompletos)
                    Text(
                      'Nutrientes incompletos (ingredientes sin revisar)',
                      style: textos.bodySmall?.copyWith(
                        color: AppColores.alerta,
                      ),
                    ),
                ],
              ),
            ),
            if (habilitado)
              IconButton(
                tooltip: 'Editar o adaptar receta',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => RecipeEditorDialog(recipeId: receta.id),
                ),
              ),
            Switch(
              value: receta.habilitada,
              onChanged: habilitado ? onAlternar : null,
            ),
          ],
        ),
      ),
    );
  }
}
