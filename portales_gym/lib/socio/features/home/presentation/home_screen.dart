import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/feature_providers.dart';
import '../../notices/notices_controller.dart';
import '../../training/training_providers.dart';
import 'home_feature_card.dart';
import 'home_dashboard_preferences.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(workoutSyncProvider);
    final member = ref.watch(memberContextProvider).value;
    final unread = ref.watch(myNoticesProvider).value?.unread ?? 0;
    final order = ref.watch(homeDashboardOrderProvider).value ?? const [];
    final destinations = orderedHomeDestinations(order);
    final firstName = member?.name.trim().split(' ').first;
    return ColoredBox(
      color: const Color(0xFF080B0D),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
        children: [
          _HomeBrand(
            unread: unread,
            onCustomize: () => context.push('/inicio/personalizar'),
          ),
          const SizedBox(height: 20),
          Stack(
            children: [
              Positioned.fill(
                child: ExcludeSemantics(
                  child: Image.asset(
                    'assets/images/gym-background.webp',
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    cacheWidth: 960,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF080B0D),
                        const Color(0xFF080B0D).withValues(alpha: .75),
                        const Color(0xFF080B0D).withValues(alpha: .2),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 3,
                      color: const Color(0xFFFFD51A),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Bienvenido',
                      style: TextStyle(
                        fontSize: 36,
                        height: 1.1,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (firstName != null && firstName.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        firstName,
                        style: const TextStyle(
                          fontSize: 17,
                          color: Color(0xFFFFD51A),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    const Text(
                      'Gestiona tu entrenamiento\ny alcanza tus objetivos.',
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.4,
                        color: Color(0xFFD2D4D5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          for (final destination in destinations) ...[
            HomeFeatureCard(destination: destination),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _HomeBrand extends StatelessWidget {
  const _HomeBrand({required this.unread, required this.onCustomize});
  final int unread;
  final VoidCallback onCustomize;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: 'Abrir menú',
        onPressed: () => showHomeMenu(context),
        icon: const Icon(Icons.menu, color: Colors.white),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image.asset(
                'assets/images/logo.webp',
                width: 32,
                height: 32,
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'PORTALES GYM',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .5,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      IconButton(
        tooltip: 'Personalizar inicio',
        onPressed: onCustomize,
        icon: const Icon(Icons.tune, color: Colors.white),
      ),
      IconButton(
        tooltip: unread > 0 ? 'Avisos: $unread sin leer' : 'Avisos',
        onPressed: () => context.push('/avisos'),
        icon: Badge(
          isLabelVisible: unread > 0,
          backgroundColor: const Color(0xFFFFD51A),
          child: const Icon(
            Icons.notifications_none_rounded,
            color: Colors.white,
          ),
        ),
      ),
    ],
  );
}
