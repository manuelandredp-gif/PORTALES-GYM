# Plan de implementación ESTRICTO y DETALLADO — 9 semanas

> **Portales Gym 2026** · Flutter + Supabase · Desarrollo en Windows · iOS vía Codemagic.
> 45 días hábiles (Lun–Vie). Versión detallada: bloques de trabajo, tiempos, pruebas y commits.

---

## 📏 REGLAS DEL PLAN (obligatorias)

1. **Definición de "terminado" (DoD):** una tarea solo cuenta si pasa su **prueba de aceptación (PA)**. Sin PA en verde, no se avanza.
2. **Regla de arrastre:** si un día no cierra su ✅, se arrastra al siguiente ANTES de empezar lo nuevo. Nada se "deja para después".
3. **Commit diario:** cada día termina con `git add . && git commit` usando el mensaje sugerido. Si no hay commit, el día no está cerrado.
4. **Un solo foco por bloque:** no se mezclan tareas de bloques distintos.
5. **Bloqueo > 45 min:** si te trabas más de 45 min en algo, lo anotas en `BLOQUEADORES.md` y me lo pasas; no quemes el día en un solo error.
6. **Backup:** `git push` al repo remoto al cerrar cada viernes, mínimo.

## 🕗 RUTINA DIARIA (todos los días)

- **Inicio (10 min):** abrir el proyecto, leer el día de hoy, `git pull`, revisar `BLOQUEADORES.md`.
- **Bloque 1 (mañana):** la tarea más difícil del día.
- **Bloque 2 (tarde):** la tarea secundaria + pruebas.
- **Cierre (15 min):** correr pruebas de aceptación, commit, anotar pendientes.

## 🔤 LEYENDA

- **(tú)** lo haces tú · **(juntos)** conmigo en sesión · **(auto)** proceso en segundo plano.
- ⏱ tiempo estimado · **PA:** prueba de aceptación · 🧱 bloqueador típico · 💾 commit del día.
- Ritmo asumido: **4 h/día** (2 bloques de ~2 h). Si trabajas menos, estira la semana.

---

# SEMANA 1 — Entorno, cuentas y cimientos
**Entregable de la semana:** app Flutter vacía corriendo en Chrome, conectada a Supabase, con el modelo de datos aprobado y subido a Git.
**Riesgo principal:** descargas lentas y PATH mal configurado.

### Lunes — Instalación de herramientas
- **B1.1 (tú)** Instalar Flutter en `C:\dev\flutter` y agregar `C:\dev\flutter\bin` al PATH. ⏱45m
  - **PA:** en terminal **nueva**, `flutter --version` imprime 3.47.x.
  - 🧱 Si "no se reconoce el comando" → el PATH no quedó; reabrir terminal o revisar variable de usuario.
- **B1.2 (tú)** Instalar Android Studio, abrirlo una vez y aceptar la descarga del SDK. ⏱60m
  - **PA:** Android Studio abre sin errores y descargó el "Android SDK".
- **B2.1 (juntos)** Correr `flutter doctor` y resolver cada ✗ salvo iOS. ⏱40m
  - **PA:** `flutter doctor` solo falla en iOS (normal en Windows).
- **B2.2 (juntos)** `flutter doctor --android-licenses` → aceptar todas. ⏱15m
  - **PA:** "All SDK package licenses accepted".
- 💾 (nada de código aún) — anotar en `SETUP.md` las rutas instaladas.

### Martes — Proyecto Flutter corriendo
- **B1.1 (juntos)** `flutter create` del proyecto + estructura de carpetas (core/data/domain/features). ⏱45m
  - **PA:** la app demo corre con `flutter run -d chrome`.
- **B1.2 (juntos)** Inicializar Git en el proyecto, `.gitignore` de Flutter, primer commit. ⏱20m
  - **PA:** `git log` muestra el commit inicial.
- **B2.1 (tú)** Instalar extensiones **Flutter** y **Dart** en VS Code. ⏱15m
  - **PA:** al abrir un `.dart` aparece el botón "Run".
- **B2.2 (juntos)** Crear repo remoto (GitHub) y `git push`. ⏱20m
  - **PA:** el código se ve en GitHub.
- 💾 `chore: proyecto flutter base + repo remoto`

