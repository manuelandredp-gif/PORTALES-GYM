import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class HomeDestination {
  const HomeDestination(
    this.id,
    this.title,
    this.description,
    this.icon,
    this.image,
    this.route, {
    this.branch = false,
  });
  final String id, title, description, image, route;
  final IconData icon;
  final bool branch;
  void open(BuildContext context) {
    if (branch) {
      context.go(route);
    } else {
      context.push(route);
    }
  }
}

const homeDestinations = [
  HomeDestination(
    'routines',
    'Rutinas',
    'Ejercicios, demostraciones y registro de series',
    Icons.fitness_center,
    'assets/images/home-routines.webp',
    '/rutinas',
    branch: true,
  ),
  HomeDestination(
    'nutrition',
    'Comidas',
    'Plan diario, recetas y alimentos disponibles',
    Icons.restaurant_outlined,
    'assets/images/home-meals.webp',
    '/nutricion',
    branch: true,
  ),
  HomeDestination(
    'progress',
    'Progreso',
    'Peso, medidas, fotos e historial',
    Icons.bar_chart_rounded,
    'assets/images/home-progress.webp',
    '/progreso',
    branch: true,
  ),
  HomeDestination(
    'attendance',
    'Mi constancia',
    'Asistencias, calendario y racha',
    Icons.calendar_month_outlined,
    'assets/images/home-attendance.webp',
    '/asistencia',
  ),
  HomeDestination(
    'card',
    'Mi tarjeta',
    'Tu QR y vigencia de membresía',
    Icons.qr_code_rounded,
    'assets/images/home-membership.webp',
    '/tarjeta',
  ),
  HomeDestination(
    'achievements',
    'Logros',
    'Tus metas, medallas y reconocimientos',
    Icons.emoji_events_outlined,
    'assets/images/home-achievements.webp',
    '/logros',
    branch: true,
  ),
  HomeDestination(
    'notices',
    'Avisos',
    'Novedades y comunicados del gimnasio',
    Icons.campaign_outlined,
    'assets/images/home-notices.webp',
    '/avisos',
  ),
  HomeDestination(
    'profile',
    'Perfil',
    'Tus datos, preferencias y privacidad',
    Icons.person_outline,
    'assets/images/home-profile.webp',
    '/perfil',
    branch: true,
  ),
];

class HomeFeatureCard extends StatelessWidget {
  const HomeFeatureCard({super.key, required this.destination});
  final HomeDestination destination;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${destination.title}. ${destination.description}',
    child: Material(
      color: const Color(0xFF101416),
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => destination.open(context),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: .24)),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: ExcludeSemantics(
                  child: Image.asset(
                    destination.image,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    cacheWidth: 960,
                    errorBuilder: (_, _, _) =>
                        const ColoredBox(color: Color(0xFF15191B)),
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withValues(alpha: .88),
                        Colors.black.withValues(alpha: .65),
                        Colors.black.withValues(alpha: .10),
                      ],
                      stops: const [0, .55, 1],
                    ),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 142),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 23,
                  ),
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 54,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .055),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: .22),
                            ),
                          ),
                          child: Icon(
                            destination.icon,
                            color: const Color(0xFFFFD51A),
                            size: 25,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          width: 2,
                          height: 52,
                          color: const Color(0xFFFFD51A),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                destination.title,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                destination.description,
                                // Más claro y con sombra: va sobre la foto.
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFFF2F3F4),
                                  height: 1.4,
                                  shadows: [
                                    Shadow(color: Colors.black, blurRadius: 6),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.chevron_right,
                          color: Color(0xFFFFD51A),
                          size: 28,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> showHomeMenu(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (sheetContext) => SafeArea(
    child: FractionallySizedBox(
      heightFactor: .75,
      child: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 4, 24, 16),
            child: Text(
              'Tu Portales Gym',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
          ),
          for (final destination in homeDestinations)
            ListTile(
              leading: Icon(destination.icon),
              title: Text(destination.title),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(sheetContext);
                destination.open(context);
              },
            ),
          ListTile(
            leading: const Icon(Icons.qr_code_scanner),
            title: const Text('Escanear máquina'),
            onTap: () {
              Navigator.pop(sheetContext);
              context.push('/escanear');
            },
          ),
        ],
      ),
    ),
  ),
);
