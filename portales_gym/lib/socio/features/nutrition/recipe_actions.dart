import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/privacy/privacy_screen.dart';
import 'recipe_presentation.dart';

final recipeClipboardWriterProvider = Provider<Future<void> Function(String)>(
  (_) =>
      (text) => Clipboard.setData(ClipboardData(text: text)),
);

class RecipeShareButton extends ConsumerWidget {
  const RecipeShareButton({super.key, required this.data});
  final RecipePresentation data;
  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    tooltip: 'Compartir o copiar receta',
    icon: const Icon(Icons.share_outlined),
    onPressed: () => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      useSafeArea: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        minChildSize: .35,
        maxChildSize: .95,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Compartir receta',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const Text(
              'Copia la receta con sus cantidades para enviarla en tu aplicación de mensajes.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Copiar receta'),
              onPressed: () async {
                try {
                  await ref.read(recipeClipboardWriterProvider)(data.copyText);
                  if (!sheetContext.mounted) return;
                  Navigator.pop(sheetContext);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Receta copiada')),
                    );
                  }
                } catch (_) {
                  if (sheetContext.mounted) {
                    ScaffoldMessenger.of(sheetContext).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'No pudimos copiar la receta. Puedes seleccionar el texto.',
                        ),
                      ),
                    );
                  }
                }
              },
            ),
            const SizedBox(height: 18),
            SelectableText(data.copyText),
          ],
        ),
      ),
    ),
  );
}

class RecipeSourceButton extends StatelessWidget {
  const RecipeSourceButton({super.key});
  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
    icon: const Icon(Icons.open_in_new, size: 18),
    label: const Text('Ver tablas INS'),
    onPressed: () async {
      var opened = false;
      try {
        opened = await ProviderScope.containerOf(context, listen: false).read(
          externalDocumentOpenerProvider,
        )(Uri.parse('https://tablasperuanas.ins.gob.pe/'));
      } catch (_) {
        opened = false;
      }
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No pudimos abrir las tablas INS. Inténtalo con conexión.',
            ),
          ),
        );
      }
    },
  );
}
