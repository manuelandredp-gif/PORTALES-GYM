import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/achievement.dart';
import '../../../design_system/design_system.dart';
import '../../widgets/member_feature_widgets.dart';
import '../../widgets/member_tabs.dart';
import 'achievement_provider.dart';

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      title: const Text('Mis logros'),
      actions: const [AppBarBadge(icon: Icons.emoji_events)],
    ),
    body: ref
        .watch(achievementsProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => MobilePage(
            children: [
              MobileEmptyState(
                icon: Icons.emoji_events_outlined,
                title: 'Tus logros estarán aquí',
                detail: error is Failure
                    ? error.mensaje
                    : 'No se pudieron cargar tus logros.',
                action: FilledButton.icon(
                  onPressed: () => ref.invalidate(achievementsProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Volver a intentar'),
                ),
              ),
            ],
          ),
          data: (data) => AchievementsContent(data: data),
        ),
  );
}

class AppBarBadge extends StatelessWidget {
  const AppBarBadge({super.key, required this.icon});
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 16),
    child: ExcludeSemantics(
      child: Icon(icon, color: Theme.of(context).colorScheme.primary),
    ),
  );
}

class AchievementsContent extends ConsumerWidget {
  const AchievementsContent({super.key, required this.data});
  final AchievementsState data;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = data.filtered.where((badge) => badge.unlocked).toList();
    final pending = data.filtered.where((badge) => !badge.unlocked).toList()
      ..sort((a, b) => b.progress.compareTo(a.progress));
    return MobilePage(
      children: [
        const SizedBox(height: 8),
        AchievementSummaryCard(data: data),
        const SizedBox(height: 16),
        MemberShortcut(
          icon: Icons.bar_chart_rounded,
          title: 'Récords personales',
          onTap: () => context.push('/records'),
        ),
        const SizedBox(height: 16),
        MemberTabs(
          labels: const ['Todas', 'Entreno', 'Constancia', 'Más'],
          selected: _tabFor(data.selectedCategory),
          onSelected: (tab) => ref
              .read(achievementsProvider.notifier)
              .filterByCategory(_categoryFor(tab)),
        ),
        const SizedBox(height: 16),
        Text(
          'Insignias desbloqueadas',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (unlocked.isEmpty)
          const Text('Aún no hay insignias desbloqueadas en esta categoría.')
        else
          AchievementBadgeGrid(progress: unlocked),
        const SizedBox(height: 16),
        Text(
          'Metas pendientes',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (pending.isEmpty)
          const Text('No hay metas pendientes en esta categoría.')
        else
          AchievementBadgeGrid(progress: pending),
        const SizedBox(height: 20),
      ],
    );
  }
}

class AchievementSummaryCard extends StatelessWidget {
  const AchievementSummaryCard({super.key, required this.data});
  final AchievementsState data;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final level = _AchievementLevel.fromUnlocked(data.totalUnlocked);
    final radius = BorderRadius.circular(MobileStyle.of(context).featureRadius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: .4),
        ),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            Color.alphaBlend(
              theme.colorScheme.primary.withValues(alpha: .08),
              theme.colorScheme.surface,
            ),
            theme.colorScheme.surface.withValues(alpha: .97),
          ],
        ),
      ),
      child: _summary(context, level),
    );
  }

  Widget _summary(BuildContext context, _AchievementLevel level) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.emoji_events_rounded,
                size: 44,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NIVEL ${level.number}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.8,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    Text(level.name, style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '${level.xp} / ${level.nextXp} XP',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          AchievementBar(value: level.progress, height: 10),
          const SizedBox(height: 10),
          Text(
            '${data.totalUnlocked} de ${data.totalAvailable} insignias desbloqueadas',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AchievementLevel {
  const _AchievementLevel(this.number, this.name, this.xp, this.nextXp);
  final int number, xp, nextXp;
  final String name;

  double get progress => (xp % 500) / 500;

  // El servidor no tiene nivel ni XP: solo se deriva para la presentación.
  // Cada insignia desbloqueada vale 100 XP y cada 500 XP sube un nivel.
  factory _AchievementLevel.fromUnlocked(int unlocked) {
    final xp = unlocked * 100;
    final number = xp ~/ 500 + 1;
    final name = switch (number) {
      1 => 'En camino',
      2 => 'Constante',
      3 => 'Comprometido',
      4 => 'Imparable',
      _ => 'Leyenda Portales',
    };
    return _AchievementLevel(number, name, xp, number * 500);
  }
}

int _tabFor(AchievementCategory? category) => switch (category) {
  null => 0,
  AchievementCategory.entrenamiento || AchievementCategory.fuerza => 1,
  AchievementCategory.asistencia || AchievementCategory.constancia => 2,
  _ => 3,
};

AchievementCategory? _categoryFor(int tab) => switch (tab) {
  0 => null,
  1 => AchievementCategory.entrenamiento,
  2 => AchievementCategory.constancia,
  _ => AchievementCategory.nutricion,
};

class AchievementBadgeGrid extends StatelessWidget {
  const AchievementBadgeGrid({super.key, required this.progress});
  final List<AchievementProgress> progress;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final largeText = MediaQuery.textScalerOf(context).scale(14) >= 20;
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          mainAxisExtent: largeText ? 280 : 168,
        ),
        itemCount: progress.length,
        itemBuilder: (_, index) => AchievementBadge(progress: progress[index]),
      );
    },
  );
}

