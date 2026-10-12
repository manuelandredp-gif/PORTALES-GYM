import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../design_system/design_system.dart';

class AccessLoadingScreen extends ConsumerWidget {
  const AccessLoadingScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref.watch(memberContextProvider);
    return Scaffold(
      body: Center(
        child: member.hasError
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('No se pudo verificar tu cuenta.'),
                  FilledButton(
                    onPressed: () => ref.invalidate(memberContextProvider),
                    child: const Text('Reintentar'),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(authRepositoryProvider).cerrarSesion(),
                    child: const Text('Cerrar sesión'),
                  ),
                ],
              )
            : const CircularProgressIndicator(),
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
    appBar: AppBar(title: const Text('Tus datos, tu decisión')),
    body: MobilePage(
      children: [
        const MobileHeading(
          title: 'Tu confianza va primero.',
          description:
              'Antes de personalizar tu plan, conoce cómo usamos tus datos.',
        ),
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        Icons.shield_outlined,
        size: 36,
        color: Theme.of(context).colorScheme.secondary,
      ),
      const SizedBox(height: 24),
      Text(
        'Qué información utilizamos',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 12),
      const Text(
        'Para personalizar tus planes utilizaremos peso, talla, objetivos, preferencias y las limitaciones que decidas compartir. Son datos sensibles; no se muestran a otros socios ni a otros gimnasios.',
      ),
      const Divider(height: 36),
      Text(
        'Quién puede consultarla',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 12),
      const Text(
        'Tu gimnasio puede consultar la información necesaria para acompañarte. Las fotos de progreso son privadas. Los planes son orientativos; las condiciones médicas y menores de edad requieren revisión profesional.',
      ),
      const Divider(height: 36),
      Text(
        'Mantienes el control',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 12),
      const Text(
        'Puedes consultar o solicitar correcciones y retirar tu consentimiento contactando con la administración. No completes datos de salud si no aceptas este tratamiento.',
      ),
    ],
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
        ],
      ),
    );
  }
}
