import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/feature_providers.dart';
import '../features/notices/notices_controller.dart';
import 'member_feature_widgets.dart';

class MemberToolbar extends ConsumerWidget implements PreferredSizeWidget {
  const MemberToolbar({super.key});
  @override
  Size get preferredSize => const Size.fromHeight(56);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(
      myNoticesProvider.select((value) => value.value?.unread ?? 0),
    );
    final gym =
        ref.watch(
          memberContextProvider.select((value) => value.value?.gymName),
        ) ??
        'Portales Gym';
    return AppBar(
      toolbarHeight: 56,
      backgroundColor: const Color(0xFF080F13),
      titleSpacing: 18,
      title: Row(
        children: [
          const Icon(Icons.fitness_center, color: memberGold, size: 25),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              gym,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: unread > 0 ? 'Avisos: $unread sin leer' : 'Avisos',
          onPressed: () => context.push('/avisos'),
          icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: memberGold,
            child: const Icon(Icons.notifications_none),
          ),
        ),
        IconButton(
          tooltip: 'Escanear una máquina',
          onPressed: () => context.push('/escanear'),
          icon: const Icon(Icons.qr_code_scanner),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}
