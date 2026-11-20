# Biblioteca y registro de entrenamiento — 18/11/2026

## Cambios locales

- Acceso permanente **Entreno → Biblioteca de ejercicios**, con o sin rutina.
- 26 fichas con identificadores propios y correspondencia exacta con `CATALOG`
  de la maqueta. Las dos variantes de gemelos permanecen separadas.
- Búsqueda por nombre español/inglés, equipo y músculos, sin depender de tildes;
  filtros por seis zonas y limpieza de resultados vacíos. El índice se prepara
  una vez por pantalla y las tarjetas se construyen bajo demanda.
- Cada ficha ofrece músculos, preparación, movimiento, errores y fuente técnica.
  Las guías son locales y no requieren red. No crean rutinas ni copian las cargas
  ficticias del MVP; tampoco certifican disponibilidad de equipo en el gimnasio.
- El press de hombros en máquina enlaza la foto real PORTALES-003 y su MP4 3D
  existente, rotulado como equipo equivalente. No se atribuyen fotos o vídeos
  incompatibles a los demás movimientos; su demostración está pendiente.
- Ficha y sesión usan el mismo `WorkoutSetEntry`: peso, repeticiones, esfuerzo,
  numeración y hora UTC. Conservan la relectura del último borrador antes de
  añadir y los bloqueos por sesión cerrada o fallo de carga.
- Límites compartidos: 0–1000 kg, 1–100 repeticiones, 100 series por ejercicio
  y 200 por sesión. El esfuerzo ausente de una serie antigua permanece ausente;
  no se transforma en «Justo» para sugerir una subida de carga.

## Investigación

Revisión de las 26 guías específicas del autor/editor StrengthLog, el
18/11/2026. Cada ficha enlaza su URL. Se redactaron resúmenes propios en español;
no se descargaron sus fotografías, animaciones ni vídeos.

Ejemplos de fuentes: [press de banca](https://www.strengthlog.com/bench-press/),
[press de hombros en máquina](https://www.strengthlog.com/machine-shoulder-press/),
[gemelos en prensa](https://www.strengthlog.com/calf-raise-in-leg-press/),
[gemelos de pie](https://www.strengthlog.com/standing-calf-raise/),
[plancha](https://www.strengthlog.com/plank/).

Las variantes no idénticas se explican en la ficha: remo en cable con agarre
estrecho, remo unilateral con apoyo y goblet con pesa rusa en la referencia.
La plancha se explica como ejercicio por tiempo; no se ha cambiado el contrato
actual de registro para convertirlo en un temporizador de series.

## Verificación y límites

Pruebas de catálogo contra el archivo MVP real, búsqueda/filtros, acceso con y
sin rutina, navegación, recuperación de enlaces desconocidos y fallo al abrir
fuentes. Una prueba de ambos registradores conserva la misma sesión, numeración
y esfuerzos elegidos. También se verifican límites y series ajenas intactas.
Capturas a 320 px y texto al 200 %, además de las regresiones móviles existentes.

Resultado: `flutter analyze --no-pub` sin incidencias; batería completa de 506
pruebas aprobada y seis pruebas adicionales de biblioteca aprobadas tras el ajuste
visual final. No se infiere rendimiento físico a partir de pruebas de widgets.
Los registros detallados locales están en `work/training-2026-11-18/`.

No se añadieron dependencias, fotografías ni vídeos nuevos. Se mantienen las
1.200 recetas y sus recursos. No se ha desplegado ni modificado Supabase, ni se
ha reconstruido un APK en este bloque. Los APK del 17/11 no incluyen estos cambios.

Quedan pendientes la activación remota autorizada de la migración existente de
esfuerzo, la prueba en un teléfono real, más demostraciones compatibles y la
confirmación de los dos equipos provisionales. Este bloque no cierra la beta ni
las demás funciones pendientes del MVP.
