# Auditoría integral de Portales Gym — 30/11/2026

Equipo simulado: crítico, principiante, entrenador, nutricionista y auditor de software.
Método: lectura del código (Flutter, SQL de Supabase, funciones), cálculos a mano y con scripts sobre el catálogo,
consultas de solo lectura al servidor y ejecución de las pruebas. **No se modificó ni borró ningún dato.**

**Lo que no se pudo inspeccionar:** la app funcionando en un teléfono (el emulador no arranca en esta PC desde el
29/11), datos reales del servidor (qué máquinas están "operativas"), funciones de Supabase ejecutadas en Deno y
usuarios reales. Lo marcado **(S)** es sospecha y necesita prueba; lo demás está **comprobado en el código**.

---

## 1. Veredicto general

**No está lista para usuarios reales. Sirve para pruebas internas.** La base técnica es seria (seguridad por filas en
todas las tablas, trabajo sin conexión, 560 pruebas), pero el producto falla justo donde un gimnasio se juega la
retención: **el socio no mejora guiado por la app**. La progresión de cargas está muerta, la sesión de entrenamiento no
guía a nadie, no existe un registro real de lo que se come, y el módulo de nutrición puede dar un plan de déficit a una
persona con bajo peso. Encima, un principiante necesita unas 14 pantallas antes de ver algo útil.

---

## 2. Los 10 peores problemas

| # | Problema | Dónde | Severidad |
|---|---|---|---|
| 1 | **La sobrecarga progresiva nunca se activa.** Necesita `weight_increment_kg` y ninguna pantalla ni migración lo escribe. Además exige "Fácil" en 2 sesiones (el valor por defecto es "Justo") y no sugiere nada si el salto supera el 10 % del peso (mancuerna de 10 kg con saltos de 2 kg: nunca). La app promete "progresión según tu registro". | `progressive_overload_service.dart:28,87`, `training.dart:30` | Crítica |
| 2 | **Nutrición sin control de bajo peso.** Una mujer de 40 kg y 165 cm (IMC 14,7) que elige "perder grasa" recibe 1500 kcal con déficit. Sin preguntas de trastornos alimentarios. | `20261129000100_nutrition_goal_consistency.sql` (0 referencias a IMC) | Crítica |
| 3 | **La sesión de entrenamiento no guía.** Ejercicios en un desplegable, sin "Serie 2 de 3", peso por defecto 0, sin "la última vez hiciste…", sin enlace a la técnica. Unos 55 toques para 5 ejercicios × 3 series. | `workout_screen.dart:72,299,492-518` | Crítica |
| 4 | **Macros distorsionadas en obesidad.** La proteína se calcula sobre el peso total: un hombre de 130 kg en déficit recibe 260 g de proteína y 46 g de carbohidratos (9 %), un plan casi cetogénico sin supervisión. Una mujer de 160 kg queda bloqueada por carbohidratos negativos. | `nutrition_targets` | Alta |
| 5 | **El cuestionario frustra.** Dice "Paso X / 14" con 11 pasos reales; la "X" de "Continuar después" te devuelve al mismo cuestionario (bucle); "Días por semana" exige coincidir frecuencia, días, franja y actividad; editar una respuesta obliga a rehacer todo. | `onboarding_visuals.dart:106,114`, `onboarding_screen.dart:34`, `member_redirect.dart:54`, `onboarding_draft.dart:168-207` | Alta |
| 6 | **Respuestas del socio ignoradas o mal usadas.** "Lesiones (opcional)": cualquier texto, incluso "ninguna", bloquea la rutina. Las zonas de enfoque se preguntan y no se usan. El modo elegido (cuerpo completo, PPL) se cambia sin avisar. | `mejoras_noviembre.sql:126` | Alta |
| 7 | **No hay registro real de lo que se come.** "Ya comí esta receta" se guarda solo en el teléfono (se pierde al cambiarlo y nadie lo ve). El "+" promete "Registra lo que comiste" y solo abre la pestaña. | `supabase_nutrition_extras.dart:226-257`, `member_shell.dart` | Alta |
| 8 | **Series imposibles de corregir.** No se pueden editar ni borrar, y el servidor ignora cualquier reenvío (`on conflict(id) do nothing`). Las sesiones no se pueden abandonar: una sin terminar se retoma días después con la fecha vieja. | `20261116000100_workout_set_effort.sql:38`, `workout_screen.dart:135` | Alta |
| 9 | **Volumen de entrenamiento bajo y desequilibrado.** Intermedio 5 días para perder grasa: 4 series semanales de pecho y 4 de cuádriceps, frente a 10 de core. Para ganar músculo, el tren inferior queda en 6. La referencia es 10–20 series por músculo y semana. | `personalized_training_dose`, `mejoras_noviembre.sql:85-229` | Alta |
| 10 | **El proyecto no está en un estado publicable.** Hay 3 migraciones locales (29/11) que **no están en el servidor**. Con los cambios sin guardar de otra persona, **2 pruebas fallan**. Un único proyecto de Supabase hace de desarrollo y de producción. `alta-socio` y `eliminar-cuenta` no están desplegadas. Notificaciones push sin Firebase. APK firmado con clave de desarrollo. | `git status`, `db push --dry-run` | Alta |