### Miércoles — Cuentas y servicios
- **B1.1 (tú)** Crear cuenta y proyecto en **Supabase** (región más cercana a Perú). ⏱30m
  - **PA:** tienes `Project URL` y `publishable key` copiadas en `SETUP.md` (NO en Git).
- **B1.2 (tú)** Crear cuenta **Google Play Developer** (US$25) + verificación de identidad. ⏱40m
  - **PA:** la consola de Play Console abre tu cuenta activa.
- **B2.1 (tú)** Registrar **dominio** + crear **correo de soporte**. ⏱40m
  - **PA:** el dominio resuelve y el correo recibe un mensaje de prueba.
- **B2.2 (tú)** Crear `SETUP.md` con todas las claves/URLs (y agregarlo a `.gitignore`). ⏱15m
  - **PA:** `SETUP.md` NO aparece en `git status`.
- 💾 `chore: notas de setup (ignoradas por git)`

### Jueves — Decisión y modelo de datos
- **B1.1 (juntos)** **DECISIÓN:** ¿un gym o multi-gimnasio? Documentar en `ARQUITECTURA.md`. ⏱30m
  - **PA:** decisión escrita y firmada por ti.
- **B1.2 (juntos)** Diseñar el modelo de datos completo (tablas, campos, tipos, relaciones). ⏱90m
  - **PA:** diagrama/lista de 11 tablas con claves foráneas y `gym_id` donde toca.
- **B2.1 (juntos)** Revisar `gymdata.js` del MVP y mapear qué dato va a qué tabla. ⏱45m
  - **PA:** tabla de mapeo "dato del MVP → tabla destino" completa.
- 💾 `docs: modelo de datos y decision multi-tenant`

### Viernes — Conexión app ↔ Supabase
- **B1.1 (juntos)** Agregar el SDK de Supabase a Flutter e inicializarlo con tus claves. ⏱45m
  - **PA:** la app arranca sin error de inicialización.
- **B1.2 (juntos)** Pantalla de prueba que lee la hora del servidor de Supabase. ⏱45m
  - **PA:** la app muestra un dato traído de Supabase.
- **B2.1 (juntos)** Configurar temas/colores base con los tokens del MVP (`tokens.css`). ⏱40m
  - **PA:** la app usa los colores de tu marca.
- **B2.2 (tú)** `git push` de cierre de semana. ⏱10m
- 💾 `feat: conexion flutter-supabase + tema base` · **PUSH obligatorio.**

---

# SEMANA 2 — Base de datos y autenticación real
**Entregable:** esquema completo en Supabase, RLS activa, y login/registro/recuperación funcionando.
**Riesgo principal:** RLS mal configurada (o ves todo, o no ves nada).

### Lunes — Tablas núcleo
- **B1 (juntos)** Crear `gyms` y `profiles` (con `gym_id`, `rol`, estado de membresía). ⏱90m
- **B2 (juntos)** Insertar 1 gym y 2 perfiles de prueba (1 socio, 1 admin). ⏱60m
- **PA:** ves el gym y los 2 perfiles en el panel de Supabase.
- 🧱 Olvidar el `gym_id` como FK → corregir antes de seguir.
- 💾 `feat(db): tablas gyms y profiles + seed`

### Martes — Tablas de catálogo
- **B1 (juntos)** Crear `exercises`, `foods`, `machines` con todos sus campos. ⏱90m
- **B2 (juntos)** Insertar 3 registros de prueba por tabla. ⏱60m
- **PA:** cada catálogo tiene datos visibles.
- 💾 `feat(db): catalogos exercises/foods/machines`

### Miércoles — Tablas de usuario
- **B1 (juntos)** `routines`, `routine_days`, `routine_items`, `nutrition_plans`. ⏱100m
- **B2 (juntos)** `progress`, `attendance`, `notices`. ⏱60m
- **PA:** esquema de 11 tablas completo; diagrama actualizado.
- 💾 `feat(db): tablas de usuario (rutinas, progreso, avisos)`

### Jueves — Seguridad (RLS)
- **B1 (juntos)** Activar RLS en todas las tablas y escribir políticas por `gym_id`/usuario. ⏱100m
- **B2 (juntos)** Probar con 2 usuarios de gyms distintos. ⏱50m
- **PA:** el usuario A **no** puede leer ni escribir datos del gym de B. El socio no ve datos de otros socios.
- 🧱 Si ves "permission denied" en todo → falta policy de SELECT para el propio usuario.
- 💾 `feat(db): RLS por tenant y por usuario`

