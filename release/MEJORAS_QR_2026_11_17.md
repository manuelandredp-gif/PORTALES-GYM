# Continuación funcional y calidad — 17/11/2026

Trabajo iniciado el 16/11 sobre `ec9722a` y los cambios locales existentes.
Se preserva el trabajo previo de entrenamiento, esfuerzo por serie, rachas y
fotos privadas. Esta entrega no declara terminadas todas las fases ni activa
migraciones remotas.

## Mejora implementada

El escáner muestra un encuadre amarillo, instrucciones, enfoque al tocar,
linterna cuando existe y cambio de cámara cuando el dispositivo informa al
menos dos. Conserva el acceso manual y se adapta mediante desplazamiento a
pantallas pequeñas y texto ampliado.

- Detecta únicamente QR; el intervalo de lectura queda limitado a 300 ms.
- No pide imágenes al plugin ni guarda fotos o vídeo. No imprime códigos en
  los registros. Usa recursos existentes, sin añadir imágenes ni dependencias.
- Analiza todos los códigos de cada captura hasta encontrar un destino válido
  de máquina o entrada; una lectura repetida no abre varias pantallas.
- Conserva los formatos anteriores y solo navega a rutas internas. Un QR ajeno
  muestra un mensaje recuperable; nunca abre directamente una URL externa.
- Detiene la cámara antes de navegar, al pasar a segundo plano o cubrirse la
  ruta. La reanudación respeta la visibilidad actual y el desmontaje libera los
  recursos después de terminar una apertura pendiente.
- Los efectos nativos se serializan mediante `QrCameraSession`. Un fallo al
  detener no impide intentar liberar el controlador.
- Distingue permiso denegado de dispositivo no compatible. La denegación no
  provoca nuevas solicitudes automáticas al reanudar; explica cómo habilitar
  Cámara en los ajustes y permite reintentar explícitamente.

Archivos: `qr_scanner_screen.dart`, `qr_camera_view.dart`,
`qr_camera_session.dart`, `qr_destination.dart` en
`portales_gym/lib/socio/features/machines/`. `machine_screens.dart` reexporta las
interfaces anteriores para conservar rutas y consumidores.

## Verificación

- Análisis estático completo sin incidencias.
- Batería completa: **492 pruebas Flutter aprobadas**.
- Once pruebas nuevas de QR: seis de selección/cola/cierre y cinco de pantalla
  con la interfaz oficial del plugin simulada. Se comprueban cámara/linterna,
  permiso y reintento, segundo plano/ruta cubierta, navegación única y acceso
  manual a 320 px con texto al 200 %.
- Las 18 pruebas focalizadas incluyen las anteriores de destinos permitidos y
  del retorno QR → login → consentimiento → cuestionario → entrada.
- Capturas de interfaz en `work/qr-2026-11-16/capturas/`. **La cámara de esas
  capturas es simulada**, no una prueba con hardware real.

La matriz SQL local inicialmente se detenía porque el adaptador de pgTAP para
PGlite no implementaba `has_column`, usada por la migración local de esfuerzo.
Se añadió esa aserción comprobando esquema, tabla, columna y recuento. Una
prueba Node verifica casos presentes/ausentes y recuento incompleto; se añade
al workflow manual. Ahora pasan **49 migraciones, reimportación idempotente y
25 suites SQL locales**. PGlite usa stubs de Auth/Storage: no certifica políticas
reales ni equivale a pgTAP contra Supabase.

## Compilación Android

Contador base `20261117`, misma firma local de pruebas. La primera compilación
falló en la caché incremental de Kotlin de `image_picker_android`: sus rutas
Pub/Gradle estaban en raíces C:/D: diferentes. El script de compilación añade
la opción explícita `-DisableKotlinIncremental`, que envía
`--android-project-arg=kotlin.incremental=false` únicamente a esa ejecución.
No se cambia el SDK, la configuración permanente de Gradle ni las dependencias.

Los registros y la instantánea de fuentes están en `work/qr-2026-11-16/`.
Ambos APK finales pasan la auditoría nativa de firma, ABI, identidad, versión,
CRC, fuentes y configuración Firebase. Se comprobaron 2.741 archivos de fuente
y recursos contra la instantánea de compilación. Los 1.242 recursos del APK
anterior permanecen idénticos: 1.200 fotos y seis vídeos incluidos, sin fuentes
de producción ni miniaturas redundantes reintroducidas en el paquete.

| Instalador | Tamaño | Código Android | SHA-256 |
|---|---:|---:|---|
| ARM64 | 91,87 MiB | 20263117 | `b14db554f2fcc377447e30ef545d8fa5434c3566b06823eed9cafd7a520bc8ef` |
| ARM32 | 88,24 MiB | 20262117 | `d83f419cec6d80c03b2cae5074bfd1f5f431b943ba3287cb1e135221ffd81d5f` |

El APK integra también los cambios locales previos de fotos y entrenamiento,
ausentes del instalador anterior. El crecimiento frente a la entrega del 15/11
es de 1.345.237 bytes ARM64 / 1.803.985 bytes ARM32; no corresponde a fotos o
vídeos nuevos. No se presenta esta ampliación funcional como una reducción de
tamaño. Huellas y auditorías en
`outputs/portales-gym-2026-11-17-mejoras-entrega.json`.

## Pendientes reales, por prioridad

1. Aplicar en el entorno autorizado la migración existente de esfuerzo por serie
   y verificar lectura/sincronización remotas. La ejecución local no la despliega.
2. Probar en teléfono físico permisos, cámara/QR, vídeos, reanudación y modo sin
   red; medir arranque y memoria. Revisar técnica y confirmar los dos equipos
   que siguen provisionales.
3. Completar FCM/APNs, URLs legales, firma de producción, cuentas de tiendas y
   compilación iOS/beta real. No se simulan proveedores activos ni una publicación.

No se modifica la cuenta de Diego, el catálogo de recetas ni los datos remotos.
