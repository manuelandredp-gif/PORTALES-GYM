import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class QrCameraView extends StatelessWidget {
  const QrCameraView({
    super.key,
    required this.controller,
    required this.onDetect,
    required this.onDetectError,
    required this.retry,
  });
  final MobileScannerController controller;
  final void Function(BarcodeCapture) onDetect;
  final void Function(Object, StackTrace) onDetectError;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, constraints.maxHeight) * .7;
        final window = Rect.fromCenter(
          center: constraints.biggest.center(Offset.zero),
          width: side,
          height: side,
        );
        return MobileScanner(
          controller: controller,
          scanWindow: window,
          tapToFocus: true,
          onDetect: onDetect,
          onDetectError: onDetectError,
          placeholderBuilder: (_) => const ColoredBox(
            color: Colors.black,
            child: Center(child: CircularProgressIndicator()),
          ),
          overlayBuilder: (context, _) => IgnorePointer(
            child: ScanWindowOverlay(
              controller: controller,
              scanWindow: window,
              borderRadius: BorderRadius.circular(18),
              borderWidth: 3,
              borderColor: Theme.of(context).colorScheme.primary,
            ),
          ),
          errorBuilder: (_, error) =>
              QrCameraProblem(code: error.errorCode, retry: retry),
        );
      },
    ),
  );
}

class QrCameraProblem extends StatelessWidget {
  const QrCameraProblem({super.key, required this.code, required this.retry});
  final MobileScannerErrorCode code;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    final denied = code == MobileScannerErrorCode.permissionDenied;
    final unsupported = code == MobileScannerErrorCode.unsupported;
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.no_photography_outlined, size: 34),
            const SizedBox(height: 12),
            Text(
              denied
                  ? 'Activa el permiso de cámara'
                  : unsupported
                  ? 'Escaneo no disponible en este dispositivo'
                  : 'No pudimos abrir la cámara',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            Text(
              denied
                  ? 'En los ajustes del teléfono, permite Cámara para Portales Gym. Vuelve aquí y pulsa Reintentar.'
                  : 'Puedes consultar la máquina escribiendo su código con el botón de abajo.',
              textAlign: TextAlign.center,
            ),
            if (!unsupported) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: retry,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar cámara'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class QrCameraControls extends StatelessWidget {
  const QrCameraControls({
    super.key,
    required this.controller,
    required this.toggleTorch,
    required this.switchCamera,
    required this.enabled,
  });
  final MobileScannerController controller;
  final VoidCallback toggleTorch, switchCamera;
  final bool enabled;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (context, state, _) {
      final ready = enabled && state.isRunning && state.error == null;
      final torch = state.torchState;
      return Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          FilledButton.tonalIcon(
            onPressed: ready && torch != TorchState.unavailable
                ? toggleTorch
                : null,
            icon: Icon(
              torch == TorchState.on
                  ? Icons.flashlight_off
                  : Icons.flashlight_on,
            ),
            label: Text(
              torch == TorchState.on ? 'Apagar linterna' : 'Encender linterna',
            ),
          ),
          OutlinedButton.icon(
            onPressed: ready && (state.availableCameras ?? 0) > 1
                ? switchCamera
                : null,
            icon: const Icon(Icons.cameraswitch_outlined),
            label: const Text('Cambiar cámara'),
          ),
        ],
      );
    },
  );
}
