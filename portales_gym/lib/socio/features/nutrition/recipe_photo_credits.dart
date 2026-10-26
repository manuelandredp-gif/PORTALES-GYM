import 'package:flutter/material.dart';

import '../../../core/models/nutrition.dart';
import 'recipe_photo_catalog.dart';
import 'recipe_photo_reference.dart';

class RecipePhotoCreditButton extends StatelessWidget {
  const RecipePhotoCreditButton({super.key, required this.reference});
  final RecipePhotoReference reference;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: 'Foto de referencia y créditos',
    style: IconButton.styleFrom(
      backgroundColor: Colors.black87,
      foregroundColor: Colors.white,
    ),
    icon: const Icon(Icons.info_outline),
    onPressed: () async {
      await showDialog<void>(
        context: context,
        builder: (_) => _RecipePhotoCreditDialog(reference: reference),
      );
    },
  );
}

class _RecipePhotoCreditDialog extends StatelessWidget {
  const _RecipePhotoCreditDialog({required this.reference});
  final RecipePhotoReference reference;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Fotografía de referencia'),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Esta foto real se comparte entre variantes de una '
          'preparación. Puede mostrar ingredientes diferentes; para cocinar '
          'y calcular tu porción sigue la lista y los gramos de tu receta.',
        ),
        const SizedBox(height: 16),
        Text(reference.title),
        const SizedBox(height: 8),
        Text('Autor: ${reference.author}'),
        Text('Licencia: ${reference.license}'),
        const SizedBox(height: 12),
        SelectableText(reference.sourceUrl),
        const SizedBox(height: 8),
        SelectableText(reference.licenseUrl),
        const SizedBox(height: 12),
        const Text(
          'Adaptación: tamaño, márgenes y compresión WebP. '
          'No se generó una imagen nueva con IA.',
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cerrar'),
      ),
    ],
  );
}

class RecipePhotoNotice extends StatelessWidget {
  const RecipePhotoNotice({super.key, required this.recipe});
  final Recipe recipe;

  @override
  Widget build(BuildContext context) => Text(
    RecipePhotoCatalog.reference(recipe.id, recipe.name) == null
        ? 'Foto ilustrativa; consulta las cantidades de tu receta.'
        : 'Foto real de referencia, compartida por variantes. '
              'Consulta los gramos de tu receta y el botón de créditos.',
    style: Theme.of(context).textTheme.bodySmall,
  );
}
