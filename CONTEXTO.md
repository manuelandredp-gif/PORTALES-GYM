# CONTEXTO — Portales Gym 2026

> **Léeme primero.** Este archivo resume el proyecto y dice dónde está cada cosa, para no tener que leer archivo por archivo.
> Detalle técnico: [ARQUITECTURA.md](ARQUITECTURA.md) · Plan y estado: [PLAN_IMPLEMENTACION_FASES.md](PLAN_IMPLEMENTACION_FASES.md)
> Actualizado: 2026-11-15 · Repositorio privado: `github.com/manuelandredp-gif/PORTALES-GYM`

## 1. De qué trata

App para **Portales Gym** (Tacna, Perú; ~412 socios), preparada para venderse a **varios gimnasios**:

- **App del socio** (Android + iOS): login, cuestionario inicial, **rutina y dieta generadas por IA**, registro de series, escaneo **QR de máquinas** con video, progreso (peso, medidas, fotos), avisos y clases.
- **Panel admin** (web): socios y membresías, máquinas e impresión de QR, avisos con notificaciones, asistencia, retención y métricas.

Parte de una **maqueta web** ya aprobada por la gerencia (`Maqueta MVP del applicativo/`), que se está reconstruyendo como app real.

**Stack:** Flutter (Dart) para la app y el panel · Supabase (login, base de datos, archivos, funciones) · API de Claude para la IA (solo desde el servidor) · Codemagic para compilar iOS sin Mac · Firebase para notificaciones.

## 2. Estado actual

15/11: optimización sin pérdida de los dos atlas: WebP exactos en el APK y PNG de producción conservados fuera del paquete en `portales_gym/art_sources/nutrition/`. Se ahorran aproximadamente 1,45 MB por APK. `food_art_lookup.dart` conserva la clasificación y evita expresiones regulares repetidas; `PantrySearchIndex` prepara nombres/grupos una vez por catálogo y se reemplaza al recargarlo. El selector de extras reutiliza nombres normalizados y la lista de compras calcula su contenido al abrirse. Análisis limpio, 471 pruebas y ambos APK auditados: 1.240 recursos anteriores idénticos, 1.200 fotos y seis vídeos. Compilación final con contador `20261116` y respaldo Android desactivado, incorporando los ajustes concurrentes de plataforma. Ver `release/OPTIMIZACION_2026_11_15.md`; las medidas AOT de Windows no equivalen a rendimiento medido en celular.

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

**Historial de entregas (12/10–09/11/2026):** movido sin cambios a [docs/historial/CONTEXTO_historial_2026-10-12_a_2026-11-09.md](docs/historial/CONTEXTO_historial_2026-10-12_a_2026-11-09.md).
