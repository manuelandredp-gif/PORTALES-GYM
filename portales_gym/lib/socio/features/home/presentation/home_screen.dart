import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/feature_providers.dart';
import '../../../member_shell.dart' show QuickActionsButton;
import '../../../widgets/member_reference_layout.dart';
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
    description: 'Realiza tu plan del día',
    route: '/rutinas',
    branch: true,
  ),
  (
    id: 'nutrition',
    icon: Icons.restaurant_outlined,
    title: 'Alimentación',
    description: 'Plan de comidas y macros',
    route: '/nutricion',
    branch: true,
  ),
  (
    id: 'progress',
    icon: Icons.bar_chart_rounded,
    title: 'Progreso',
    description: 'Sigue tu evolución',
    route: '/progreso',
    branch: true,
  ),
  (
    id: 'programs',
    icon: Icons.event_note_outlined,
    title: 'Programas',
    description: 'Planes y objetivos',
    route: '/programas',
    branch: false,
  ),
];

const homeShortcuts = <HomeAccess>[
  (
    id: 'card',
    icon: Icons.qr_code_rounded,
    title: 'Mi tarjeta',
    description: '',
    route: '/tarjeta',
    branch: false,
  ),
  (
    id: 'achievements',
    icon: Icons.emoji_events_outlined,
    title: 'Logros',
    description: '',
    route: '/logros',
    branch: true,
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
    final completed =
        goal.value?.done ?? ref.watch(weeklyWorkoutCountProvider).value;
    final streak = ref.watch(attendanceControllerProvider).value?.streak;
    final weight = ref.watch(weightTrendProvider).value?.current;
    final firstName = member?.name.trim().split(' ').first ?? '';
    final style = MemberReference(context);
    final main = orderedAccesses(homeMainAccesses, order);
    return style.viewport(
      child: ListView(
        padding: EdgeInsets.only(bottom: style.unit(22)),
        children: [
          _HomeHero(
            firstName: firstName,
            unread: unread,
            avatarUrl: member?.avatarUrl,
          ),
          Padding(
            padding: EdgeInsets.only(
              left: style.unit(15),
              right: style.unit(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WeeklyGoalCard(
                  goal: goal.value,
                  onTap: () => context.go('/rutinas'),
                ),
                style.gap(10.5),
                const HomeWorkoutAction(),
                style.gap(9.5),
                for (var i = 0; i < main.length; i += 2) ...[
                  if (i > 0) style.gap(7.5),
                  _HomeRow(
                    gap: style.unit(8),
                    children: [
                      for (final access in main.skip(i).take(2))
                        HomeAccessCard(
                          icon: access.icon,
                          title: access.title,
                          description: access.description,
                          image: _accessImages[access.id]!,
                          onTap: () => openHomeAccess(context, access),
                        ),
                    ],
                  ),
                ],
                style.gap(9),
                HomeSectionTitle(
                  'Tu progreso',
                  onTap: () => context.go('/progreso'),
                ),
                style.gap(5),
                _HomeRow(
                  gap: style.unit(7),
                  children: [
                    HomeStat(
                      icon: Icons.local_fire_department_rounded,
                      value: streak == null ? '—' : '$streak',
                      label: 'Racha (días)',
                      onTap: () => context.push('/asistencia'),
                    ),
                    HomeStat(
                      icon: Icons.event_available_rounded,
                      value: completed?.toString() ?? '—',
                      label: 'Entrenos esta\nsemana',
                      onTap: () => context.go('/rutinas'),
                    ),
                    HomeStat(
                      icon: Icons.monitor_weight_outlined,
                      value: weight == null
                          ? '—'
                          : '${weight.toStringAsFixed(1)} kg',
                      label: 'Peso actual',
                      onTap: () => context.go('/progreso'),
                    ),
                  ],
                ),
                style.gap(8),
                _HomeRow(
                  gap: style.unit(7),
                  children: [
                    for (final access in orderedAccesses(homeShortcuts, order))
                      HomeShortcut(
                        icon: access.icon,
                        title: access.title,
                        badge: access.id == 'notices' ? unread : 0,
                        onTap: () => openHomeAccess(context, access),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeRow extends StatelessWidget {
  const _HomeRow({required this.gap, required this.children});

  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [for (final child in children) Expanded(child: child)],
    ),
  );
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({
    required this.firstName,
    required this.unread,
    required this.avatarUrl,
  });

  final String firstName;
  final int unread;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    final style = MemberReference(context);
    final photo = Uri.tryParse(avatarUrl ?? '');
    final hasPhoto = photo?.scheme == 'https' && photo!.host.isNotEmpty;
    final greetingStyle = style.text(28, weight: FontWeight.w700, height: 1.06);
    return Stack(
      children: [
        if (style.dark)
          Positioned(
            top: style.unit(28),
            right: -style.unit(19),
            bottom: 0,
            width: style.unit(293),
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => const LinearGradient(
                colors: [Colors.transparent, Colors.white],
                stops: [.24, .71],
              ).createShader(rect),
              child: Image.asset(
                'assets/images/home-routines.webp',
                fit: BoxFit.cover,
                alignment: Alignment.centerLeft,
                excludeFromSemantics: true,
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            style.unit(18),
            style.unit(5),
            style.unit(14),
            style.unit(10.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(style.unit(9)),
                    child: Image.asset(
                      'assets/images/logo.webp',
                      width: style.unit(37),
                      height: style.unit(37),
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                  style.space(10),
                  Expanded(
                    child: Text(
                      'Portales Gym',
                      maxLines: 2,
                      style: style.text(18.5, weight: FontWeight.w700),
                    ),
                  ),
                  QuickActionsButton(
                    diameter: style.unit(36),
                    iconSize: style.unit(21),
                  ),
                  SizedBox(
                    width: style.unit(52),
                    height: style.unit(38),
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      tooltip: unread > 0
                          ? 'Avisos: $unread sin leer'
                          : 'Avisos',
                      onPressed: () => context.push('/avisos'),
                      icon: Badge(
                        isLabelVisible: unread > 0,
                        backgroundColor: style.gold,
                        child: Icon(
                          Icons.notifications_none_rounded,
                          color: style.ink,
                          size: style.unit(22),
                        ),
                      ),
                    ),
                  ),
                  Tooltip(
                    message: 'Mi perfil',
                    child: Material(
                      color: style.panel,
                      shape: CircleBorder(
                        side: BorderSide(
                          color: style.gold,
                          width: style.unit(1.25),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => context.go('/perfil'),
                        child: SizedBox.square(
                          dimension: style.unit(38),
                          child: hasPhoto
                              ? Padding(
                                  padding: EdgeInsets.all(style.unit(2)),
                                  child: CircleAvatar(
                                    foregroundImage: NetworkImage(
                                      photo.toString(),
                                    ),
                                    backgroundColor: style.panel,
                                    child: _initial(style),
                                  ),
                                )
                              : _initial(style),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              style.gap(8),
              Text.rich(
                TextSpan(
                  text: firstName.isEmpty ? 'Hola' : 'Hola, ',
                  children: [
                    if (firstName.isNotEmpty)
                      TextSpan(
                        text: firstName,
                        style: TextStyle(color: style.gold),
                      ),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                        padding: EdgeInsets.only(left: style.unit(7)),
                        child: Icon(
                          Icons.waving_hand_rounded,
                          color: style.gold,
                          size: style.unit(24),
                          semanticLabel: 'saludo',
                        ),
                      ),
                    ),
                  ],
                ),
                style: greetingStyle,
              ),
              style.gap(3),
              Text(
                'Tu progreso, nuestra motivación.',
                style: style.text(13.5, color: style.muted),
              ),
              style.gap(9.5),
              Container(
                width: style.unit(32),
                height: style.unit(3),
                decoration: BoxDecoration(
                  color: style.gold,
                  borderRadius: BorderRadius.circular(style.unit(1)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _initial(MemberReference style) => Center(
    child: Text(
      firstName.isEmpty ? 'P' : firstName[0].toUpperCase(),
      maxLines: 1,
      style: style.text(16, color: style.gold, weight: FontWeight.w700),
    ),
  );
}
