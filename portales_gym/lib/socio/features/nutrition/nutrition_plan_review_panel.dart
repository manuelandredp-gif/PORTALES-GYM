import 'package:flutter/material.dart';

import '../../../core/models/nutrition.dart';
import '../../../core/models/nutrition_plan_review.dart';

class NutritionPlanReviewPanel extends StatelessWidget {
  const NutritionPlanReviewPanel({
    super.key,
    required this.plan,
    this.initiallyExpanded = false,
  });
  final NutritionPlan plan;
  final bool initiallyExpanded;
  @override
  Widget build(BuildContext context) {
    final review = NutritionPlanReview(plan);
    return Card(
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        leading: const Icon(Icons.balance_outlined),
        title: const Text('Tus platos frente a tu objetivo'),
        subtitle: Text(
          review.outsideEnergyTolerance
              ? 'La energía del plan se aleja más del 5 % de la meta'
              : 'Energía y macronutrientes del día',
        ),
        childrenPadding: const EdgeInsets.all(16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Compara lo previsto, incluidas las porciones y tus extras. No representa lo que has comido.',
          ),
          const SizedBox(height: 12),
          for (final row in review.nutrients)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.label,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    '${row.planned.toStringAsFixed(1)} ${row.unit} previstos · meta ${row.target.toStringAsFixed(1)} ${row.unit}',
                  ),
                  Text(
                    row.differencePercent == null
                        ? 'No se puede comparar sin una meta válida.'
                        : 'Diferencia ${row.difference >= 0 ? '+' : ''}${row.difference.toStringAsFixed(1)} ${row.unit} (${row.differencePercent! >= 0 ? '+' : ''}${row.differencePercent!.toStringAsFixed(1)} %)',
                  ),
                ],
              ),
            ),
          Text(
            'Carbohidratos totales del menú: ${plan.actualCarbs.toStringAsFixed(1)} g. La meta energética usa carbohidratos disponibles y el catálogo todavía no ofrece ese dato para todas las recetas.',
          ),
          const SizedBox(height: 8),
          const Text(
            'Pesos y nutrientes se calculan con la composición del alimento y su estado indicado: crudo y cocido no son intercambiables. Los valores son estimaciones, no una medición exacta de cada plato.',
          ),
          const SizedBox(height: 8),
          const Text(
            'Varía verduras, frutas, legumbres y cereales integrales. Esta vista no verifica toda la fibra, vitaminas o minerales del día.',
          ),
          const SizedBox(height: 8),
          const Text(
            'El 5 % es la tolerancia de ajuste del plan en la app; no es un umbral médico. Revisa cambios y necesidades individuales con tu nutricionista.',
          ),
        ],
      ),
    );
  }
}