### Viernes — Login real
- **B1 (juntos)** Pantallas de **login** y **registro** con Supabase Auth. ⏱100m
- **B2 (juntos)** **Recuperar clave** por correo + manejo de errores (clave corta, correo repetido). ⏱50m
- **PA:** creas un usuario, cierras sesión, vuelves a entrar, y recuperas la clave por correo.
- 💾 `feat(auth): login, registro y recuperacion` · **PUSH obligatorio.**

---

# SEMANA 3 — Migración de datos y panel admin (1)
**Entregable:** catálogos reales migrados y panel admin mostrando socios.
**Riesgo principal:** formatos del MVP (arrays posicionales) vs. columnas de la BD.

### Lunes — Migrar ejercicios
- **B1 (juntos)** Script de carga de `exercises` desde el MVP (incluye zona y video_url). ⏱90m
- **B2 (juntos)** Pantalla de depuración que lista ejercicios desde la BD. ⏱60m
- **PA:** ves ≥20 ejercicios reales en la app.
- 💾 `feat(data): migracion catalogo de ejercicios`

### Martes — Migrar nutrición
- **B1 (juntos)** Cargar `foods` (de `FOODS`/`PANTRY`) con macros. ⏱90m
- **B2 (juntos)** Cargar sustituciones/equivalencias si aplican. ⏱60m
- **PA:** cada alimento muestra kcal/proteína/carbos/grasa.
- 💾 `feat(data): migracion catalogo nutricional`

### Miércoles — Migrar máquinas
- **B1 (juntos)** Cargar `machines` con código QR único y video de uso. ⏱90m
- **B2 (juntos)** Verificar que cada máquina tenga un código QR distinto. ⏱60m
- **PA:** lista de máquinas con sus códigos únicos.
- 💾 `feat(data): migracion de maquinas con QR`

### Jueves — Panel admin base
- **B1 (juntos)** Proyecto/módulo **Flutter Web admin**: login de admin + layout con menú. ⏱100m
- **B2 (juntos)** Guardia de rol: solo `rol=admin` entra al panel. ⏱50m
- **PA:** un socio NO puede entrar al panel; el admin sí.
- 💾 `feat(admin): shell del panel + guardia de rol`

### Viernes — Admin: Socios
- **B1 (juntos)** Sección **Socios**: lista real + buscador + detalle. ⏱100m
- **B2 (juntos)** Mostrar estado de membresía (activa/vencida) con color. ⏱50m
- **PA:** el admin ve, busca y abre el detalle de un socio real.
- 💾 `feat(admin): gestion de socios` · **PUSH obligatorio.**

---

# SEMANA 4 — App del socio: navegación y onboarding
**Entregable:** el socio entra, navega las 5 secciones y completa el cuestionario.
**Riesgo principal:** cuestionario largo → guardar progreso parcial.

### Lunes — Navegación
- **B1 (juntos)** Barra de 5 tabs (Inicio, Rutinas, Nutrición, Progreso, Perfil) + rutas. ⏱90m
- **B2 (juntos)** Estado de sesión: si no hay login → a la pantalla de entrada. ⏱60m
- **PA:** navegas entre tabs; al cerrar sesión vuelves al login.
- 💾 `feat(app): navegacion principal`

### Martes — Inicio
- **B1 (juntos)** Pantalla **Inicio** con saludo, estado de membresía y último aviso. ⏱90m
- **B2 (juntos)** Accesos rápidos (escanear QR, ver rutina de hoy). ⏱60m
- **PA:** Inicio muestra datos reales del socio logueado.
- 💾 `feat(app): pantalla inicio`

### Miércoles — Cuestionario (1/2)
- **B1 (juntos)** Pasos: bienvenida, objetivo, datos corporales. ⏱100m
- **B2 (juntos)** Guardar progreso parcial (si cierra, no pierde lo avanzado). ⏱50m
- **PA:** cierras a mitad y al volver sigue donde quedaste.
- 💾 `feat(app): cuestionario parte 1`

