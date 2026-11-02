import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/data/services/photo_compressor.dart';

Future<Uint8List> _png(int width, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  // Ruido de color para que el PNG no se comprima trivialmente.
  for (var x = 0; x < width; x += 16) {
    for (var y = 0; y < height; y += 16) {
      canvas.drawRect(
        Rect.fromLTWH(x.toDouble(), y.toDouble(), 16, 16),
        Paint()..color = Color(0xFF000000 | ((x * 7919 + y * 104729) & 0xFFFFFF)),
      );
    }
  }
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

Future<(int, int)> _size(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final size = (frame.image.width, frame.image.height);
  frame.image.dispose();
  codec.dispose();
  return size;
}

void main() {
  testWidgets('reduce una foto grande conservando la proporción y el límite', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final input = await _png(2400, 1800);
      final result = await const PhotoCompressor().compress(input);
      final bytes = result.valorOnull!;
      expect(bytes.length, lessThanOrEqualTo(1900000));
      final (w, h) = await _size(bytes);
      expect(w, lessThanOrEqualTo(1280));
      expect((w / h - 4 / 3).abs(), lessThan(0.01));
    });
  });

  testWidgets('baja de tamaño si el PNG supera el presupuesto', (tester) async {
    await tester.runAsync(() async {
      final input = await _png(1600, 1600);
      final full = (await const PhotoCompressor().compress(input)).valorOnull!;
      // Un presupuesto apenas menor que el PNG de 1280 px obliga a bajar.
      final result = await PhotoCompressor(
        maxBytes: full.length - 1,
        sides: const [1280, 200],
      ).compress(input);
      final (w, _) = await _size(result.valorOnull!);
      expect(w, 200);
    });
  });

  testWidgets('rechaza archivos que no son imágenes o vacíos', (tester) async {
    await tester.runAsync(() async {
      final notImage = await const PhotoCompressor().compress(
        Uint8List.fromList(List.filled(64, 7)),
      );
      expect(notImage.falloOnull, isA<DatosInvalidos>());
      final empty = await const PhotoCompressor().compress(Uint8List(0));
      expect(empty.falloOnull?.mensaje, contains('25 MB'));
    });
  });
}
