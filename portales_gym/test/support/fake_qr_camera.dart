import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Official plugin boundary; tests never request access to a real camera.
class FakeQrCamera extends MobileScannerPlatform {
  final captures = StreamController<BarcodeCapture?>.broadcast();
  final torches = StreamController<TorchState>.broadcast();
  final zoom = StreamController<double>.broadcast();
  final starts = <StartOptions>[];
  bool denied = false;
  int stops = 0, disposals = 0, toggles = 0;
  Rect? window;
  TorchState torch = TorchState.off;

  @override
  Stream<BarcodeCapture?> get barcodesStream => captures.stream;
  @override
  Stream<TorchState> get torchStateStream => torches.stream;
  @override
  Stream<double> get zoomScaleStateStream => zoom.stream;
  @override
  Widget buildCameraView() => const ColoredBox(
    color: Color(0xFF161C22),
    child: Center(
      child: Icon(Icons.qr_code_2, size: 90, color: Colors.white24),
    ),
  );
  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) async {
    starts.add(options);
    if (denied) {
      throw const MobileScannerException(
        errorCode: MobileScannerErrorCode.permissionDenied,
      );
    }
    return MobileScannerViewAttributes(
      cameraDirection: options.cameraDirection,
      currentTorchMode: torch,
      size: const Size(640, 480),
      numberOfCameras: 2,
    );
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> dispose() async {
    disposals++;
  }

  @override
  Future<void> updateScanWindow(Rect? value) async {
    window = value;
  }

  @override
  Future<void> toggleTorch() async {
    toggles++;
    torch = torch == TorchState.off ? TorchState.on : TorchState.off;
    torches.add(torch);
  }

  @override
  Future<void> setFocusPoint(Offset value) async {}

  void scan(List<String?> values) => captures.add(
    BarcodeCapture(
      barcodes: [
        for (final value in values)
          Barcode(rawValue: value, format: BarcodeFormat.qrCode),
      ],
    ),
  );
  Future<void> closeStreams() async {
    await captures.close();
    await torches.close();
    await zoom.close();
  }
}
