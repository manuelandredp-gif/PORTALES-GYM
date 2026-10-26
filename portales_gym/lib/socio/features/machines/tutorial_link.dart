import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shared/utils/external_tutorial.dart';

class TutorialLink extends StatelessWidget {
  const TutorialLink({
    super.key,
    required this.url,
    this.title = 'Ver cómo se hace',
  });
  final String url, title;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FilledButton.tonalIcon(
        icon: const Icon(Icons.play_circle_outline),
        label: Text(title),
        onPressed: tutorialUri(url) == null
            ? null
            : () async {
                final opened = await openTutorial(url);
                if (!context.mounted) return;
                if (!opened) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'No se pudo abrir el video. Puedes copiar el enlace de abajo.',
                      ),
                    ),
                  );
                }
              },
      ),
      TextButton.icon(
        icon: const Icon(Icons.copy),
        label: const Text('Copiar enlace del video'),
        onPressed: tutorialUri(url) == null
            ? null
            : () async {
                await Clipboard.setData(ClipboardData(text: url));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Enlace copiado.')),
                  );
                }
              },
      ),
    ],
  );
}
