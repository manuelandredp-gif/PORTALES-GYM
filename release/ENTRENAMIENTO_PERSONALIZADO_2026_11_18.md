# Propuestas de rutina según estado actual y equipo — 18/11/2026

## Resultado local

El generador nuevo utiliza el catálogo revisado y equipo operativo, en lugar de
limitarse al respaldo anterior de peso corporal. No necesita claves de IA ni
envía respuestas de salud a un proveedor externo.

- 26 referencias del MVP y dos variantes adicionales con mancuernas (press en
  el suelo y peso muerto rumano). Conserva nombres, músculos, instrucciones y
  fuentes; no importa imágenes ni vídeos de terceros.
- Conserva las seis máquinas fotografiadas y sus seis vínculos de ejercicio de
  los cuatro tipos identificados con placa. Las dos identificaciones geométricas
  siguen provisionales y fuera de la generación hasta confirmarlas.
- La disponibilidad de mancuernas y poleas alta/baja fue confirmada expresamente
  por el usuario en este chat. Se registran como dos zonas de equipo de Portales,
  con vínculos al catálogo. Reimportar no reactiva equipos en mantenimiento ni
  sobrescribe las modificaciones del personal.
- Martillo y otros curls, jalón al pecho, remo sentado y con mancuerna, empujes,
  piernas, bisagra de cadera, gemelos y abdomen. No se confunde una activación
  escapular con una tracción de fuerza.

## Personalización

El formulario conserva sus 14 pasos. Experiencia incorpora estado **actual**
(empezando, retomando, constante) y tiempo por sesión. No se deduce capacidad
física a partir de peso, sexo, edad o apariencia. Las respuestas antiguas sin
estado actual reciben una propuesta conservadora.

Se ajustan selección, complejidad, series, repeticiones, descanso y número de
ejercicios según nivel, objetivo, estado declarado y tiempo disponible. Quien
retoma tras una pausa recibe menor volumen aunque declare experiencia avanzada.
Las propuestas de rendimiento son una base general, no una programación deportiva
específica. No se promete pérdida de grasa localizada.

El reparto respeta 1–7 días: cuerpo completo a baja frecuencia, divisiones
equilibradas a mayor frecuencia y movilidad/recuperación el séptimo día. Un
calendario de cuerpo completo en días consecutivos exige corregir la recuperación.

Las cargas externas iniciales quedan **por ajustar con el entrenador**, sin
copiar kilos del MVP ni estimarlos por el peso corporal. Dolor, limitaciones,
minoría de edad o revisión profesional declarada bloquean la asignación automática.
La propuesta del entrenador se conserva.

## Comportamiento de la app

`generate_personalized_routine` es la primera opción del repositorio y de la
Edge Function. Solo la ausencia del endpoint permite volver al flujo anterior;
un rechazo de seguridad, equipo o revisión no se salta usando otro generador.

Entreno permite actualizar expresamente la propuesta con los datos vigentes;
no regenera al iniciar sesión ni elimina sesiones anteriores. Conserva identidad
en reintentos. El cambio de equipo invalida la firma de disponibilidad y se
advierte en la vista. La sustitución se activa al final de una transacción:
un fallo deja la rutina anterior activa.

Las fichas muestran notas, carga por ajustar y enlace a la guía compatible.
Se conservan las fotos/MP4 existentes y los límites de sincronización.

## Fuentes y límites

