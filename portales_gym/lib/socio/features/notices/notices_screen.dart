import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/achievement.dart';
import '../../../core/models/gym_notice.dart';
import '../../../design_system/design_system.dart';
import '../../widgets/member_tabs.dart';
import '../achievements/achievement_provider.dart';
import 'notices_controller.dart';

final noticeDate = DateFormat('dd/MM/yyyy');
final noticeDateTime = DateFormat('dd/MM/yyyy HH:mm');
final _hour = DateFormat('HH:mm');

IconData noticeIcon(NoticeType type) => switch (type) {
  NoticeType.aviso => Icons.campaign_outlined,
  NoticeType.evento => Icons.event_outlined,
  NoticeType.clase => Icons.sports_gymnastics,
};

/// Una fila de la bandeja: un aviso del gimnasio o un logro desbloqueado.
class _Entry {
  const _Entry({
    required this.when,
    required this.icon,
    required this.label,
    required this.title,
    required this.route,
    this.detail,
    this.unread = false,
    this.isAchievement = false,
  });
  final DateTime when;
  final IconData icon;
  final String label, title, route;
  final String? detail;
  final bool unread, isAchievement;
}

enum _Tab { todas, avisos, logros }

/// `/avisos`: bandeja con avisos, eventos y clases del gimnasio y los logros
/// que ya desbloqueaste, separados por día.
class NoticesScreen extends ConsumerStatefulWidget {
  const NoticesScreen({super.key});
  @override
  ConsumerState<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends ConsumerState<NoticesScreen> {
  _Tab _tab = _Tab.todas;

  List<_Entry> _entries(NoticeFeed feed) {
    final achievements = ref.watch(achievementsProvider).value;
    final byId = <String, Achievement>{
      for (final a in achievements?.all ?? <Achievement>[]) a.id: a,
    };
    return [
      if (_tab != _Tab.logros)
        for (final n in feed.notices)
          _Entry(
            when: n.publishAt.toLocal(),
            icon: noticeIcon(n.type),
            label: n.type.label,
            title: n.title,
            detail: n.startsAt == null
                ? n.body
                : 'Empieza el ${noticeDateTime.format(n.startsAt!.toLocal())}',
            route: '/avisos/${n.id}',
            unread: !n.isRead,
          ),
      if (_tab != _Tab.avisos && achievements != null)
        for (final e in achievements.unlocked.entries)
          if (byId[e.key] case final a?)
            _Entry(
              when: e.value.toLocal(),
              icon: Icons.emoji_events_outlined,
              label: 'Logro',
              title: '¡Nuevo logro! ${a.title}',
              detail: a.description,
              route: '/logros',
              isAchievement: true,
            ),
    ]..sort((a, b) => b.when.compareTo(a.when));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notificaciones')),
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
            final entries = _entries(feed);
            return RefreshIndicator(
              onRefresh: () => ref.refresh(myNoticesProvider.future),
              child: MobilePage(
                children: [
                  MobileHeading(
                    title: 'Avisos, recordatorios y logros.',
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
                  MemberTabs(
                    labels: const ['Todas', 'Avisos', 'Logros'],
                    selected: _tab.index,
                    onSelected: (i) => setState(() => _tab = _Tab.values[i]),
                  ),
                  const SizedBox(height: 16),
                  if (entries.isEmpty)
                    MobileEmptyState(
                      icon: Icons.notifications_none,
                      title: _tab == _Tab.logros
                          ? 'Aún no hay logros'
                          : 'Aún no hay avisos',
                      detail: _tab == _Tab.logros
                          ? 'Cuando desbloquees un logro aparecerá aquí.'
                          : 'Aquí verás horarios, eventos y clases que publique tu gimnasio.',
                    ),
                  ..._grouped(context, entries),
                ],
              ),
            );
          },
        ),
  );

  List<Widget> _grouped(BuildContext context, List<_Entry> entries) {
    final today = DateUtils.dateOnly(DateTime.now());
    String group(DateTime d) {
      final days = today.difference(DateUtils.dateOnly(d)).inDays;
      return days <= 0
          ? 'Hoy'
          : days == 1
          ? 'Ayer'
          : 'Anteriores';
    }

    final widgets = <Widget>[];
    String? current;
    for (final entry in entries) {
      final name = group(entry.when);
      if (name != current) {
        current = name;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 10),
            child: Text(name, style: Theme.of(context).textTheme.titleMedium),
          ),
        );
      }
      widgets.add(_EntryTile(entry: entry, today: today));
    }
    return widgets;
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.today});
  final _Entry entry;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final recent = today.difference(DateUtils.dateOnly(entry.when)).inDays <= 1;
    final time = recent
        ? _hour.format(entry.when)
        : noticeDate.format(entry.when);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: entry.unread
                ? colors.primary.withValues(alpha: .6)
                : colors.outlineVariant,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => entry.isAchievement
              ? context.go(entry.route)
              : context.push(entry.route),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SizedBox.square(
                    dimension: 44,
                    child: Icon(entry.icon, color: colors.primary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(entry.label, style: theme.textTheme.labelLarge),
                          if (entry.unread)
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.primary,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                child: Text(
                                  'Nuevo',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.onPrimary,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        entry.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: entry.unread
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (entry.detail != null &&
                          entry.detail!.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          entry.detail!.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(time, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
