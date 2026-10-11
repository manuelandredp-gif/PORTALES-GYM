/// Resumen de un socio para la tabla del panel admin (§7, pantalla "Socios").
///
/// Es una vista mínima de `profiles`: lo justo para listar y buscar. El detalle
/// completo (membresía, rutina, asistencia) llega en fases siguientes.
class SocioResumen {
  const SocioResumen({
    required this.id,
    required this.nombreCompleto,
    this.codigo,
    this.correo,
    this.onboardingHecho = false,
  });

  final String id;
  final String nombreCompleto;

  /// Código de socio (único por gimnasio); `null` si aún no se le asignó.
  final String? codigo;
  final String? correo;

  /// `true` si el socio ya completó el cuestionario inicial.
  final bool onboardingHecho;

  factory SocioResumen.desdeJson(Map<String, dynamic> json) {
    return SocioResumen(
      id: json['id'] as String,
      nombreCompleto: (json['full_name'] as String?)?.trim().isNotEmpty == true
          ? json['full_name'] as String
          : 'Sin nombre',
      codigo: json['member_code'] as String?,
      correo: json['email'] as String?,
      onboardingHecho: json['onboarding_done'] as bool? ?? false,
    );
  }
}