### Jueves — Cuestionario (2/2)
- **B1 (juntos)** Pasos: nivel, días, zonas, modo de dieta, despensa, resumen. ⏱110m
- **B2 (juntos)** Validaciones (no dejar campos vacíos) + guardar completo. ⏱40m
- **PA:** cuestionario 100% guardado en la BD.
- 💾 `feat(app): cuestionario completo`

### Viernes — Perfil
- **B1 (juntos)** Pantalla **Perfil**: ver/editar datos + avatar. ⏱90m
- **B2 (juntos)** Cerrar sesión + preferencias básicas. ⏱60m
- **PA:** editas el perfil y persiste tras reiniciar la app.
- 💾 `feat(app): perfil del socio` · **PUSH obligatorio.**

---

# SEMANA 5 — IA de rutina y nutrición
**Entregable:** la IA genera rutina y plan de comidas reales desde el cuestionario.
**Riesgo principal:** exponer la clave de IA (nunca va en la app → va en Edge Function).

### Lunes — Edge Function de IA
- **B1 (tú)** Crear cuenta en la consola de Claude + clave API. ⏱30m
- **B1 (juntos)** Edge Function (TypeScript) que recibe el cuestionario y llama a la IA. ⏱100m
- **B2 (juntos)** Guardar la clave como secreto en Supabase (no en el cliente). ⏱20m
- **PA:** llamando la función devuelve una rutina de prueba en JSON.
- 🧱 Clave en el cliente = prohibido. Debe vivir solo en el servidor.
- 💾 `feat(ai): edge function de rutina`

### Martes — Cuestionario → rutina
- **B1 (juntos)** Conectar fin del cuestionario → función → guardar `routines`+`routine_items`. ⏱100m
- **B2 (juntos)** Fallback: si la IA falla, usar plantilla base del MVP. ⏱50m
- **PA:** al terminar el cuestionario se crea una rutina real; si la IA cae, hay plan igual.
- 💾 `feat(ai): generacion y guardado de rutina`

### Miércoles — Pantalla Rutinas
- **B1 (juntos)** Mostrar días, ejercicios, series/reps/peso con diseño del MVP. ⏱100m
- **B2 (juntos)** Navegación entre días de la rutina. ⏱50m
- **PA:** el socio ve su rutina completa y legible.
- 💾 `feat(app): pantalla de rutinas`

### Jueves — Registro de series
- **B1 (juntos)** Marcar serie hecha, editar peso/reps, guardar avance. ⏱100m
- **B2 (juntos)** Registrar PRs (récord personal) como en el MVP. ⏱50m
- **PA:** el avance de hoy queda guardado y se ve mañana.
- 💾 `feat(app): registro de series y PRs`

### Viernes — Nutrición por IA
- **B1 (juntos)** Edge Function de nutrición + guardar `nutrition_plans`. ⏱100m
- **B2 (juntos)** Pantalla de plan de comidas (desayuno/almuerzo/cena/snack). ⏱50m
- **PA:** el socio ve su plan de alimentación generado.
- 💾 `feat(ai): plan de nutricion` · **PUSH obligatorio.**

---

# SEMANA 6 — QR de máquinas y nutrición detallada
**Entregable:** escaneo QR con video funcionando + nutrición completa.
**Riesgo principal:** permisos de cámara (web vs. móvil).

### Lunes — Escáner QR
- **B1 (juntos)** Integrar paquete de cámara/QR + pedir permiso de cámara. ⏱100m
- **B2 (juntos)** Probar lectura de un QR impreso de prueba. ⏱50m
- **PA:** la app lee un QR y muestra su contenido.
- 🧱 En web el permiso de cámara requiere HTTPS/localhost.
- 💾 `feat(app): escaner QR`

### Martes — QR → máquina
- **B1 (juntos)** Código QR → buscar máquina → ficha con nombre, zona y **video**. ⏱100m
- **B2 (juntos)** Manejo de QR inválido / máquina no encontrada. ⏱50m
- **PA:** escaneas el QR de una máquina y ves su ficha correcta con video.
- 💾 `feat(app): ficha de maquina por QR`

### Miércoles — Visitante sin sesión
- **B1 (juntos)** Flujo de consulta de máquina **sin login** (como el MVP). ⏱90m
- **B2 (juntos)** CTA para registrarse tras consultar. ⏱60m
- **PA:** un no-socio consulta una máquina y ve invitación a registrarse.
- 💾 `feat(app): consulta de maquina para visitantes`

