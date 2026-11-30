import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../../design_system/design_system.dart';
import '../../../data/feature_providers.dart';
import 'member_pass_provider.dart';

class MemberCardScreen extends ConsumerWidget {
  const MemberCardScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Mi tarjeta')),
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
      DigitalMemberCard(data: data),
      const SizedBox(height: 20),
      _CardOption(
        icon: Icons.person_outline,
        title: 'Datos de miembro',
        onTap: () => context.go('/perfil'),
      ),
      _CardOption(
        icon: Icons.history,
        title: 'Historial de accesos',
        onTap: () => context.push('/asistencia'),
      ),
      _CardOption(
        icon: Icons.credit_card_outlined,
        title: 'Renovar plan',
        onTap: () => _showRenew(context, refresh),
      ),
      const SizedBox(height: 12),
      Text(
        'Este QR identifica tu cuenta. Recepción comprueba tu membresía '
        'antes de autorizar la entrada.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 20),
    ],
  );
}

void _showRenew(BuildContext context, VoidCallback refresh) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Renovar plan', style: Theme.of(sheet).textTheme.titleLarge),
            const SizedBox(height: 10),
            const Text(
              'La renovación se hace en recepción. Cuando el gimnasio la '
              'registre, actualiza aquí tu membresía.',
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(sheet).pop();
                refresh();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Ya renové: actualizar'),
            ),
          ],
        ),
      ),
    );

class _CardOption extends StatelessWidget {
  const _CardOption({
    required this.icon,
    required this.title,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colors.outlineVariant),
        ),
        child: ListTile(
          minVerticalPadding: 14,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          leading: Icon(icon, color: colors.primary),
          title: Text(title),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      ),
    );
  }
}

/// Tarjeta de socio: marca, nombre y código a la izquierda, QR a la derecha.
/// Con letra grande o poco ancho, el QR pasa debajo.
class DigitalMemberCard extends StatelessWidget {
  const DigitalMemberCard({super.key, required this.data});
  final MemberPassData data;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final stacked =
        MediaQuery.textScalerOf(context).scale(16) > 22 ||
        MediaQuery.sizeOf(context).width < 340;
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(data.member.name, style: theme.textTheme.titleLarge),
        const SizedBox(height: 10),
        MemberCardStatus(data: data),
        const SizedBox(height: 14),
        Text('N.º DE SOCIO', style: theme.textTheme.labelSmall),
        const SizedBox(height: 2),
        Text(
          data.memberCode ?? 'Código pendiente',
          style: theme.textTheme.titleMedium?.copyWith(color: colors.primary),
        ),
        const SizedBox(height: 12),
        Text(
          data.active ? 'VIGENCIA HASTA' : 'VIGENCIA REGISTRADA',
          style: theme.textTheme.labelSmall,
        ),
        const SizedBox(height: 2),
        Text(data.validUntil, style: theme.textTheme.titleSmall),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.primary.withValues(alpha: .6)),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            colors.primary.withValues(alpha: .18),
            colors.surface,
            colors.surface,
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MemberCardBrand(gymName: data.member.gymName),
            const SizedBox(height: 18),
            if (stacked) ...[
              info,
              const SizedBox(height: 18),
              Center(child: MemberCardQr(data: data)),
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: info),
                  const SizedBox(width: 14),
                  MemberCardQr(data: data),
                ],
              ),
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
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.asset(
          'assets/images/logo.webp',
          width: 34,
          height: 34,
          cacheWidth: 102,
          excludeFromSemantics: true,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          gymName.toUpperCase(),
          style: Theme.of(context).textTheme.titleSmall,
        ),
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
                    padding: const EdgeInsets.all(8),
                    child: SizedBox.square(
                      dimension: 112,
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
            const SizedBox(height: 6),
            Text('MI QR', style: Theme.of(context).textTheme.labelSmall),
          ],
        );
}
