import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/gym_notice.dart';
import '../../../design_system/design_system.dart';
import '../auth/rol_panel.dart';
import 'admin_notices_providers.dart';
import 'notice_editor_dialog.dart';

final _format = DateFormat('dd/MM/yyyy HH:mm');

/// Sección "Avisos" del panel (§7): estado, audiencia y lecturas; crear,
/// editar, programar y archivar. Solo admin/owner (el servidor lo exige).
class AdminNoticesScreen extends ConsumerWidget {
  const AdminNoticesScreen({super.key, required this.rol});
  final RolPanel rol;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textos = Theme.of(context).textTheme;
    if (rol == RolPanel.coach) {
      return Padding(
        padding: const EdgeInsets.all(AppEspaciado.xxl),
        child: Text(
          'La publicación de avisos corresponde a administración. Los socios ven los avisos en la app.',
          style: textos.bodyLarge,
        ),
      );
    }
    final board = ref.watch(adminNoticeBoardProvider);
    return Padding(
      padding: const EdgeInsets.all(AppEspaciado.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppEspaciado.m,
            runSpacing: AppEspaciado.m,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Avisos, eventos y clases', style: textos.headlineMedium),
              FilledButton.icon(
                onPressed: board.value == null
                    ? null
                    : () => _edit(context, ref, null, board.value!.audience),
                icon: const Icon(Icons.add),
                label: const Text('Nuevo aviso'),
              ),
              IconButton(
                tooltip: 'Actualizar avisos',
                onPressed: () => ref.invalidate(adminNoticeBoardProvider),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: AppEspaciado.l),
          Expanded(
            child: board.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    error is Failure
                        ? error.mensaje
                        : 'No se pudieron cargar los avisos.',
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(adminNoticeBoardProvider),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
              data: (data) => data.notices.isEmpty
                  ? const Text(
                      'Todavía no hay avisos. Crea el primero con «Nuevo aviso».',
                    )
                  : ListView.separated(
                      itemCount: data.notices.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppEspaciado.s),
                      itemBuilder: (context, i) => _NoticeRow(
                        item: data.notices[i],
                        onEdit: () => _edit(
                          context,
                          ref,
                          data.notices[i],
                          data.audience,
                        ),
                        onArchive: () => _archive(context, ref, data.notices[i]),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    AdminNotice? item,
    Map<NoticeSegment, int> audience,
  ) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => NoticeEditorDialog(initial: item, audience: audience),
    );
    if (saved == true) ref.invalidate(adminNoticeBoardProvider);
  }

  Future<void> _archive(
    BuildContext context,
    WidgetRef ref,
    AdminNotice item,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Archivar aviso?'),
        content: Text(
          '«${item.notice.title}» dejará de verse en la app. Sus lecturas se conservan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Archivar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final result = await ref
        .read(adminNoticeRepositoryProvider)
        .archive(item.notice.id);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(result.falloOnull?.mensaje ?? 'Aviso archivado.'),
      ),
    );
    if (result.esExito) ref.invalidate(adminNoticeBoardProvider);
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({
    required this.item,
    required this.onEdit,
    required this.onArchive,
  });
  final AdminNotice item;
  final VoidCallback onEdit, onArchive;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final n = item.notice;
    final archived = item.status == NoticeStatus.archivado;
    final reach = item.status == NoticeStatus.publicado
        ? '${item.reads} de ${item.reach} leyeron (${item.readRatePct} %)'
        : '${item.reads} lecturas';
    return Card(
      color: AppColores.superficie1,
      child: Padding(
        padding: const EdgeInsets.all(AppEspaciado.l),
        child: Wrap(
          spacing: AppEspaciado.l,
          runSpacing: AppEspaciado.s,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(n.title, style: textos.titleMedium),
                  const SizedBox(height: AppEspaciado.xxs),
                  Text(
                    '${n.type.label} · ${item.segment?.label ?? 'Audiencia desconocida (no visible)'}'
                    '${n.startsAt == null ? '' : ' · empieza ${_format.format(n.startsAt!.toLocal())}'}',
                    style: textos.bodySmall,
                  ),
                  Text(
                    item.status == NoticeStatus.programado
                        ? 'Se publica el ${_format.format(n.publishAt.toLocal())}'
                        : 'Fecha de publicación: ${_format.format(n.publishAt.toLocal())}',
                    style: textos.bodySmall,
                  ),
                ],
              ),
            ),
            Chip(
              avatar: Icon(switch (item.status) {
                NoticeStatus.borrador => Icons.edit_note,
                NoticeStatus.programado => Icons.schedule,
                NoticeStatus.publicado => Icons.check_circle_outline,
                NoticeStatus.archivado => Icons.inventory_2_outlined,
              }, size: 18),
              label: Text(item.status.label),
            ),
            Text(reach, style: textos.bodyMedium),
            if (!archived) ...[
              OutlinedButton(onPressed: onEdit, child: const Text('Editar')),
              TextButton(onPressed: onArchive, child: const Text('Archivar')),
            ],
          ],
        ),
      ),
    );
  }
}
