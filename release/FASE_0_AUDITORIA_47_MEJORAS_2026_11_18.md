# Fase 0 — Auditoría de las 47 mejoras de entrenamiento

Fecha: 18 de noviembre de 2026
Estado: completada como auditoría local; no aplica migraciones, no despliega ni altera cuentas/datos.

## Resultado ejecutivo

- **6 existentes de manera sustancial:** 2, 3, 11, 22, 37 y 46.
- **14 parciales:** 1, 4, 5, 6, 14, 17, 19, 20, 23, 24, 34, 43, 44 y 47.
- **27 pendientes:** el resto.

La conclusión no es que haya que desarrollar 47 pantallas. La base ya cubre piezas relevantes: catálogo/biblioteca, sesión y series, temporizador, guardado recuperable, historial, revisión general por zona, control de equipo operativo, progreso, notificaciones y pruebas. Las fases siguientes deben extender esos contratos, no reemplazarlos.

## Evidencia de la base existente

| Área | Evidencia local | Implicación |
|---|---|---|
| Prescripción | `supabase/migrations/20261118000200_personalized_training_engine.sql` | Motor determinista, contexto de prescripción, control de equipo, protección de plan de entrenador y sustitución atómica de propuesta. |
| Ejecución | `workout_screen.dart`, `workout_set_entry.dart`, `rest_countdown.dart` | Registro por serie con esfuerzo, borrador y temporizador ya existen. |
| Registro real | `routines`, `routine_days`, `routine_items`, `workout_sessions`, `workout_sets` en `20261011120300_member.sql` | Prescripción y ejecución ya son entidades distintas. |
| Revisión | `training_plan_review.dart`, `training_week.dart`, `training_plan_review_panel.dart` | Hay frecuencia/series por zona y detección de zonas repetidas; todavía no hay análisis por patrón o solapamiento. |
| Catálogo | `exercise_library_*`, `mvp_example_catalog.dart`, `seed/training/catalog.json` | Biblioteca, búsqueda y fichas técnicas ya sirven de punto de partida. |
| Equipo real | `20261026000200_open_machine_inventory.sql`, motor personalizado y pantalla semanal | El motor ya rechaza equipo no operativo; 002/004 permanecen provisionales. |
| Seguridad | pruebas SQL, RLS, RPC y `generar-rutina` | La generación evita inventar equipos/pesos/resultados clínicos y deriva casos sensibles al entrenador. |

## Matriz de las 47 iniciativas

Leyenda: **E** existente sustancialmente; **P** parcial; **N** pendiente. “Siguiente” es el alcance mínimo y no autoriza expandir la función sin revisión de fase.

