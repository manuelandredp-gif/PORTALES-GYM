# Hoja de ruta — 47 mejoras de entrenamiento

Fecha: 18 de noviembre de 2026
Alcance: Portales Gym (app de socio, panel administrador, Supabase y catálogo editorial).
Fuente de ideas: análisis funcional de SparkyFitness y wger. Esta hoja no incorpora ni redistribuye código, assets ni datos de esos proyectos.

## Principios no negociables

- Implementar con código propio. SparkyFitness restringe el uso comercial; wger es AGPL y su catálogo puede contener licencias por elemento.
- Una rutina es orientativa y editable por entrenador; no es diagnóstico, alta médica ni garantía de resultado.
- Nunca sugerir equipo no confirmado u operativo para el gimnasio y sede del socio.
- Separar prescripción, registro real y análisis. El registro histórico no se reescribe al actualizar una rutina.
- Disponibilidad significa posibilidad, no obligación de entrenar; el descanso planificado cuenta como adherencia.
- Todas las reglas de datos se validan en servidor/RPC y se reflejan en la app solo como ayuda de interfaz.

## Inventario y estado inicial

La auditoría inicial debe clasificar cada iniciativa como **existente**, **parcial**, **pendiente** o **descartada**. La base actual ya contiene piezas de varias: registro por serie, RPE, temporizador, QR, historial, progreso, catálogo, fotos privadas, cache/offline y revisión amplia del plan. No se duplicarán por tener nombres similares.

| ID | Mejora | Fase propuesta |
|---:|---|---|
| 1 | Entrenamiento guiado paso a paso | 3 |
| 2 | Temporizador por serie | 0: auditar; 3: pulir |
| 3 | Reanudar sesión sin perder datos | 3 |
| 4 | Mostrar última ejecución | 3 |
| 5 | Resumen de sesión | 3 |
| 6 | Calendario planificado vs realizado | 4 |
| 7 | Reprogramar sesión perdida | 4 |
| 8 | Descanso planificado distinto de omisión | 4 |
| 9 | Alternativas de ejercicio | 2 |
| 10 | Alternativas solo con equipo operativo confirmado | 2 |
| 11 | Historial por ejercicio | 0: auditar; 5: completar |
| 12 | Gráficas por ejercicio y periodo | 5 |
| 13 | Volumen semanal explicado | 5 |
| 14 | Resumen de patrones/músculos | 1 y 5 |
| 15 | Detección de desequilibrios | 1 |
| 16 | Series directas vs solapamiento | 1 |
| 17 | Revisión de recuperación consecutiva | 1 |
| 18 | Estimación de duración real | 1 |
| 19 | Catálogo semántico de ejercicios | 1 |
| 20 | Instrucciones, media y evidencia editorial | 2 |
| 21 | Versionado de rutinas | 2 |
| 22 | Separar prescripción y ejecución | 2 |
| 23 | Progresión de carga segura | 3 |
| 24 | Logros por adherencia y recuperación | 4 |
| 25 | Plantillas reutilizables | 2 |
| 26 | Duplicar/adaptar rutina | 2 |
| 27 | Programas con fechas/ciclos | 4 |
| 28 | Etiquetas de semana | 4 |
| 29 | Notas por rutina, día, ejercicio y sesión | 2 |
| 30 | Percepción global de sesión | 3 |
| 31 | Calentamientos sugeridos | 3 |
| 32 | Series de aproximación separadas | 3 |
| 33 | Inventario de discos/mancuernas | 6: decisión de negocio |
| 34 | Calculadora visual de barra/discos | 6: decisión de negocio |
| 35 | Reordenar ejercicios | 2 |
| 36 | Favoritos | 2 |
| 37 | Búsqueda por equipo, patrón y dificultad | 2 |
| 38 | CSV de historial | 5 |
| 39 | Reporte descargable | 5 |
| 40 | Filtros por rango de fechas | 5 |
| 41 | Comparación de periodos | 5 |
| 42 | Panel configurable | 6 |
| 43 | Recordatorios configurables | 4 |
| 44 | Aviso de plan publicado/modificado | 4 |
| 45 | Internacionalización y auditoría de textos | 6 |
| 46 | Pruebas automatizadas de reglas críticas | Todas |
| 47 | Auditoría de cambios editoriales y de planes | 2 |

## Fase 0 — Inventario, decisiones y línea base

**Objetivo:** no construir duplicados ni degradar las funcionalidades en curso.

Entregables:

1. Matriz de las 47 iniciativas con estado real, archivos responsables, dueño funcional y riesgo.
2. Inventario de equipo por sede con estados `confirmado`, `operativo`, `provisional` y `fuera_de_servicio`.
3. Contrato explícito entre rutina prescrita, sesión y serie realizada.
4. Pruebas de regresión de entrenamiento, RLS y cola offline.

Aceptación:

- Cada mejora tiene un estado y no aparece en dos fases como desarrollo paralelo.
- Las recomendaciones del generador no atraviesan equipos provisionales o fuera de servicio.
- La suite actual permanece verde antes de cualquier migración.

## Fase 1 — Motor de calidad de prescripción

**Objetivo:** que una rutina sea explicable, equilibrada y compatible con el inventario real.

**Estado local, 18/11/2026:** implementación inicial completada en la app. El
modelo ahora lee el patrón editorial del catálogo y la revisión calcula trabajo
directo, solapamiento conservador, patrones fundamentales ausentes, carga de
recuperación consecutiva y duración aproximada. Pasan las pruebas focalizadas y
el análisis estático de los archivos tocados; falta la verificación completa del
árbol de trabajo antes de una entrega.

Entregables:

1. Metadatos propios para cada ejercicio: patrón, grupos primarios/secundarios, equipo obligatorio, nivel técnico, variante y estado editorial. (19)
2. Revisión por patrón, cobertura y volumen: directas, indirectas y huecos notorios. (14, 15, 16)
3. Verificador de recuperación semanal, incluidos días consecutivos y domingo→lunes. (17)
4. Estimador de sesión que sume calentamiento, preparación, series, descansos y transiciones. (18)
5. Panel de explicación: advertencia, motivo, incertidumbre y recomendación de revisión humana. (14–18)

Aceptación:

- La app no afirma cobertura anatómica completa solo por una zona amplia.
- Las advertencias no bloquean una rutina válida de baja frecuencia para un principiante.
- Todo cálculo determinista tiene pruebas Dart y SQL/Edge Function.

## Fase 2 — Catálogo, rutina y gobernanza editorial

**Objetivo:** hacer reutilizable y auditable la programación del entrenador.

Entregables:

1. Alternativas aprobadas por patrón y equipo, filtradas por gimnasio/sede y estado operativo. (9, 10)
2. Fichas de ejercicio con instrucciones propias, medio licenciado, fuentes editoriales y fecha de revisión. (20)
3. Rutinas versionadas: plantilla, copia, publicación, vigencia y preservación del historial. (21, 25, 26)
4. Notas por nivel de rutina, día, ejercicio y sesión. (29)
5. Orden manual de ejercicios, favoritos y búsqueda avanzada. (35, 36, 37)
6. Bitácora de cambio de catálogo, sustituciones y planes publicados. (47)

Aceptación:

- Una modificación futura jamás altera lo realmente realizado en sesiones pasadas.
- Una alternativa no se puede guardar si falla equipo, sede o disponibilidad.
- Todo medio tiene procedencia y licencia registradas.

## Fase 3 — Experiencia de sesión segura

**Objetivo:** reducir fricción al entrenar sin automatizar decisiones clínicas ni cargas.

Entregables:

1. Flujo guiado por ejercicio/serie, persistente y reanudable. (1, 3)
2. Temporizador mejorado, controles de pausa y resumen por ejercicio. (2, 5)
3. Referencia de última sesión real, no solo de lo prescrito. (4)
4. Calentamiento y series de aproximación separadas, opcionales y no contabilizadas como trabajo efectivo. (31, 32)
5. Esfuerzo global, notas de sesión y motivo de ajuste. (30)
6. Recomendación de progresión condicionada a técnica, tolerancia, incremento real de equipo y revisión de entrenador. (23)

Aceptación:

- El socio puede terminar, pausar o retomar con conectividad intermitente.
- El sistema no impone kilos, 1RM ni cambios de carga.
- Cualquier cambio de ejercicio conserva trazabilidad del motivo.

## Fase 4 — Calendario, adherencia y comunicación

**Objetivo:** acompañar consistencia saludable, no premiar sobreentrenamiento.

Entregables:

1. Calendario con estados: programado, realizado, reprogramado, descanso planificado y omitido. (6, 8)
2. Reprogramación con verificador de recuperación. (7)
3. Programas fechados, ciclos y etiquetas de semana. (27, 28)
4. Logros por adherencia al plan, sesiones completas y descansos respetados. (24)
5. Recordatorios configurables y avisos de publicación/modificación de planes. (43, 44)

Aceptación:

- Un día de descanso indicado no reduce la adherencia.
- Reprogramar no puede crear un conflicto ignorado de recuperación.
- Las notificaciones son consentidas, deduplicadas y respetan zona horaria.

## Fase 5 — Historial, informes y exportación

**Objetivo:** mostrar progreso real sin prometer resultados o medicalizar métricas.

Entregables:

1. Historial por ejercicio con carga, repeticiones, esfuerzo, notas y alternativa usada. (11)
2. Gráficas simples por periodo y filtros de fecha. (12, 40)
3. Volumen, frecuencia y patrones con leyendas de limitación. (13)
4. Comparación de periodos equivalentes y explicable. (41)
5. Exportación CSV y reporte PDF con alcance/privacidad claros. (38, 39)

Aceptación:

- Métricas de rutina no se presentan como métricas clínicas.
- Los reportes respetan RLS y no incluyen fotos privadas por defecto.
- CSV y PDF se validan con datos vacíos, parciales y grandes.

## Fase 6 — Capacidades opcionales, condicionadas por producto

**Objetivo:** solo construirlas con una decisión explícita de negocio, coste y operación.

Entregables posibles:

1. Inventario de discos/mancuernas y calculadora de barra; condicionado a confirmar barras, discos, rack y responsable de inventario. (33, 34)
2. Dashboard configurable por socio. (42)
3. Internacionalización completa y auditoría automática de cadenas visibles. (45)

No se inicia sin definir responsable, presupuesto de mantenimiento y reglas de soporte.

## Calidad transversal

La iniciativa 46 se aplica en cada fase:

- tests unitarios para reglas de programación;
- tests de integración para RPC, RLS y migraciones;
- tests de interfaz para estados de sesión y accesibilidad;
- pruebas de regresión offline;
- revisión manual con entrenador antes de publicar catálogo o reglas nuevas.

## Secuencia de entrega recomendada

1. Cerrar Fase 0 y validar qué piezas ya están implementadas.
2. Ejecutar Fase 1 y Fase 2 antes de enriquecer interfaces; son la fuente de verdad.
3. Ejecutar Fase 3 con usuarios piloto y entrenadores.
4. Desplegar Fase 4 y Fase 5 de manera gradual, con métricas de uso y reversión.
5. Decidir explícitamente si Fase 6 justifica su coste.