- [ACSM 2026: individualización, continuidad y fuerza por grupos principales](https://acsm.org/resistance-training-guidelines-update-2026/).
- [Posicionamiento completo ACSM 2026](https://pmc.ncbi.nlm.nih.gov/articles/PMC12965823/).
- Referencias técnicas individuales StrengthLog enlazadas en el catálogo, más
  [press en el suelo con mancuernas](https://www.strengthlog.com/dumbbell-floor-press/)
  y [rumano con mancuernas](https://www.strengthlog.com/dumbbell-romanian-deadlift/).

Los límites numéricos del motor son una política conservadora del producto,
no una supuesta dosis universal establecida por esas fuentes. La propuesta no
sustituye la evaluación de un entrenador o profesional sanitario.

## Activación y validación

Migraciones nuevas `20261118000100_personalized_training_catalog.sql` y
`20261118000200_personalized_training_engine.sql`. El catálogo se compila desde
las fichas y el inventario mediante `scripts/build_training_catalog.py`.

Las pruebas SQL revisan permisos, separación entre gimnasios, idempotencia,
seis registros fotográficos sin duplicar vínculos, martillo/tirón/abdomen,
frecuencias 1–7, 45 perfiles de dosis, estado no informado, mantenimiento,
recuperación semanal y conservación del plan del entrenador o ante un fallo.
Las pruebas Flutter incluyen compatibilidad del servidor, rechazos sin bypass,
persistencia del estado actual, acceso a ficha y texto al 200 %.

El proyecto vinculado `qvfjbrertdkamahnxugt` se identifica como **production** en
Supabase CLI. La simulación fue aprobada expresamente por el usuario y se aplicaron únicamente
las tres migraciones del plan en ese destino. No hay APK nuevo en este bloque.


### Resultados finales locales

- Análisis Flutter sin incidencias y 514 pruebas aprobadas.
- 51 migraciones, catálogo nutricional reimportado idempotentemente y 26 suites
  SQL aprobadas en PGlite; no equivalen a pgTAP/Supabase real.
- Suite focalizada del motor aprobada: ocho aserciones agregadas, 45 perfiles
  de dosis y los siete repartos de frecuencia, entre otros controles.
- Cinco pruebas de los guardas de generación IA existentes aprobadas en Node.
- Catálogo de 28 referencias reproducible sin diferencias al compilarlo otra vez.
- Recursos de imágenes/vídeos previos intactos y sin nuevas dependencias Flutter.


### Activación real completada

El usuario autorizó las tres migraciones en el proyecto vinculado de producción
`qvfjbrertdkamahnxugt`. Se verificaron historial, RPC, permisos y catálogo:
28 referencias revisadas, seis máquinas fotográficas y seis vínculos confirmados.
Después confirmó operativas únicamente 001, 003, 005 y 006; esas cuatro se
habilitaron. 002 y 004 mantienen `por_verificar` y no se asignan automáticamente.
Las zonas de mancuernas y poleas constan operativas por confirmación anterior.

pgTAP real pasó nueve aserciones agregadas con fixture de un gimnasio de prueba
separado y rollback: generación, autorización entre socios, frecuencia 1–7,
45 perfiles de dosis, mantenimiento, calendario, respeto del entrenador y
sincronización idempotente de esfuerzo (incluida compatibilidad sin `rpe`).
La petición HTTP anónima a la nueva RPC responde 401/42501; el endpoint está
visible y mantiene la prohibición de acceso sin sesión.

Huellas agregadas antes/después verificaron conservación íntegra de perfiles,
membresías, respuestas, rutinas existentes, sesiones, series y 1.200 recetas.
Los cambios de estado de las cuatro máquinas son los aprobados por el usuario.
No se generó ni sustituyó la rutina de ninguna cuenta real durante las pruebas.

La suite real adapta sus fixtures para no reutilizar el slug ni identificadores
de las máquinas de Portales; la identidad y disponibilidad del inventario real
se comprobaron por separado con consultas de solo lectura. Evidencia en
`work/personalized-training-2026-11-18/remote-tests.log`,
`remote-preservation-final.json` y `http-endpoint.json`.


### Entrega del cliente Android

Posteriormente se compilaron y auditaron los APK ARM64 y ARM32 del 18/11,
con contador base 20261118 y firma compatible. Incluyen estos cambios y conservan
los recursos anteriores. Ver `ENTREGA_APK_2026_11_18.md`. Prueba física pendiente.


### Cuenta de prueba y plantilla anterior

Ante el aviso del usuario sobre ejercicios de pared, se comprobó que la rutina
activa de Diego era la plantilla anterior, con contexto vacío. Se regeneró solo
esa propuesta con las respuestas existentes y el motor nuevo. El resultado usa
el reparto Empuje/Tirón/Pierna/Torso/Pierna y equipo operativo del gimnasio.
Se verificó ausencia de `base-wall-push`, `base-incline-push`, `base-close-push`,
`base-wall-slide` y `base-scapula`, presencia de tirón en polea y mancuernas.
No se alteraron respuestas ni rutinas de otros socios. El historial anterior se
conserva; refrescar Entreno muestra la propuesta nueva sin reinstalar.
