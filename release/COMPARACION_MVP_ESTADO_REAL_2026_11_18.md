# MVP frente a la aplicación real — 18/11/2026

Revisión del código de la maqueta, sus datos y las rutas/modelos/pantallas
Flutter actuales. No se hicieron cambios funcionales, despliegues, consultas
remotas ni nuevas compilaciones durante esta comparación. «Existe» significa
presencia comprobada en el código; no certifica funcionamiento en un teléfono.

## Hallazgo que cambia la prioridad

El traspaso de ejercicios estaba descrito de forma demasiado amplia:

- `project/data/gymdata.js` contiene 26 entradas en `CATALOG` y 22 nombres únicos
  en las tres distribuciones `TPL`.
- `mvp_example_catalog.dart` contiene 21 etiquetas traducidas, con nombre,
  zona y tipo de equipo. No son 21 fichas con explicación y vídeo.
- `weekly_training_screen.dart` muestra ese panel únicamente en la rama
  `routine == null`. Un socio con rutina asignada no dispone de esa biblioteca.
- Las variantes Calf Press y Standing Calf Raise no están diferenciadas en el
  panel traducido. El catálogo general también incluye press inclinado,
  flexiones, dominadas asistidas y elevaciones de piernas colgado, que no están
  en las plantillas. Esto no prueba su ausencia de cualquier rutina generada;
  identifica el alcance incompleto de la referencia portada.
- Hay dos flujos de registro: `workout_screen.dart` guarda `rpe`, pero
  `exercise_detail_screen.dart` añade series sin ese campo. Una migración de
  servidor por sí sola no resuelve esa diferencia de interfaz y datos.
- El panel dice «seis máquinas confirmadas», mientras `machine_guide_catalog.dart`
  mantiene dos entradas `provisional: true`. Esa descripción también necesita
  corregirse; seis recursos disponibles no equivalen a seis equipos confirmados.

## Matriz funcional

| Área | Lo observado en el MVP | Estado observado en Flutter | Falta concreta |
|---|---|---|---|
| Acceso y formulario | Login y perfiles de muestra; 14 pasos | Login real, consentimiento, formulario guardado y control de membresía | Comprobación integral en dispositivo; no rehacer el acceso |
| Biblioteca de ejercicios | Catálogo general y distribuciones PPL, torso/pierna y cuerpo completo | Rutinas por socio y panel de 21 ejemplos solo sin rutina | Biblioteca permanente, búsqueda, fichas y correspondencia de las 26 entradas |
| Registro y progresión | Peso, repeticiones y esfuerzo fácil/justo/al límite | Registro offline y recomendaciones; los dos flujos no guardan los mismos campos | Unificar esfuerzo, historial y sincronización; verificar la migración remota pendiente |
| Máquinas y demostraciones | Ficha y explicación de ejemplo; no hay GIFs en el paquete revisado | Seis fotos y seis MP4 locales; dos tipos provisionales | Confirmación física y demostraciones compatibles para el resto de ejercicios |
| Plan y recetas | Comidas, porciones, sustituciones y semana de muestra | 1.200 recetas con foto, plan semanal, despensa, extras y sustituciones | Conservar lo existente; revisar selección de menús con profesional y datos reales |
| Hidratación | Contador, sumar/restar volumen y meta visible | Servicio de cálculo portado y meta en base de datos | Pantalla/contador diario conectado, guardado y cambio de día; el servicio no tiene consumidores de UI |
| Registro alimentario libre | Buscar alimentos, añadir/eliminar y sumar kcal/macros del día | Extras vinculados a platos y comidas del plan marcables | Diario de alimentos independiente del plan, con cantidades y totales reales |
| Modo cocina | Un paso a pantalla completa, anterior/siguiente y temporizador por paso | Instrucciones numeradas e ilustradas | Flujo guiado y temporizadores con tiempos definidos por receta, sin inventarlos |
| Lista de compras | Productos marcables y contador de comprados | Cantidades agregadas por semana, descontando la despensa | Marcar/desmarcar comprado y conservar el estado; actualmente presenta ListTile informativos |
| Clases y eventos | Horarios, cupos, reservar/cancelar y lista de espera de muestra | Publicación de avisos tipo clase/evento con fechas | Reservas reales, cupos, cancelación y espera; un aviso no equivale a una reserva |
| Ranking mensual y retos | Podio y reto con datos estáticos | Logros personales, rachas y récords individuales | Ranking entre socios y retos con reglas y datos de servidor |
| Referidos | Código/QR y promoción de muestra | Sin flujo de referidos localizado en app/rutas | Invitación atribuida al socio, alta del referido y beneficio validado por el gimnasio |
| Composición corporal | Modal InBody con métricas y segmentos de muestra | Peso, medidas, fotos y porcentaje de grasa manual | Informe corporal completo basado en mediciones reales; no implica integración automática con un equipo |
| Membresía | Carné y opciones de congelar/cambiar plan de muestra | Tarjeta/QR, vigencia, renovación comprobable y gestión administrativa | Flujo de solicitud de congelación/cambio de plan si el gimnasio lo incorpora |
| Panel administrativo | Socios, máquinas, avisos, dashboard y retención | Esas áreas existen, más administración nutricional | Edición/asignación visible de rutinas por entrenador; no se encontró sección de rutinas en el panel |

