# CONTEXTO — Portales Gym 2026

> **Léeme primero.** Este archivo resume el proyecto y dice dónde está cada cosa, para no tener que leer archivo por archivo.
> Detalle técnico: [ARQUITECTURA.md](ARQUITECTURA.md) · Plan y estado: [PLAN_IMPLEMENTACION_FASES.md](PLAN_IMPLEMENTACION_FASES.md)
> Actualizado: 2026-11-14 · Repositorio privado: `github.com/manuelandredp-gif/PORTALES-GYM`

## 1. De qué trata

App para **Portales Gym** (Tacna, Perú; ~412 socios), preparada para venderse a **varios gimnasios**:

- **App del socio** (Android + iOS): login, cuestionario inicial, **rutina y dieta generadas por IA**, registro de series, escaneo **QR de máquinas** con video, progreso (peso, medidas, fotos), avisos y clases.
- **Panel admin** (web): socios y membresías, máquinas e impresión de QR, avisos con notificaciones, asistencia, retención y métricas.

Parte de una **maqueta web** ya aprobada por la gerencia (`Maqueta MVP del applicativo/`), que se está reconstruyendo como app real.

**Stack:** Flutter (Dart) para la app y el panel · Supabase (login, base de datos, archivos, funciones) · API de Claude para la IA (solo desde el servidor) · Codemagic para compilar iOS sin Mac · Firebase para notificaciones.

## 2. Estado actual

14/11: comidas con paleta negra/amarilla propia (`nutrition_design.dart`), preparación compartida para recetario y porciones reales del plan (`recipe_preparation.dart`, `recipe_hero.dart`, `recipe_sections.dart`, `recipe_steps.dart`, `recipe_notes.dart`). Foto propia protagonista, nutrientes calculados, ingredientes ilustrados, metas del catálogo y pasos numerados adaptables. `recipe_presentation.dart` mantiene cifras/gramos/extras al copiar; `recipe_actions.dart` permite copiar y abrir tablas INS mediante servicios existentes. Dos atlas PNG generados locales comparten 48 ilustraciones de alimentos y seis recursos de preparación; grupos desconocidos conservan icono neutro. Recetario perezoso con dos columnas en pantalla ancha y despensa/lista de compras con el mismo lenguaje visual. No se modifican las 1.200 recetas, sus fotos ni backend. Ver `release/COMIDAS_2026_11_14.md`.

12/11: revisión de base con fuentes ACSM/OMS/ISSN/NIDDK/INS. Actividad diaria explícita, sin inferirla de días de gimnasio; nuevos modelos `core/models/training_plan_review.dart` y `nutrition_plan_review.dart` y paneles de explicación por zona/calendario y platos frente a metas. La API de rutina incluye zonas/músculos; respaldo introductorio con reparto adaptado, recuperación y protección de planes del entrenador. La generación IA valida equipo operativo, cobertura y volumen también al aplicar el resultado; las plantillas no consumen cuota del proveedor. Se mantiene la aritmética nutricional v2 con guardia si el límite de energía contradice el déficit. Ver `release/BASE_ENTRENAMIENTO_NUTRICION_2026_11_12.md`, con límites clínicos y pendientes explícitos. No confundir respaldo de peso corporal con un programa completo de máquinas.

10/11, segunda mejora: recetario con índice de nombres/familias por catálogo, búsqueda con espera de 200 ms, borrado inmediato, contador y limpieza de filtros. `training/rest_countdown.dart` aísla los ticks y respeta duración, rutas ocultas y segundo plano. `data/services/foreground_queue_retry.dart` comparte reintentos sin solapamiento para formulario y sesiones, pausados en segundo plano. Registrar/terminar sesión relee el último borrador y bloquea escritura tras fallo de carga; no sustituye series guardadas en otro ejercicio. Ver `release/FLUIDEZ_2026_11_10.md`.

10/11: progreso con gráfica/meta de peso, estadísticas exactas de sesiones completadas separadas de asistencias y accesos a medidas/fotos privadas; semana de entrenamiento con siete casillas, ilustraciones anatómicas ligeras y horario real del formulario. Distribución sugerida solo cuando falta un horario válido, ajustada al número real de días. No se renombran ni regeneran rutinas guardadas. Nuevos módulos: `core/models/training_week.dart`, `weight_trend.dart`, `workout_summary.dart`; `socio/member_plan_preferences.dart`, `socio/widgets/`, `features/progress/progress_overview_providers.dart`, `weight_overview_panel.dart` y `training/weekly_training_screen.dart`. La meta se guarda por el flujo existente de borrador, conservando las demás respuestas; no cambia automáticamente la dieta. No se requieren migraciones nuevas.

| Fase | Estado local vigente al 02/11/2026 |
|---|---|
| I | Base y estructura del proyecto existentes. |
| II–VI | Login, cuestionario, entrenamiento offline, nutrición, máquinas y panel implementados en gran parte. Desarrollo actualizado al bloque VII; quedan comprobaciones físicas y equipos provisionales. No declarar cerradas todas las fases. |
| VII | Cinco migraciones y `eliminar-cuenta` activadas en desarrollo por autorización expresa del usuario. Progreso/fotos, avisos, dashboard y eliminación verificados con pgTAP y HTTP reales; falta validación humana de reglas y prueba física. |
| VIII | Preferencias, horario silencioso y backend push implementados y activados en desarrollo; integración Firebase voluntaria y diagnóstico Sentry mínimo preparados. Privacidad accesible y eliminación sin exigir consentimiento/membresía. Faltan proveedores reales, políticas publicadas y prueba física. |
| IX | Preflight, protección de firma, protocolo beta, borradores y flujos manuales preparados. Sin publicación, firma de tienda ni compilación iOS real. |
| X | Operación posterior al lanzamiento todavía pendiente. |

**Código del socio:** inicio, perfil/tarjeta/QR, asistencia/racha, logros,
cuestionario y despensa, rutina/series/historial/récords, 1.200 recetas con foto
propia y miniatura, ingredientes/porciones/extras y seis demostraciones animadas.
Las licencias se consultan sin sesión, sin red y durante la inicialización.
Dos de los seis equipos fotografiados siguen provisionales; inventario abierto.

**Código del panel:** socios, membresías, máquinas/vínculos/QR e invitaciones;
además dashboard/retención y avisos de VII, ahora activados en el backend de
desarrollo. El panel exige una cuenta de personal; no se cambiaron roles reales.

**Entrega integrada:** repo principal en `feat/fases-iii-vi`; conservar sus cambios
locales previos. Ver `ENTREGA_INTEGRACION_LOCAL_2026_11_02.txt`, `BUGS.md` y
`release/BETA_LOCAL.md`. El usuario autorizó «ACTUALIZA EN SUPABASE» y se aplicó
solo en desarrollo. No se modificó producción ni la cuenta de Diego. El texto
siguiente conserva el historial del desarrollo.

