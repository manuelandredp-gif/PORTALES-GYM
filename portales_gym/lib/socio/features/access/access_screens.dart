import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../design_system/design_system.dart';

class AccessLoadingScreen extends ConsumerWidget {
  const AccessLoadingScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref.watch(memberContextProvider);
    final identity = ref.watch(identidadSesionProvider);
    final sessionId = ref.watch(authRepositoryProvider).userId;
    final showError =
        member.hasError &&
        !member.isLoading &&
        !identity.isLoading &&
        identity.value == sessionId;
    return Scaffold(
      body: GymBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        showError
                            ? Icons.cloud_off_outlined
                            : Icons.verified_user_outlined,
                        size: 48,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        showError
                            ? 'Revisemos tu acceso'
                            : 'Preparando tu cuenta',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        showError
                            ? 'No pudimos consultar tu cuenta. Comprueba tu conexión y vuelve a intentarlo.'
                            : 'Estamos cargando tu gimnasio y tu membresía.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 28),
                      if (showError) ...[
                        FilledButton(
                          onPressed: () =>
                              ref.invalidate(memberContextProvider),
                          child: const Text('Reintentar'),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () =>
                              ref.read(authRepositoryProvider).cerrarSesion(),
                          child: const Text('Cerrar sesión'),
                        ),
                        TextButton(
                          onPressed: () => context.push('/informacion'),
                          child: const Text('Privacidad y ayuda'),
                        ),
                      ] else
                        const Center(child: CircularProgressIndicator()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HealthConsentScreen extends ConsumerStatefulWidget {
  const HealthConsentScreen({super.key});
  @override
  ConsumerState<HealthConsentScreen> createState() =>
      _HealthConsentScreenState();
}

class _HealthConsentScreenState extends ConsumerState<HealthConsentScreen> {
  bool _accepted = false, _busy = false;
  String? _error;
  Future<void> _save() async {
    setState(() => _busy = true);
    final result = await ref
        .read(memberRepositoryProvider)
        .acceptHealthConsent();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.falloOnull?.mensaje;
    });
    if (result.esExito) ref.invalidate(memberContextProvider);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Portales Gym'),
      actions: [
        IconButton(
          tooltip: 'Escanear una máquina',
          onPressed: () => context.push('/escanear'),
          icon: const Icon(Icons.qr_code_scanner),
        ),
      ],
    ),
    body: MobilePage(
      children: [
        GymHero(
          title: 'Tu confianza va primero.',
          accent: 'va primero.',
          eyebrow: 'TUS DATOS, TU DECISIÓN',
          image: GymImages.athlete(ref.watch(memberContextProvider).value?.sex),
          description:
              'Antes de personalizar tu plan, conoce cómo usamos tus datos.',
        ),
        const _ConsentTopics(),
        const SizedBox(height: 24),
        const _ConsentDisclosure(),
        const SizedBox(height: 24),
        Card(
          child: CheckboxListTile(
            contentPadding: const EdgeInsets.all(16),
            controlAffinity: ListTileControlAffinity.leading,
            value: _accepted,
            onChanged: _busy
                ? null
                : (value) => setState(() => _accepted = value == true),
            title: const Text(
              'Acepto el tratamiento de mis datos de salud para personalizar mis planes.',
            ),
          ),
        ),
        if (_error != null) CajaError(mensaje: _error),
        TextButton.icon(
          onPressed: () => context.push('/informacion'),
          icon: const Icon(Icons.privacy_tip_outlined),
          label: const Text('Privacidad y ayuda'),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: MobileStyle.of(context).pageInset,
          vertical: 12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: _accepted && !_busy ? _save : null,
              child: Text(
                _busy ? 'Guardando…' : 'Aceptar y continuar',
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => ref.read(authRepositoryProvider).cerrarSesion(),
              child: const Text(
                'Salir sin aceptar',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ConsentDisclosure extends StatelessWidget {
  const _ConsentDisclosure();
  @override
  Widget build(BuildContext context) => const Column(
    children: [
      _PrivacyCard(
        icon: Icons.shield_outlined,
        title: 'Qué información utilizamos',
        text: 'Para personalizar tus planes utilizaremos peso, talla, objetivos, preferencias y las limitaciones que decidas compartir. Son datos sensibles; no se muestran a otros socios ni a otros gimnasios.',
      ),
      _PrivacyCard(
        icon: Icons.groups_outlined,
        title: 'Quién puede consultarla',
        text: 'Tu gimnasio puede consultar la información necesaria para acompañarte. Las fotos de progreso son privadas. Los planes son orientativos; las condiciones médicas y menores de edad requieren revisión profesional.',
      ),
      _PrivacyCard(
        icon: Icons.tune,
        title: 'Mantienes el control',
        text: 'Puedes consultar o solicitar correcciones y retirar tu consentimiento contactando con la administración. No completes datos de salud si no aceptas este tratamiento.',
      ),
    ],
  );
}

class _PrivacyCard extends StatelessWidget {
  const _PrivacyCard({
    required this.icon,
    required this.title,
    required this.text,
  });
  final IconData icon;
  final String title, text;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 32, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Text(text),
        ],
      ),
    ),
  );
}

class MembershipExpiredScreen extends ConsumerWidget {
  const MembershipExpiredScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final member = ref.watch(memberContextProvider).value;
    final date = member?.membershipEnd;
    final formatted = date == null
        ? 'Sin fecha registrada'
        : '${date.day}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    final gymName = member?.gymName ?? 'Portales Gym';

    return Scaffold(
      appBar: AppBar(title: const Text('Tu membresía')),
      body: MobilePage(
        children: [
          const SizedBox(height: 16),

          // -- Status card --
          MobileFeaturePanel(
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF453A).withValues(alpha: .12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.event_busy_rounded,
                    size: 36,
                    color: Color(0xFFFF453A),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Membresía vencida',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  date != null
                      ? 'Venció el $formatted'
                      : 'Sin membresía vigente',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // -- Info card --
          MobileFeaturePanel(
            calm: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '¿Qué puedes hacer?',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _ExpiredInfoRow(
                  icon: Icons.storefront_outlined,
                  text: 'Acércate a recepción de $gymName para renovar.',
                ),
                const SizedBox(height: 8),
                _ExpiredInfoRow(
                  icon: Icons.cloud_done_outlined,
                  text: 'Tus registros, logros y rutinas se conservan y estarán disponibles al renovar.',
                ),
                const SizedBox(height: 8),
                _ExpiredInfoRow(
                  icon: Icons.badge_outlined,
                  text: 'Puedes mostrar tu tarjeta de socio en recepción para identificarte.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // -- Actions --
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => ref.invalidate(memberContextProvider),
              icon: const Icon(Icons.refresh),
              label: const Text('Ya renové: comprobar'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/tarjeta'),
                  icon: const Icon(Icons.badge_outlined),
                  label: const Text('Mi tarjeta'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      ref.read(authRepositoryProvider).cerrarSesion(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Cerrar sesión'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // -- Member info --
          TextButton.icon(
            onPressed: () => context.push('/informacion'),
            icon: const Icon(Icons.privacy_tip_outlined),
            label: const Text('Privacidad y ayuda'),
          ),
          TextButton.icon(
            onPressed: () => context.push('/notificaciones'),
            icon: const Icon(Icons.notifications_outlined),
            label: const Text('Preferencias de notificaciones'),
          ),
          if (member != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${member.name} · ${member.email}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

class _ExpiredInfoRow extends StatelessWidget {
  const _ExpiredInfoRow({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        icon,
        size: 18,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
    ],
  );
}

class _ConsentTopics extends StatelessWidget {
  const _ConsentTopics();
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 18,
    runSpacing: 16,
    children: [
      for (final item in const [
        (Icons.monitor_weight_outlined, 'Peso y talla'),
        (Icons.track_changes, 'Objetivos'),
        (Icons.tune, 'Preferencias'),
      ])
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              item.$1,
              size: 28,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Text(item.$2, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
    ],
  );
}
