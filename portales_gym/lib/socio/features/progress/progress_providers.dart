import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/progress.dart';
import '../../../core/repositories/progress_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/supabase_progress_repository.dart';
import '../../../data/services/photo_compressor.dart';

final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => SupabaseProgressRepository(
    Supabase.instance.client,
    ref.watch(localDatabaseProvider),
  ),
);

final photoCompressorProvider = Provider<PhotoCompressor>(
  (_) => const PhotoCompressor(),
);

/// Abre la galería y devuelve los bytes elegidos, o `null` si se cancela.
/// Las pruebas lo reemplazan para no depender del sistema de archivos.
final progressPhotoPickerProvider = Provider<Future<Uint8List?> Function()>(
  (_) => () async {
    final file = await FilePicker.pickFile(type: FileType.image);
    return file?.readAsBytes();
  },
);

final progressProvider = FutureProvider.autoDispose<ProgressSnapshot>((
  ref,
) async {
  ref.watch(identidadSesionProvider);
  final result = await ref.watch(progressRepositoryProvider).load();
  if (result.falloOnull != null) throw result.falloOnull!;
  return result.valorOnull!;
}, retry: (_, _) => null);

/// URL firmada (1 h) de una foto propia; se descarta al salir de la vista.
final progressPhotoUrlProvider = FutureProvider.autoDispose
    .family<String, ProgressPhoto>((ref, photo) async {
      ref.watch(identidadSesionProvider);
      final result = await ref.watch(progressRepositoryProvider).photoUrl(photo);
      if (result.falloOnull != null) throw result.falloOnull!;
      return result.valorOnull!;
    }, retry: (_, _) => null);

/// Fecha de hoy en la zona horaria del gimnasio del socio.
DateTime progressToday(WidgetRef ref) => gymToday(
  ref.read(clockProvider),
  timezone: ref.read(memberContextProvider).value?.gymTimezone ?? 'America/Lima',
);