**Activación Supabase dev (02/11/2026):** migraciones `20261102000100` a
`20261102000500` y Edge `eliminar-cuenta` v1 ACTIVE, `verify_jwt=true`, en
`qvfjbrertdkamahnxugt`. Cinco suites pgTAP reales con ROLLBACK y pruebas HTTP con
tres usuarios desechables/dos gimnasios: progreso/fotos privadas, avisos/leído,
dashboard/roles, aislamiento, confirmación y eliminación completa de Auth/Storage
(incluida subcarpeta). Fixtures retirados; huellas de datos previos iguales y
1.200 recetas conservadas. No hay nuevas migraciones pendientes. Ver
`ENTREGA_SUPABASE_DEV_2026_11_02.txt`. Esto no activa Firebase, dominios ni tiendas.

**Auditoría Android local (Codex + Claude, 02/11):** herramienta portable en
`scripts/audit_android_artifact.py`, 36 pruebas Python y protección frente a
cambios del APK durante la revisión (R1 solicitado y comprobado por Codex).
Se ejecutó con SDK real sobre ARM64 y ARM32: ambos dev pasan; producción rechaza
el certificado de pruebas. No hay publicación ni verificación física. Ver
`ENTREGA_AUDITORIA_ANDROID.md` y `release/AUDITORIA_ANDROID.md`.
**Actualización Codex (2026-10-12, tras agotarse la cuota de Claude):** corrección de identidad de cuenta y respuestas fuera de orden en nutrición admin; cierre del cuestionario protegido ante logout; prueba real de navegación QR → login → consentimiento → cuestionario → destino; vínculos máquina–ejercicio desde el panel y acceso QR al ejercicio de la rutina vigente. Coach no puede editar máquinas ni vínculos. Despensa precalculada por receta y reimportación del catálogo verificada con datos alterados y segunda ejecución idempotente.

**Validación local vigente (02/11):** 371 pruebas Flutter y análisis limpio; 44 migraciones y 22 suites SQL en PGlite, más reimportación idempotente del catálogo. Node: 10 pruebas de eliminación y 10 del preflight. Las compilaciones web se verifican por separado; nada de esto equivale a probar el nuevo backend remoto.

> ⚠️ **PGlite ≠ Supabase real.** El harness usa PostgreSQL WASM con *stubs* de auth/storage/grants; valida sintaxis y lógica, **no** RLS/Auth/Storage reales, pgTAP, ni la API de IA (sin despliegue ni credenciales). Validación real pendiente de Docker/dev. Ver `supabase/README.md`.

> **Alcance ampliado (traspaso Codex 2026-10-12):** cuestionario de 14 pasos con Drift/outbox/reanudación, navegación privada + QR, rutinas/series offline, nutrición/sustituciones, escáner/video/asistencia, panel de máquinas/QR/invitaciones/membresías, **administración nutricional por gimnasio**, catálogo global INS (1125 alimentos + 50 recetas), Edge Functions con respaldo. **No** probado contra API pagada ni Supabase real; fases III–VI **no** cerradas (faltan validaciones humanas e insumos).

**Dominio portado (Fase V):** cálculos del MVP en Dart puro (`lib/core/domain/`): `WeightKg`, `Macros`, `MemberCode`, `MetabolicCalculator`, `HydrationService`, `ProgressiveOverloadService`, `BarbellPlateCalculator`, con sus 24 pruebas. UI de entrenamiento completa (rutinas, día, sesión, récords); IA pendiente de credenciales.

## 3. Qué se hizo (resumen)

1. **Análisis** de la maqueta y de la propuesta comercial.
2. **Decisiones:** Flutter, Supabase, multi-gimnasio (`gym_id` + seguridad por filas), cálculos del socio en Dart, métricas en SQL, panel en Flutter Web, un solo proyecto con dos entradas (`main.dart` = app, `main_admin.dart` = panel).
3. **Arquitectura** completa: base de datos, pantallas, IA, seguridad y ley peruana, publicación en tiendas, optimización, pruebas.
4. **Entorno:** Flutter 3.47.6, Android Studio, emulador, NDK, hipervisor de Windows, exclusiones del antivirus.
5. **Proyecto Flutter** con la base de la app, el logo y las pruebas.
6. **Optimización:** paquetes innecesarios fuera, letras incluidas, arranque inmediato, imágenes livianas, auditoría de accesibilidad.
7. **Repositorio** Git privado en GitHub.

## 4. Mapa de carpetas

```
APP Portales Gym/                      ← repositorio Git (rama main)
├── CONTEXTO.md                        ← este archivo (empezar aquí)
├── CLAUDE.md                          ← reglas para Claude en este proyecto
├── ARQUITECTURA.md                    ← especificación completa (≈1 800 líneas; leer solo la sección que haga falta)
├── PLAN_IMPLEMENTACION_FASES.md       ← 10 fases con casillas [x]/[ ]; la Fase I registra todo lo hecho
├── Maqueta MVP del applicativo/       ← REFERENCIA, no se modifica (ver 4.2)
├── deploy-….zip                       ← copia de despliegue de la maqueta (fuera de Git)
├── supabase/                          ← BACKEND: migraciones, semilla y pruebas RLS (ver 4.3)
└── portales_gym/                      ← EL PROYECTO FLUTTER (ver 4.1)
```

### 4.1 `portales_gym/` — la app

