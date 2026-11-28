import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/gym_notice.dart';
import '../../../design_system/design_system.dart';
import 'notices_controller.dart';
import 'notices_screen.dart';

/// `/avisos/:id`: detalle; al abrirlo se marca como leído en el servidor.
class NoticeDetailScreen extends ConsumerStatefulWidget {
  const NoticeDetailScreen({super.key, required this.noticeId});
  final String noticeId;
  @override
  ConsumerState<NoticeDetailScreen> createState() => _NoticeDetailScreenState();
}

class _NoticeDetailScreenState extends ConsumerState<NoticeDetailScreen> {
  bool _requested = false;
  String? _readProblem;

  Future<void> _markRead() async {
    _requested = true;
    final result = await ref
        .read(myNoticesProvider.notifier)
        .markRead(widget.noticeId);
    if (!mounted || result.esExito) return;
    setState(
      () => _readProblem = result.falloOnull is SinConexion
          ? 'Sin conexión: se marcará como leído cuando vuelvas a abrirlo con internet.'
          : 'No se pudo marcar como leído. ${result.falloOnull!.mensaje}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(myNoticesProvider);
    final notice = feed.value?.byId(widget.noticeId);
    if (notice != null && !_requested) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_requested) unawaited(_markRead());
      });
    }
    return Scaffold(
      appBar: AppBar(title: Text(notice?.type.label ?? 'Aviso')),
      body: feed.isLoading && notice == null
          ? const Center(child: CircularProgressIndicator())
          : MobilePage(
              children: [
                if (notice == null)
                  MobileEmptyState(
                    icon: Icons.notifications_off_outlined,
                    title: 'Aviso no disponible',
                    detail: feed.hasError
                        ? 'No se pudo cargar. Revisa tu conexión.'
                        : 'Puede haber sido retirado o no estar dirigido a ti.',
                    action: FilledButton(
                      onPressed: () => ref.invalidate(myNoticesProvider),
                      child: const Text('Reintentar'),
                    ),
                  )
                else
                  _Body(notice: notice, readProblem: _readProblem),
              ],
            ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.notice, required this.readProblem});
  final GymNotice notice;
  final String? readProblem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(noticeIcon(notice.type), color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Text(notice.type.label, style: theme.textTheme.labelLarge),
          ],
        ),
        const SizedBox(height: 8),
        Text(notice.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(
          'Publicado el ${noticeDate.format(notice.publishAt.toLocal())}',
          style: theme.textTheme.bodySmall,
        ),
        if (notice.startsAt != null) ...[
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.schedule),
              title: Text(
                'Empieza: ${noticeDateTime.format(notice.startsAt!.toLocal())}',
              ),
              subtitle: notice.endsAt == null
                  ? null
                  : Text(
                      'Termina: ${noticeDateTime.format(notice.endsAt!.toLocal())}',
                    ),
            ),
          ),
        ],
        if (notice.imageUrl != null) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              notice.imageUrl!,
              cacheWidth: 900,
              semanticLabel: 'Imagen del aviso',
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ],
        if (notice.body != null) ...[
          const SizedBox(height: 16),
          SelectableText(notice.body!, style: theme.textTheme.bodyLarge),
        ],
        if (readProblem != null) ...[
          const SizedBox(height: 16),
          Text(readProblem!, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }
}
