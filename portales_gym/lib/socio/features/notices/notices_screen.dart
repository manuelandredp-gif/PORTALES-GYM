import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/gym_notice.dart';
import '../../../design_system/design_system.dart';
import 'notices_controller.dart';

final noticeDate = DateFormat('dd/MM/yyyy');
final noticeDateTime = DateFormat('dd/MM/yyyy HH:mm');

IconData noticeIcon(NoticeType type) => switch (type) {
  NoticeType.aviso => Icons.campaign_outlined,
  NoticeType.evento => Icons.event_outlined,
  NoticeType.clase => Icons.sports_gymnastics,
};

/// `/avisos`: avisos, eventos y clases del gimnasio dirigidos al socio.
class NoticesScreen extends ConsumerStatefulWidget {
  const NoticesScreen({super.key});
  @override
  ConsumerState<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends ConsumerState<NoticesScreen> {
  NoticeType? _filter;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Avisos')),
    body: ref
        .watch(myNoticesProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => MobilePage(
            children: [
              MobileEmptyState(
                icon: Icons.wifi_off,
                title: 'No se pudieron cargar los avisos',
                detail: error is Failure
                    ? error.mensaje
                    : 'Inténtalo de nuevo en un momento.',
                action: FilledButton(
                  onPressed: () => ref.invalidate(myNoticesProvider),
                  child: const Text('Reintentar'),
                ),
              ),
            ],
          ),
          data: (feed) {
            final shown = feed.notices
                .where((n) => _filter == null || n.type == _filter)
                .toList();
            return RefreshIndicator(
              onRefresh: () => ref.refresh(myNoticesProvider.future),
              child: MobilePage(
                children: [
                  MobileHeading(
                    title: 'Novedades del gimnasio',
                    description: feed.unread == 0
                        ? 'Estás al día.'
                        : feed.unread == 1
                        ? 'Tienes 1 aviso sin leer.'
                        : 'Tienes ${feed.unread} avisos sin leer.',
                  ),
                  if (feed.fromCache)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Sin conexión: ves los avisos descargados la última vez.',
                      ),
                    ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Todos'),
                        selected: _filter == null,
                        onSelected: (_) => setState(() => _filter = null),
                      ),
                      for (final type in NoticeType.values)
                        ChoiceChip(
                          label: Text('${type.label}s'),
                          selected: _filter == type,
                          onSelected: (_) => setState(() => _filter = type),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (shown.isEmpty)
                    MobileEmptyState(
                      icon: Icons.notifications_none,
                      title: feed.notices.isEmpty
                          ? 'Aún no hay avisos'
                          : 'Nada en esta categoría',
                      detail: 'Aquí verás horarios, eventos y clases que publique tu gimnasio.',
                    ),
                  for (final notice in shown) _NoticeTile(notice: notice),
                ],
              ),
            );
          },
        ),
  );
}

class _NoticeTile extends StatelessWidget {
  const _NoticeTile({required this.notice});
  final GymNotice notice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final when = notice.startsAt == null
        ? 'Publicado el ${noticeDate.format(notice.publishAt.toLocal())}'
        : 'Empieza el ${noticeDateTime.format(notice.startsAt!.toLocal())}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => context.push('/avisos/${notice.id}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(noticeIcon(notice.type), color: theme.colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            notice.type.label,
                            style: theme.textTheme.labelLarge,
                          ),
                          if (!notice.isRead)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'Nuevo',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.onPrimary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notice.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: notice.isRead
                              ? FontWeight.w400
                              : FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(when, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
