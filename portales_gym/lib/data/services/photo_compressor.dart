import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';

/// Reduce una foto de progreso antes de subirla con el motor de imágenes de
/// Flutter (sin paquetes nuevos): lado mayor de 1280 px como máximo y PNG
/// re-codificado, que descarta los metadatos EXIF (incluida la ubicación).
/// Si el PNG supera el límite, prueba lados menores. JPEG/WebP con pérdida
/// requeriría añadir una dependencia; queda como decisión pendiente.
class PhotoCompressor {
  const PhotoCompressor({
    this.maxBytes = 1900000,
    this.sides = const [1280, 1024, 800, 640],
    this.maxInputBytes = 25 * 1024 * 1024,
  });
  final int maxBytes, maxInputBytes;
  final List<int> sides;

  Future<Result<Uint8List>> compress(Uint8List input) async {
    if (input.isEmpty || input.length > maxInputBytes) {
      return const Fallo(
        DatosInvalidos('Elige una foto de hasta 25 MB.'),
      );
    }
    try {
      for (final side in sides) {
        final bytes = await _encode(input, side);
        if (bytes.length <= maxBytes) return Exito(bytes);
      }
      return const Fallo(
        DatosInvalidos('No se pudo reducir la foto a menos de 2 MB.'),
      );
    } on Exception {
      return const Fallo(DatosInvalidos('El archivo no es una imagen válida.'));
    }
  }

  Future<Uint8List> _encode(Uint8List input, int side) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(input);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        final scale = math.min(1.0, side / math.max(width, height));
        return ui.TargetImageSize(
          width: math.max(1, (width * scale).round()),
          height: math.max(1, (height * scale).round()),
        );
      },
    );
    try {
      final frame = await codec.getNextFrame();
      try {
        final data = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        if (data == null) throw const FormatException('Imagen vacía');
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }
}
