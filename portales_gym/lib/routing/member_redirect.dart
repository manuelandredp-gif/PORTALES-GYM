import '../core/models/member_context.dart';

/// Decide qué contexto de socio puede usar la sesión ACTUAL.
///
/// Devuelve `null` (es decir, "trátalo como no cargado") si hubo error o si el
/// perfil cargado pertenece a OTRA cuenta ([loadedId] != [sessionUserId]). Así,
/// al cambiar de cuenta, no se usan datos de la cuenta anterior aún en caché.
MemberContext? memberForSession({
  required MemberContext? loaded,
  required bool hasError,
  required String? sessionUserId,
}) {
  if (hasError || loaded == null) return null;
  if (sessionUserId == null || loaded.id != sessionUserId) return null;
  return loaded;
}

/// Redirección pura: no I/O, sin bucles y preserva enlaces públicos.
String? memberRedirect({
  required String path,
  required bool connected,
  required bool signedIn,
  required MemberContext? member,
  required DateTime today,
}) {
  // Con sesión iniciada, la bienvenida no pide tocar "Entrar" cada vez: pasa
  // directo a Inicio o al paso pendiente (cargando, consentimiento, etc.).
  final welcomeWithSession = path == '/' && connected && signedIn;
  if ((path == '/' && !welcomeWithSession) ||
      path == '/licencias' ||
      path == '/informacion' ||
      path == '/recuperar' ||
      path == '/nueva-clave' ||
      RegExp(r'^/m/[^/]+$').hasMatch(path) ||
      path == '/maquinas' ||
      RegExp(r'^/maquinas/guias/PORTALES-00[1-6]$').hasMatch(path) ||
      path == '/escanear') {
    return null;
  }
  if (!connected) return '/';
  if (!signedIn) return path == '/login' ? null : '/login';
  // Removing an account must never require health consent or paid membership.
  if (path == '/perfil/eliminar') return null;
  if (member == null) return path == '/cargando' ? null : '/cargando';
  // La identificación no concede acceso; también permite consultar una vigencia vencida.
  if (path == '/tarjeta') return null;
  if (path == '/notificaciones') return null;
  if (!member.hasAccess(today)) {
    return path == '/membresia-vencida' ? null : '/membresia-vencida';
  }
  if (!member.healthConsent) {
    return path == '/consentimiento' ? null : '/consentimiento';
  }
  if (!member.onboardingDone) {
    return path == '/onboarding' ? null : '/onboarding';
  }
  if (const [
    '/',
    '/login',
    '/cargando',
    '/consentimiento',
    '/onboarding',
    '/membresia-vencida',
  ].contains(path)) {
    return '/inicio';
  }
  return null;
}
