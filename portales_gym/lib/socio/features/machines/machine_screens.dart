import 'package:flutter/material.dart';

import '../attendance/attendance_controller.dart';

import '../../../design_system/design_system.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'machine_animation.dart';
import 'machine_guide_catalog.dart';
export 'machine_animation.dart' show MachineVideo;

import '../../../data/feature_providers.dart';

/// Solo acepta los dos formatos definidos por el producto; no abre URLs arbitrarias.
String? qrLocation(String raw) {
  final value = raw.trim();
  if (RegExp(r'^[A-Za-z0-9_-]{3,80}$').hasMatch(value)) return '/m/$value';
  final uri = Uri.tryParse(value);
  if (uri == null) return null;
  final path = uri.path;
  return RegExp(r'^/(m|entrada)/[A-Za-z0-9_-]{2,80}$').hasMatch(path)
      ? path
      : null;
}

class MachineLookupScreen extends StatefulWidget {
  const MachineLookupScreen({super.key});
  @override
  State<MachineLookupScreen> createState() => _MachineLookupScreenState();
}

class _MachineLookupScreenState extends State<MachineLookupScreen> {
  final _code = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Máquinas de Portales')),
    body: MobilePage(
      children: [
        const MobileHeading(
          title: 'Conoce tus máquinas',
          description: 'Guías y demostraciones de las máquinas del gimnasio, también sin conexión.',
        ),
        for (final entry in MachineGuideCatalog.entries)
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  entry.photoAsset,
                  width: 70,
                  height: 64,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(
                    width: 70,
                    child: Icon(Icons.fitness_center),
                  ),
                ),
              ),
              title: Text(entry.name),
              subtitle: Text(
                '${entry.zone} · ${entry.provisional ? 'Por confirmar' : 'Ver ejercicios'}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/maquinas/guias/${entry.code}'),
            ),
          ),
        const SizedBox(height: 24),
        Text(
          'Consultar un código del gimnasio',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _code,
          decoration: const InputDecoration(labelText: 'Código o enlace QR'),
        ),
        if (_error != null) Text(_error!),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () {
            final path = qrLocation(_code.text);
            if (path == null) {
              setState(() => _error = 'Código inválido.');
            } else {
              context.push(path);
            }
          },
          child: const Text('Consultar'),
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: () => context.push('/escanear'),
          child: const Text('Escanear con cámara'),
        ),
      ],
    ),
  );
}

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});
  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  bool _accepted = false;
  String? _error;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Escanear QR')),
    body: SafeArea(
      top: false,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Usamos la cámara únicamente para leer el QR de la máquina o entrada.',
            ),
          ),
          Expanded(
            child: MobileScanner(
              onDetect: (capture) {
                if (_accepted) return;
                final raw = capture.barcodes.firstOrNull?.rawValue;
                final path = raw == null ? null : qrLocation(raw);
                if (path == null) {
                  setState(
                    () => _error =
                        'Este QR no corresponde a una máquina o entrada.',
                  );
                  return;
                }
                _accepted = true;
                context.pushReplacement(path);
              },
              errorBuilder: (context, error) => const Center(
                child: Text(
                  'No se pudo abrir la cámara. Revisa el permiso o introduce el código manualmente.',
                ),
              ),
            ),
          ),
          if (_error != null)
            Padding(padding: const EdgeInsets.all(16), child: Text(_error!)),
          TextButton(
            onPressed: () => context.pushReplacement('/maquinas'),
            child: const Text('Introducir código manualmente'),
          ),
        ],
      ),
    ),
  );
}

final machineProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>?, String>((ref, code) async {
      final result = await ref.watch(machineRepositoryProvider).byCode(code);
      if (result.falloOnull != null) throw result.falloOnull!;
      return result.valorOnull;
    }, retry: (_, _) => null);

