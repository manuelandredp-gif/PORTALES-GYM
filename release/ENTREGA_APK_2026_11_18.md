# APK actualizada — 18/11/2026

Compilación de prueba Android terminada y auditada. Actualiza la entrega del 17/11 con el mismo certificado y contadores superiores. No se publicaron tiendas ni se modificó Supabase durante esta compilación.

Incluye biblioteca de 26 ejercicios, registro unificado de esfuerzo, estado actual/tiempo por sesión y el cliente del generador personalizado ya activado en Supabase. Conserva las mejoras previas y las fotografías/vídeos existentes.

| Variante | Tamaño | Código Android | SHA-256 |
|---|---:|---:|---|
| arm64 | 91.87 MiB | 20263118 | `4bd3290efdf1c69263c76e8c57d0795e628d622ef2fda28a2d96df67cfe02345` |
| arm32 | 88.27 MiB | 20262118 | `8d7ef22d4a685471a18dda8589518729c2bb1054c9a9371c8c84410d81ebc199` |

Archivos en `outputs/portales-gym-2026-11-18-actualizada-arm64.apk` y `outputs/portales-gym-2026-11-18-actualizada-arm32.apk`.

Verificado: firma compatible, identidad nativa, ABI, contador exacto, integridad ZIP, configuración del cliente y presencia del nuevo generador/campos en el binario AOT. Los 2.927 archivos del snapshot de entrada no cambiaron durante el build. Los 1.242 recursos empaquetados previos permanecen idénticos, incluidas 1.200 fotos de recetas y seis MP4.

La entrega parte del árbol de trabajo actual, con 514 pruebas Flutter y análisis limpios de la verificación anterior. Servidor: 51 migraciones/26 suites locales y nueve aserciones pgTAP reales del motor y esfuerzo. Máquinas 001/003/005/006 operativas por confirmación del usuario; 002/004 siguen provisionales.

No se ha ejecutado todavía en un celular físico. Ver `PRUEBA_APK_2026_11_18.md`: instalar como actualización, revisar Perfil → Mis datos y usar Entreno → Actualizar propuesta con mis datos. Las rutinas de entrenador conservan sus protecciones.

Evidencia: auditorías JSON y manifiesto de entrega en `outputs/`; build y snapshot en `work/apk-2026-11-18/`.


Acceso de prueba tras la entrega: se extendió solo la membresía de Diego Mamani
hasta el 18/12/2026, sin registrar cobros, al confirmar que había vencido el 11/11.
La pantalla permite recargar con «Ya renové: comprobar»; no cambia el APK.