### Jueves — Nutrición detallada
- **B1 (juntos)** Detalle de comida, macros por comida, total diario. ⏱100m
- **B2 (juntos)** Sustituir alimentos por equivalentes. ⏱50m
- **PA:** el socio sustituye un alimento y los macros se recalculan.
- 💾 `feat(app): nutricion detallada y sustituciones`

### Viernes — Pulido visual (1)
- **B1 (juntos)** Ajustar Inicio/Rutinas/Nutrición al diseño del MVP (espaciados, tipografía, tokens). ⏱110m
- **B2 (tú)** Comparar lado a lado con las capturas del MVP y anotar diferencias. ⏱40m
- **PA:** las 3 pantallas coinciden visualmente con la maqueta.
- 💾 `style(app): pulido visual nucleo` · **PUSH obligatorio.**

---

# SEMANA 7 — Progreso, avisos y requisitos de tienda
**Entregable:** progreso con foto, avisos admin↔app, y eliminación de cuenta.
**Riesgo principal:** olvidar "eliminar cuenta" (causa rechazo seguro en ambas tiendas).

### Lunes — Progreso (datos)
- **B1 (juntos)** Registrar peso y medidas + historial ordenado por fecha. ⏱100m
- **B2 (juntos)** Validaciones y edición/borrado de registros. ⏱50m
- **PA:** registras peso hoy y aparece en el historial.
- 💾 `feat(app): progreso peso y medidas`

### Martes — Progreso (foto y gráfico)
- **B1 (juntos)** Subir foto a **Supabase Storage** con permiso de galería/cámara. ⏱100m
- **B2 (juntos)** Gráfico simple de evolución de peso. ⏱50m
- **PA:** la foto se guarda y el gráfico refleja los últimos registros.
- 💾 `feat(app): fotos y grafico de progreso`

### Miércoles — Avisos en la app
- **B1 (juntos)** Lista de **avisos/eventos/clases** desde `notices`. ⏱90m
- **B2 (juntos)** Detalle del aviso + banner en Inicio. ⏱60m
- **PA:** el socio ve los avisos publicados por el gym.
- 💾 `feat(app): avisos y eventos`

### Jueves — Admin: avisos y retención
- **B1 (juntos)** Admin crea/edita/borra avisos. ⏱90m
- **B2 (juntos)** Admin ve **asistencia** y **riesgo de retención** (etiqueta del MVP). ⏱60m
- **PA:** publicas un aviso en el panel y aparece en la app del socio.
- 💾 `feat(admin): avisos + retencion`

### Viernes — Eliminar cuenta (requisito tiendas)
- **B1 (juntos)** Opción en Perfil: **eliminar cuenta y datos** con confirmación. ⏱100m
- **B2 (juntos)** Borrado real en Auth + tablas (o anonimización). ⏱50m
- **PA:** borras una cuenta de prueba y sus datos desaparecen; no puedes volver a entrar.
- 💾 `feat(app): eliminacion de cuenta` · **PUSH obligatorio.**

---

# SEMANA 8 — Notificaciones, legal y pulido final
**Entregable:** push funcionando, documentos legales publicados, app estable.
**Riesgo principal:** configuración de Firebase/push.

### Lunes — Push (setup)
- **B1 (tú)** Crear proyecto Firebase + registrar la app Android. ⏱45m
- **B1 (juntos)** Integrar notificaciones push en Flutter (Android). ⏱90m
- **B2 (juntos)** Enviar notificación de prueba manual. ⏱45m
- **PA:** llega una notificación de prueba al teléfono.
- 💾 `feat(push): configuracion de notificaciones`

### Martes — Push desde admin
- **B1 (juntos)** Al publicar un aviso, enviar push a los socios del gym. ⏱100m
- **B2 (juntos)** Preferencia del socio para activar/desactivar avisos. ⏱50m
- **PA:** publicar un aviso envía notificación a los socios suscritos.
- 💾 `feat(push): avisos envian notificacion`

### Miércoles — Legal
- **B1 (tú)** Publicar **política de privacidad** y **términos** en tu dominio. ⏱90m
- **B1 (juntos)** Redactar qué datos de salud se recolectan y para qué (declaración). ⏱40m
- **B2 (juntos)** Enlazar ambos documentos dentro de la app. ⏱30m
- **PA:** las URLs abren públicamente y están enlazadas en la app.
- 💾 `docs: privacidad y terminos enlazados`