| Ruta | Qué contiene |
|---|---|
| `lib/main.dart` | Arranque de la **app del socio**: registra licencias de letras y dibuja al instante |
| `lib/main_admin.dart` | Arranque del **panel admin** (Flutter Web): `flutter run -d chrome -t lib/main_admin.dart` |
| `lib/socio/socio_app.dart` | Tema + pantalla de arranque **provisional**; "Entrar" lleva al login |
| `lib/socio/features/auth/` | Login real: pantallas (login, recuperar/nueva clave), `auth_controller` |
| `lib/socio/features/home/` | Inicio fotográfico negro/amarillo con ocho accesos reales, menú y avisos sin leer; respeta áreas seguras y letra al 200 % |
| `lib/socio/member_shell.dart` | Menú inferior: Inicio · Logros · **+** · Entreno · Perfil. El **+** abre Registrar entrada, Mi constancia, Comidas y Mi progreso |
| `lib/socio/features/achievements/` | 80 logros (dificultad 1..80). El servidor calcula y desbloquea con `refresh_my_achievements`; la app solo lee |
| `lib/admin/admin_app.dart` | Raíz del panel + "gate" (conexión → sesión → rol decide qué mostrar) |
| `lib/admin/admin_shell.dart` | Menú lateral + barra superior (rol y "salir"); navegación por estado |
| `lib/admin/features/auth/` | Login del panel con **verificación de rol** (`admin_auth_controller`, `rol_panel`) |
| `lib/admin/features/socios/` | Tabla de socios con búsqueda (`socios_screen`, `socios_controller`) |
| `lib/admin/widgets/proximamente.dart` | Marcador para secciones que llegan en fases siguientes |
| `lib/core/errors/`, `lib/core/repositories/` | Dart puro: `Failure`/`Result` y contratos (`AuthRepository`, `PerfilRepository`, `SociosRepository`) |
| `lib/core/domain/` | Cálculos del MVP portados (value objects + servicios), con 24 pruebas |
| `lib/core/models/` | Modelos simples (`SocioResumen`) |
| `lib/data/repositories/` | Implementaciones Supabase (`SupabaseAuthRepository`, `SupabasePerfilRepository`, `SupabaseSociosRepository`) |
| `lib/shared/utils/validadores.dart` | Validaciones de formularios (correo, contraseña) |
| `lib/socio/features/training/` | Rutinas (cards por grupo muscular), día de entrenamiento (ejercicios numerados + chips), sesión (registro de series + timer de descanso circular), récords (cards con medalla) |
| `lib/socio/features/profile/` | Perfil: avatar, QR, tarjeta de membresía (activa/por vencer/vencida), editar nombre y teléfono, cerrar sesión |
| `lib/design_system/widgets/` | Widgets base: `boton_primario`, `boton_secundario`, `campo_texto`, `caja_error`, `MobilePage`, `MobileFeaturePanel`, `MobileActionRow`, `GymHero`, `GymBackdrop` |
| `lib/data/providers.dart` | Providers de Riverpod: config, conexión, `authRepositoryProvider`, `sesionProvider`, `perfilRepositoryProvider`, `sociosRepositoryProvider` |
| `lib/data/supabase/supabase_init.dart` | Inicia Supabase y restaura sesión local, sin health check bloqueante |
| `lib/shared/config/` | `AppConfig` y `Entorno`: leen las claves pasadas al compilar |
| `lib/design_system/tokens/` | Colores, tipografía, espaciado, radios, sombras y animaciones del MVP |
| `lib/design_system/theme/` | `tema_socio.dart` (app, oscuro) y `tema_admin.dart` (panel web) |
| `test/socio/`, `test/admin/`, `test/core/domain/`, `test/shared/`, `test/support/` | 261 pruebas: config, arranque, auth, panel, dominio portado, navegación, cuestionario, accesibilidad, recetas, logros, entrenamiento |
| `config/example.json` | Plantilla de configuración (sí va a Git) |
| `config/dev.json` | Claves reales de Supabase dev (**NO va a Git**) |
| `assets/fonts/` | Inter (400/600/700) y Big Shoulders (700/800/900) + sus licencias OFL |
| `assets/images/logo.webp` | Logo que se ve dentro de la app (20 KB) |
| `branding/` | Imágenes fuente del ícono y de la pantalla de carga (no van dentro de la app) |
| `flutter_launcher_icons.yaml` / `flutter_native_splash.yaml` | Configuración para regenerar ícono y pantalla de carga |
| `.run/Socio_dev.run.xml` | Configuración "Socio (dev)" de Android Studio |
| `pubspec.yaml` | Paquetes: `supabase_flutter`, `flutter_riverpod`, `http` |
| `android/`, `ios/`, `web/` | Generados por Flutter; solo se tocan para ID, ícono, permisos y firma |
| `build/`, `.dart_tool/`, `.idea/` | Generados automáticamente; **no leer** |

Carpetas que todavía no existen y se crearán por fase (`core/`, `admin/`, `features/`, `supabase/`, etc.): ver el inventario en ARQUITECTURA.md §3.8.

### 4.2 `Maqueta MVP del applicativo/` — referencia

| Ruta | Qué contiene |
|---|---|
| `project/portales gym 2026.dc.html` | App del socio completa (≈3 300 líneas) |
| `project/portales gym admin.dc.html` | Panel admin |
| `project/data/gymdata.js` | Catálogos: ejercicios y plantillas de rutina, alimentos, objetivos, zonas, pasos del cuestionario |
| `src/domain/services/` | Cálculos a portar a Dart: metabólico, sobrecarga progresiva, discos, hidratación, adherencia, ocupación |
| `src/domain/value-objects/` | `macros`, `weightkg`, `membercode` |
| `src/infrastructure/data/*.json` | Datos de ejemplo: socios, máquinas, avisos, riesgo, alimentos, sustitutos |
| `src/design/tokens.css` | Colores y tipografías originales |
| `tests/` | Pruebas JS de los cálculos (casos a replicar en Dart) |
| `propuesta_portales_gym_2026.html/.pdf` | Propuesta comercial (precios, requisitos, cronograma, SLA) |
| `project/uploads/pasted-1788578065021-0.png` | Logo original del gimnasio (447×447) |
| `project/vendor/`, `styles/`, `scripts/` | Código de la maqueta; **no hace falta leerlo** |

### 4.3 `supabase/` — el backend

| Ruta | Qué contiene |
|---|---|
| `migrations/` | Esquema por pasos: enums, tablas, triggers, índices, hook de token, RLS y Storage (10 archivos, orden por fecha) |
| `seed/seed.sql` | Datos de desarrollo: Portales Gym, planes y 2 socios de prueba (`diego`/`rosa` @portales.test, clave `portales123`) |
| `tests/rls_matriz_test.sql` | Prueba pgTAP de seguridad: 2 gimnasios, 16 casos, objetivo 0 fugas |
| `migrations/20261018000100_achievements.sql` + `tests/achievements_test.sql` | Logros: catálogo de 80, cálculo de métricas, desbloqueo solo en servidor y eventos (tarjeta/recetas) |
| `README.md` | Cómo aplicar las migraciones y **activar el hook** (paso manual imprescindible) |

> Para aplicar/validar hace falta la **Supabase CLI** (tarea conjunta de II.1). Ver `supabase/README.md`.

## 5. Cómo trabajar

| Para… | Hacer |
|---|---|
| Ver la app rápido | Android Studio → **Chrome (web)** + **Socio (dev)** → Run ▶ |
| Ver la app en el teléfono virtual | Device Manager → ▶ Medium Phone API 37.0 → elegirlo arriba → Run ▶ |
| Probar | `flutter analyze` y `flutter test` (desde `portales_gym/`) |
| Descargar paquetes | `flutter pub get` en la terminal de Android Studio |
| Guardar | commit + `git push` al terminar cada sesión |

**Reglas que no se rompen:**
1. Nada de claves en Git (`config/dev.json`, `prod.json`, keystore, llaves de Apple/Firebase).
2. Un paquete se agrega **en la fase en que se usa**, no antes.
3. `main()` no espera nada antes de mostrar la app.
4. Cada pantalla nueva pasa la auditoría de accesibilidad (`test/socio/accesibilidad_test.dart`).
5. La clave de la IA vive solo en el servidor (Edge Functions), nunca en la app.

