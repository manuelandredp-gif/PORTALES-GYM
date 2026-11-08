import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/providers.dart';
import 'public_documents.dart';

final publicDocumentsProvider = Provider<PublicDocuments>(
  (_) => PublicDocuments.fromEnvironment(),
);
final externalDocumentOpenerProvider = Provider<Future<bool> Function(Uri)>(
  (_) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final documents = ref.watch(publicDocumentsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacidad y ayuda')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Tu información, bajo tu control.',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),
            const Text(
              'La app utiliza tu cuenta y las preferencias que compartes para mostrar tus planes. Las fotos de progreso tienen acceso privado. Los avisos del celular no incluyen tus medidas ni tus datos de salud.',
            ),
            const SizedBox(height: 16),
            const Text(
              'Para corregir datos, retirar tu consentimiento o resolver dudas, contacta a la administración de tu gimnasio.',
            ),
            const SizedBox(height: 24),
            for (final (label, url) in [
              ('Política de privacidad', documents.privacy),
              ('Términos del servicio', documents.terms),
              ('Información sobre eliminación', documents.deletion),
              ('Ayuda del gimnasio', documents.support),
            ])
              _DocumentTile(label: label, url: url),
            const SizedBox(height: 16),
            const Text(
              'Los documentos que figuren como pendientes todavía no han sido publicados por el gimnasio. Esta pantalla explica funciones de la app y no sustituye esos documentos.',
            ),
            const SizedBox(height: 16),
            if (ref.watch(sesionProvider).value == true)
              OutlinedButton.icon(
                onPressed: () => context.push('/perfil/eliminar'),
                icon: const Icon(Icons.person_remove_outlined),
                label: const Text('Eliminar mi cuenta'),
              ),
            TextButton(
              onPressed: () => context.push('/licencias'),
              child: const Text('Licencias de código y tipografías'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DocumentTile extends ConsumerWidget {
  const _DocumentTile({required this.label, required this.url});
  final String label, url;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uri = PublicDocuments.safeUrl(url);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.description_outlined),
      title: Text(label),
      subtitle: uri == null
          ? const Text('Pendiente de publicación')
          : Text(uri.host),
      trailing: uri == null ? null : const Icon(Icons.open_in_new),
      onTap: uri == null
          ? null
          : () async {
              bool opened;
              try {
                opened = await ref.read(externalDocumentOpenerProvider)(uri);
              } catch (_) {
                opened = false;
              }
              if (!context.mounted || opened) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'No se pudo abrir el documento. Inténtalo más tarde.',
                  ),
                ),
              );
            },
    );
  }
}