| ID | Iniciativa | Estado | Evidencia / siguiente paso |
|---:|---|:---:|---|
| 1 | Sesión guiada | P | Existe registro por ejercicio; añadir avance explícito, estado de etapa y accesibilidad. |
| 2 | Temporizador por serie | E | `rest_countdown.dart`; conservar y probar sus pausas/reanudación. |
| 3 | Reanudar sesión | E | Cola/borrador y recuperación ya son parte de entrenamiento; probar recuperación end-to-end. |
| 4 | Última ejecución por ejercicio | P | Hay historial/peso; falta consulta y tarjeta por ejercicio antes de iniciar. |
| 5 | Resumen final de sesión | P | Hay contador y guardado; falta cierre con prescrito, realizado, cambio y pendiente. |
| 6 | Calendario planificado vs. realizado | P | `TrainingWeek` da semana planificada; falta capa de estados realizados/reprogramados. |
| 7 | Reprogramar sesión | N | Diseñar sin editar el historial ni crear conflictos de recuperación. |
| 8 | Descanso vs. omisión | P | La rutina contempla descanso; falta persistir y visualizar ambos estados. |
| 9 | Alternativas | N | Crear sustituciones editoriales, no recomendaciones genéricas. |
| 10 | Alternativas solo con equipo operativo | N | Reutilizar control actual de inventario como condición de servidor. |
| 11 | Historial por ejercicio | E | Pantalla/historial y panel de peso existen; completar solo si auditoría UX descubre huecos. |
| 12 | Gráficas por ejercicio | N | Empezar por datos registrados, no 1RM estimado. |
| 13 | Volumen semanal explicado | N | Derivar con etiquetas de alcance y evitar lectura clínica. |
| 14 | Resumen de patrones/músculos | P | Hoy es por zona amplia; ampliar en Fase 1 con metadatos. |
| 15 | Detección de desequilibrios | N | Implementar tras patrón, grupos primarios/secundarios y reglas explicables. |
| 16 | Series directas vs. solapamiento | N | Definir coeficientes/editorial antes de mostrar una cifra. |
| 17 | Recuperación consecutiva | P | Detecta zonas consecutivas; falta analizar patrón, carga y descanso intersemanal. |
| 18 | Tiempo estimado de sesión | N | Calcular preparación, series, descansos y transición; marcarlo como estimación. |
| 19 | Catálogo semántico | P | `training_metadata` existe; normalizar patrón, músculo, equipo, nivel y variantes. |
| 20 | Instrucciones/media/evidencia | P | Biblioteca y algunas guías existen; falta trazabilidad editorial/licencia por recurso. |
| 21 | Versionado de rutinas | N | La sustitución preserva rutinas inactivas, pero falta versión/plantilla/publicación explícitas. |
| 22 | Prescripción separada de ejecución | E | Tablas de rutina frente a sesiones/series; mantener inmutabilidad histórica. |
| 23 | Progresión segura | P | Existe `ProgressiveOverloadService`; debe condicionarse a escalón del equipo y revisión humana. |
| 24 | Logros por adherencia/recuperación | P | Hay 80 logros; modificar criterios para no premiar sobreentrenamiento. |
| 25 | Plantillas reutilizables | N | Diseñar propiedad, visibilidad y copia antes de UI. |
| 26 | Duplicar/adaptar rutina | N | Depende de plantilla/versionado. |
| 27 | Programas con ciclos | N | Requiere modelo de programa, fecha, estado y compatibilidad con rutinas actuales. |
| 28 | Etiquetas de semana | N | Depende de ciclos/programas. |
| 29 | Notas por nivel | N | Definir privacidad y visibilidad socio/entrenador/admin. |
| 30 | Percepción global de sesión | N | RPE por serie existe; falta percepción opcional al cerrar sesión. |
| 31 | Calentamientos sugeridos | N | Deben ser editoriales y opcionales; no contar como series de fuerza. |
| 32 | Series de aproximación | N | Distinguir de las series prescritas/efectivas y no alterar récords. |
| 33 | Inventario de discos/mancuernas | N | Requiere confirmar físicamente cantidades, barras, rack y responsable de mantenimiento. |
| 34 | Calculadora de barra/discos | P | Existe herramienta local; no activar como recomendación hasta confirmar inventario. |
| 35 | Reordenar ejercicios | N | Mantener orden seguro y registrar cambio de entrenador. |
| 36 | Favoritos | N | Requiere entidad o preferencia por socio y RLS. |
| 37 | Búsqueda por equipo/patrón/dificultad | E | Biblioteca permite búsqueda por nombre/músculo/equipo; patrón/dificultad serán parte de Fase 1. |
| 38 | Exportar CSV | N | Definir campos, propietario, vencimiento y auditoría de descarga. |
| 39 | Reporte descargable | N | Hay paquete PDF; diseñar contenido/privacidad antes de producirlo. |
| 40 | Rango de fechas | N | Añadir primero a consultas de historial/gráficas. |
| 41 | Comparar períodos | N | Depende de rangos y suficiencia de datos. |
| 42 | Dashboard configurable | N | Postergar hasta que las métricas estén consolidadas. |
| 43 | Recordatorios configurables | P | Preferencias y backend de notificaciones existen; falta caso de uso específico de rutina. |
| 44 | Aviso de plan publicado/cambiado | P | Push existe; falta evento de publicación/versionado. |
| 45 | Internacionalización/auditoría de texto | N | Decisión de producto; no agregar infraestructura sin idiomas destino. |
| 46 | Pruebas automatizadas | E | Hay pruebas Flutter, SQL/PGlite y servicios; cada fase aumenta cobertura dirigida. |
| 47 | Auditoría de cambios | P | Existe `audit_log`; falta registrar versiones, sustituciones y publicación de planes. |

## Decisiones cerradas para Fase 1

1. El inventario confirma mancuernas, poleas alta/baja y cuatro máquinas operativas; 002/004 siguen provisionales. Ninguna regla nueva las usará.
2. Un día disponible no es un día de entrenamiento obligatorio. La regla debe distinguir disponibilidad, sesión propuesta, sesión reprogramada y descanso planificado.
3. La app no prescribe kilos ni reemplaza evaluación profesional. Los cálculos informan y remiten al entrenador cuando no hay datos suficientes.
4. No se incorpora código, medios, textos ni datos de SparkyFitness o wger. Solo patrones de producto desarrollados de forma propia.

## Bloqueadores que requieren insumo externo

| Bloqueador | Afecta | Acción necesaria |
|---|---|---|
| Identificación/verificación de máquinas 002/004 | 9, 10, 33, 34 | Confirmación física y ficha técnica del gimnasio. |
| Reglas de entrenador sobre sustituciones | 9, 10, 15, 16, 23, 31, 32 | Taller editorial breve y aprobación del catálogo. |
| Responsables y política de visibilidad | 21, 25, 26, 29, 47 | Decidir quién crea, publica, adapta y audita planes. |
| Inventario de barras/discos/mancuernas | 33, 34 | Inventario físico con mantenimiento. |
| Idiomas objetivo | 45 | Decisión de producto antes de añadir i18n. |

## Línea base de calidad

- Se preservó un árbol de trabajo ya modificado antes de esta fase: no se revirtieron ni mezclaron esos cambios.
- Se inspeccionaron contratos, migraciones, pantallas y pruebas existentes de entrenamiento mediante lectura estática.
- Se intentó `flutter analyze`; la resolución de dependencias completó, pero ejecuciones concurrentes del analizador quedaron sin finalizar dentro del límite de sesión. Se detuvieron los procesos de análisis iniciados por esta auditoría para no dejar procesos huérfanos. La verificación completa debe ejecutarse una sola vez desde `portales_gym/` antes de abrir Fase 1.

## Salida de Fase 0

Fase 1 puede iniciar con las iniciativas 14–19, usando `training_metadata` y la revisión existente. No debe tocar progresión de carga, calendario ni nuevas tablas hasta que el modelo de patrones y la matriz editorial hayan quedado aprobados.
