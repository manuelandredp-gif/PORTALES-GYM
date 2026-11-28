import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/progress.dart';
import '../../../core/repositories/progress_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/rpc_failures.dart';
import '../../../data/repositories/supabase_progress_repository.dart';
import '../../../data/services/photo_compressor.dart';

/// Socio y gimnasio del contexto cargado; `null` mientras no se conocen.
MemberScope? memberScopeOf(Ref ref) {
  final member = ref.read(memberContextProvider).value;
  return member == null ? null : (memberId: member.id, gymId: member.gymId);
}

final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => SupabaseProgressRepository(
    Supabase.instance.client,
    ref.watch(localDatabaseProvider),
    currentScope: () => memberScopeOf(ref),
  ),
);

/// Ejecuta [read] y descarta su resultado si el socio o el gimnasio cambian
/// mientras espera (la respuesta pertenece a un contexto invalidado).
Future<T> readInScope<T>(Ref ref, Future<T> Function() read) async {
  final member = await ref.watch(memberContextProvider.future);
  final before = (member.id, member.gymId);
  final value = await read();
  final now = ref.read(memberContextProvider).value;
  if (!ref.mounted ||
      ref.read(identidadSesionProvider).value != before.$1 ||
      (now?.id, now?.gymId) != before) {
    throw const SesionNecesaria();
  }
  return value;
}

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

/// Abre la cámara y devuelve los bytes de la foto, o `null` si se cancela.
/// Sin permiso o sin cámara lanza una excepción que la vista traduce a texto.
final progressCameraPickerProvider = Provider<Future<Uint8List?> Function()>(
  (_) => () async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 2048,
      maxHeight: 2048,
    );
    return file?.readAsBytes();
  },
);

final progressProvider = FutureProvider.autoDispose<ProgressSnapshot>((
  ref,
) async {
  ref.watch(identidadSesionProvider);
  final repo = ref.watch(progressRepositoryProvider);
  final result = await readInScope(ref, repo.load);
  if (result.falloOnull != null) throw result.falloOnull!;
  return result.valorOnull!;
}, retry: (_, _) => null);

/// URLs firmadas (1 h) de todas las fotos propias, por id, en una sola
/// petición; se descartan al salir de la vista.
final progressPhotoUrlsProvider =
    FutureProvider.autoDispose<Map<String, String>>((ref) async {
      ref.watch(identidadSesionProvider);
      final photos = (await ref.watch(progressProvider.future)).photos;
      final repo = ref.watch(progressRepositoryProvider);
      final result = await readInScope(ref, () => repo.photoUrls(photos));
      if (result.falloOnull != null) throw result.falloOnull!;
      return result.valorOnull!;
    }, retry: (_, _) => null);

/// Fecha de hoy en la zona horaria del gimnasio del socio.
DateTime progressToday(WidgetRef ref) => gymToday(
  ref.read(clockProvider),
  timezone:
      ref.read(memberContextProvider).value?.gymTimezone ?? 'America/Lima',
);
