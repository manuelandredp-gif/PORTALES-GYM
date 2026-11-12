# Base de entrenamiento y alimentación — 12/11/2026

La revisión distingue evidencia general, política del producto y datos que realmente registra la app. No constituye una validación clínica del sistema ni una prescripción para todos los usuarios.

## Fuentes contrastadas

- [ACSM, actualización de fuerza de 2026](https://acsm.org/resistance-training-guidelines-update-2026/): regularidad, individualización y trabajo de grandes grupos musculares al menos dos veces por semana. El volumen depende de los objetivos y no es necesario llevar cada serie al fallo. No se convierte una referencia de volumen para hipertrofia en un mínimo obligatorio para principiantes.
- [ISSN, proteína y ejercicio](https://link.springer.com/article/10.1186/s12970-017-0177-8): sitúa habitualmente las necesidades de adultos sanos que entrenan en 1,4–2,0 g/kg/día. No demuestra que una fórmula por peso real sea apropiada para toda condición médica.
- [NIDDK, Body Weight Planner](https://www.niddk.nih.gov/health-information/weight-management/body-weight-planner): las estimaciones energéticas dependen de datos personales y actividad; su alcance excluye menores, embarazo y lactancia. La app utiliza su propia fórmula, no el modelo dinámico de NIDDK.
- [OMS, alimentación saludable, 2026](https://www.who.int/news-room/fact-sheets/detail/healthy-diet): variedad y calidad alimentaria, además de energía y macronutrientes. La app aún no tiene datos completos para certificar fibra y micronutrientes del menú.
- [INS, Tablas Peruanas de Composición de Alimentos](https://tablasperuanas.ins.gob.pe/): fuente del catálogo alimentario, con estados de preparación distintos. No intercambiar gramos de alimento crudo y cocido.

## Correcciones implementadas

1. **Actividad elegida por la persona.** Cambiar los días de gimnasio ya no cambia automáticamente el factor energético. Los formularios nuevos y las revisiones requieren confirmar la actividad de todo el día. Los borradores antiguos conservan sus respuestas; no se reinician cuentas. Se retira el botón que infería el factor solo por frecuencia.
2. **Reparto del respaldo.** Para 1–3 días se usa una base general; para cuatro, torso/pierna. La opción PPL de cinco días pasa de empuje/tirón/pierna/empuje/tirón a empuje/tirón/pierna/torso/pierna. Con seis se repite PPL; el séptimo día es movilidad/recuperación. Los demás modos de alta frecuencia alternan torso/pierna. Esta adaptación es una regla de producto para un respaldo introductorio, no un programa deportivo completo.
3. **Datos musculares reales.** `get_my_routine` incluye zona, músculos y procedencia del ejercicio. Antes omitía esos campos. La app cuenta sesiones y series previstas por zona, excluye dos ejercicios de movilidad/activación del recuento de fuerza y avisa de información faltante. No deduce músculos a partir del nombre de una sesión.
4. **Recuperación.** La revisión detecta zonas repetidas en días consecutivos del calendario, incluido domingo→lunes. Es un aviso para revisar intensidad y volumen, no un diagnóstico de sobreentrenamiento. Si falta horario válido se identifica expresamente como sugerido.
5. **Protección de planes.** La migración no regenera rutinas guardadas. Los reintentos conservan el plan asociado a las mismas respuestas; un respaldo automático no sustituye una rutina activa del entrenador al cambiar el cuestionario. No se asignan cargas externas inventadas.
6. **Control de salida IA opcional.** Solo se admiten ejercicios de peso corporal o vinculados a máquinas operativas. Se aporta el calendario al proveedor y se comprueba cobertura semanal de pecho/espalda/piernas. Movilidad no sustituye fuerza. El límite introductorio de 24 series por sesión es una salvaguarda de producto, no un máximo fisiológico universal. Base de datos y Edge validan el resultado; la guardia transaccional conserva planes del entrenador incluso si cambian durante la petición. Las plantillas locales v1/v2 no consumen cuota del proveedor. Si falla la validación se mantiene el respaldo; no se contrataron proveedores.
7. **Platos frente a metas.** Se muestran diferencias en energía, proteína, carbohidratos y grasa del día elegido, con porciones y extras. La tolerancia del 5 % se refiere al ajuste energético del producto; no certifica equilibrio nutricional ni mide consumo.
8. **Conflicto energético.** Se conserva la aritmética `adult-fixed-v2` compartida con el servidor. Si el límite configurado impide un déficit estimado para el objetivo de pérdida de grasa, la generación automática exige revisión profesional. Los límites 1500/1800 no se presentan como mínimos médicos universales. Se menciona lactancia junto a embarazo en el formulario.

## Límites que siguen abiertos

- El respaldo de peso corporal contiene movilidad y activación escapular, pero no asegura un estímulo de fuerza completo para espalda. Se informa de esa carencia. Hace falta una rutina revisada por entrenador y un inventario operativo suficiente para cubrir movimientos y objetivos.
- Las seis máquinas fotografiadas no equivalen a un gimnasio con todos los patrones necesarios. Dos identificaciones siguen provisionales; el inventario continúa abierto. No se cambia su estado ni se añaden máquinas supuestas.
- La clasificación por zonas no permite calcular con rigor series efectivas de cada músculo ni certificar la calidad técnica de una ejecución.
- La app no incrementa automáticamente cargas. El servicio heredado de sobrecarga no está conectado a las pantallas; su recomendación de incremento mínimo fijo no debe activarse sin revisar rendimiento, esfuerzo e incrementos disponibles. Se conservaron los cambios locales del usuario en ese archivo.
- Los ajustes fijos −500/+300 kcal, factores de actividad, proteína por peso y grasa de `adult-fixed-v2` siguen siendo una política inicial. No se presentan como tratamiento, predicción exacta ni modelo personalizado validado para obesidad extrema o enfermedad.
- La selección de recetas aproxima macronutrientes; no garantiza igualdad exacta de todos ellos. Tampoco se certifican fibra, micronutrientes o calidad culinaria de 1.200 platos mediante una prueba aritmética.
- Calorías reproducibles a partir de tablas no son calorías biológicamente exactas de cada preparación. Pesado, marcas y cocción introducen variación. No se fuerza igualdad exacta 4/4/9 contra la energía publicada por INS.
- Siguen pendientes revisión profesional del contenido, vídeos/técnica y prueba física de instalación/usabilidad. Las pruebas automatizadas no sustituyen esas revisiones.

## Validación y activación

Migraciones: `20261112000100_training_foundations.sql`, `20261112000200_nutrition_estimate_guards.sql` y `20261112000300_ai_foundation_guards.sql`; función `generar-rutina`. Los resultados y la activación final se registran a continuación.

- Flutter: 464 pruebas completas aprobadas, también con los nueve cambios locales previos del usuario integrados; análisis estático limpio. Paneles comprobados a 320 px y texto al 100/200 %.
- Supabase real: 25 suites pgTAP completas con captura estricta de cada aserción y de sus planes, todas con ROLLBACK. Se probó además la propuesta de funciones/migraciones dentro de una transacción revertida antes de su activación.
- PGlite: 48 migraciones y 25 suites aprobadas, con reimportación idempotente del catálogo. Se corrigieron los permisos de los roles del adaptador local y de la tabla temporal de captura pgTAP; no se ampliaron permisos de tablas de la app.
- Tres migraciones activadas y `generar-rutina` v3 ACTIVE, `verify_jwt=true`. POST sin sesión rechazado con HTTP 401. No se llamó a un proveedor IA de pago.
- Huellas y cantidades de perfiles, respuestas, rutinas, días, elementos, planes de nutrición y recetario iguales antes y después. No se reinició la cuenta de Diego ni se regeneraron planes existentes.
- Auditoría independiente Decimal: 1.200 recetas, 7.564 líneas de ingredientes, 1.200 composiciones únicas y fotos presentes; las cuentas por ingrediente y por receta coinciden con la tabla utilizada.
- Cinco pruebas del validador TS, once del preflight de entregas y 37 del auditor Android aprobadas. No se añadieron dependencias de la app ni se cambiaron Flutter/Dart.

El destino remoto es `qvfjbrertdkamahnxugt`, la referencia históricamente autorizada y la URL de `config/dev.json`. La CLI de Supabase denomina `production` a su rama principal; no existe una segunda configuración de producción utilizada en este trabajo. La referencia, etiqueta y huellas constan en `outputs/base-supabase-2026-11-12.json` del workspace de entrega.

La entrega Android se registra en `outputs/portales-gym-2026-11-12-entrega.json`: versiones, SHA-256, firma, arquitectura y comparación de medios con la revisión anterior. No hay teléfono conectado para comprobar instalación y reproducción reales.