## 6. Pendientes importantes (insumos externos)
- **Activar el hook del token** en el Dashboard de Supabase (dev ya creado: `qvfjbrertdkamahnxugt`, Ohio). Sin él, las consultas con RLS por `gym_id` salen vacías. Producción se creará en São Paulo (§11.2).
- Decidir a nombre de quién irán las cuentas de Google Play y Apple.
- Pedir al gimnasio su logo original en 1024×1024 (ideal con fondo transparente).
- **Fotos de las máquinas** (`fotos_maquinas/`) y **videos** para armar el catálogo real (Fase III/VI).
- **Clave de la API de Claude** como secreto del servidor (Fase V), **dominio** para deep links (Fase VI) y **Docker** para correr la matriz RLS en local.

**Arranque (Codex, 2026-10-12):** se eliminó la espera del health check de Supabase antes del login/navegación. La disponibilidad real se comprueba al realizar cada operación; “Listo para entrar” no afirma conectividad. Perfil y membresías se consultan en paralelo; la carga completa de contexto tiene un timeout de 8 segundos y usa la caché del socio actual ante fallo de red, sin guardar respuestas tardías. Un rechazo PostgREST de autorización no permite usar esa caché. Mejora pendiente de medir en Android real; no equivale a tiempos de inicio medidos.

**Ajustes visuales Android (2026-10-12):** consentimiento con SafeArea inferior, botones con altura/padding y espacio final; salida sin aceptar comprobada en 360×800 y 320×568 al 200 %. Bienvenida centrada y desplazable, logo/título y botones separados, contornos vectoriales de pesas amarillas con baja opacidad detrás del contenido (sin imágenes nuevas ni animación). Pruebas de contraste y tamaños pasan; renders locales revisados.

**Rediseño móvil (2026-10-12, autorizado por el usuario):** identidad de acero oscuro, tiza, amarillo Portales y salvia; Big Shoulders para títulos e Inter de lectura más amplia, con fuentes incluidas. Tema móvil claro/oscuro explícito, extensión MobileStyle y componentes MobilePage/Heading/FeaturePanel/ActionRow/EmptyState. Panel admin conserva TemaAdmin. Bienvenida, login/recuperación, consentimiento con acciones fijas, cuestionario, inicio, navegación, rutinas/registro de series, alimentación/recetas, progreso, perfil y máquinas usan la nueva identidad. No cambia repositorios, permisos ni datos. Las vistas previas de tests usan escenarios de ejemplo; no se incluyen esos datos en producción.

**Vistas de referencia (2026-10-13):** nueva composición móvil según las capturas del usuario: fotografías locales de gimnasio/atletas, Inter en títulos y lectura, amarillo, paneles translúcidos con borde y navegación redondeada. Perfil muestra avatar_url real o iniciales, campos de nombre/teléfono y QR de identificación por gimnasio/código (no credencial de acceso). Calendario consulta la plantilla diaria vigente, sin fingir historial o ingestas. Totales y barras de alimentación derivan del plan real y sus objetivos. Fotos del plato y entrenamientos son ilustrativas. Consentimiento conserva el texto completo, aceptación explícita y salida fija dentro de SafeArea. Se conserva el tema del admin y los flujos/repositorios de negocio; sin SQL, dependencias nuevas ni cambios de SDK. Fotos recreadas con imagegen: los originales temporales del usuario ya no están en disco, por lo que la copia exacta de esos recursos queda pendiente de su reposición. Proveniencia y prompts en RECURSOS_FOTOGRAFICOS_MOVIL.md.

**Fotos de todas las recetas (2026-10-13):** las 50 recetas de `supabase/seed/nutrition/recipes.json` tienen una fotografía ilustrativa propia incluida en `portales_gym/assets/images/recipes/`. Asociación exacta por ID (y nombre exacto para datos anteriores), sin la heurística pollo/arroz. RecipePhoto/Card se reutiliza en plan, recetario, preparación y sustituciones; lista del catálogo perezosa para evitar decodificar 50 fotos al abrir. JPEG de 900 px, 5.4 MiB en total. Recipe admite `image_url` HTTPS cuando lo entregue la API, con respaldo local para recetas conocidas y estado Foto pendiente para recetas nuevas sin imagen; no se cambió ni desplegó el esquema remoto. Nuevas recetas requieren foto y asociación en RecipePhotoCatalog; no se inventa una foto de otro plato. Prompts y procedencia ImageGen: `RECURSOS_FOTOGRAFICOS_RECETAS.json`. Cantidades, instrucciones, fuentes y permisos nutricionales conservados.

**Corrección de acceso y bienvenida (2026-10-13):** usuario reportó un error transitorio tras login y PGRST202 al aceptar consentimiento. Se confirmó login/lectura de perfil/membresía/gimnasio mediante API real. Con autorización explícita se aplicó SOLO `20261012000100_member_workflow.sql` en dev qvfjbrertdkamahnxugt, desde copia aislada con dry-run que excluye las demás migraciones pendientes. Verificación en Postgres remoto dentro de BEGIN/ROLLBACK: consentimiento e idempotencia, guardar/leer borrador, completar cuestionario válido, rechazar respuestas inválidas y otra identidad, negar escritura directa de flags y ejecución anónima. Pruebas HTTP negativas ahora devuelven 403/42501 en lugar de 404/PGRST202. No se completaron respuestas del usuario ni se aceptó su consentimiento fuera de la transacción de prueba. Las otras migraciones siguen pendientes de autorización/despliegue; no se declara habilitada toda la nutrición/rutinas remotas. Cuenta en carga: no muestra el error anterior mientras recarga o identifica la sesión; reintentos explícitos para contexto. Vista de error con márgenes/desplazamiento en letra grande. Bienvenida usa atleta local y texto sobre fondo, sin el bloque grande. Sin dependencias nuevas ni cambios de SDK.

**APK ligero (2026-10-13):** distribución por arquitectura con scripts/build_android_ligero.ps1 (ARM64 y ARM32, sin motor x86 de emulador dentro del APK móvil). Las 57 fotos utilizadas pasan a WebP, máximo 720 px de ancho, calidad 82; de 7,162,634 a 3,531,760 bytes. Mantiene las 50 fotos de recetas offline, cámara/QR, SQLite, vídeo y PDF. Eliminados WelcomeBackground y GymPhotoCard sin referencias y la foto antigua meal-chicken sin uso. Servicios de dominio usados por tests se conservan; el compilador ya excluye el Dart inalcanzable del APK. Sin dependencias nuevas ni cambios de SDK. Primer build ligero: ARM64 34.4 MiB, ARM32 30.5 MiB frente al universal anterior 87.6 MiB. Los APKs son de desarrollo con firma de pruebas existente.

