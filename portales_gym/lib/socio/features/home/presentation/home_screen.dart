import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/feature_providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../member_shell.dart' show QuickActionsButton;
import '../../attendance/attendance_controller.dart';
import '../../notices/notices_controller.dart';
import '../../progress/progress_overview_providers.dart';
import '../../training/training_providers.dart';
import 'home_dashboard_preferences.dart';
import 'home_sections.dart';
import 'home_weekly_goal.dart';
import 'home_workout_action.dart';

/// Acceso del Inicio; [id] coincide con el orden que guarda "Personalizar inicio".
typedef HomeAccess = ({
  String id,
  IconData icon,
  String title,
  String description,
  String route,
  bool branch,
});

const homeMainAccesses = <HomeAccess>[
  (
    id: 'routines',
    icon: Icons.fitness_center,
    title: 'Entrenamiento',
    description: 'Plan del día, rutinas y ejercicios',
    route: '/rutinas',
    branch: true,
  ),
  (
    id: 'nutrition',
    icon: Icons.restaurant_outlined,
    title: 'Alimentación',
    description: 'Plan de comidas y recetas',
    route: '/nutricion',
    branch: true,
  ),
  (
    id: 'progress',
    icon: Icons.bar_chart_rounded,
    title: 'Progreso',
    description: 'Peso, medidas y fotos',
    route: '/progreso',
    branch: true,
  ),
  (
    id: 'programs',
    icon: Icons.event_note_outlined,
    title: 'Programas',
    description: 'Planes para tu objetivo',
    route: '/programas',
    branch: false,
  ),
];

const homeShortcuts = <HomeAccess>[
  (
    id: 'achievements',
    icon: Icons.emoji_events_outlined,
    title: 'Logros',
    description: '',
    route: '/logros',
    branch: true,
  ),
  (
    id: 'card',
    icon: Icons.qr_code_rounded,
    title: 'Mi tarjeta',
    description: '',
    route: '/tarjeta',
    branch: false,
  ),
  (
    id: 'notices',
    icon: Icons.campaign_outlined,
    title: 'Avisos',
    description: '',
    route: '/avisos',
    branch: false,
  ),
];

/// Respeta el orden elegido en "Personalizar inicio"; lo no guardado va al final.
List<HomeAccess> orderedAccesses(List<HomeAccess> items, List<String> order) =>
    [...items]..sort((a, b) {
      int rank(String id) {
        final i = order.indexOf(id);
        return i < 0 ? order.length : i;
      }

      return rank(a.id).compareTo(rank(b.id));
    });

void openHomeAccess(BuildContext context, HomeAccess access) =>
    access.branch ? context.go(access.route) : context.push(access.route);

/// Foto de fondo de cada acceso principal (a la derecha de la tarjeta).
const _accessImages = <String, String>{
  'routines': 'assets/images/home-routines.webp',
  'nutrition': 'assets/images/home-meals.webp',
  'progress': 'assets/images/home-progress.webp',
  'programs': 'assets/images/home-achievements.webp',
};

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(workoutSyncProvider);
    final member = ref.watch(memberContextProvider).value;
    final unread = ref.watch(myNoticesProvider).value?.unread ?? 0;
    final order = ref.watch(homeDashboardOrderProvider).value ?? const [];
    final goal = ref.watch(homeWeeklyGoalProvider);
    final streak = ref.watch(attendanceControllerProvider).value?.streak;
    final weight = ref.watch(weightTrendProvider).value?.current;
    final firstName = member?.name.trim().split(' ').first ?? '';
    final colors = Theme.of(context).colorScheme;
    final main = orderedAccesses(homeMainAccesses, order);
    return ColoredBox(
      color: colors.surfaceContainerLowest,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          MobileStyle.of(context).pageInset,
          6,
          MobileStyle.of(context).pageInset,
          24,
        ),
        children: [
          _HomeHeader(
            unread: unread,
            initial: firstName.isEmpty ? 'P' : firstName[0].toUpperCase(),
            avatarUrl: member?.avatarUrl,
          ),
          const SizedBox(height: 18),
          _Greeting(firstName: firstName),
          const SizedBox(height: 12),
          const HomeWorkoutAction(),
          const SizedBox(height: 12),
          WeeklyGoalCard(
            goal: goal.value,
            photo: GymImages.athlete(member?.sex),
            onTap: () => context.go('/rutinas'),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < main.length; i += 2) ...[
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (j, access) in main.skip(i).take(2).indexed) ...[
                    if (j > 0) const SizedBox(width: 10),
                    Expanded(
                      child: HomeAccessCard(
                        icon: access.icon,
                        title: access.title,
                        description: access.description,
                        image: _accessImages[access.id],
                        onTap: () => openHomeAccess(context, access),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          HomeSectionTitle(
            'Tu progreso',
            action: TextButton(
              onPressed: () => context.go('/progreso'),
              child: const Text('Ver detalles'),
            ),
          ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: HomeStat(
                    icon: Icons.local_fire_department_rounded,
                    value: streak == null ? '—' : '$streak',
                    label: 'Racha (días)',
                    onTap: () => context.push('/asistencia'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: HomeStat(
                    icon: Icons.event_available_rounded,
                    value: goal.value == null ? '—' : '${goal.value!.done}',
                    label: 'Entrenos esta semana',
                    onTap: () => context.go('/rutinas'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: HomeStat(
                    icon: Icons.monitor_weight_outlined,
                    value: weight == null
                        ? '—'
                        : '${weight.toStringAsFixed(1)} kg',
                    label: 'Peso actual',
                    onTap: () => context.go('/progreso'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, access) in orderedAccesses(
                homeShortcuts,
                order,
              ).indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: HomeShortcut(
                    icon: access.icon,
                    title: access.title,
                    badge: access.id == 'notices' ? unread : 0,
                    onTap: () => openHomeAccess(context, access),
                  ),
                ),
              ],
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () => context.push('/inicio/personalizar'),
              child: const Text('Personalizar inicio'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.firstName});
  final String firstName;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: firstName.isEmpty ? 'Hola ' : 'Hola, ',
            children: [
              if (firstName.isNotEmpty)
                TextSpan(
                  text: '$firstName ',
                  style: TextStyle(color: theme.colorScheme.primary),
                ),
              // Icono propio: el emoji depende de la fuente del teléfono.
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Icon(
                  Icons.waving_hand_rounded,
                  color: theme.colorScheme.primary,
                  size: 30,
                ),
              ),
            ],
          ),
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        Text(
          'Tu progreso, nuestra motivación.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.unread,
    required this.initial,
    required this.avatarUrl,
  });
  final int unread;
  final String initial;
  final String? avatarUrl;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final photo = Uri.tryParse(avatarUrl ?? '');
    final hasPhoto = photo?.scheme == 'https' && photo!.host.isNotEmpty;
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Image.asset(
            'assets/images/logo.webp',
            width: 34,
            height: 34,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'Portales Gym',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const QuickActionsButton(),
        IconButton(
          tooltip: unread > 0 ? 'Avisos: $unread sin leer' : 'Avisos',
          onPressed: () => context.push('/avisos'),
          icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: colors.primary,
            child: Icon(
              Icons.notifications_none_rounded,
              color: colors.onSurface,
            ),
          ),
        ),
        Tooltip(
          message: 'Mi perfil',
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.go('/perfil'),
              child: Container(
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.primary, width: 1.5),
                ),
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: colors.surfaceContainerHigh,
                  foregroundImage: hasPhoto
                      ? NetworkImage(photo.toString())
                      : null,
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
