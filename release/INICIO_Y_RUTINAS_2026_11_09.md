# Inicio y rutinas — 09/11/2026

- Inicio acorde a referencias: Portales, negro/grafito, amarillo, ocho accesos con fotografía propia, campana con estado real y menú funcional. Sin indicadores de páginas ficticios. Las ocho imágenes WebP pesan 144.846 bytes en conjunto.
- Rutinas: listado de días, tarjetas de ejercicio con foto real y nuevo detalle con músculos, guía, video 3D local, series e historial. Fotografías del lote del usuario convertidas a WebP conservando originales; se recortó el fondo de 002/005 para evitar personas identificables. No se generaron máquinas ficticias.
- Asociación por nombres explícitos de máquina; genéricos y variantes de barra/mancuernas/polea se dejan sin asignar. Se conservan dos equipos provisionales sin demostración atribuida.
- Registro: recarga antes de añadir cada serie, no pierde las guardadas desde otra vista, bloquea escritura si no pudo leer la sesión y respeta sesiones terminadas. Se conservan repositorio, cola offline, identidad y aislamiento por gimnasio existentes.
- Firebase: configuración del cliente Android facilitada por el usuario, importada en archivo privado ignorado. El script valida paquete, unicidad de cliente, ID/proyecto y destino dev; conserva Supabase y configuración iOS. No imprime claves, no instala paquetes, no habilita el registro automático de tokens ni Analytics. Android obtiene los recursos nativos de las opciones de cada compilación, sin plugin nuevo ni JSON estático que pueda contaminar producción. Firebase Core puede inicializarse al arrancar el proceso; el acceso a Messaging y los permisos siguen condicionados al consentimiento.

## Límites

No hay grabaciones reales nuevas: se reutilizan los seis MP4 animados de equipo equivalente, etiquetados así. PORTALES-002/004 requieren confirmar equipo y mecanismo. No se cerró el inventario. La credencial FCM del servidor no viene en google-services.json; envío remoto y recepción física pendientes. No se alteró producción, cuentas, recetas ni planes.

Trabajo continuado por Codex sin nuevas tareas a Claude, revisando e integrando el trabajo previo de su rama feat/rutinas-editorial.

Referencia de configuración Firebase: https://firebase.google.com/docs/flutter/setup y https://firebase.google.com/docs/cloud-messaging/flutter/get-started.

Recursos nativos Android según https://firebase.google.com/docs/projects/multiprojects.

## Validación

423 pruebas Flutter, análisis sin incidencias y tres pruebas del importador privado de Firebase. Comprobados ocho destinos de inicio, 320 px y texto al 200 %, asociaciones ambiguas, fallo de lectura/reintento, A → B → A sin perder series y sesión finalizada desde otra vista. El reproductor conserva sus pruebas de pausa, reproducción, desplazamiento y pantalla completa. Las capturas usan datos de prueba; no se modificaron socios reales. Contador Android de esta entrega: 20261109 (más el desplazamiento por ABI). La auditoría y huellas del APK se entregan fuera del repositorio junto a los archivos finales.