class AchievementBadge extends StatelessWidget {
  const AchievementBadge({super.key, required this.progress});
  final AchievementProgress progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final achievement = progress.achievement;
    final unlocked = progress.unlocked;
    final inProgress = !unlocked && progress.safeCurrent > 0;
    final status = unlocked
        ? 'Desbloqueada'
        : inProgress
        ? 'En progreso, ${progress.progressLabel}'
        : 'Bloqueada';
    final icon = unlocked
        ? achievementIcon(achievement.icon)
        : inProgress
        ? achievementIcon(achievement.icon)
        : Icons.lock_outline_rounded;
    final color = unlocked
        ? theme.colorScheme.primary
        : inProgress
        ? theme.colorScheme.secondary
        : theme.colorScheme.onSurfaceVariant;
    return Semantics(
      button: true,
      label: '${achievement.title}. $status.',
      hint: 'Ver detalle de la insignia',
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => showAchievementDetail(context, progress),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 34),
                const SizedBox(height: 7),
                Text(
                  achievement.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                if (unlocked)
                  const _BadgeStatus(icon: Icons.check_circle, text: 'Lista')
                else if (inProgress) ...[
                  AchievementBar(value: progress.progress, height: 5),
                  const SizedBox(height: 4),
                  Text(
                    progress.progressLabel,
                    style: theme.textTheme.labelSmall,
                  ),
                ] else
                  const _BadgeStatus(
                    icon: Icons.lock_outline,
                    text: 'Bloqueada',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BadgeStatus extends StatelessWidget {
  const _BadgeStatus({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14),
      const SizedBox(width: 3),
      Flexible(
        child: Text(text, style: Theme.of(context).textTheme.labelSmall),
      ),
    ],
  );
}

Future<void> showCategorySummary(
  BuildContext context,
  AchievementsState data,
  ValueChanged<AchievementCategory> onSelect,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (sheet) {
    final theme = Theme.of(sheet);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Progreso por categoría',
              style: theme.textTheme.titleLarge,
            ),
          ),
          for (final category in AchievementCategory.values)
            if (data.countFor(category) case (final done, final total)
                when total > 0)
              ListTile(
                title: Text(category.label),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: AchievementBar(value: done / total),
                ),
                trailing: Text(
                  '$done/$total',
                  style: theme.textTheme.labelLarge,
                ),
                onTap: () {
                  Navigator.of(sheet).pop();
                  onSelect(category);
                },
              ),
        ],
      ),
    );
  },
);

