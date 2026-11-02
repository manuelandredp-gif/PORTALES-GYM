import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';

/// Traduce un rechazo de PostgREST de las RPC de la Fase VII. Los mensajes
/// 22023 los redacta el servidor en español para el usuario; el resto se
/// generaliza para no filtrar detalles técnicos.
Failure rpcFailure(PostgrestException error, {required String fallback}) =>
    switch (error.code) {
      '22023' => DatosInvalidos(error.message),
      '42501' => const DatosInvalidos(
        'No tienes permiso para esta acción. Vuelve a iniciar sesión.',
      ),
      'PGRST202' => const DatosInvalidos(
        'Esta función aún no está activada en el servidor.',
      ),
      _ => DatosInvalidos(fallback),
    };

/// Socio y gimnasio del contexto cargado en la app (no del token). Las
/// copias locales de la Fase VII viven en el ámbito `memberId:gymId`.
typedef MemberScope = ({String memberId, String gymId});

String isoDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
