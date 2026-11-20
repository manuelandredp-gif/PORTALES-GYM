import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as image;

import '../../core/errors/failure.dart';
import '../../core/errors/result.dart';

/// Reduce una foto de progreso a WebP antes de subirla: lado mayor de 1280 px,
/// pérdida controlada y sin
/// metadatos EXIF (incluida la ubicación). La recodificación se hace fuera del
/// isolate de interfaz para no congelar la pantalla al elegir una foto grande.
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
      return const Fallo(DatosInvalidos('Elige una foto de hasta 25 MB.'));
    }
    try {
      for (final side in sides) {
        final bytes = await compute(_encodeWebP, (input: input, side: side));
        if (bytes.length <= maxBytes) return Exito(bytes);
      }
      return const Fallo(
        DatosInvalidos('No se pudo reducir la foto a menos de 2 MB.'),
      );
    } on Exception {
      return const Fallo(DatosInvalidos('El archivo no es una imagen válida.'));
    }
  }
}

/// Entrada de [compute]: debe permanecer de nivel superior para poder enviarse
/// a un isolate. El decodificador devuelve nulo para archivos no válidos.
Uint8List _encodeWebP(({Uint8List input, int side}) request) {
  final decoded = image.decodeImage(request.input);
  if (decoded == null) throw const FormatException('Imagen vacía');
  // Gira según EXIF antes de descartarlo; una foto pequeña no se agranda.
  final upright = image.bakeOrientation(decoded);
  final resized = math.max(upright.width, upright.height) <= request.side
      ? upright
      : image.copyResize(
          upright,
          maintainAspect: true,
          width: upright.width >= upright.height ? request.side : null,
          height: upright.height > upright.width ? request.side : null,
          interpolation: image.Interpolation.average,
        );
  // El encoder WebP escribe el EXIF heredado (GPS incluido) si no se vacía.
  resized.exif = image.ExifData();
  return image.encodeWebP(resized, lossless: false, quality: 82, method: 4);
}