class AchievementBar extends StatelessWidget {
  const AchievementBar({super.key, required this.value, this.height = 6});
  final double value;
  final double height;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: value,
        minHeight: height,
        color: colors.primary,
        backgroundColor: colors.onSurface.withValues(alpha: .12),
      ),
    );
  }
}

class AchievementCategoryFilter extends StatelessWidget {
  const AchievementCategoryFilter({
    super.key,
    required this.selected,
    required this.onChanged,
  });
  final AchievementCategory? selected;
  final ValueChanged<AchievementCategory?> onChanged;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.textScalerOf(context).scale(16) > 24 ? 64 : 44,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        _chip(context, null, 'Todos'),
        for (final category in AchievementCategory.values)
          _chip(context, category, category.label),
      ],
    ),
  );

  Widget _chip(
    BuildContext context,
    AchievementCategory? category,
    String label,
  ) {
    final colors = Theme.of(context).colorScheme;
    final isSelected = category == selected;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        selected: isSelected,
        showCheckmark: false,
        label: Text(label),
        labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: isSelected ? colors.onPrimary : colors.onSurface,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: StadiumBorder(
          side: BorderSide(
            color: isSelected ? colors.primary : colors.outlineVariant,
          ),
        ),
        color: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colors.primary
              : colors.surfaceContainerHigh,
        ),
        onSelected: (_) => onChanged(isSelected ? null : category),
      ),
    );
  }
}

enum AchievementTier {
  facil('Fácil', Color(0xFF34C759)),
  medio('Medio', Color(0xFF9B6BFF)),
  dificil('Difícil', Color(0xFFFF9F0A)),
  muyDificil('Muy difícil', Color(0xFFFF453A)),
  legendario('Legendario', Color(0xFFFFD60A));

  const AchievementTier(this.label, this.color);
  final String label;
  final Color color;

  static AchievementTier of(int difficulty) => difficulty <= 20
      ? facil
      : difficulty <= 40
      ? medio
      : difficulty <= 60
      ? dificil
      : difficulty <= 75
      ? muyDificil
      : legendario;
}