El dashboard ya muestra entradas por horario; no debe confundirse con ocupación
instantánea o un porcentaje de aforo. Las cifras, premios y promociones del MVP
son ejemplos, no registros reales ni condiciones comerciales activas.

## Trabajo que corresponde hacer ahora

**Bloque 1: completar entrenamiento de principio a fin.**

1. Dar acceso permanente a la biblioteca desde Entreno, con o sin rutina.
2. Completar la referencia de las 26 entradas con IDs y fichas: equipo, zonas,
   explicación y demostración cuando exista una coincidencia verificada.
3. Mantener diferenciadas las variantes del catálogo; no asignar un vídeo de
   otra máquina para rellenar una ficha ni copiar cargas de ejemplo a socios.
4. Usar el mismo registro de peso/repeticiones/esfuerzo desde sesión y detalle.
5. Completar y probar persistencia remota del esfuerzo en el entorno autorizado.
6. Comprobar el recorrido completo: día → ejercicio → guía → series/esfuerzo →
   finalizar → historial/recomendación → reiniciar/sincronizar sin perder datos.

**Criterio de terminado:** un socio con rutina puede consultar su ejercicio,
registrar lo mismo desde ambos accesos y recuperar su sesión y esfuerzo tras
sincronizar. El catálogo no depende de dejar la rutina vacía.

**Bloque 2: cerrar las pestañas de nutrición del MVP.**

Contador diario de agua; registro libre de alimentos fuera del plan; modo cocina
con temporizadores y pasos; compras marcables. No sustituye las recetas y fotos
que ya existen ni elimina funciones actuales.

**Bloque 3: funciones de participación y operación.**

Reservas de clases/eventos, ranking/retos y referidos; editor de rutinas para el
entrenador. Definir reglas y datos reales antes de activar beneficios o cupos.
Composición corporal y solicitudes de membresía requieren el flujo operativo
que realmente vaya a utilizar el gimnasio.

**Bloque 4: beta y publicación.**

Prueba física, backend remoto coherente, push real, iOS, firma y URLs legales.
La existencia de pruebas automatizadas y APK compilados no cierra estos puntos.

## Fuentes revisadas

- `Maqueta MVP del applicativo/project/portales gym 2026.dc.html`: nutrición,
  cocina, entrenamiento, clases, carné, referidos, InBody y ranking.
- `Maqueta MVP del applicativo/project/portales gym admin.dc.html`: secciones del panel.
- `Maqueta MVP del applicativo/project/data/gymdata.js`: catálogo y plantillas.
- `portales_gym/lib/routing/socio_router.dart` y `lib/admin/admin_shell.dart`: accesos actuales.
- `lib/socio/features/training/`: referencia, semana, sesión, detalle y herramientas.
- `lib/socio/features/nutrition/`: recetas, pasos, compras, extras y comidas completadas.
- `lib/core/domain/services/hydration_service.dart`, `lib/core/models/progress.dart`
  y `lib/core/models/gym_notice.dart`: capacidad implementada y datos disponibles.
- `release/PLAN_MEJORAS_ACTIVO.md`: pendientes locales declarados; no sustituye
  una inspección del estado remoto de Supabase.


## Avance posterior de este mismo día

Implementados localmente los puntos 1–4 del bloque 1: biblioteca permanente,
26 fichas diferenciadas, vínculo multimedia compatible y registro unificado de
peso/repeticiones/esfuerzo. Los puntos remotos y la validación física permanecen
abiertos. Detalle en `BIBLIOTECA_ENTRENAMIENTO_2026_11_18.md`.
