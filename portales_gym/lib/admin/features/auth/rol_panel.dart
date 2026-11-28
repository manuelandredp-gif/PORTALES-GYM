import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';

/// Roles que pueden entrar al panel admin (§7). El socio queda fuera.
enum RolPanel {
  owner('Dueño'),
  admin('Administrador'),
  coach('Entrenador');

  const RolPanel(this.etiqueta);

  /// Nombre para mostrar en la barra superior.
  final String etiqueta;

  /// Convierte el texto del rol (de `profiles.role`) a [RolPanel].
  /// Devuelve `null` si el rol no tiene acceso al panel (p. ej. `socio`).
  static RolPanel? desdeTexto(String? rol) => switch (rol) {
    'owner' => RolPanel.owner,
    'admin' => RolPanel.admin,
    'coach' => RolPanel.coach,
    _ => null,
  };
}

/// Rol del usuario con sesión, resuelto desde su perfil.
///
/// - `null` dentro del valor → la sesión no es staff (o no hay sesión).
/// - Se recalcula cuando cambia la sesión (login/logout).
/// El panel lo usa para decidir entre el login, el panel y "sin acceso".
final rolPanelProvider = FutureProvider<RolPanel?>((ref) async {
  // Recalcular en cada cambio de sesión (login/logout).
  final sesion = ref.watch(sesionProvider);
  final haySesion = sesion.asData?.value ?? false;
  if (!haySesion) return null;

  final resultado = await ref.watch(perfilRepositoryProvider).miRol();
  // Un fallo de red no es "sin acceso": se lanza para que el panel ofrezca reintentar.
  if (resultado.falloOnull case final fallo?) throw fallo;
  return RolPanel.desdeTexto(resultado.valorOnull);
}, retry: (_, _) => null);