**Comidas operativas y cuestionario renovado (verificación final 2026-10-14):** autorización explícita del usuario para plan de 11 migraciones y catálogo en Supabase dev. Aplicadas 20261012000200/00300/00400/00500/00800/01000/01100/01200/01400/01500/01700, sin desplegar otras migraciones ni IA/Edge. Importado catálogo INS/50 recetas existente. Pruebas Postgres reales con BEGIN/ROLLBACK: generación y lectura de cuatro comidas/rutina, validación, bloqueo de otra identidad, grants y catálogo. API autenticada de Diego: perfil ya completado y consentido, lectura del plan HTTP 200 con cuatro comidas y catálogo HTTP 200 con 50 recetas; no respuestas inventadas ni reset permanente de su cuestionario. Cliente: consultas nutricionales limitadas a 12 s, errores de configuración/autorización diferenciados de red, sin usar caché ante rechazo explícito, reintentos manuales. Cuestionario: 14 preguntas con cabecera/progreso, tarjetas seleccionables y descripciones, campos con iconos, pie fijo y adaptación al teclado/letra grande. Guardado y validación existentes; paso final muestra resultados reales de creación de rutina/comidas y conserva el error cuando un plan no se genera. El contexto de socio se refresca al elegir Ir al inicio, permitiendo leer el cierre. Galería de capturas con respuestas de ejemplo en outputs/cuestionario-renovado/index.html.


**Perfil y nutrición V2 (2026-10-14, implementación local; despliegue pendiente):** cálculo puro NutritionCalculator con Mifflin sin redondeo intermedio, cinco factores, ajustes -500/+300 kcal, mínimos del producto 1500/1800 y reparto P/G/resto. Adaptador MetabolicCalculator conserva API existente sin los porcentajes anteriores. Cuestionario con frecuencia 1–7, calendario/horarios, unidades métricas/imperiales, validación visible, estimación y revisión posterior desde /preferencias. Perfiles nuevos usan despensa estricta; ingredientes revisados por categorías/búsqueda y exclusiones por preferencia. Historial de peso cronológico y gráfico; confirmación de perfil/registro de peso recalcula planes admisibles. Recuperación P+C ordenada según mañana/tarde/noche, siete menús con descanso de menos carbohidratos, sustitución validada y compra agregada. Perfiles antiguos no reciben días inventados: revisan horarios desde Perfil.
Recetario: filtros, favoritas locales, metadatos de dificultad/metas/etiquetas, API PostgREST paginada, CRUD owner/admin de recetas privadas del gimnasio y copias de las compartidas; coach no escribe. Nuevos contratos NutritionExtrasRepository y RecipeEditingRepository; SupabaseNutritionRepository reparte extras en un mixin privado. Caché por UID/gimnasio y descarte del plan al confirmar cambios, sin servir caché ante rechazo de autorización. Marcas de comidas por fecha/favoritos locales; peso/planes requieren red. 50 miniaturas WebP (360px) junto a detalle 720px, todas las imágenes de interfaz <100000 bytes; sin nuevos paquetes ni cambios de SDK.
Tres migraciones nuevas 20261014000100/00200/00300: NO aplicadas a dev/producción todavía. Dry-run aislado solo enumera esas tres; helpers admin nutricionales incluidos sin desplegar otras operaciones. Pruebas locales: analyze sin incidencias y 219 tests; PGlite con aserciones y subconjunto real de dependencias dev, no equivale a integración Supabase/pgTAP real. Galería/plan/informe en outputs/perfil-nutricion-v2 e outputs/activar-perfil-nutricion-v2-dev.txt de la tarea Codex. APK Android/panel web e iOS real: ver informe final; iOS queda pendiente de Mac/Xcode/firma.

**Artefactos V2 verificados:** APK ARM64 35.33 MiB y ARM32 31.41 MiB, firmas válidas/mismo certificado anterior; ZIP un ABI y 50 fotos/50 miniaturas. Compilaciones Android (248.6 s) y panel web (159.8 s) pasan en segundo plano. 219 tests y analyze pasan. PGlite final pasa 10 archivos de pruebas y también el subconjunto dev. Tres migraciones V2 aún NO desplegadas; informe/plan de activación concretos en outputs de la tarea.


**Activación V2 y reinicio solicitado de Diego (2026-10-14):** autorización explícita «hazlo y resetea la cuenta de Diego Mamani para ver el formulario». Aplicadas exclusivamente las tres migraciones 20261014000100/00200/00300 a qvfjbrertdkamahnxugt con copia aislada, hashes verificados y dry-run; sin producción ni otras migraciones. Pruebas pgTAP reales dentro de BEGIN/ROLLBACK pasan visual_nutrition_v2_test y recipe_api_v2_test: cálculo, siete menús, descanso, recuperación, peso, despensa, RLS, CRUD, filtros y bloqueo de otro gimnasio/coach. API autenticada: login 200, catálogo 200 con 50 recetas. Reinicio limitado a Diego Mamani Quispe (diego@portales.test): onboarding_done=false y borrador vacío paso 0; se mantienen Auth/contraseña, consentimiento, membresías, respuestas anteriores hasta nueva confirmación y demás datos. Cliente detecta reversión de perfil completado a pendiente o borrador local finalizado y descarta solo el formulario/cola antiguos y caché nutricional; no borra entrenamientos ni favoritos. Pruebas verifican conservación de borradores incompletos y aislamiento de otros usuarios.

**Catálogo de 250 recetas (2026-10-14):** conserva los 50 IDs anteriores y añade 200 preparaciones con 250 composiciones distintas y 1272 filas de ingredientes. Scripts nutrition_recipe_expansion.py y build_nutrition_seed.py generan ingredientes, cantidades, estados de pesado, instrucciones y totales por porción a partir del INS; audit_recipe_catalog.py verifica independientemente con Decimal y exporta CSV/SQL. Se sustituyó pasta de composición incierta por mote de trigo cocido con gluten explícito. Las fotos son ilustrativas; no representan cantidades medidas.
RecipeIngredient calcula las kcal desde la base INS y los gramos visibles (0.01 g), redondea cada aporte en centésimas enteras y Recipe suma esos aportes: cabecera y filas coinciden incluso en porciones ajustadas. Compra agrega los mismos gramos visibles. Dos decimales expresan coherencia de cálculo, no exactitud física de los alimentos; marca, cocción y pesado pueden variar. Sin nuevas dependencias ni cambios de SDK.
Activación autorizada «Sí, activar las 250 recetas solo en desarrollo»: aplicada exclusivamente 20261014000400_bounded_recipe_search.sql y la importación filtrada de recetas/metadatos al proyecto qvfjbrertdkamahnxugt. Se invalidó weekly_nutrition (caché derivada), conservando cuentas, respuestas y planes base; no se reinició nuevamente a Diego. El selector usa como máximo 16 candidatos por comida (12 por ajuste y 4 por menor carbohidrato), después de filtros autoritativos, y como máximo 65536 combinaciones. Conserva restricciones y busca el mejor ajuste dentro de esa selección; no promete óptimo global. Excluye recetas de kcal cero. Pruebas reales con rollback: auditoría de las 250 kcal/P/C/G, semana/descanso/recuperación/peso/despensa/RLS y API admin/coach/otro gimnasio pasan. Generación día+semana en fixture: 1451.97 ms. HTTP autenticado: 250 IDs únicos en cinco páginas, todos los totales coinciden y diez detalles comprobados; ninguna escritura al perfil real.
Verificación final de recetas: 250 fotos propias y 250 miniaturas, revisión visual completa en 13 hojas, ocho batidos corregidos para retirar almendras ajenas a su receta. Preservadas las asociaciones v2 de cuatro fotos originales. Mapas Dart constantes divididos en cinco partes; procedencia/prompts en RECURSOS_FOTOGRAFICOS_RECETAS.json. Archivados fuera del repo doce WebP de seis variantes de pasta descartadas; los PNG originales se conservan. Audit --require-photos pasa; analyze sin incidencias y 223 tests pasan (incluye 1000 porciones contra oráculo independiente BigInt). Build Android en segundo plano 267.8 s: ARM64 49.89 MiB y ARM32 46.00 MiB, cada ZIP con un ABI, 250 fotos/250 miniaturas idénticas a los archivos fuente; firma válida y mismo certificado de pruebas anterior. APKs y CSV de calorías en outputs de la tarea Codex. Sin push ni producción; instalación y prueba física a cargo del usuario.