class AchievementTile extends StatelessWidget {
  const AchievementTile({super.key, required this.progress});
  final AchievementProgress progress;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final achievement = progress.achievement;
    final unlocked = progress.unlocked;
    final inProgress = !unlocked && progress.current > 0;
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 24;
    final badge = inProgress
        ? const AchievementPill(label: 'En progreso')
        : AchievementPill(
            label: AchievementTier.of(achievement.difficulty).label,
            color: AchievementTier.of(achievement.difficulty).color,
          );
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showAchievementDetail(context, progress),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 6, 14),
          child: Row(
            children: [
              AchievementIcon(
                icon: achievement.icon,
                unlocked: unlocked,
                difficulty: achievement.difficulty,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            achievement.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (!largeText) ...[const SizedBox(width: 8), badge],
                      ],
                    ),
                    if (largeText) ...[const SizedBox(height: 4), badge],
                    const SizedBox(height: 2),
                    Text(
                      achievement.description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (unlocked)
                      const AchievementUnlockedLabel()
                    else
                      Row(
                        children: [
                          Expanded(
                            child: AchievementBar(value: progress.progress),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            progress.progressLabel.replaceAll(' ', ''),
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              ExcludeSemantics(
                child: Icon(
                  Icons.chevron_right,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AchievementUnlockedLabel extends StatelessWidget {
  const AchievementUnlockedLabel({super.key});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(Icons.check_circle, size: 16, color: theme.colorScheme.primary),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Desbloqueado',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class AchievementPill extends StatelessWidget {
  const AchievementPill({super.key, required this.label, this.color});
  final String label;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = color ?? theme.colorScheme.onSurface;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: tint.withValues(alpha: color == null ? .08 : .16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: color ?? theme.colorScheme.onSurfaceVariant,
            fontSize: 10,
            letterSpacing: .2,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class AchievementIcon extends StatelessWidget {
  const AchievementIcon({
    super.key,
    required this.icon,
    required this.unlocked,
    required this.difficulty,
    this.size = 52,
  });
  final String icon;
  final bool unlocked;
  final int difficulty;
  final double size;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = unlocked
        ? AchievementTier.of(difficulty).color
        : theme.colorScheme.onSurfaceVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: unlocked ? .18 : .10),
        border: Border.all(
          color: color.withValues(alpha: unlocked ? .75 : .25),
          width: 2,
        ),
      ),
      child: SizedBox.square(
        dimension: size,
        child: Icon(achievementIcon(icon), size: size * .48, color: color),
      ),
    );
  }
}

Future<void> showAchievementDetail(
  BuildContext context,
  AchievementProgress progress,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) {
    final theme = Theme.of(context);
    final achievement = progress.achievement;
    final tier = AchievementTier.of(achievement.difficulty);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AchievementIcon(
              icon: achievement.icon,
              unlocked: progress.unlocked,
              difficulty: achievement.difficulty,
              size: 84,
            ),
            const SizedBox(height: 16),
            Text(
              achievement.title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            AchievementPill(label: tier.label, color: tier.color),
            const SizedBox(height: 12),
            Text(
              achievement.description,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Condición', style: theme.textTheme.labelLarge),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Meta registrada: ${achievement.threshold} ${achievement.metric}.',
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 20),
            if (progress.unlocked)
              Column(
                children: [
                  const Center(child: AchievementUnlockedLabel()),
                  if (progress.unlockedAt case final date?) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Desbloqueada el ${MaterialLocalizations.of(context).formatMediumDate(date.toLocal())}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              )
            else ...[
              AchievementBar(value: progress.progress, height: 8),
              const SizedBox(height: 8),
              Text(
                'Llevas ${progress.progressLabel}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  },
);

IconData achievementIcon(String name) => switch (name) {
  'directions_walk' => Icons.directions_walk,
  'local_fire_department' => Icons.local_fire_department,
  'star_outline' => Icons.star_outline,
  'star' => Icons.star,
  'whatshot' => Icons.whatshot,
  'military_tech' => Icons.military_tech,
  'emoji_events' => Icons.emoji_events,
  'workspace_premium' => Icons.workspace_premium,
  'diamond' => Icons.diamond,
  'fitness_center' => Icons.fitness_center,
  'speed' => Icons.speed,
  'shield' => Icons.shield,
  'auto_awesome' => Icons.auto_awesome,
  'trending_up' => Icons.trending_up,
  'arrow_upward' => Icons.arrow_upward,
  'bolt' => Icons.bolt,
  'event_available' => Icons.event_available,
  'calendar_month' => Icons.calendar_month,
  'date_range' => Icons.date_range,
  'verified' => Icons.verified,
  'person' => Icons.person,
  'photo_camera' => Icons.photo_camera,
  'assignment_turned_in' => Icons.assignment_turned_in,
  'badge' => Icons.badge,
  'share' => Icons.share,
  'restaurant' => Icons.restaurant,
  'menu_book' => Icons.menu_book,
  'play_arrow' => Icons.play_arrow,
  'explore' => Icons.explore,
  'accessibility_new' => Icons.accessibility_new,
  'auto_stories' => Icons.auto_stories,
  'wb_sunny' => Icons.wb_sunny,
  'nightlight' => Icons.nightlight,
  'event_repeat' => Icons.event_repeat,
  'weekend' => Icons.weekend,
  'done_all' => Icons.done_all,
  'cake' => Icons.cake,
  'change_circle' => Icons.change_circle,
  'monitor_weight' => Icons.monitor_weight,
  _ => Icons.emoji_events,
};
