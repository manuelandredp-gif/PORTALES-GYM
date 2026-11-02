# Preparación local de beta — 2 de noviembre de 2026

Estado: **preparación parcial, sin publicación**. Las cinco migraciones de VII
y la Edge Function `eliminar-cuenta` se activaron y verificaron en desarrollo
el 02/11/2026 por autorización expresa. Ver `ENTREGA_SUPABASE_DEV_2026_11_02.txt`.
La instalación y medición en dispositivo físico siguen pendientes.

## Comprobación reproducible

Desde la raíz del repositorio:

```text
node scripts/release_preflight.mjs --track beta --platform android --json
node --test scripts/release_preflight_test.mjs
node scripts/check_database.mjs
```

El preflight devuelve 0 sin bloqueos locales, 1 con bloqueos y 2 ante argumentos
inválidos. Las comprobaciones MANUAL siguen pendientes aunque devuelva 0.
No contacta con servicios, no verifica que una URL esté publicada, no valida
certificados criptográficamente ni despliega nada. Un campo declarado no es
evidencia de una prueba en tienda. Los fixtures de firma son archivos ficticios.

Configurar `release_manifest.json` con las decisiones reales del dueño. No marcar
aprobaciones, cuentas o pruebas como realizadas para silenciar el informe. Los
JSON privados, contraseñas, certificados y keystores quedan fuera de Git.

## Flujos preparados, no ejecutados en la nube

`.github/workflows/calidad-local.yml` solo se inicia manualmente. Usa Flutter
3.47.6, Node 24 y el lockfile existente; analiza, prueba Flutter y ejecuta las
comprobaciones SQL/Node. No despliega ni publica.

`codemagic.yaml` define `ios-candidato` sin disparadores ni publicación. Requiere
integración `portales_apple`, grupo privado `portales_beta`, perfil App Store,
`PORTALES_CONFIG_BASE64` (JSON de beta codificado) y `PORTALES_BUILD_NUMBER` único.
El manifiesto debe reflejar las decisiones reales antes de pasar el preflight.
La sintaxis YAML se validó localmente; disponibilidad del SDK en Codemagic,
certificados, compilación y funcionamiento en iPad todavía no comprobados.

Android: `ENTORNO=prod` o `-PportalesRelease=true` exige `android/key.properties`;
campos `storeFile`, `storePassword`, `keyAlias`, `keyPassword`, con ruta relativa
a `android/app` o absoluta (usar `/`). Sin firma de subida se detiene Gradle.
Desarrollo mantiene su certificado de pruebas. No se creó ningún keystore.
El control local por nombre/alias no sustituye verificar el certificado del
artefacto antes de subirlo a Play.

## Prueba física pendiente

Registrar modelo, Android/iPadOS, versión instalada, arquitectura, red y resultado.
Usar cuentas de prueba específicas, nunca borrar una cuenta real para esta prueba.

1. Actualizar desde el APK anterior conservando sesión y series pendientes.
2. Login sin red, red lenta y recuperación; confirmar que un timeout no inicia
   una sesión tardía. Cambiar de cuenta y comprobar separación de datos.
3. Rutina offline: guardar una serie, minimizar, recuperar red y comprobar una
   sola sincronización. Repetir durante cambio de cuenta/gimnasio.
4. Abrir recetario, buscar y consultar fotos de las 1.200 recetas sin red.
   Reproducir las seis demostraciones; dos equipos continúan provisionales.
5. Texto al 200 %, teclado abierto, permiso de cámara denegado y navegación
   inferior: no deben tapar botones ni explicaciones.
6. Con VII ya activada en desarrollo, comprobar en dispositivo: medidas, fotos privadas, avisos
   y roles admin/coach; denegar acceso entre gimnasios. En fixtures, probar
   cancelación, timeout y salida de pantalla durante eliminación de cuenta.
7. Medir arranque en frío, fluidez, memoria y batería en un teléfono modesto.
   Anotar valores observados; las pruebas de widgets no sustituyen mediciones.

## Bloqueos externos

- No hay Firebase ni dominio/políticas publicados, confirmado por el usuario.
  Push y enlaces legales no se simulan. Sentry tampoco está configurado.
- Firma de tienda, identidad definitiva y cuentas Play/Apple no confirmadas.
- Compilación/firma iOS y prueba física en iPad pendientes; Windows no las prueba.
- Tamaño de descarga Play <25 MB sin demostrar. Se conservan fotos offline.
- Para una instalación futura en otro entorno, preparar respaldo y revisar
  rutas antes de aplicar migraciones. La activación dev ya está verificada;
  no repetirla ni ejecutar seeds o resets sobre los datos existentes.

## Fuentes oficiales consultadas el 02/11/2026

- [Pruebas de cuentas personales Play](https://support.google.com/googleplay/android-developer/answer/14151465):
  determinadas cuentas personales requieren 12 testers durante 14 días continuos.
- [Target SDK de Play](https://developer.android.com/google/play/requirements/target-sdk):
  comprobar API 36 para nuevas apps/actualizaciones desde agosto de 2026.
- [Eliminación de cuenta en Play](https://support.google.com/googleplay/android-developer/answer/13327111):
  revisar el flujo dentro de la app y la solicitud desde web según el caso.
- [Requisitos de Apple](https://developer.apple.com/news/upcoming-requirements/):
  Xcode 26/SDK 26 o posterior para subidas; comprobar también deployment target.
- [Flutter en Codemagic](https://docs.codemagic.io/yaml-quick-start/building-a-flutter-app/)
  y [firma iOS](https://docs.codemagic.io/yaml-code-signing/signing-ios/).

Revalidar requisitos en las consolas antes de subir; no se ha ejecutado CI remoto.