**Catálogo de 1.200 recetas (2026-10-26):** conserva las 250 recetas anteriores y añade 950 formulaciones originales en 21 familias, con composiciones de alimentos diferentes (no variaciones solo de gramaje). Los 60 alimentos utilizados se cotejaron contra 11 páginas de las tablas INS. Auditoría independiente Decimal de kcal/proteínas/carbohidratos/grasas para 1.200 porciones y 7.564 ingredientes; estados crudo/cocido/listo y gramos comestibles explícitos. Las cifras son estimaciones de tablas, no mediciones físicas exactas ni una revisión clínica de dietas.
Las nuevas imágenes son 21 fotografías reales con licencia, compartidas entre las variantes; las 250 fotos ilustrativas anteriores se conservan. No se generaron nuevas imágenes IA. Cada referencia tiene aviso de posible diferencia de ingredientes y diálogo con autor, fuente, licencia y adaptaciones; manifiestos y LICENCIAS_FOTOS_RECETAS.md contienen hashes/procedencia. Añadidos 1.204.552 bytes de imágenes y miniaturas. Los mapas enlazan 1.200 IDs; las listas siguen siendo diferidas. RecipeCatalogLoader obtiene 24 páginas con un máximo de cuatro solicitudes simultáneas y rechaza sesión cambiada, faltantes o duplicados, sin guardar catálogo truncado.
Activación exclusiva de datos en desarrollo qvfjbrertdkamahnxugt: 950 borradores cargados por lotes tras límite HTTP413 de la carga grande; simulación real con ROLLBACK y publicación conjunta con COMMIT tras auditoría completa. Sin nuevas migraciones, cambios a usuarios, membresías, respuestas, planes o sustituciones/caché semanal. API autenticada: 1.200 IDs únicos, todas las kcal coincidentes, 31 detalles de las familias/originales revisados, 24 páginas en 5.523 ms en la prueba. SQL real con fixtures/ROLLBACK: catálogo1200, APIadmin/coach/otro-gym, escalado de búsqueda y nutriciónV2 pasan; PGlite confirmó equivalencia delta/semilla e idempotencia y cinco suites, distinguido de las pruebas reales. No coordinar con Claude: usuario revocó esa autorización de trabajo el 26/10; continuar independientemente.
Entrega Android del recetario 1200: analyze actual limpio y 261 tests PASS. Release compilado en 447.2 s: ARM64 51.31 MiB / ARM32 47.46 MiB, un ABI por APK; 271 fotos y 271 miniaturas SHA-256 idénticas a fuente; firma válida y certificado de pruebas igual a la entrega anterior. Informe y APKs en outputs de la tarea Codex. Instalación física no comprobada. Cambios locales previos ajenos al recetario conservados sin incluirlos en el commit del catálogo.


**Consolidación de desarrollo y máquinas reales (26/10/2026):** ejecución de las fases 1 y 2 del diagnóstico nuevo, distintas de la numeración romana histórica. En qvfjbrertdkamahnxugt se simularon y aplicaron atómicamente ocho migraciones históricas pendientes y 20261026000100_phase1_staff_consolidation, preservando cuentas, membresías, respuestas, recetas y series. Restablecidos controles posteriores que el backfill podía sobrescribir; require_staff consulta perfil vigente/gimnasio activo. Los helpers de identidad ya leían el perfil desde member_workflow: no es una corrección nueva de todos los JWT. Desplegadas alta-socio, generar-rutina y generar-nutricion con verificación JWT. HTTP: anónimo 401, método no permitido autenticado 405 y socio intentando alta 403; no se enviaron invitaciones ni se habilitaron servicios IA de pago. 36 migraciones en total tras añadir inventario abierto; 80 logros base.
Inventario ABIERTO: 12 originales archivados sin cambios, seis equipos estables por pares, cuatro tipos identificados por placa y dos provisionales (V-Squat y Hack squat). 20261026000200_open_machine_inventory añade evidencia y estado por_verificar; seis fichas y seis vínculos de ejercicios confirmados cargados en desarrollo con importación que preserva ediciones posteriores. Los seis equipos quedan por_verificar y fuera del QR público hasta aprobación; los dos provisionales no tienen ejercicios vinculados. Active Life no es Life Fitness: los tutoriales enlazados son referencias de equipos equivalentes, no del modelo exacto. No se descargan/republican videos ni se incluyen las fotos originales con personas en el APK. Admin muestra evidencia, músculos, fuentes y tutoriales; Android abre YouTube/navegador por enlace validado y conserva reproducción MP4 existente. Otras plataformas ofrecen copiar enlace si no disponen del canal nativo.
Validación: analyze limpio, 265 pruebas Flutter, 15 suites SQL en PGlite y 15 suites pgTAP reales con captura estricta del plan/aserciones y fixtures ROLLBACK. Regresión HTTP: 1.200 recetas únicas, 24 páginas, kcal coincidentes y 31 detalles; cero escrituras al socio real. La generación base sigue usando peso corporal. Pendiente antes de habilitar IA externa: filtrar su catálogo por disponibilidad de máquinas aprobadas y probar proveedor real. También pendientes correo de invitación con dominio, reproducción completa de tutoriales en dispositivo, inspección física, aprobación de equipos y recepción del resto de imágenes. La fase 2 no se cierra todavía; la publicación productiva no está autorizada.

