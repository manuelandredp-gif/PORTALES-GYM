import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/progress.dart';
import 'progress_providers.dart';

final _day = DateFormat('dd/MM/yyyy');

/// Fotos de progreso privadas: solo el socio las ve (RLS + bucket privado).
class ProgressPhotosPanel extends ConsumerStatefulWidget {
  const ProgressPhotosPanel({super.key});
  @override
  ConsumerState<ProgressPhotosPanel> createState() =>
      _ProgressPhotosPanelState();
}

class _ProgressPhotosPanelState extends ConsumerState<ProgressPhotosPanel> {
  bool _busy = false;
  String? _error, _message;

  Future<void> _add({bool camera = false}) async {
    setState(() {
      _busy = true;
      _error = _message = null;
    });
    final String? problem;
    try {
      final picked = await ref.read(
        camera ? progressCameraPickerProvider : progressPhotoPickerProvider,
      )();
      if (picked == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final compressed = await ref
          .read(photoCompressorProvider)
          .compress(picked);
      if (!mounted) return;
      final bytes = compressed.valorOnull;
      if (bytes == null) {
        problem = compressed.falloOnull!.mensaje;
      } else {
        final result = await ref
            .read(progressRepositoryProvider)
            .addPhoto(bytes, progressToday(ref));
        problem = result.falloOnull?.mensaje;
        if (result.esExito) ref.invalidate(progressProvider);
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = camera
              ? 'No se pudo abrir la cámara. Revisa el permiso en Ajustes.'
              : 'No se pudo abrir la galería.';
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = problem;
      _message = problem == null ? 'Foto guardada de forma privada.' : null;
    });
  }

  Future<void> _open(ProgressPhoto photo) async {
    final delete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Foto del ${_day.format(photo.takenOn)}'),
        content: SizedBox(
          width: 360,
          child: AspectRatio(aspectRatio: 3 / 4, child: _PhotoTile(photo)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Borrar foto'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
    if (delete != true || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Borrar esta foto?'),
        content: const Text(
          'Se elimina del almacenamiento y no se puede recuperar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final result = await ref
        .read(progressRepositoryProvider)
        .deletePhoto(photo);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje;
      _message = result.esExito ? 'Foto borrada.' : null;
    });
    if (result.esExito) ref.invalidate(progressProvider);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = ref.watch(progressProvider);
    final snapshot = progress.value;
    final canAdd =
        !_busy &&
        snapshot != null &&
        !snapshot.fromCache &&
        !snapshot.photoLimitReached;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.lock_outline),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Fotos privadas',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const Text(
              'Solo tú las ves: ni tu coach ni el gimnasio tienen acceso. Se reducen y se les quitan los datos de ubicación antes de subirlas.',
            ),
            const SizedBox(height: 12),
            progress.when(
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => Text(
                error is Failure
                    ? error.mensaje
                    : 'No se pudieron cargar tus fotos.',
              ),
              data: (snapshot) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${snapshot.photos.length} de ${snapshot.photoLimit} fotos',
                  ),
                  if (snapshot.fromCache)
                    const Text(
                      'Sin conexión: las fotos se ven al recuperar internet.',
                    ),
                  if (snapshot.photoLimitReached)
                    const Text(
                      'Llegaste al máximo. Borra alguna para subir otra.',
                    ),
                  const SizedBox(height: 8),
                  if (snapshot.photos.isEmpty)
                    const Text(
                      'Aún no tienes fotos. Una por mes ayuda a ver cambios.',
                    )
                  else
                    LayoutBuilder(
                      builder: (context, constraints) => GridView.count(
                        crossAxisCount: constraints.maxWidth > 420 ? 4 : 3,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 3 / 4,
                        children: [
                          for (final photo in snapshot.photos)
                            Semantics(
                              button: true,
                              label:
                                  'Foto del ${_day.format(photo.takenOn)}. Abrir',
                              excludeSemantics: true,
                              child: InkWell(
                                onTap: _busy ? null : () => _open(photo),
                                child: snapshot.fromCache
                                    ? const _Placeholder('Sin conexión')
                                    : _PhotoTile(photo),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            if (_message != null) ...[
              const SizedBox(height: 8),
              Text(_message!),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: canAdd ? () => _add(camera: true) : null,
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(_busy ? 'Procesando…' : 'Tomar foto'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: canAdd ? _add : null,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Agregar foto de la galería'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoTile extends ConsumerWidget {
  const _PhotoTile(this.photo);
  final ProgressPhoto photo;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: ref
        .watch(progressPhotoUrlsProvider)
        .when(
          loading: () => const _Placeholder('Cargando'),
          error: (_, _) => const _Placeholder('No disponible'),
          data: (urls) => switch (urls[photo.id]) {
            final url? => Image.network(
              url,
              fit: BoxFit.cover,
              cacheWidth: 480,
              errorBuilder: (_, _, _) => const _Placeholder('No disponible'),
            ),
            null => const _Placeholder('No disponible'),
          },
        ),
  );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Text(text, textAlign: TextAlign.center),
      ),
    ),
  );
}
