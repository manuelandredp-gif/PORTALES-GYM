import 'package:flutter/material.dart';

import '../attendance/attendance_controller.dart';

import '../../../design_system/design_system.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:video_player/video_player.dart';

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
    appBar: AppBar(title: const Text('Consultar una máquina')),
    body: MobilePage(
      children: [
        const MobileHeading(
          title: 'Conoce tu máquina',
          description:
              'Consulta su uso y ejercicios con el código impreso o la cámara.',
        ),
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
    });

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
                    if (machine['video_url'] is String)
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

class MachineVideo extends StatefulWidget {
  const MachineVideo({super.key, required this.url});
  final String url;
  @override
  State<MachineVideo> createState() => _MachineVideoState();
}

class _MachineVideoState extends State<MachineVideo> {
  VideoPlayerController? _controller;
  bool _failed = false;
  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final uri = Uri.tryParse(widget.url);
    if (uri == null || uri.scheme != 'https') {
      setState(() => _failed = true);
      return;
    }
    final controller = VideoPlayerController.networkUrl(uri);
    _controller = controller;
    try {
      await controller.initialize();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_failed) return const Text('El video no está disponible.');
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: VideoPlayer(controller),
        ),
        IconButton(
          tooltip: controller.value.isPlaying ? 'Pausar' : 'Reproducir',
          onPressed: () {
            if (controller.value.isPlaying) {
              controller.pause();
            } else {
              controller.play();
            }
            setState(() {});
          },
          icon: Icon(
            controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
          ),
        ),
      ],
    );
  }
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Registrar asistencia')),
    body: MobilePage(
      children: [
        Text(
          ref.watch(memberContextProvider).value?.gymName ?? 'Tu gimnasio',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const Text(
          'Confirma tu entrada. Puedes registrar una asistencia cada 3 horas.',
        ),
        if (_message != null) Text(_message!),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy || _done ? null : _checkIn,
          child: Text(
            _busy
                ? 'Confirmando…'
                : _done
                ? 'Asistencia registrada'
                : 'Confirmar entrada',
          ),
        ),
        if (_done)
          OutlinedButton.icon(
            onPressed: () => context.go('/asistencia'),
            icon: const Icon(Icons.calendar_month),
            label: const Text('Ver mis días'),
          ),
      ],
    ),
  );
}