**Despensa, variedad y medios originales (27/10/2026, trabajo en curso):** el usuario confirmó que quiere marcar más alimentos disponibles en casa, conservando 1.200 recetas y una foto propia por receta. El selector carga los 1.125 alimentos en páginas de 250; búsqueda sin tildes, filtro por grupo, lista diferida y filtro de marcados. Mi despensa se edita desde Perfil y Comidas sin repetir el cuestionario. Guardado atómico, alcance socio/gimnasio, modo estricto y recuperación de caché aislada. No se marcan automáticamente ingredientes como revisados ni se cambian nutrientes de recetas.
En desarrollo qvfjbrertdkamahnxugt se simularon/aplicaron 20261027000100_pantry_and_weekly_variety y 20261027000200_clear_legacy_pantry; el selector semanal penaliza repeticiones conservando alergias, restricciones, recuperación y menos carbohidratos en descanso. Las semanas existentes se renuevan al guardar la despensa. Ninguna cuenta real se reinició. Pasan las 16 suites SQL locales y pgTAP reales, incluida actualización idempotente, fallo estricto sin cambios parciales y al menos cinco menús distintos con el catálogo completo. Auditoría Decimal: 1.200 composiciones, 7.564 ingredientes, kcal PASS.
Los enlaces externos de tutorial se retiraron del código de reproducción y de los seis registros dev; las fuentes de investigación quedan en evidencia histórica. Cuatro tipos confirmados disponen de seis MP4 locales originales, esquemáticos y en bucle (206.034 bytes total), sin atribuirlos al modelo exacto. Los dos equipos provisionales siguen sin demostraciones y el inventario sigue ABIERTO. HyperFrames 0.8.209, 4.848 invariantes de articulaciones, check y revisión de fotogramas MP4 pasan. No se verificó reproducción en teléfono físico.
Fotos completadas al 28/10/2026: 250 imágenes propias conservadas + 950 sustituciones propias revisadas/publicadas (1.200 recetas); cero referencias compartidas activas. audit_recipe_media.py --complete pasa: 1.200 contenidos fotográficos distintos, mapas por receta y SHA-256 verificados, detalles WebP de hasta 45 KB y miniaturas de hasta 12 KB. Los prompts y las rutas a PNG originales de las 950 sustituciones quedan registrados en RECURSOS_FOTOGRAFICOS_RECETAS.json; las fotos son ilustrativas, no porciones pesadas. Se archivaron y verificaron los 42 archivos compartidos antiguos antes de retirarlos de assets; respaldo en outputs/recipe-shared-references-archive.zip de la tarea. La recompresión de 1.890 archivos previamente existentes ahorró 19,02 MiB; copia previa verificada en outputs/recipe-photo-compression-backup-20261027.zip. Sin push ni producción; cambios locales previos ajenos preservados.

**Ampliación a AMBAS opciones confirmada el 27/10/2026:** además de disponibilidad en casa, el usuario quiere añadir ingredientes a un plato y recalcular. Se implementó personalización por fecha, plan, comida y receta; guarda gramos adicionales con dos decimales, conserva la receta compartida y sus objetivos, y muestra el nuevo aporte del plato/día. El recetario también ofrece un cálculo de prueba de una porción; el guardado se hace desde la comida del plan. Los añadidos de una semana se incluyen en la lista de compras y no se trasladan a otra fecha o a un plan/receta diferentes.
20261027000300_personal_meal_extras ya está aplicada exclusivamente en desarrollo, después de simulación. Tabla member_meal_extras con RLS de propietario/gimnasio y escrituras solo por RPC. La selección de añadidos usa hechos revisados, alergias/exclusiones y dieta; los 1.125 alimentos de disponibilidad no se convierten automáticamente en ingredientes revisados. No hay datos nutricionales enviados por el cliente: el servidor deriva kcal/P/C/G, devuelve la semana actualizada y el cliente verifica el cálculo por ingrediente. Caché privada escrita con esa respuesta, sin borrar el plan base; cambios conocidos de perfil invalidan opciones/totales antiguos. El cálculo sin guardar también se limpia al cambiar de cuenta.
Validación: 17 suites PGlite y 17 suites pgTAP reales pasan con fixtures ROLLBACK, incluidas cantidades, alergias, cambios de plan/receta, día incorrecto, duplicados, escritura directa y lectura cruzada. Última suite Flutter completa: 280 PASS y análisis limpio; incluye cambio de cuenta y revisión de fotos/controles al 200 %. Metadatos REST verificados (argumentos/retorno jsonb, authenticated habilitado y anon denegado); solicitada recarga de esquema con NOTIFY pgrst conforme a https://docs.postgrest.org/en/stable/references/schema_cache.html. Medición aislada en dev: semana nueva 7.684 ms y semana cacheada 1.277 ms, sin incluir red del teléfono.

Entrega intermedia verificable 27/10: outputs/portales-gym-despensa-extras-2026-10-27-arm64.apk (94,63 MiB) y arm32.apk (90,82 MiB) en la tarea Codex. Build release dividido por ABI PASS, 585,5 segundos. Este corte de APK contiene 806 recetas con foto propia revisada y todavía 394 referencias compartidas; no representa el avance posterior del árbol de fuentes. Todas las asociaciones activas de fotos/miniaturas y seis MP4 coinciden por SHA-256 con los archivos empaquetados; firma válida y mismo certificado de pruebas anterior. Informe y SHA de APKs en outputs/despensa-extras-apks-verificacion.json. Reproducción e instalación físicas no comprobadas. Ese corte fue ampliado y reemplazado por la entrega final descrita a continuación; la prueba física sigue pendiente.


**Entrega final de nutrición y medios (28/10/2026):** terminado el reemplazo de las 950 referencias conservando las 250 fotos propias previas. Las 1.200 composiciones y 7.564 filas de ingredientes pasan audit_recipe_catalog.py --require-photos; audit_recipe_media.py --complete verifica 1.200 fotos de contenido distinto, 1.200 miniaturas y cero referencias compartidas. Los 2.400 archivos de recetas suman 62,98 MiB. Se retiraron de assets los 42 archivos de referencia después de archivarlos y verificar sus hashes. Galerías de revisión y PNG originales se conservan fuera del APK.

Verificación final: flutter analyze sin incidencias y flutter test con 280 PASS; no se modificó el backend después de las 17 suites locales y pgTAP reales aprobadas. Release dividido por ABI compila en segundo plano (609,0 s). APK ARM64 95,86 MiB y ARM32 92,01 MiB; firma válida, mismo certificado de pruebas anterior, 2.400 imágenes y seis MP4 coincidentes por SHA-256, ningún recurso de receta sobrante. Archivos portales-gym-1200-fotos-2026-10-28-arm64.apk y arm32.apk en outputs de la tarea Codex; informe portales-gym-entrega-2026-10-28.txt y comprobaciones 1200-fotos-apks-verificacion.json, 1200-fotos-media-verificacion.json y recipes1200-final-catalog-audit.json.