class MachineScreen extends ConsumerWidget {
  const MachineScreen({super.key, required this.code});
  final String code;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Máquina')),
    body: ref
        .watch(machineProvider(code))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: FilledButton(
              onPressed: () => ref.invalidate(machineProvider(code)),
              child: const Text('Reintentar consulta'),
            ),
          ),
          data: (machine) => machine == null
              ? const Center(
                  child: Text(
                    'Código no disponible o máquina en mantenimiento.',
                  ),
                )
              : MobilePage(
                  children: [
                    GymHero(
                      title: machine['name'],
                      description:
                          machine['brand_model'] ??
                          'Conoce su uso antes de entrenar.',
                      image:
                          machine['name'].toString().toLowerCase().contains(
                                'prensa',
                              ) &&
                              machine['name'].toString().toLowerCase().contains(
                                'pierna',
                              )
                          ? GymImages.legPress
                          : GymImages.background,
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.person_outline,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        title: Text(
                          machine['instructions'] ?? 'Solicita las indicaciones al entrenador antes de usarla.',
                        ),
                      ),
                    ),
                    if (MachineAnimationCatalog.byCode.containsKey(
                      machine['qr_code'],
                    ))
                      MachineDemonstration(
                        machineCode: machine['qr_code'] as String,
                        videoUrl: machine['video_url'] is String
                            ? machine['video_url'] as String
                            : null,
                      )
                    else if (machine['video_url'] is String)
                      MachineVideo(url: machine['video_url'])
                    else
                      const Card(
                        child: ListTile(
                          leading: Icon(Icons.play_circle_outline),
                          title: Text(
                            'Este gimnasio aún no ha publicado un video.',
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () => context.go(
                        '/m/${Uri.encodeComponent(code)}/entrenar',
                      ),
                      child: const Text('Registrar ejercicios de esta máquina'),
                    ),
                    TextButton(
                      onPressed: () => context.go('/login'),
                      child: const Text('Iniciar sesión con mi gimnasio'),
                    ),
                  ],
                ),
        ),
  );
}

class CheckInScreen extends ConsumerStatefulWidget {
  const CheckInScreen({super.key, required this.slug});
  final String slug;
  @override
  ConsumerState<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends ConsumerState<CheckInScreen> {
  bool _busy = false, _done = false;
  String? _message;
  Future<void> _checkIn() async {
    final member = ref.read(memberContextProvider).value;
    if (member == null) return;
    setState(() => _busy = true);
    final result = await ref
        .read(machineRepositoryProvider)
        .checkIn(widget.slug);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _done = result.esExito;
      _message = result.esExito
          ? 'Tu asistencia quedó registrada.'
          : result.falloOnull?.mensaje;
    });
    if (result.esExito) ref.invalidate(attendanceControllerProvider);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gymName =
        ref.watch(memberContextProvider).value?.gymName ?? 'Tu gimnasio';

    return Scaffold(
      appBar: AppBar(title: const Text('Registrar asistencia')),
      body: MobilePage(
        children: [
          const SizedBox(height: 24),
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: _done
                    ? const Color(0xFF34C759).withValues(alpha: .12)
                    : theme.colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _done ? Icons.check_circle_rounded : Icons.location_on_rounded,
                size: 42,
                color: _done
                    ? const Color(0xFF34C759)
                    : theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              gymName,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              _done
                  ? '¡Entrada registrada!'
                  : 'Confirma tu entrada al gimnasio.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          if (!_done)
            Center(
              child: Text(
                'Puedes registrar una asistencia cada 3 horas.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          if (_message != null && !_done)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _message!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy || _done ? null : _checkIn,
              icon: Icon(
                _busy
                    ? Icons.hourglass_top
                    : _done
                    ? Icons.check
                    : Icons.how_to_reg_rounded,
              ),
              label: Text(
                _busy
                    ? 'Confirmando…'
                    : _done
                    ? 'Asistencia registrada'
                    : 'Confirmar entrada',
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: _done ? const Color(0xFF34C759) : null,
              ),
            ),
          ),
          if (_done) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.go('/asistencia'),
                    icon: const Icon(Icons.calendar_month),
                    label: const Text('Mis días'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.go('/logros'),
                    icon: const Icon(Icons.emoji_events_outlined),
                    label: const Text('Mis logros'),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
