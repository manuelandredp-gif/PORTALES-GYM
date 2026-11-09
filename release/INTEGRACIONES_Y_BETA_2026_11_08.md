# Integraciones y beta — 8 de noviembre de 2026

La app funciona sin Firebase ni Sentry: ninguna inicialización ni petición de permiso se ejecuta por tener los paquetes instalados. Las preferencias se guardan online en Supabase de desarrollo. No se promete recepción de push sin configurar y probar el proveedor.

## Configuración futura

Completar únicamente el JSON privado del entorno (config/example.json contiene los nombres): FIREBASE_PROJECT_ID, FIREBASE_SENDER_ID, FIREBASE_API_KEY, FIREBASE_ANDROID_APP_ID y FIREBASE_IOS_APP_ID. Registrar los identificadores de aplicación existentes antes de generar esos valores. Nunca incluir la cuenta de servicio FCM dentro del APK.

En servidor: FCM_SERVICE_ACCOUNT_JSON, solo secreto de la Edge enviar-push. Contrato HTTP v1 con registration tokens: se conserva expresamente ese modo compatible de Firebase Messaging 17, no se activa el modo nuevo FID. Los métodos de token obsoletos siguen disponibles en esta versión; cambiar al modo FID exige adaptar y probar servidor y cliente conjuntamente.

El usuario activa las preferencias y pulsa Guardar. Solo esa acción puede solicitar permiso. Abrir la app o reanudarla consulta el permiso existente. En iOS faltan APNs y los perfiles/capabilities correspondientes: Push Notifications y Background Modes deben configurarse con Apple Developer y probarse en un iPhone/iPad. No hay una compilación iOS comprobada en Windows.

SENTRY_DSN opcional de un proyecto Sentry alojado (ingest global/us/de). Se usa transporte Dart con eventos reconstruidos: categoría flutter/dart, fecha e identificador técnico. No se transmiten mensajes originales, stack traces, perfiles, solicitudes, fotos, migas de navegación ni sesiones/replay. Esta primera integración cuenta errores; no ofrece diagnóstico detallado de fallos nativos. No se inicializa el SDK nativo.

PRIVACY_POLICY_URL, TERMS_URL, ACCOUNT_DELETION_URL y SUPPORT_URL: URLs HTTPS publicadas y aprobadas por el gimnasio. En su ausencia la pantalla muestra Pendiente de publicación. No se inventó razón social ni se publicó un borrador como política definitiva.

## Pruebas de aceptación antes de tiendas

- Instalar el APK nuevo encima del anterior, conservando sesión y series pendientes.
- Perfil → Notificaciones: guardar categorías/días/horas y volver a entrar; probar error de red sin mensaje falso de guardado.
- Inicio sin sesión → Privacidad y ayuda. Con sesión, eliminar cuenta debe poder abrirse sin aceptar salud, sin completar formulario y con membresía vencida. Utilizar exclusivamente una cuenta desechable para confirmar eliminación.
- Con Firebase real: permitir/denegar, primer plano/fondo/app cerrada, refresco de token, A→B en un mismo dispositivo, horario silencioso, aviso programado/archivado, plan nuevo y recordatorio en zona horaria del gimnasio.
- Datos de planes/recetas, fotos y rutinas continúan sujetos a permisos del servidor; un payload push no concede acceso.
- Completar protocolo release/BETA_LOCAL.md en dispositivos físicos y registrar resultados. Las pruebas locales no equivalen a dos semanas de beta.

## Bloqueos pendientes

Usuario confirmó que no dispone de Firebase, Sentry, dominio/políticas, Google Play Console, Apple Developer o Codemagic. No se compraron servicios, no se creó firma de tienda y no se publicó. El preflight y los flujos manuales existentes permiten revisar los requisitos cuando esos recursos existan. El APK de esta entrega es para desarrollo, firmado con el certificado de prueba existente.

Referencias técnicas consultadas: https://firebase.google.com/docs/cloud-messaging/flutter/get-started y las fuentes instaladas de firebase_messaging 17.0.1/sentry_flutter 9.30.1. Las configuraciones nativas permanecen con auto-inicialización desactivada.

Compatibilidad Android: Sentry 10.3 exigía minSdk 26 y el ensamblador lo rechazó. Se seleccionó Sentry 9.30.1 (minSdk 21, sin forzar Kotlin languageVersion 1.6 y con paquete Swift disponible), manteniendo minSdk 24 del proyecto y Flutter/Dart existentes. No se forzó overrideLibrary ni se excluyeron teléfonos anteriores a Android 8.