La compilación usa scripts/build_android_ligero.ps1 -BuildNumber 20261028 y config/dev.json. Flutter añade 2.000 al código para ARM64 y 1.000 para ARM32: códigos Android verificados 20263028 y 20262028, versión 1.0.0. La comprobación de APK contempla ese ajuste. Sin nuevas dependencias Flutter, sin cambios de SDK, sin push ni producción y sin reiniciar cuentas reales. Instalación y reproducción en teléfono físico no comprobadas (ADB sin dispositivos). El inventario sigue ABIERTO: seis equipos fotografiados, cuatro tipos confirmados y dos provisionales; no cerrar la fase 2 ni declarar operativos equipos por las fotos.


**Codex, 02/11/2026 — bloque independiente VIII:** en la rama `feat/fase-viii-codex` se reforzaron el login ante respuestas tardías, los límites de red, el aislamiento de entrenamiento por identidad/gimnasio y la sincronización al reanudar. Se conservan las colas antiguas y los recursos de recetas/máquinas. Script completo: análisis limpio y 310 pruebas; compilaciones web de socio y panel correctas. Ver `ENTREGA_FASE_VIII_CODEX.txt` y `BUGS.md`. No se desplegó Supabase ni se configuraron Firebase/Sentry/dominio. Fase VIII parcial; fase VII de Claude en revisión antes de integrar.
**Fase VII en rama propia (Claude, 02/11/2026; sin desplegar):** rama `feat/fase-vii-claude` desde `8b41cb5`. Cuatro migraciones nuevas NO aplicadas a dev ni producción: `20261102000100_progress_tracking` (medidas y registro de fotos privadas por RPC, escrituras directas revocadas), `…0200_retention_metrics` (`admin_dashboard`, `member_risk_snapshot`, reglas en `gym_retention_rules` siempre pendientes hasta que el owner valide), `…0300_notices_publishing` (audiencias todos/activos/en_riesgo, borrador/programado/archivado, `list_my_notices`, `mark_notice_read`, `notice_audience_members` para push) y `…0400_account_deletion` (borrado/anonimización solo con service_role). Edge Function `eliminar-cuenta` con lógica pura en `supabase/functions/_shared/account_deletion.ts`. Cliente: `lib/socio/features/progress/` (medidas, fotos), `lib/socio/features/notices/` (`/avisos`, `/avisos/:id`), `lib/socio/features/profile/delete_account_screen.dart` (`/perfil/eliminar`), `lib/admin/features/notices/` y `lib/admin/features/dashboard/` (reemplazan los marcadores «próximamente»). Fotos reducidas con `dart:ui` a PNG (sin dependencias nuevas). Pruebas: 4 suites SQL nuevas en PGlite, 7 pruebas Node de la Edge Function con dobles y pruebas Flutter de modelos, compresor, pantallas, roles y texto al 200 %. Validación real en Supabase pendiente; informe en `ENTREGA_FASE_VII.md`.

**Integración local Codex, 02/11/2026:** VII revisada e integrada con VIII; 367 pruebas Flutter, 44 migraciones/22 suites SQL locales y 10 pruebas de eliminación. Nueva quinta migración exige avatares canónicos y detiene rutas antiguas sin tocarlas. Ningún despliegue. Preflight de publicación y flujos manuales preparados; Firebase/dominio no existen, confirmado por el usuario. Claude alcanzó su límite durante IX; Codex completó la preparación local. Ver ENTREGA_INTEGRACION_LOCAL_2026_11_02.txt y release/BETA_LOCAL.md. No cerrar VII–IX ni anunciar los servicios como activos.

## Continuación VIII/IX — 08/11/2026

Migración 20261102000600 y Edge enviar-push desplegadas solo en desarrollo. Doce comprobaciones pgTAP reales antes/después (ROLLBACK), sin alterar datos existentes. Edge rechaza anónimo; worker autorizado responde 503 sin credenciales FCM y no reclama cola. El catálogo mantiene 1.200 recetas. App: /notificaciones, /informacion y acceso a eliminación aun sin formulario/consentimiento/membresía. Cuatro dependencias autorizadas; SDK Flutter/Dart conservado. Integraciones, configuración futura y pruebas físicas en release/INTEGRACIONES_Y_BETA_2026_11_08.md. No hay publicación en tiendas ni push real recibido.

Validación 08/11: análisis Flutter limpio y 382 pruebas aprobadas; 45 migraciones y 23 suites SQL locales más reimportación idempotente; 19 pruebas Node de push/eliminación, 11 de preflight y 36 del auditor Android. Supabase dev sin migraciones pendientes. No hay dispositivo ADB conectado.

Entrega Android 08/11: APK ARM64 y ARM32 compilados con Sentry 9.30.1, Android mínimo 24 y mismo certificado dev. Códigos 20263104/20262104; auditoría real con 16 comprobaciones aprobadas por APK, sin fallos: firma, identidad, ABI, imágenes/demostraciones y estabilidad. Artefactos en outputs de la tarea, nombres portales-gym-2026-11-08-arm64.apk y -arm32.apk. No probados en teléfono físico.

### Inicio y rutinas — 09/11/2026

Inicio con identidad Portales y ocho tarjetas fotográficas comprimidas (~145 KB en total). Rutinas/día enlazan al detalle de ejercicio con foto real de la máquina, músculos, guía, demostración 3D local y registro de series. Los seis archivos de demostración existentes corresponden a cuatro equipos confirmados: no son grabaciones reales; PORTALES-002/004 siguen provisionales y el inventario abierto. Los nombres ambiguos de ejercicios no reciben fotos/videos supuestos. Antes de añadir una serie se recarga la sesión para conservar aportes de otras vistas; fallos de lectura bloquean escritura y permiten reintentar.

El usuario proporcionó google-services.json de Android; sus opciones se importan únicamente a config/dev.json ignorado mediante scripts/import_firebase_android.py, sin SDK/dependencias nuevos. Coincide el paquete Android. Cliente configurado, sin habilitar recolección automática: siguen pendientes credencial FCM del servidor y recepción en teléfono real; iOS no configurado con este archivo. Ver release/INICIO_Y_RUTINAS_2026_11_09.md.

### Optimización del paquete — 09/11/2026

El APK conserva las 1.200 fotos originales de recetas, los seis vídeos, las seis fotos reales de máquinas y las fuentes. Las listas decodifican cada original a 360 px; el detalle mantiene 720 px. Ya no se empaquetan las 1.200 miniaturas precomprimidas (13.974.834 bytes) ni seis posters 3D sin consumidores (101.086 bytes); ambos permanecen intactos en el repositorio para herramientas y web. Eliminadas las propiedades Dart que apuntaban a esos posters. PNG nativos: compresión sin pérdida, 25 archivos y 107.560 bytes ahorrados, igualdad RGBA verificada. Búsqueda/favoritos construyen un filtro por pasada y evitan normalizar nombres cuando la búsqueda está vacía. Ningún SDK, dependencia ni servicio cambiado. Ver release/OPTIMIZACION_2026_11_09.md.