### Jueves — Robustez
- **B1 (juntos)** Estados de carga, mensajes de error claros, pantallas vacías. ⏱100m
- **B2 (juntos)** Modo sin internet básico + reintentos. ⏱50m
- **PA:** sin conexión la app avisa y no se rompe; con datos vacíos muestra placeholder.
- 💾 `fix: robustez y manejo de errores`

### Viernes — QA general
- **B1 (tú+juntos)** Recorrer TODA la app con un checklist y anotar bugs en `BUGS.md`. ⏱110m
- **B2 (juntos)** Corregir los **bugs críticos**. ⏱40m
- **PA:** 0 bugs críticos abiertos.
- 💾 `fix: cierre de bugs criticos` · **PUSH obligatorio.**

---

# SEMANA 9 — Pruebas en dispositivo y publicación
**Entregable:** app en Google Play (revisión) y enviada a App Store.
**Riesgo principal:** firma iOS en Codemagic + rechazos de Apple.

### Lunes — Assets de tienda
- **B1 (juntos)** Ícono final + splash + nombre + descripción (ES). ⏱90m
- **B2 (juntos)** Capturas de pantalla para Play y App Store (tamaños correctos). ⏱60m
- **PA:** carpeta `store/` con todos los assets listos.
- 💾 `chore: assets de tienda`

### Martes — Build Android
- **B1 (juntos)** Configurar `applicationId`, versión, firma de Android (keystore). ⏱90m
- **B2 (juntos)** Generar **AAB** y subir a **Pruebas internas** en Play Console. ⏱60m
- **PA:** la app se instala en un teléfono real desde el enlace de prueba.
- 🧱 Guardar el **keystore** y su clave en lugar seguro (si se pierde, no puedes actualizar la app nunca más).
- 💾 `build: release android + pruebas internas`

### Miércoles — Ficha Play + fixes
- **B1 (juntos)** Completar **formulario de seguridad de datos** + clasificación de contenido. ⏱90m
- **B2 (juntos)** Corregir lo detectado en pruebas internas. ⏱60m
- **PA:** ficha de Google Play 100% completa, sin advertencias.
- 💾 `fix: ajustes post-pruebas android`

### Jueves — iOS en Codemagic
- **B1 (tú)** Activar **Apple Developer Program** (US$99) + crear la app en App Store Connect. ⏱60m
- **B1 (juntos)** Configurar **Codemagic**: firma automática iOS + build. ⏱90m
- **B2 (juntos)** Subir build a **TestFlight**. ⏱... (espera de compilación)
- **PA:** build de iOS generado en la nube (sin Mac) y visible en TestFlight.
- 🧱 Firma iOS: usar el modo de firma automática de Codemagic para evitar el lío de certificados.
- 💾 `build: pipeline ios en codemagic`

### Viernes — Envío a revisión
- **B1 (juntos)** Enviar **Google Play** a producción (o cerrado→producción). ⏱60m
- **B2 (juntos)** Completar ficha App Store (privacidad, cuenta de prueba para el revisor) y **enviar a revisión**. ⏱90m
- **PA:** ambas apps en estado "En revisión".
- 💾 `release: envio a ambas tiendas` · **PUSH obligatorio.**

---

## ✅ Al terminar las 9 semanas tendrás
- App del socio (Android + iOS) funcional y conectada a backend real.
- Panel admin web operativo.
- IA generando rutinas y dietas.
- QR, progreso, avisos y notificaciones.
- Cumplimiento legal y de tiendas.
- Google Play en revisión/publicada y App Store enviada.

## ⚠️ Realidad sobre la Semana 9
- **Apple suele rechazar el primer envío.** Reserva la **Semana 10 como colchón** para iterar rechazos. No es fracaso, es el proceso normal.
- Android se aprueba en horas/días; iOS puede tardar más.

## 📁 Archivos de control que usará este plan
- `SETUP.md` — claves y rutas (IGNORADO por Git).
- `ARQUITECTURA.md` — decisiones y modelo de datos.
- `BLOQUEADORES.md` — lo que te traba > 45 min.
- `BUGS.md` — lista de bugs con severidad.
