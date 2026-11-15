import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../../design_system/design_system.dart';
import '../../../data/feature_providers.dart';
import 'member_pass_provider.dart';

class MemberCardScreen extends ConsumerWidget {
  const MemberCardScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Mi tarjeta de socio')),
    body: ref
        .watch(memberPassProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => MobilePage(
            children: [
              MobileEmptyState(
                icon: Icons.badge_outlined,
                title: 'Tu tarjeta estará aquí',
                detail: error is Failure
                    ? error.mensaje
                    : 'No se pudo cargar tu tarjeta.',
                action: FilledButton.icon(
                  onPressed: () => ref.invalidate(memberPassProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Volver a intentar'),
                ),
              ),
            ],
          ),
          data: (data) => MemberCardContent(
            data: data,
            refresh: () {
              ref.invalidate(memberContextProvider);
              ref.invalidate(memberPassProvider);
            },
          ),
        ),
  );
}

class MemberCardContent extends StatelessWidget {
  const MemberCardContent({
    super.key,
    required this.data,
    required this.refresh,
  });
  final MemberPassData data;
  final VoidCallback refresh;
  @override
  Widget build(BuildContext context) => MobilePage(
    children: [
      GymHero(
        title: 'Tu lugar está aquí.',
        accent: 'está aquí.',
        compact: true,
        eyebrow: '${data.member.gymName.toUpperCase()} · TARJETA DIGITAL',
        description: 'Lleva contigo lo que te identifica como parte del gym.',
      ),
      DigitalMemberCard(data: data),
      const SizedBox(height: 24),
      Text(
        'Lista para mostrar en recepción',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 12),
      const Text(
        'Este QR identifica tu cuenta. Recepción comprueba tu membresía antes de autorizar la entrada.',
      ),
      const SizedBox(height: 18),
      OutlinedButton.icon(
        onPressed: refresh,
        icon: const Icon(Icons.refresh),
        label: const Text('Actualizar mi membresía'),
      ),
      const SizedBox(height: 20),
    ],
  );
}

class DigitalMemberCard extends StatelessWidget {
  const DigitalMemberCard({super.key, required this.data});
  final MemberPassData data;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: .6),
        ),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            theme.colorScheme.primary.withValues(alpha: .16),
            theme.colorScheme.surface,
            theme.colorScheme.surfaceContainerHighest,
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MemberCardBrand(gymName: data.member.gymName),
            const SizedBox(height: 28),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: MemberCardAvatar(data: data),
            ),
            const SizedBox(height: 16),
            Text(data.member.name, style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              data.member.gymName,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            MemberCardStatus(data: data),
            const SizedBox(height: 24),
            Text('N.º DE SOCIO', style: theme.textTheme.labelSmall),
            const SizedBox(height: 6),
            Text(
              data.memberCode ?? 'Código pendiente',
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 20),
            MemberCardQr(data: data),
            const SizedBox(height: 24),
            Text(
              data.active ? 'VIGENCIA HASTA' : 'VIGENCIA REGISTRADA',
              style: theme.textTheme.labelSmall,
            ),
            const SizedBox(height: 6),
            Text(data.validUntil, style: theme.textTheme.titleSmall),
          ],
        ),
      ),
    );
  }
}

class MemberCardBrand extends StatelessWidget {
  const MemberCardBrand({super.key, required this.gymName});
  final String gymName;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        Icons.fitness_center,
        color: Theme.of(context).colorScheme.primary,
        size: 30,
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          gymName.toUpperCase(),
          style: Theme.of(context).textTheme.titleSmall,
        ),
      ),
      Icon(
        Icons.shield_outlined,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ],
  );
}

class MemberCardStatus extends StatelessWidget {
  const MemberCardStatus({super.key, required this.data});
  final MemberPassData data;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary.withValues(alpha: .09),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Icon(
            data.active ? Icons.verified_outlined : Icons.info_outline,
            size: 20,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              data.status,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ],
      ),
    ),
  );
}

class MemberCardAvatar extends StatelessWidget {
  const MemberCardAvatar({super.key, required this.data});
  final MemberPassData data;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        width: 2,
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: ClipOval(
        child: SizedBox.square(
          dimension: 76,
          child: data.avatar == null
              ? MemberCardInitials(initials: data.initials)
              : Image.network(
                  data.avatar!,
                  fit: BoxFit.cover,
                  cacheWidth: 228,
                  errorBuilder: (_, _, _) =>
                      MemberCardInitials(initials: data.initials),
                ),
        ),
      ),
    ),
  );
}

class MemberCardInitials extends StatelessWidget {
  const MemberCardInitials({super.key, required this.initials});
  final String initials;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          initials,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
    ),
  );
}

class MemberCardQr extends StatelessWidget {
  const MemberCardQr({super.key, required this.data});
  final MemberPassData data;
  @override
  Widget build(BuildContext context) => data.qr == null
      ? const Text('Pide tu código de socio en recepción para habilitar tu QR.')
      : Column(
          children: [
            Semantics(
              label:
                  'QR de identificación de ${data.member.name} en ${data.member.gymName}',
              image: true,
              child: ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox.square(
                      dimension: 200,
                      child: QrImageView(
                        data: data.qr!,
                        backgroundColor: Colors.white,
                        errorCorrectionLevel: QrErrorCorrectLevel.M,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'MI QR DE SOCIO',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        );
}
