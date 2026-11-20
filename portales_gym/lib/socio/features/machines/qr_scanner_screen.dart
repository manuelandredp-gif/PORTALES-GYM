import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'qr_camera_session.dart';
import 'qr_camera_view.dart';
import 'qr_destination.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});
  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  late final MobileScannerController _camera;
  late final QrCameraSession _session;
  late final AppLifecycleListener _lifecycle;
  bool _accepted = false, _visible = true, _ready = false;
  bool _foreground = true;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _camera = MobileScannerController(
      autoStart: false,
      formats: const [BarcodeFormat.qrCode],
      detectionSpeed: DetectionSpeed.normal,
      detectionTimeoutMs: 300,
    );
    _session = QrCameraSession(
      start: _camera.start,
      stop: _camera.stop,
      dispose: _camera.dispose,
      onError: _cameraError,
      canAutoStart: () =>
          _camera.value.error?.errorCode !=
          MobileScannerErrorCode.permissionDenied,
    );
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (!mounted) return;
        setState(() => _foreground = state == AppLifecycleState.resumed);
        _syncVisibility();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ready = true;
      _syncVisibility();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible =
        (ModalRoute.isCurrentOf(context) ?? true) &&
        TickerMode.valuesOf(context).enabled;
    _syncVisibility();
  }

  void _syncVisibility() {
    if (_ready) {
      unawaited(_session.setActive(_foreground && _visible && !_accepted));
    }
  }

  void _cameraError(Object error, StackTrace stack) {
    // Never log the contents of a scanned code or camera frame.
    debugPrint('No se pudo controlar la cámara QR (${error.runtimeType}).');
    if (!mounted) return;
    setState(
      () => _problem =
          'No se pudo completar la acción de cámara. Vuelve a intentarlo.',
    );
  }

  void _detect(BarcodeCapture capture) {
    if (!mounted ||
        _accepted ||
        !_session.isActive ||
        !_camera.value.isRunning) {
      return;
    }
    final values = capture.barcodes.map((barcode) => barcode.rawValue);
    final path = firstGymQr(values);
    if (path == null) {
      if (!values.any((value) => value != null && value.trim().isNotEmpty)) {
        return;
      }
      const problem =
          'Ese QR no corresponde a una máquina o entrada. Prueba el código de Portales Gym.';
      if (_problem != problem) setState(() => _problem = problem);
      return;
    }
    _accept(path);
  }

  void _accept(String path) {
    if (_accepted) return;
    setState(() {
      _accepted = true;
      _problem = null;
    });
    unawaited(_open(path));
  }

  Future<void> _open(String path) async {
    await _session.setActive(false);
    if (!mounted) return;
    try {
      context.pushReplacement(path);
    } on Exception catch (error, stack) {
      _navigationError(error, stack);
    }
  }

  void _navigationError(Object error, StackTrace stack) {
    if (!mounted) return;
    _accepted = false;
    _cameraError(error, stack);
    _syncVisibility();
  }

  void _retry() {
    setState(() => _problem = null);
    unawaited(_session.restart());
  }

  @override
  void dispose() {
    _ready = false;
    _lifecycle.dispose();
    unawaited(_session.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Escanear QR')),
    body: SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Tu gym, a un escaneo.',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Encuadra el QR de la máquina para ver su guía, o el de entrada para registrar tu visita.',
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: (constraints.maxHeight * .5).clamp(250.0, 440.0),
                    child: QrCameraView(
                      controller: _camera,
                      onDetect: _detect,
                      onDetectError: _cameraError,
                      retry: _retry,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _accepted ? 'Código reconocido…' : 'Acerca el código al recuadro. Toca la imagen para enfocar.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  QrCameraControls(
                    controller: _camera,
                    enabled: !_accepted && _foreground && _visible,
                    toggleTorch: () {
                      unawaited(_session.control(_camera.toggleTorch));
                    },
                    switchCamera: () {
                      unawaited(_session.control(_camera.switchCamera));
                    },
                  ),
                  if (_problem != null) ...[
                    const SizedBox(height: 16),
                    Semantics(
                      liveRegion: true,
                      child: Text(_problem!, textAlign: TextAlign.center),
                    ),
                    TextButton(
                      onPressed: _retry,
                      child: const Text('Reintentar cámara'),
                    ),
                  ],
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: _accepted ? null : () => _accept('/maquinas'),
                    icon: const Icon(Icons.keyboard_outlined),
                    label: const Text('Introducir código manualmente'),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Solo leemos el código. No guardamos fotos ni grabamos vídeo.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
