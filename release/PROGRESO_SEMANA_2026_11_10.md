# Progreso y semana personal — 10/11/2026

Referencias: las dos capturas facilitadas por el usuario. Dirección visual negro/grafito/amarillo, tarjetas con bordes suaves y músculos destacados. Cuatro ilustraciones transparentes, 129.472 bytes en total. Fotos de las máquinas y seis demostraciones MP4 existentes conservadas.

La semana presenta siete casillas y asigna en orden los días de la rutina al horario elegido en el formulario. Si ese horario falta o no coincide con la rutina guardada, identifica la distribución como sugerida y adapta el descanso a la frecuencia real (1–7). En cinco días, la sugerencia es lunes/martes/miércoles/viernes/sábado. No modifica ejercicios ni IDs ni cambia nombres guardados por el entrenador. Editar plan abre el cuestionario de revisión existente; cambiar el esquema muscular pasa por ese flujo y sus validaciones. Los bloques adicionales de una rutina personalizada de más de siete días siguen accesibles.

Progreso distingue asistencias (racha/semana) de sesiones terminadas (mes/total). Dos consultas HEAD con conteo exacto evitan confundir el límite de 100 filas del historial con el total. Filtros por usuario y gimnasio, límites UTC calculados con zona del gimnasio, comprobación de identidad al recibir respuesta y caché aislada por usuario/gimnasio/mes. Una denegación remota no activa caché. La sincronización al terminar una sesión invalida las cifras sin demorar el guardado local.

Gráfica basada en los registros disponibles. Avance = cambio desde el primer registro disponible / distancia a la meta, acotado entre 0 y 100 %, con tratamiento de ganancia/pérdida y meta igual al inicio. Ejemplo: 125 → 120 kg con meta de 95 kg da 17 %, no el 40 % decorativo de la referencia. Sin registros/meta, no inventa valores. La meta se guarda con saveDraft conservando respuestas y paso 13, solo para socio con onboarding completo, validada entre 20 y 400 kg. No altera automáticamente el objetivo nutricional. Guardados fallidos no se publican como éxito.

Peso, medidas y fotos privadas abren paneles existentes bajo demanda, evitando cargar fotos privadas al entrar a progreso. Logros, récords, calendario, historial y avisos/QR mantienen destinos reales. Texto grande redistribuye columnas y conserva scroll; no se reduce la escala del sistema.

No modifica Supabase ni producción, cuentas o rutinas. La automatización de navegador terminó al no poder verificar la URL con seguridad; no se siguieron usando entradas de interfaz. Prueba física pendiente: no había dispositivo conectado. Las capturas de revisión usan fixtures de prueba, no datos de una cuenta real.

Verificación del código integrado: flutter analyze sin incidencias y 439 pruebas Flutter aprobadas (14 nuevas: frecuencias/horarios, avance de peso, HEAD exacto/aislamiento/caché, persistencia de meta/cambio de gimnasio y vistas/interacciones con texto al 200 %). Auditoría y tamaños de los APK finales en el informe de entrega separado.
