# Optimización conservando funciones y calidad — 15/11/2026

Base: `41f84d9` y los APK del 14/11. Trabajo iniciado la noche del 14/11;
compilación final del 15/11, contador base `20261116`, firma de pruebas existente.
La compilación preliminar usó `20261115`; la revisión final incorpora también el
ajuste concurrente de plataforma y verifica `android:allowBackup="false"`.

## Resultado

| Instalador | Antes (bytes) | Después (bytes) | Ahorro |
|---|---:|---:|---:|
| ARM64 | 96.431.991 | 94.984.633 | 1.447.358 bytes |
| ARM32 | 92.170.735 | 90.723.381 | 1.447.354 bytes |

ARM64 queda en 90,58 MiB y ARM32 en 86,52 MiB. El tamaño del instalador no
representa necesariamente el espacio total utilizado al instalarlo.

## Cambios

- Los dos atlas pasan de PNG a WebP sin pérdida, conservando dimensiones y todos
  los bytes RGBA, incluida la transparencia y los colores invisibles. Pasan de
  4.813.667 a 3.366.258 bytes (30,1 % menos). Los PNG se conservan en
  `portales_gym/art_sources/nutrition/`, fuera del paquete. Se mantiene el mismo
  tamaño de decodificación y la misma caché compartida; no se reduce resolución.
- La clasificación de ilustraciones usa búsqueda literal con los mismos límites
  de palabra y plurales de antes. Conserva prioridades y coincidencias, evitando
  llamadas repetidas al motor de expresiones regulares. Se separa la función pura
  de su widget en `food_art_lookup.dart`.
- La despensa prepara `PantrySearchIndex` una vez por catálogo, con nombres y
  grupos inmutables. Buscar ya no normaliza los 1.125 alimentos para cada término.
  La recarga y el cambio de cuenta siguen reemplazando el índice; se conservan
  acentos, alias frijol/frejol, orden, grupos y filtros de alimentos marcados.
- El selector de ingredientes extra normaliza nombres una vez y recalcula sus
  resultados solo al cambiar la consulta o el catálogo, no al aparecer el teclado.
- La lista de compras calcula cantidades e ilustraciones al abrirse, conservando
  la presentación, los extras y las existencias de la despensa.

La compresión se hizo con la herramienta oficial cwebp 1.6.0 y opciones
`-lossless -exact -m 6 -q 100 -mt`. El modo exacto conserva también el RGB de las
zonas transparentes ([documentación del codificador](https://developers.google.com/speed/webp/docs/cwebp)).
Manifiesto RGBA: `optimization_atlases_2026_11_14.json`;
verificación repetible: `python scripts/audit_nutrition_atlases.py`.

## Medición y comprobaciones

- Comparación con las funciones de `41f84d9`: mismos resultados para 8.689 nombres
  (1.125 alimentos más 7.564 filas de ingredientes) y 192 combinaciones de búsqueda.
- Microbenchmark Dart AOT en Windows: mediana de nueve muestras tras tres
  calentamientos, mismas entradas para las dos versiones. Clasificación:
  1.251.039 → 122.554 µs por lote (10,2 veces menos tiempo); despensa:
  118.415 → 17.843 µs por lote de 192 búsquedas (6,6 veces menos). Construir el índice
  costó 4.594 µs una vez. Datos en `optimization_runtime_2026_11_15.json`.
  **Estas cifras no significan que toda la app sea 10 veces más rápida**, ni
  sustituyen mediciones de memoria, arranque o fotogramas sobre un celular.
- Análisis estático limpio y 471 pruebas Flutter completas aprobadas. Las dos
  nuevas verifican inmutabilidad del índice y sustitución al recargar catálogo.
  Se conservan pruebas de búsqueda, texto grande, extras y aislamiento de cuentas.
- Cinco capturas Flutter con el mismo diseño y contenido. Fuente RGBA exacta;
  el rasterizador presenta diferencias de redondeo de hasta 2/255 en canales de
  ilustraciones transparentes al cambiar de codec. No hay cambios de distribución,
  textos ni fotos. Capturas en `outputs/comidas-optimizadas-2026-11-14/` y detalle
  de comparación en `outputs/optimization-2026-11-15-visual-proof.json` del workspace.
- Ambos APK pasan auditoría real de ABI, identidad, versión, firma, CRC, medios,
  fuentes y opciones nativas Firebase. 1.240 recursos anteriores permanecen
  idénticos; solo se sustituyen los dos atlas, con RGBA exacto verificado también
  dentro del APK. Se mantienen las 1.200 fotos y seis vídeos offline.

No se añaden dependencias ni se cambia el SDK. No se alteran recetas, calorías,
cuentas, planes ni backend. Se conservan los nueve archivos locales anteriores.
Se preservaron los cambios concurrentes de CI/iOS/validación. Una segunda
compilación incorpora el AndroidManifest definitivo, cuyo ajuste llegó durante
el primer build. Se verifican sus 2.736 archivos de fuente/recursos contra la
instantánea `3748007` y el respaldo desactivado dentro del APK. No se atribuye a
esta tarea una validación de iOS o del backend por esos cambios concurrentes.

Los APK auditados y sus SHA-256 se registran en
`outputs/portales-gym-2026-11-15-optimizada-r2-entrega.json` del workspace de entrega.
La prueba de instalación y rendimiento en teléfono físico continúa pendiente.
