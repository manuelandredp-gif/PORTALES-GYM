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
    final member = ref.watch(memberContextProvider).value;
    final date = member?.membershipEnd;
    final formatted = date == null
        ? 'Sin membresía vigente'
        : '${date.day}/${date.month}/${date.year}';
    return Scaffold(
      appBar: AppBar(title: const Text('Tu membresía')),
      body: MobilePage(
        children: [
          const Icon(Icons.event_busy, size: 64),
          const SizedBox(height: 20),
          Text(
            'Necesitas renovar tu membresía',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          Text(formatted),
          const SizedBox(height: 20),
          const Text(
            'Contacta con recepción para revisar o renovar tu plan. Tus registros se conservan.',
          ),
          FilledButton(
            onPressed: () => ref.invalidate(memberContextProvider),
            child: const Text('Ya renové: comprobar'),
          ),
          OutlinedButton(
            onPressed: () => ref.read(authRepositoryProvider).cerrarSesion(),
            child: const Text('Cerrar sesión'),
          ),
          TextButton.icon(
            onPressed: () => context.push('/tarjeta'),
            icon: const Icon(Icons.badge_outlined),
            label: const Text('Ver mi tarjeta de socio'),
          ),
        ],
      ),
    );
  }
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