---

## 3. Errores funcionales

**Comprobados:**
- **Progresión de cargas inactiva** (ver #1).
- **Bucle en la "X" del cuestionario:** `go('/')` → la redirección vuelve a `/onboarding`.
- **Contador del cuestionario falso** (11 pasos, dice 14), también para el lector de pantalla.
- **"Todo sincronizado." en rojo de error** (`workout_screen.dart:413-421`).
- **"Terminar sesión" aparece antes de los campos de cierre**, y el esfuerzo de la sesión se etiqueta "Esfuerzo de la serie".
- **"Actualizar mi plan" regenera el plan sin confirmar**, y tocar una alternativa sustituye la receta al instante.
- **Logros es una rama sin pestaña:** ningún botón de la barra queda marcado y "atrás" vuelve a Inicio.
- **El panel de nutrición en días de descanso** compara con la meta del plan base, no con la del día.
- **Las 2 pruebas que fallan ahora** son `mobile_redesign_test.dart`: "Comidas abre con el plato de hoy…" y "Hoy inicia en un toque…". Las rompieron los cambios sin guardar en el árbol de trabajo.

**Sospechas que hay que probar en un teléfono:**
- **El inicio automático de sesión** (cambio sin guardar, `?start=1`) puede crear sesiones vacías y sin terminar e inflar asistencia o adherencia.
- **Una sesión rechazada por el servidor** (por ejemplo, con la membresía vencida) se reintenta para siempre; el socio solo ve "N pendientes".
- **El enlace de invitación es https:** sin app links configurados, abre la web y no la app.
- **La condición de un logro muestra la clave interna** ("Meta registrada: N {metric}").

---

## 4. Experiencia del principiante

1. **Primera vez:** abre la app antes de leer el correo y se queda en el login sin contraseña; nada le dice "revisa tu invitación". El enlace del correo lleva a una pantalla que dice "Nueva contraseña / Protege tu cuenta", texto de recuperación y no de bienvenida. *Abandono probable.*
2. **Bienvenida:** 5 botones antes de entrar.
3. **Consentimiento:** se repite tres veces lo mismo y tiene un escáner de QR que no viene al caso.
4. **Cuestionario:** jerga ("TMB", "ecuación metabólica", "Push / pull / legs"), la estimación de calorías aparece 3 veces y el paso de días obliga a unos 9 toques. Total: **unas 14 pantallas antes de ver algo útil.**
5. **Entrenar:** el botón de Inicio es claro, pero dentro de la sesión nadie le dice qué peso usar, cuántas series le faltan ni cómo se hace el ejercicio.
6. **Comer:** ve un plan bonito, pero no puede registrar lo que realmente comió. Lo que marca se pierde si cambia de teléfono.
7. **Progreso:** la racha cuenta días consecutivos, así que quien entrena 3 días por semana la pierde siempre. La misma información aparece en 4 o 5 lugares.

**Lo que siente:** "La app es bonita pero no me dice qué hacer, y lo que hago no parece contar."

---

## 5. Auditoría de gimnasio

**Conservar:**
- Generador determinista y seguro.
- Filtro por nivel que evita barra y dominadas a principiantes.
- Cuerpo completo para 1–3 días, sin días seguidos.
- Tope de 4 días de fuerza para principiantes.
- Registro sin conexión.
- Esfuerzo "Fácil / Justo / Al límite" en vez de "RPE".

**Corregir:**
- **Progresión (crítica):** doble progresión por ejercicio con rango de repeticiones (por ejemplo 8–12). Al completar el tope con "Justo" o "Fácil", subir el incremento mínimo del equipo (mancuerna 1–2 kg, polea por placa). Tras 2 sesiones fallidas, bajar 10 %. El incremento por defecto debe salir del tipo de equipo, no de un campo que nadie llena.
- **"La última vez":** precargar el peso y las repeticiones de la última serie de trabajo y mostrar la tendencia por ejercicio.
- **Volumen:**
  - 3 series (no 2) en grasa y mantenimiento para quien no es principiante, porque en déficit conserva músculo.
  - Un segundo ejercicio de rodilla o cadera el día de pierna cuando el objetivo es músculo.
  - Avisar que 1 día por semana es solo mantenimiento.
- **Lesiones:** pregunta sí/no explícita y, solo si es "sí", el detalle y la revisión profesional.
- **Zonas de enfoque y modo de entrenamiento:** usarlos de verdad, o quitar las preguntas.
- **Editar o borrar series, y abandonar una sesión.**
- **Catálogo:**
  - Fusionar los duplicados: press de hombros (2), elevación de talones (2) y flexión contra pared (2).
  - Traducir "Bird dog", "Dead bug" y "Hip thrust".
  - Completar las instrucciones de una sola línea.
  - Reclasificar el curl femoral como flexión de rodilla.
- **Récord personal:** que cuente también las repeticiones (hoy solo el peso, y llega a registrar 0 kg).

**Calificación: 4/10.** Es seguro, pero no hace progresar a nadie.

---

## 6. Auditoría nutricional

**Conservar:**
- Fórmula de Mifflin-St Jeor, idéntica en cliente y servidor.
- Mínimos de 1500 / 1800 kcal.
- Déficit de como máximo 25 %.
- Proteína de 2 g/kg en déficit.
- Filtro de alérgenos en el servidor.
- Menores bloqueados.
- Avisos honestos de que son estimaciones.
- Catálogo coherente: en las 1255 recetas, las calorías declaradas coinciden con las de sus ingredientes.

**Corregir:**
- **Bajo peso (crítica):** si el IMC es menor de 18,5 (o la edad ≥65 con IMC <22), pedir revisión profesional; prohibir "perder grasa" con IMC <20. Añadir preguntas explícitas de embarazo o lactancia, diabetes o insulina, enfermedad renal y trastornos alimentarios.
- **Obesidad (alta):** calcular proteína y grasa sobre el peso ajustado si el IMC es ≥30, y bloquear si los carbohidratos quedan por debajo de unos 130 g.
- **Grasa (media):** hoy es fija en 0,75 g/kg y en volumen queda en 14 % de la energía. Usar el máximo entre 0,6 g/kg y el 20–25 % de la energía.
- **Bloqueos (media):** el 18 % de las mujeres sedentarias o con actividad ligera que quieren perder grasa queda sin plan. Ofrecer mantenimiento en 1500 kcal con una explicación, en vez de cerrar el módulo.
- **Catálogo estrecho (alta):**
  - 1255 recetas salen de **solo 78 alimentos** (4 carnes, 1 pescado), y almuerzo y cena comparten el mismo grupo de 811 recetas.
  - Un vegano o alérgico a la leche tiene **4–11 opciones de desayuno o snack**.
  - Ingredientes caros o difíciles de encontrar: almendra, nuez, aceite de oliva extra virgen (en 767 recetas), pavo. Dar sustitutos locales: maní, aceite vegetal, pollo.
- **Carbohidratos (media):** la meta usa carbohidratos disponibles y el plan suma totales, y en 922 recetas falta el dato de disponibles. Unificar el criterio.
- **Metas muy altas (sospecha):** con unas 3600 kcal, el almuerzo pasa de 1,2 kg de comida. Repartir en 5–6 comidas cuando la meta supera unas 3000 kcal.
- **Registro real (alta):** guardar en el servidor qué se comió, la porción (0–1,5) y lo que estuvo fuera del plan. Mostrar "Comido X / Plan Y".
- **Hidratación:** hoy es 3000 ml fijos para todos y no se muestra. Calcularla con unos 35 ml/kg o eliminarla.

**Calificación: 5/10.**

---

## 7. Auditoría técnica

**Lo bueno, comprobado:**
- Seguridad por filas en todas las tablas, con una prueba que lo vigila.
- Funciones privilegiadas con ruta fija.
- Límites de peticiones.
- Fotos privadas.
- Sin claves en Git.
- 560 pruebas y 40 pruebas de base de datos.
- Trabajo sin conexión.
- APK reducido a 60 MB.

**Problemas:**
- **Estado del repositorio:** dos personas trabajan a la vez sin coordinarse. Hay 9 archivos modificados sin guardar, 2 pruebas fallan, 3 migraciones nuevas no están en el servidor y el Inicio que rediseñé ya fue editado por encima. *Riesgo de pisarse cambios.*
- **Un solo proyecto de Supabase** para desarrollo y producción.
- **La protección contra contraseñas filtradas está apagada.**
- **La tarea de eliminaciones de cuenta no está programada** y las funciones no están desplegadas.
- **Código:**
  - 39 archivos superan las 300 líneas (el mayor, 769).
  - Unos 60 colores fijos y 45 tamaños de letra fijos fuera del tema.
  - Código muerto: `metabolic_calculator.dart`, `hydration_service.dart`, `mvp_example_catalog.dart` (un segundo catálogo de 26 ejercicios) y el respaldo `generate_basic_routine`.
- **Rendimiento:** no se midió en un teléfono de gama baja; el emulador falla.

**Seguridad: 7/10. Rendimiento: 6/10 (sin medición real).**

---

## 8. Qué debería eliminarse

| Elemento | Veredicto | Por qué |
|---|---|---|
| `metabolic_calculator.dart`, `hydration_service.dart`, `water_ml=3000` | ELIMINAR | Código muerto y un dato fijo inútil |
| `mvp_example_catalog.dart` | FUSIONAR con el catálogo del servidor | Dos fuentes de verdad |
| `generate_basic_routine` (respaldo) | ELIMINAR | No se ejecuta nunca |
| Pasos 0, 11 y 12 del cuestionario (bienvenida, resumen y preparar) | FUSIONAR en un solo resumen | Pantallas sin decisión |
| Estimación de calorías repetida 3 veces en el cuestionario | SIMPLIFICAR a una | Repetición y jerga |
| "Calculadora de discos", "Serie de aproximación", "Motivo de ajuste" y "Comprobar sincronización" en la sesión | SACAR del flujo principal | Para expertos; confunden al principiante |
| Registro de series duplicado en el detalle del ejercicio | FUSIONAR con la sesión | Dos maneras de hacer lo mismo |
| Atajo "Avisos" en Inicio (ya está la campana) | ELIMINAR | Duplicado |
| Racha o asistencia en 5 lugares; peso en 4; QR en 4 | FUSIONAR | Ruido |
| "Tonificar", "Rendimiento" y "Bienestar" (calculan lo mismo) | FUSIONAR o diferenciar | Opciones falsas |
| "Programas" como catálogo estático | ELIMINAR o integrar en el plan | Promete algo que no hace |
| Escáner de QR en el consentimiento | ELIMINAR | Distrae en un paso legal |

---

## 9. Cómo debería quedar

**Barra inferior:** Hoy · Entrenar · Comer · Progreso · Yo.
- **Hoy:** una sola acción del día (entrenar o descansar), las comidas de hoy con "Comido X / Plan Y" y una línea de progreso semanal.
- **Entrenar:** sesión guiada ejercicio por ejercicio:
  - Serie actual y total, con el peso de la última vez precargado.
  - Un toque para registrar la serie.
  - Descanso con vibración y botones "saltar" y "+30 s".
  - Técnica a un toque.
  - Final con resumen y logro.
- **Comer:** plan del día, registro de lo comido en un toque por comida (en el servidor) y sustituciones con confirmación.
- **Progreso:** Peso, Medidas, Fotos, Constancia (racha **semanal**), Logros y Récords en un solo lugar.
- **Yo:** tarjeta con QR, ajustes del plan por secciones (sin rehacer el cuestionario), notificaciones y cuenta.
- **Avisos:** solo la campana. **Escáner:** solo en la tarjeta y en Entrenar.

**Recorrido ideal para un principiante (8 pasos):**
1. Correo → "Crea tu contraseña".
2. Consentimiento en 3 líneas.
3. Objetivo.
4. Cuerpo.
5. Días (solo tocar los días).
6. Dieta y alergias.
7. Resumen → "Crear mi plan".
8. "Empieza tu primer entreno" → sesión guiada → logro.

---

## 10. Plan de acción

**Inmediato (esta semana):**
1. Ordenar el repositorio: decidir los cambios sin guardar, arreglar las 2 pruebas, revisar y subir (o descartar) las 3 migraciones del 29/11.
2. Nutrición: control de IMC (bajo peso), proteína sobre peso ajustado en obesidad y grasa como el máximo entre 0,6 g/kg y el 20 % de la energía.
3. Lesiones: pregunta sí/no; dejar de bloquear por cualquier texto.
4. Cuestionario: contador real y salida que funcione.
5. Progresión: incremento por tipo de equipo, doble progresión y "la última vez" precargada.
6. Editar o borrar series y abandonar sesión.
7. Confirmar antes de regenerar el plan o sustituir una receta.

**Corto plazo (2–4 semanas):**
- Sesión guiada.
- Registro de comidas en el servidor.
- Cuestionario de 7 pasos.
- Unificar Progreso.
- Racha semanal.
- Nombres consistentes.
- Volumen 3 series y segundo ejercicio de pierna.
- Terminar el rediseño (fases 3–10).

**Mediano plazo:**
- Ampliar el catálogo de comidas: desayunos veganos y sin lácteos, sustitutos locales y más pescados.
- 5–6 comidas para metas altas.
- Ajustes del plan por secciones.
- Decidir qué hacer con Programas.
- Proyecto de producción separado y firma real.

**Futuras versiones:**
- Notificaciones push.
- Recordatorios de entrenamiento.

No hace falta añadir más funciones hasta que lo anterior funcione.

---

## 11. Calificación y nota final

| Dimensión | Nota | Motivo |
|---|---|---|
| Experiencia de usuario | 5/10 | Buena base, pero duplicados, jerga y acciones destructivas sin confirmar |
| Facilidad para principiantes | 3/10 | 14 pantallas antes de ver valor, sesión sin guía, contador falso |
| Diseño visual | 6/10 | Inicio y Entreno coherentes; el resto aún con estilos mezclados |
| Entrenamientos | 4/10 | Seguro, pero sin progresión real y con poco volumen |
| Nutrición | 5/10 | Fórmulas correctas, pero sin control de bajo peso ni registro real |
| Funcionalidad | 5/10 | Lo básico funciona; lo que hace progresar al socio no |
| Rendimiento | 6/10 | 60 MB y trabajo sin conexión; sin medición en gama baja |
| Seguridad | 7/10 | Seguridad por filas en todo; falta separar producción y protección de contraseñas |
| Fluidez | 4/10 | Unos 55 toques por sesión, bucles y botones manuales de sincronizar |
| **Calidad general** | **4.5/10** | |

**Nota global: 4.5/10 — apta únicamente para pruebas internas.** Para pasar a una beta controlada con socios hace
falta, como mínimo, el bloque "Inmediato" del plan de acción.
