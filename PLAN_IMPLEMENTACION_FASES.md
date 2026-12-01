# Plan de implementación por fases — Portales Gym 2026

> App del socio (Android + iOS) + panel admin (web) · Flutter + Supabase · desarrollo en Windows, iOS vía Codemagic.
> Referencias: [CONTEXTO.md](CONTEXTO.md) (punto de entrada) · [ARQUITECTURA.md](ARQUITECTURA.md) (qué se construye).
> Última actualización: **2026-11-15**. Este documento conserva el detalle
> histórico de cada fase. Para el estado operativo vigente y las evidencias más
> recientes, prevalecen `CONTEXTO.md` y los informes de `release/`.

## Ejecución del diagnóstico nuevo — 26/10/2026

La solicitud actual usa las fases **1–2 del diagnóstico nuevo**, no las fases I–II del cronograma histórico de abajo. Ese tablero conserva contexto histórico y no representa por sí solo el estado desplegado actual.

- **Fase 1, consolidación backend y seguridad en desarrollo:** backfill pendiente aplicado tras simulación, controles vigentes restaurados, tres Edge Functions desplegadas, 17 suites SQL reales y regresión de las 1.200 recetas verificadas. Queda fuera de esta validación el correo de invitación entregado (la IA se descartó, ver decisión 23/11); no se declara producción lista.
- **Fase 2, catálogo real de máquinas:** en curso. Lote 001 contiene seis equipos con dos fotos cada uno; cuatro tipos confirmados y dos provisionales. Se incorporaron músculos, fuentes, demostraciones locales, evidencia administrativa y estado por_verificar. Ningún equipo se declara operativo por una foto. Inventario abierto hasta confirmación del usuario y aprobación física; no cerrar esta fase todavía.

Detalle técnico actualizado en CONTEXTO.md; datos estructurados en supabase/seed/datos/inventario_maquinas_lote_001.json. El trabajo continúa independientemente; no coordinar con Claude. Sin push ni producción.

Avance 28/10/2026: despensa ampliada a 1.125 alimentos, edición posterior al formulario y selección semanal con variedad. El alcance incluye AMBAS opciones: ingredientes disponibles en casa e ingredientes extra por comida/fecha, con calorías y macros recalculados. Tres migraciones nuevas únicamente en desarrollo y 17 suites SQL reales pasan; la suite Flutter final pasa 280 pruebas y el análisis queda limpio. Las 1.200 composiciones y sus 7.564 filas de ingredientes pasan la auditoría de calorías. Las 1.200 fotos propias están revisadas e integradas; cero referencias compartidas activas. Se archivaron y retiraron 42 archivos antiguos sin uso. Las imágenes disponen de WebP de detalle y miniatura con presupuestos de 45/12 KB. Seis demostraciones MP4 esquemáticas locales cubren cuatro tipos confirmados; los dos equipos provisionales y el inventario siguen abiertos. La entrega Android final incorpora ambas opciones y todas las fotos: ARM64 95,86 MiB y ARM32 92,01 MiB, firmas y contenido verificados. Falta la comprobación en teléfono físico. No cerrar la fase 2 por estos avances nutricionales.

**Decisión 23/11/2026: sin IA.** Rutinas, calorías y planes salen solo de fórmulas y plantillas de la base; no hay proveedor de IA ni clave que configurar.

## Leyenda
- `[x]` hecho · `[ ]` pendiente · `[~]` en curso o parcial
- **(tú)** lo hace el desarrollador · **(juntos)** en sesión con Claude
- `Sx` = semana del plan de 9 semanas · `§N` = sección de ARQUITECTURA.md

## Tablero general vigente

| Fase | Nombre | Semanas | Estado |
|---|---|---|---|
| **I** | Planificación, entorno y base del proyecto | S1 | ✅ **Completada** (2026-10-08 → 10-09) |
| II | Cuentas, backend y seguridad | S1–S2 | ✅ Implementada y activada en desarrollo; producción y comprobación física pendientes. |
| III | Catálogos reales y panel admin base | S3 | ⏳ Panel y catálogo nutricional implementados; inventario de máquinas sigue abierto (dos equipos provisionales). |
| IV | App del socio: navegación, inicio, cuestionario y perfil | S4 | ✅ Implementada; pendiente validación humana integral. |
| V | IA de rutinas y nutrición + entrenamiento | S5 | ⏳ Entrenamiento por fórmulas y plantillas implementado; IA descartada (23/11). |
| VI | QR de máquinas, asistencia y nutrición detallada | S6 | ⏳ Implementada en código; faltan inventario definitivo y comprobación física. |
| VII | Progreso, avisos, retención y eliminación de cuenta | S7 | ✅ Activada y verificada en Supabase de desarrollo; falta prueba física y producción. |
| VIII | Notificaciones, legal, robustez y optimización | S8 | ⏳ Código y backend de desarrollo preparados; faltan Firebase/push real, dominio, políticas y prueba física. |
| IX | Beta y publicación (Google Play → App Store) | S9 (+S10 colchón) | ⏳ Preflight, auditoría y APK Android preparados; sin firma de tienda, beta externa ni compilación iOS. |
| X | Operación y mejora continua (post-lanzamiento) | Continuo | Pendiente |

## Reglas que aplican a todas las fases
1. Una fase se cierra solo cuando cumple **todos** sus criterios de salida.
2. Cada día termina con commit; cada viernes, `git push` al remoto.
3. `flutter analyze` sin problemas y `flutter test` en verde antes de cada commit.
4. Los comandos `flutter pub ...` se ejecutan en el equipo real (terminal de Android Studio); la app Android se compila desde Android Studio (§16.2).
5. Nada de claves en Git: `config/dev.json`, `config/prod.json`, keystore y llaves de Apple/Firebase quedan fuera.

---

# FASE I — Planificación, entorno y base del proyecto ✅ COMPLETADA

**Objetivo:** pasar de una maqueta web a un proyecto Flutter real, funcionando en un teléfono, con la arquitectura definida.
**Fechas:** 2026-10-08 → 2026-10-09 · **Commits:** `256e72e`, `171d828`

## I.1 Análisis y planificación
- [x] Análisis completo del MVP (`Maqueta MVP del applicativo`): app del socio, panel admin, propuesta comercial, servicios de dominio, datos JSON y sistema de diseño.
- [x] Plan general (stack, cuentas, costos, requisitos de tiendas) — integrado en `ARQUITECTURA.md`.
- [x] Plan de 9 semanas día por día — integrado en este documento (cada fase = una semana).
- [x] Aclaraciones resueltas: una sola cuenta de desarrollador sirve para muchas apps; se puede publicar en App Store sin Mac (Codemagic).

## I.2 Decisiones de arquitectura (firmadas)
- [x] Flutter para Android, iOS y panel web.
- [x] Supabase como backend (Auth, Postgres, Storage, Realtime, Edge Functions).
- [x] **Multi-gimnasio** desde el día 1 (`gym_id` + RLS).
- [x] Cálculos del socio en Dart (offline); métricas de gestión en SQL.
- [x] Panel admin en Flutter Web.
- [x] IA con la API de Claude solo desde Edge Functions.
- [x] iOS sin Mac con Codemagic.
- [x] **Un solo proyecto Flutter con dos entradas** (`main.dart` app · `main_admin.dart` panel) en lugar de monorepo.

## I.3 Documento de arquitectura (`ARQUITECTURA.md` v2.4)
- [x] §0–2 Decisiones, alcance v1, requisitos no funcionales, diagrama y 6 flujos principales.
- [x] §3 Organización del código: diagrama de carpetas, capas, reglas de importación, convenciones e **inventario de ~280 archivos** por semana.
- [x] §4 Modelo de datos: ~25 tablas, enums, vistas de métricas, RLS por rol, Storage, borrado de cuenta.
- [x] §5–13 Dominio en Dart, pantallas de la app y del panel, IA, push, QR y asistencia, seguridad y Ley 29733, CI/CD y firma, publicación en tiendas.
- [x] §15 Fuentes de datos y repositorios: exercises-dataset (MIT), free-exercise-db (dominio público), wger (CC-BY-SA), Tablas Peruanas INS 2023, apps para estudiar (wger, Nexc, GRIT…), reglas de licencias (GPL/AGPL no se copia).
- [x] §16 Optimización y rendimiento: metas medibles y calendario.
- [x] §17–20 Pruebas, costos y riesgos, glosario, preguntas abiertas.

## I.4 Entorno de desarrollo
- [x] Ya existían: Git 2.51, VS Code, Node 24.
- [x] Flutter 3.47.6 (Dart 3.13.5) en `C:\Users\Manuel_Dongo\Documents\flutter` + PATH de usuario.
- [x] Android Studio + plugins Flutter y Dart.
- [x] Android SDK 36/37 + **Command-line Tools**.
- [x] `flutter doctor`: **No issues found**.
- [x] Hipervisor de Windows activo (`hypervisorlaunchtype auto`) y aceleración WHPX verificada.
- [x] Emulador **Medium Phone API 37.0** (Android 17) con dibujo por software y arranque en frío (la GPU AMD Vega se colgaba).
- [x] **NDK 28.2.13676358** instalado con la herramienta nueva de Android (Gradle no lograba descargarlo solo).
- [x] Exclusiones del antivirus de Windows para proyecto, Flutter, Android SDK, Gradle y paquetes de Dart.

## I.5 Repositorio y proyecto
- [x] Repositorio Git propio en `APP Portales Gym` (rama `main`), separado del de `Pictures`.
- [x] `.gitignore` (claves, config por entorno, zip, fotos, capturas) y `.gitattributes` (fin de línea LF).
- [x] Proyecto Flutter `portales_gym` (Android, iOS, web), organización `pe.portalesgym`.
- [x] Nombre visible **"Portales Gym"** en Android, iOS y web.
- [x] Configuración de ejecución compartida **"Socio (dev)"** (`.run/Socio_dev.run.xml`).

## I.6 Código base
- [x] Paquetes: `supabase_flutter`, `flutter_riverpod`, `http` (se quitaron `go_router`, `google_fonts` y `cupertino_icons` en I.11).
- [x] Configuración por entorno con `--dart-define-from-file` (`config/example.json` en Git; `config/dev.json` fuera).
- [x] Clave pública de Supabase con el nombre nuevo: **publishable key** (antes "anon key").
- [x] `lib/shared/config/` (`AppConfig`, `Entorno`).
- [x] `lib/data/supabase/supabase_init.dart`: inicia Supabase y **verifica que responda** (límite de 8 s).
- [x] `lib/design_system/`: colores, tipografía (Big Shoulders + Inter), espaciado, radios, sombras y animaciones tomados de `tokens.css`; tema oscuro de la app.
- [x] `lib/socio/socio_app.dart`: pantalla de arranque provisional con el estado de conexión.
- [x] `lib/main.dart`: nuevo arranque.

## I.7 Identidad visual
- [x] Logo oficial (tomado de la maqueta) como **ícono** en Android (adaptativo), iOS y web.
- [x] **Pantalla de carga** con fondo de marca y logo (Android, Android 12+, iOS, web).
- [x] Logo en la pantalla de inicio (WebP de 20 KB).
- [x] Imágenes fuente en `branding/` con su `LEEME.md`.

## I.8 Calidad y verificación
- [x] 9 pruebas automáticas (configuración, pantalla de arranque, tema) en verde.
- [x] `flutter analyze`: sin problemas.
- [x] **App corriendo en el emulador de Android Studio** con logo, ícono y pantalla de carga (captura en `capturas/`).

## I.9 Optimización inicial
- [x] Gradle: caché y compilación en paralelo; memoria 6 GB (Kotlin 2 GB).
- [x] Imágenes dentro de la app: de 1 980 KB a 20 KB.

## I.10 Problemas resueltos y lecciones
| Problema | Causa | Solución |
|---|---|---|
| El emulador no arrancaba ("hipervisor no habilitado") tras 3 reinicios | La función estaba instalada, pero el arranque de Windows la tenía apagada | `bcdedit /set hypervisorlaunchtype auto` y reinicio |
| Emulador "offline", colgado o que se cerraba | Estado guardado dañado y fallas de la GPU integrada AMD | Dibujo por software + arranque en frío + limpiar bloqueos |
| Gradle: "Package 28.2.13676358 not found" | La herramienta nueva de Android nombra los paquetes con `/` y Gradle los pide con `;` | Instalar el NDK manualmente con `android sdk install ndk/…` |
| Errores falsos: "'NSString'/'Pointer' isn't a type", "no se encuentra ProviderScope" | Paquetes descargados desde el entorno aislado de Claude, invisibles para Android Studio | Ejecutar `flutter pub get` en el equipo real |
| Compilación lanzada en "Windows (desktop)" | Destino equivocado en el selector | Usar siempre "Socio (dev)" + el teléfono |
| Comandos que no funcionaban en la terminal | Se abría `cmd` en lugar de PowerShell | Usar las versiones de los comandos para `cmd` |

## I.11 Optimización y limpieza (2026-10-10)
- [x] Auditoría de dependencias: se quitaron `go_router` y `cupertino_icons` (no se usaban) y `google_fonts`.
- [x] Letras **incluidas en la app** (Inter 400/600/700, Big Shoulders 700/800/900), verificadas por huella SHA-256, con su licencia OFL registrada → sin descargas al arrancar y funcionan sin internet.
- [x] Al salir `google_fonts` también salieron `path_provider`, `path_provider_android` y `path_provider_foundation` (la causa de los problemas del 9 de octubre) y 4 paquetes más.
- [x] **Arranque inmediato:** `main()` ya no espera la verificación de Supabase (hasta 8 s); se hace en segundo plano (`lib/data/providers.dart`) con el estado "Conectando…".
- [x] Imágenes de la pantalla de carga regeneradas cerca de su tamaño real: recursos de Android de ~2,7 MB a ~1,8 MB.
- [x] 10 pruebas en verde (nueva: "se dibuja de inmediato y muestra Conectando…"); análisis sin problemas; comprobado en la versión web.
- [x] Regla nueva: **un paquete se agrega en la fase en que se usa**, no antes.
- [x] **Auditoría de accesibilidad** (`test/socio/accesibilidad_test.dart`) con las pautas de Flutter: botones de 48×48 / 44×44, etiquetas para lectores de pantalla y contraste → pasa en los 3 estados.
- [x] Hallazgo y corrección: con letra al 200 % en un teléfono de 320×568 la pantalla se **desbordaba 389 px** → ahora se desplaza (`CustomScrollView` + `SliverFillRemaining`).
- [x] Hallazgo y corrección: `textoApagado` (#71717A) da 3,6–4,1:1, bajo el mínimo AA de 4,5:1 → el texto de ayuda de los formularios usa `textoTenue` (4,8:1). Resto de la paleta del MVP: OK.
- [x] Evaluado `flutter-skill` (ai-dashboad, MIT): es para pruebas de punta a punta manejadas por IA, no trae checklist de auditoría y exige instalar un paquete global, agregar una dependencia y modificar `main.dart` → **se pospone a la Fase IV** con una entrada aparte (`lib/main_e2e.dart`). 14 pruebas en verde.

## I.12 Pendientes heredados (pasan a fases siguientes)
- [ ] Logo original del gimnasio en **1024×1024**, ideal con fondo transparente → Fase IX.
- [x] ~~Tipografías incluidas dentro de la app~~ → resuelto en I.11.
- [x] ~~Versiones fijadas de `path_provider`~~ → resuelto en I.11 (el paquete ya no está en el proyecto).
- [x] ~~Repositorio remoto en GitHub~~ → hecho el 2026-10-10 (privado).
- [ ] iOS aún no probado (se hará con Codemagic y TestFlight) → Fase IX.

---

# FASE II — Cuentas, backend y seguridad
**Semanas:** resto de S1 + S2 · **Objetivo:** base de datos real, segura y con login funcionando.
**Depende de:** Fase I · **Arquitectura:** §4, §11

## II.1 Cuentas y servicios
- [x] (tú) Cuenta de Supabase y proyecto **"Portales Gym"** (ref `qvfjbrertdkamahnxugt`, región **East US / Ohio**). Decisión 2026-10-11: dev se queda en Ohio (proyecto ya creado y vacío); **producción se creará en São Paulo** (más cerca de Tacna, §11.2). Guardar la contraseña de la BD en un gestor.
- [x] (juntos) Pegar la URL y la **publishable key** en `config/dev.json` (2026-10-11). Falta que corras **"Socio (dev)"** en Android Studio y confirmes **"Conectado a Supabase ✓"**.
- [x] (tú) Repositorio **privado** en GitHub (`manuelandredp-gif/PORTALES-GYM`) y primer `git push` (2026-10-10).
- [ ] (tú) Decidir **a nombre de quién** irán las cuentas de Google Play y Apple (gimnasio u organización) — §13.1.
- [ ] (tú) Cuenta de Google Play Developer (US$25).
- [ ] (tú) Dominio y correo de soporte.
- [x] (juntos) **Supabase CLI** vía `npx` (Node ya instalado); `supabase init` + `login` + `link` + **`db push` aplicado a dev** (2026-10-11): las 10 migraciones corrieron sin errores en `qvfjbrertdkamahnxugt`.

## II.2 Esquema de base de datos (migraciones)
> Escrito y **aplicado a dev con `db push` sin errores** (2026-10-11).
- [x] Enums (§4.4) → `…120000_enums_and_helpers.sql`.
- [x] Tablas núcleo: `gyms`, `profiles`, `membership_plans`, `memberships` → `…120100_core.sql`.
- [x] Catálogos: `exercises`, `machines`, `machine_exercises`, `foods`, `food_substitutes`, `pantry_items` → `…120200_catalogs.sql`.
- [x] Tablas del socio: `onboarding_responses`, `routines`, `routine_days`, `routine_items`, `workout_sessions`, `workout_sets`, `personal_records`, `nutrition_plans`, `meals`, `meal_items`, `progress_entries`, `progress_photos`, `check_ins` → `…120300_member.sql`.
- [x] Comunicación: `notices`, `notice_reads`, `push_tokens`, `notification_preferences` → `…120400_comms_control.sql`.
- [x] Control: `ai_generations`, `audit_log` → `…120400_comms_control.sql`.
- [x] Triggers de `updated_at` (+ récord personal automático) → `…120500_triggers.sql`.
- [x] **Índices** de `gym_id` y compuestos `(member_id, fecha)` (§16.5) → `…120600_indexes.sql`.

## II.3 Seguridad
> Aplicado a dev (2026-10-11). Falta **activar el hook en el Dashboard** y **ejecutar la prueba de 0 fugas** en local (`db reset` + `test db`, requiere Docker).
- [x] Custom Access Token Hook: `gym_id` y `rol` dentro del token → `…120700_auth_hook.sql` (requiere activarlo, ver `supabase/README.md`).
- [x] Políticas **RLS** tabla por tabla según §4.6, con `(select auth.uid())` → `…120800_rls.sql`.
- [x] Buckets de Storage y sus políticas (§4.7) → `…120900_storage.sql`.
- [x] Prueba `supabase/tests/rls_matriz_test.sql` con 2 gimnasios y 2 socios: **0 fugas** (escrita, 16 casos; falta ejecutarla).
- [x] Datos semilla mínimos: 1 gimnasio y 2 perfiles de prueba → `supabase/seed/seed.sql`.

## II.4 Login real en la app
> Escrito y verificado (2026-10-11): `flutter analyze` limpio y `flutter test` en verde (25 pruebas).
- [x] `core/errors/` (`Failure`, `Result`) y `core/repositories/auth_repository.dart`.
- [x] `data/repositories/supabase_auth_repository.dart` y `data/providers.dart` (`authRepositoryProvider`, `sesionProvider`).
- [x] Pantallas: `login_screen`, `recuperar_clave_screen`, `nueva_clave_screen` (+ inicio provisional `home_screen`).
- [x] `auth_controller` y `sesionProvider`. *Pendiente:* abrir `nueva_clave` desde el enlace del correo (deep link) → se cablea con la robustez de la Fase VIII.
- [x] Widgets base: `boton_primario`, `boton_secundario`, `campo_texto`; `shared/utils/validadores.dart`.
- [x] Pruebas del repositorio de autenticación (repositorio falso), del controlador, de la pantalla de login y accesibilidad de las pantallas nuevas.

**Criterios de salida:** la app muestra "Conectado a Supabase ✓"; un socio de prueba entra, cierra sesión y recupera su clave por correo; la matriz RLS pasa; esquema completo con migraciones en Git.
**Riesgos:** RLS mal configurada (o se ve todo o no se ve nada) → probar siempre con 2 gimnasios.

---

# FASE III — Catálogos reales y panel admin base
**Semana:** S3 · **Objetivo:** datos del gimnasio cargados y un panel donde el admin ve a sus socios.
**Depende de:** Fase II · **Arquitectura:** §4.9, §7, §15

## III.1 Catálogo de máquinas y ejercicios
- [ ] (tú) Fotos de cada máquina y del equipo libre en `fotos_maquinas/` (de frente, de costado, placa de marca) + `nombres.txt`.
- [ ] (juntos) Identificar el equipo y asignar códigos `GYM-001…GYM-028` y zona.
- [ ] (juntos) Filtrar `hasaneyldrm/exercises-dataset` (datos MIT, instrucciones en español) por el equipo real.
- [ ] (juntos) Cruzar con las plantillas `TPL` del MVP y proponer reemplazos.
- [ ] (juntos) Imágenes con licencia (free-exercise-db / wger) con `media_license` y `media_author`.
- [ ] (tú) Revisar y aprobar la tabla final.
- [ ] `supabase/seed/datos/ejercicios.csv`, `maquinas.csv`.

## III.1 Catálogo de máquinas y ejercicios
> (sin cambios de estado) **BLOQUEADO por insumos externos:** faltan `fotos_maquinas/` y la aprobación del inventario. Se dejaron plantillas `ejercicios_PLANTILLA.csv` y `maquinas_PLANTILLA.csv` en `supabase/seed/datos/` (ver su README). No se declara catálogo real.

## III.2 Catálogo de alimentos
- [~] Alimentos del MVP (14) portados como **demo** idempotente (`supabase/seed/datos/alimentos_demo.sql`), con procedencia y base **por porción** explícita. Los **150–200 de INS 2023** quedan BLOQUEADOS (falta confirmar la fuente/licencia; no se inventan filas).
- [~] Sustitutos: 12 pares del MVP enlazados (solo donde ambos alimentos existen). Despensa (`PANTRY`): pendiente.
- [x] `alimentos_demo.sql` + sustitutos; `planes` ya estaban en `seed.sql`. `ejercicios/maquinas` quedan como plantillas (III.1 bloqueado).

## III.3 Panel admin (Flutter Web)
> Base del panel escrita y probada (2026-10-11): `flutter analyze` limpio, `flutter test` en verde y compila a web.
- [x] `main_admin.dart`, `admin_app` (gate conexión→sesión→rol), `admin_shell` (menú lateral + barra con rol y "salir"), `tema_admin`. *Nota:* la navegación es por estado; `admin_router` (go_router, URLs/favoritos) se pospone a cuando haga falta deep-link.
- [x] Login del admin con **verificación de rol** (`admin_auth_controller` + `perfil_repository`): solo entran owner/admin/coach; a un socio se le cierra la sesión y se le avisa.
- [~] Sección **Socios**: tabla + **búsqueda segura** (no rompe filtros PostgREST) + **paginación en servidor** + **coordinación de concurrencia** (descarta respuestas viejas). Faltan: filtros por estado, **detalle**, **alta** (Edge Function `alta-socio`) y **membresías**.
- [ ] Configuración de ejecución **"Admin (dev)"** para Chrome.
- [x] Paginación de listas (§16.5) — hecha en Socios (`range()` + `count(exact)`).

> **Pendiente ligado a la Fase II:** hasta activar el hook del token en el Dashboard, la lista de socios sale vacía (RLS no tiene `gym_id` en el token). La verificación de rol del login ya funciona porque lee el rol de `profiles`, no del token.

**Criterios de salida:** el catálogo real está cargado en Supabase; el admin entra al panel, da de alta un socio y el socio recibe la invitación; un socio no puede entrar al panel.

---

# FASE IV — App del socio: navegación, inicio, cuestionario y perfil
**Semana:** S4 · **Objetivo:** el socio entra, recorre la app y completa el cuestionario.
**Depende de:** Fases II y III · **Arquitectura:** §6

- [x] `socio_router` con redirecciones y shell de 5 pestañas; retorno QR probado con el router real y repositorios falsos (2026-10-12).
- [x] Pantalla de **membresía vencida**: ícono circular rojo, tarjeta informativa con pasos claros, botón "Ya renové: comprobar", acceso a tarjeta de socio y cerrar sesión (2026-10-21).
- [x] **Inicio**: saludo según hora, tarjeta de entrenamiento, tarjeta de nutrición con kcal y macros, racha + logros mini, acceso rápido (QR, recetas, tarjeta, logros). Rediseño completo (2026-10-21).
- [x] **Consentimiento de datos de salud** antes del cuestionario, con RPC autorizada.
- [x] **Cuestionario de 14 pasos** con guardado parcial, reanudación y validaciones; cierre probado mediante controlador con fallo/reintento y logout durante guardado.
- [x] **Perfil**: avatar, QR de socio, tarjeta de membresía (activa/por vencer/vencida), editar nombre/teléfono, cerrar sesión. Rediseño completo (2026-10-21).
- [ ] Textos en español (`app_es.arb`) y formatos (fechas, kg, kcal).
- [x] Widgets: tarjeta de membresía, hero banner, chips de acción rápida, barra de progreso de kcal, pills de macros, mini-cards de racha/logros, stat cards, exercise detail chips, rest timer circular. Implementados en las pantallas rediseñadas (2026-10-21).
- [x] Pruebas del flujo del cuestionario y navegación de acceso (repositorios falsos y SQLite local; prueba móvil/backend real pendiente).
- [ ] (opcional, con tu aprobación) Pruebas de punta a punta con `flutter-skill`: instalar la herramienta, agregar `flutter_skill` como dependencia **solo en `lib/main_e2e.dart`** (sin tocar `main.dart`) y recorrer login → cuestionario → inicio.
- [ ] Ampliar la auditoría de accesibilidad a cada pantalla nueva (mismas pautas + letra al 200 %).

**Criterios de salida:** un socio nuevo completa el cuestionario, lo cierra a mitad y retoma donde quedó; el perfil persiste tras reiniciar la app.

---

# FASE V — IA de rutinas y nutrición + entrenamiento
**Semana:** S5 · **Objetivo:** la IA genera rutina y dieta reales, y el socio registra sus series.
**Depende de:** Fase IV · **Arquitectura:** §5, §8, §16.6

- [x] ~~(tú) Cuenta y clave de la API de Claude~~ — **DESCARTADO** (23/11/2026: sin IA).
- [x] Portar a Dart los cálculos del MVP con sus pruebas: `MetabolicCalculator`, `Macros`, `WeightKg`, `MemberCode`, `HydrationService`, `ProgressiveOverloadService`, `BarbellPlateCalculator` → `lib/core/domain/` con **24 pruebas portadas** de los tests JS (fórmulas, constantes y redondeos conservados). En verde.
- [x] `generar-rutina` usa solo el motor determinista (`generate_personalized_routine`, con `generate_basic_routine` de respaldo); la rama de IA y su validación se retiraron (23/11/2026).
- [x] ~~Flujo asíncrono de IA~~ — **DESCARTADO** (23/11/2026: sin IA; `ai_generations` queda solo como registro de plantillas).
- [x] Pantallas **Rutinas** (cards por día con icono y color por grupo muscular, racha motivacional), **Día** (ejercicios numerados con chips de sets/reps/descanso, tip de calentamiento), **Sesión** (header de estado, timer circular de descanso, registro peso+reps lado a lado, series registradas con número) y **Récords** (cards con medalla, nombre de ejercicio). Rediseño completo (2026-10-21).
- [ ] Plan de **nutrición** (comidas del día, kcal y macros).
- [x] Base local (Drift) y cola de sincronización: registrar series sin internet; cubierta por pruebas de base en memoria y repositorios.

**Criterios de salida:** al terminar el cuestionario se crea una rutina real (o la plantilla si la IA falla); el socio registra series sin internet y se sincronizan al volver la conexión; todas las pruebas de los cálculos portados pasan.

---

# FASE VI — QR de máquinas, asistencia y nutrición detallada
**Semana:** S6 · **Objetivo:** escanear máquinas, ver su video y marcar asistencia.
**Depende de:** Fases III y V · **Arquitectura:** §10

- [x] Escáner QR (permiso de cámara con su texto de justificación); prueba aislada cubre permiso, cámara, linterna, suspensión y alternativa manual.
- [~] Ficha de máquina con video y acceso a ejercicios de la rutina vigente por QR. Vínculos máquina–ejercicio editables por owner/admin, con control SQL de gimnasio/estado. Videos reales y comprobación de cámara/streaming en teléfono pendientes.
- [ ] Consulta de máquina **sin sesión** (visitante) + invitación a registrarse.
- [ ] **Check-in** con el QR de la entrada (1 cada 3 horas) y check-in manual desde el panel.
- [ ] (tú) Grabar los videos de las máquinas (30–45 s, 720p).
- [ ] Panel: máquinas (alta, edición, video) e **impresión de QR** en hoja A4.
- [ ] Nutrición detallada: detalle de comida y **sustituciones** con recálculo de macros.
- [ ] Deep links: `assetlinks.json` y `apple-app-site-association` en el dominio.

**Criterios de salida:** un QR impreso abre la ficha correcta en la app y, sin app, en la web; los check-ins aparecen en el panel.

---

# FASE VII — Progreso, avisos, retención y eliminación de cuenta
**Semana:** S7 · **Objetivo:** cerrar los módulos del socio y las métricas del gimnasio.
**Depende de:** Fase VI · **Arquitectura:** §4.5, §4.8, §6, §7

- [~] **Progreso**: peso, medidas, historial, gráfico y fotos privadas. Activado en dev y verificado con SQL/HTTP reales (subida, registro idempotente, URL firmada y permisos); falta prueba física.
- [~] **Avisos, eventos y clases**: backend dev activado; publicación, listado, leído y aislamiento verificados con fixtures reales. Falta comprobación visual en dispositivo.
- [~] Panel: crear, editar, programar, archivar y elegir audiencia. Backend dev activado y pruebas SQL/HTTP pasan; falta validación con personal del gimnasio.
- [~] Métricas en SQL **en vivo** (`admin_dashboard`, `member_risk_snapshot`): asistencia, adherencia, llegadas por hora, riesgo y vencimientos. **No** se materializaron ni se programó `pg_cron`: queda para medir con volumen real (Fase VIII / Codex).
- [~] Panel: **dashboard**, **retención** y **asistencia** en una sola sección. Backend dev activado y roles verificados; falta validación humana con datos operativos.
- [ ] (tú) Validar con el dueño las reglas de riesgo de abandono. Son configurables y quedan **pendientes de validación**; solo el rol owner puede validarlas desde el panel.
- [~] **Eliminar cuenta**: desplegada `eliminar-cuenta` v1 con JWT verificado. Ciclo HTTP real con socio desechable: Auth/perfil retirados, fotos en subcarpeta y avatar eliminados, otro gimnasio intacto. Falta prueba física del cierre de sesión del cliente.

**Criterios de salida:** el admin publica un aviso y aparece en la app; el dashboard muestra métricas reales; una cuenta de prueba eliminada no puede volver a entrar y sus fotos ya no existen.
> Actualización 02/11/2026: el usuario autorizó actualizar Supabase. Cinco migraciones y función activadas solo en dev; cinco suites pgTAP y ciclo HTTP real pasan. Fase VII sigue parcial por prueba física y validación del dueño. Ver `ENTREGA_SUPABASE_DEV_2026_11_02.txt`; `ENTREGA_FASE_VII.md` conserva la entrega local anterior.

---

# FASE VIII — Notificaciones, legal, robustez y optimización
**Semana:** S8 · **Objetivo:** app estable, con push y lista legalmente.
**Depende de:** Fase VII · **Arquitectura:** §9, §11, §16

- [x] Proyecto Firebase; `google-services.json` existe localmente y permanece fuera de Git.
- [x] Push en Android: tokens, preferencias, horario silencioso; Edge Function `enviar-push` (FCM HTTP v1) con pruebas locales del worker.
- [ ] Push al publicar un aviso; recordatorios y "plan listo".
- [ ] (tú) Política de privacidad y términos publicados en el dominio; enlazados en la app (pantallas legal y licencias).
- [ ] Inscripción del banco de datos ante la ANPDP (a nombre del gimnasio) — §11.2.
- [~] Estados de carga, error y sin conexión: bloque independiente de entrenamiento/máquinas verificado el 02/11/2026; pendiente la integración y revisión de la fase VII.
- [ ] **Sentry** para errores (sin datos personales).
- [ ] Optimización: arranque diferido de Firebase/Sentry, primera medición contra las metas de §16.1 en un teléfono real.
- [~] QA local y `BUGS.md`: 310 pruebas correctas y compilaciones web de socio/panel en el bloque Codex del 02/11/2026. Pendientes integración VII, beta y dispositivo físico; no se declara QA completo.

**Criterios de salida:** llega un push de prueba al teléfono; las URLs legales están publicadas; 0 bugs críticos; metas de rendimiento medidas en un teléfono real.

---

# FASE IX — Beta y publicación (Google Play → App Store)
**Semana:** S9 (+S10 de colchón) · **Objetivo:** app enviada a las dos tiendas.
**Depende de:** Fase VIII · **Arquitectura:** §12, §13

## IX.1 Preparación
- [ ] (tú) Logo original en 1024×1024 → regenerar ícono y pantalla de carga.
- [ ] Capturas de pantalla y textos de las fichas (es-PE).
- [ ] Proyecto Supabase **`portales-prod`** + `config/prod.json` + migraciones aplicadas.
- [ ] Versión `1.0.0+1`; compilación release con `--obfuscate --split-debug-info`; revisión con `--analyze-size` (< 25 MB).

## IX.2 Google Play
- [ ] Keystore creado y respaldado en 3 lugares; Play App Signing activado.
- [ ] AAB en **pruebas internas**; instalación en un teléfono real.
- [ ] Si la cuenta es personal y nueva: **prueba cerrada** (12 testers durante 14 días) **[verificar]**.
- [ ] Formulario de seguridad de datos, clasificación IARC, permisos, eliminación de cuenta.
- [ ] Beta con 10–15 socios reales durante 2 semanas.
- [ ] Envío a producción con lanzamiento por etapas.

## IX.3 App Store (sin Mac)
- [ ] (tú) Apple Developer Program (US$99/año) y app creada en App Store Connect.
- [ ] Codemagic: API key de App Store Connect, firma automática, build iOS.
- [ ] TestFlight en un iPhone (prestado si hace falta).
- [ ] Etiquetas de privacidad, cuenta demo y notas para el revisor.
- [ ] Envío a revisión; iterar los rechazos (semana 10 de colchón).

**Criterios de salida:** Google Play publicada (o en revisión final); App Store enviada a revisión.

---

# FASE X — Operación y mejora continua (post-lanzamiento)
**Desde el lanzamiento · Objetivo:** sostener la app y hacerla crecer según la propuesta comercial.

## X.1 Operación
- [ ] Monitoreo semanal: errores (Sentry), uso de Supabase (< 70 %), costo de IA, valoraciones en las tiendas.
- [ ] Respaldo nocturno de la base de datos y prueba mensual de restauración.
- [ ] Soporte según el SLA de la propuesta; 4 h de mejoras al mes.
- [ ] Revisión anual: renovación de Apple, dominio y nivel de API exigido por Google.

## X.2 Versión 1.1
- [ ] Ranking y gamificación (con consentimiento).
- [ ] Referidos.
- [ ] Lectura de **códigos de barras** de alimentos (Open Food Facts).
- [ ] GIFs de ejercicios (solo con permiso escrito de Gym visual — §15.3).

## X.3 Versión 2
- [ ] Pagos de membresías dentro de la app.
- [ ] Reserva de cupos en clases.
- [ ] Integración con relojes (Health Connect / Apple Health).
- [ ] **Segundo gimnasio** (multi-tenant ya preparado): alta del gimnasio, catálogo y marca propios.


### Ajuste transversal de vistas móviles — 2026-10-13
- Interfaz adaptada a las referencias visuales del usuario; controles conectados a los flujos existentes.
- QR del perfil: identificador de gimnasio/código del socio; no autorización de entrada.
- Selector de fecha en alimentación: vista del plan diario vigente; no historial de comidas.
- Fotografías locales optimizadas, sin nuevas dependencias ni cambios de backend.
- La fidelidad exacta de fotografías requiere recuperar los adjuntos originales desaparecidos. Esta revisión de UI no completa ni despliega por sí sola las fases pendientes de backend.

**Fotos de todas las recetas (2026-10-13):** las 50 recetas de `supabase/seed/nutrition/recipes.json` tienen una fotografía ilustrativa propia incluida en `portales_gym/assets/images/recipes/`. Asociación exacta por ID (y nombre exacto para datos anteriores), sin la heurística pollo/arroz. RecipePhoto/Card se reutiliza en plan, recetario, preparación y sustituciones; lista del catálogo perezosa para evitar decodificar 50 fotos al abrir. JPEG de 900 px, 5.4 MiB en total. Recipe admite `image_url` HTTPS cuando lo entregue la API, con respaldo local para recetas conocidas y estado Foto pendiente para recetas nuevas sin imagen; no se cambió ni desplegó el esquema remoto. Nuevas recetas requieren foto y asociación en RecipePhotoCatalog; no se inventa una foto de otro plato. Prompts y procedencia ImageGen: `RECURSOS_FOTOGRAFICOS_RECETAS.json`. Cantidades, instrucciones, fuentes y permisos nutricionales conservados.

**Corrección de acceso y bienvenida (2026-10-13):** usuario reportó un error transitorio tras login y PGRST202 al aceptar consentimiento. Se confirmó login/lectura de perfil/membresía/gimnasio mediante API real. Con autorización explícita se aplicó SOLO `20261012000100_member_workflow.sql` en dev qvfjbrertdkamahnxugt, desde copia aislada con dry-run que excluye las demás migraciones pendientes. Verificación en Postgres remoto dentro de BEGIN/ROLLBACK: consentimiento e idempotencia, guardar/leer borrador, completar cuestionario válido, rechazar respuestas inválidas y otra identidad, negar escritura directa de flags y ejecución anónima. Pruebas HTTP negativas ahora devuelven 403/42501 en lugar de 404/PGRST202. No se completaron respuestas del usuario ni se aceptó su consentimiento fuera de la transacción de prueba. Las otras migraciones siguen pendientes de autorización/despliegue; no se declara habilitada toda la nutrición/rutinas remotas. Cuenta en carga: no muestra el error anterior mientras recarga o identifica la sesión; reintentos explícitos para contexto. Vista de error con márgenes/desplazamiento en letra grande. Bienvenida usa atleta local y texto sobre fondo, sin el bloque grande. Sin dependencias nuevas ni cambios de SDK.

**APK ligero (2026-10-13):** distribución por arquitectura con scripts/build_android_ligero.ps1 (ARM64 y ARM32, sin motor x86 de emulador dentro del APK móvil). Las 57 fotos utilizadas pasan a WebP, máximo 720 px de ancho, calidad 82; de 7,162,634 a 3,531,760 bytes. Mantiene las 50 fotos de recetas offline, cámara/QR, SQLite, vídeo y PDF. Eliminados WelcomeBackground y GymPhotoCard sin referencias y la foto antigua meal-chicken sin uso. Servicios de dominio usados por tests se conservan; el compilador ya excluye el Dart inalcanzable del APK. Sin dependencias nuevas ni cambios de SDK. Primer build ligero: ARM64 34.4 MiB, ARM32 30.5 MiB frente al universal anterior 87.6 MiB. Los APKs son de desarrollo con firma de pruebas existente.

**Comidas operativas y cuestionario renovado (verificación final 2026-10-14):** autorización explícita del usuario para plan de 11 migraciones y catálogo en Supabase dev. Aplicadas 20261012000200/00300/00400/00500/00800/01000/01100/01200/01400/01500/01700, sin desplegar otras migraciones ni IA/Edge. Importado catálogo INS/50 recetas existente. Pruebas Postgres reales con BEGIN/ROLLBACK: generación y lectura de cuatro comidas/rutina, validación, bloqueo de otra identidad, grants y catálogo. API autenticada de Diego: perfil ya completado y consentido, lectura del plan HTTP 200 con cuatro comidas y catálogo HTTP 200 con 50 recetas; no respuestas inventadas ni reset permanente de su cuestionario. Cliente: consultas nutricionales limitadas a 12 s, errores de configuración/autorización diferenciados de red, sin usar caché ante rechazo explícito, reintentos manuales. Cuestionario: 14 preguntas con cabecera/progreso, tarjetas seleccionables y descripciones, campos con iconos, pie fijo y adaptación al teclado/letra grande. Guardado y validación existentes; paso final muestra resultados reales de creación de rutina/comidas y conserva el error cuando un plan no se genera. El contexto de socio se refresca al elegir Ir al inicio, permitiendo leer el cierre. Galería de capturas con respuestas de ejemplo en outputs/cuestionario-renovado/index.html.


### Ampliación autorizada: perfil y nutrición V2 (2026-10-14)
- [x] Cálculo puro exacto, actividad, ajustes fijos, unidades, mínimos y pruebas manuales/propiedades.
- [x] Formulario visual, calendario 1–7/horarios, borrador, revisión desde Perfil y peso con tendencia.
- [x] 50 recetas conservadas, filtros, fotos WebP/miniaturas, favoritas y caché por cuenta/gimnasio.
- [x] Despensa estricta, exclusiones, semana entrenamiento/descanso, recuperación, sustituciones y compras.
- [x] API PostgREST paginada/detalle y escritura owner/admin por gimnasio; pruebas negativas.
- [x] Verificación local analyze/tests y PGlite con dependencias dev.
- [x] Aplicar las 3 migraciones V2 a Supabase dev con autorización específica y comprobar integración real (2026-10-14).
- [ ] Prueba en Android físico; iOS pendiente de Mac/Xcode/firma.


**Activación V2 y reinicio solicitado de Diego (2026-10-14):** autorización explícita «hazlo y resetea la cuenta de Diego Mamani para ver el formulario». Aplicadas exclusivamente las tres migraciones 20261014000100/00200/00300 a qvfjbrertdkamahnxugt con copia aislada, hashes verificados y dry-run; sin producción ni otras migraciones. Pruebas pgTAP reales dentro de BEGIN/ROLLBACK pasan visual_nutrition_v2_test y recipe_api_v2_test: cálculo, siete menús, descanso, recuperación, peso, despensa, RLS, CRUD, filtros y bloqueo de otro gimnasio/coach. API autenticada: login 200, catálogo 200 con 50 recetas. Reinicio limitado a Diego Mamani Quispe (diego@portales.test): onboarding_done=false y borrador vacío paso 0; se mantienen Auth/contraseña, consentimiento, membresías, respuestas anteriores hasta nueva confirmación y demás datos. Cliente detecta reversión de perfil completado a pendiente o borrador local finalizado y descarta solo el formulario/cola antiguos y caché nutricional; no borra entrenamientos ni favoritos. Pruebas verifican conservación de borradores incompletos y aislamiento de otros usuarios.

### Ampliación autorizada: 250 recetas (2026-10-14)
- [x] 250 IDs/nombres/composiciones distintos; 1272 ingredientes con cantidades, estados de pesado e instrucciones completas.
- [x] Auditoría Decimal independiente y CSV con base INS/aportes; totales por porción, sin confundirlos con valores por 100 g.
- [x] 250 fotografías ilustrativas propias y 250 miniaturas WebP, asociación por ID y revisión visual de las 13 hojas; corregidos ocho batidos con frutos secos ajenos a su receta.
- [x] Gramos visibles a 0.01 g y kcal a 0.01: suma de aportes en centésimas enteras, porciones ajustadas y compra coherentes.
- [x] Selector limitado a 16 candidatos/comida, conservando filtros/despensa/alergias/descanso y rechazo de energía cero; PGlite con aserciones en 11 archivos.
- [x] Activar únicamente migración 004 y catálogo filtrado en dev con autorización expresa; auditoría remota, pgTAP real e HTTP autenticado con 250 recetas pasan.
- [x] Verificación Flutter final: analyze sin incidencias y 223 tests; APKs ARM64/ARM32 con 250 fotos y 250 miniaturas, firma anterior válida.
- [ ] Comprobación por el usuario en teléfono físico.

### Siguiente encargo del usuario: asistencia y tarjeta de socio
- [ ] Vista de días asistidos y racha con mensajes positivos, basada en asistencia real.
- [ ] Renovar tarjeta de socio con la misma identidad visual de la app y datos reales.

### Recetario de 1.200 (2026-10-26)
- [x] 950 formulaciones adicionales con conjuntos de ingredientes distintos, conservando las 250 iniciales; 7.564 filas de ingredientes.
- [x] Auditoría Decimal de kcal/P/C/G de las 1.200 y cotejo de los 60 alimentos INS usados con la fuente.
- [x] 21 fotos reales con licencia compartidas por familia, aviso y créditos; 250 originales preservadas. Sin nueva generación IA.
- [x] Paginación 24×50, concurrencia máxima cuatro, sesión y catálogo íntegro; presentación diferida y pruebas de fotos/accesibilidad 100/200%.
- [x] Publicación exclusiva de datos dev en lotes de borradores y activación atómica; SQL real con rollback y API autenticada 1200/31 detalles pasan. Sin nuevas migraciones ni cambios en miembros/planes.
- [x] Analyze sin incidencias y 261 tests actuales; release ARM64/ARM32 compilado, fotos/miniaturas y firma de actualización verificados. Informe/APKs entregados; instalación física pendiente del usuario.


### Bloque independiente de fase VIII — Codex, 02/11/2026

- Rama `feat/fase-viii-codex`, base `8b41cb5`, worktree propio. Sin modificar los cambios previos del directorio original.
- Autenticación limitada en transporte a 15 s, incluidos encabezados y cuerpo: una respuesta tardía no crea una sesión tras mostrar el error. Las demás peticiones conservan su transmisión en streaming.
- Entrenamiento: consultas con límite de espera, sin caché ante rechazo explícito, validación antes de guardar, caché/cola nuevas por socio y gimnasio y conservación de las series antiguas pendientes.
- Reinicio del formulario de series al cambiar de cuenta/contexto, reintentos explícitos en vistas críticas y sincronización al volver del segundo plano.
- Verificación: script Windows completo con análisis limpio y 310 pruebas; web release de socio y panel compiladas. Auditoría de las 1.200 fotos y sus miniaturas correcta. Detalle en `ENTREGA_FASE_VIII_CODEX.txt` y `BUGS.md`.
- Firebase y dominio no existen todavía, confirmado por el usuario. Push real, URLs legales publicadas, Sentry, medición física y publicación siguen pendientes. No se cierra la fase VIII.
- Se inició revisión independiente de la entrega de Claude de la fase VII; sus migraciones y borrado de cuentas no se han desplegado.

### Integración VII/VIII y preparación IX — 02/11/2026

- [~] VII implementada e integrada tras revisión R1–R4, con cinco migraciones y
  función Edge locales. Progreso/fotos, avisos, dashboard y eliminación necesitan
  activación y pruebas reales de desarrollo; no se marcan cerrados.
- [x] Bloque VIII local de aislamiento, límites de autenticación/red, reintentos,
  caché validada y sincronización al reanudar; 367 pruebas Flutter y análisis limpio.
- [x] Preparación IX local: preflight (10 pruebas), manifiesto, protección de firma,
  borradores de ficha/datos, protocolo beta y flujos manuales sin publicación.
- [ ] Ejecución de esos flujos en nube, firma de tiendas, iOS real y prueba física.
- [ ] Firebase, Sentry y dominio/legal publicados. Usuario confirmó que no existen.

Las fases completas siguen abiertas. Ver ENTREGA_INTEGRACION_LOCAL_2026_11_02.txt.

### Continuación local VIII — licencias (02/11/2026)
- [x] Acceso a las licencias desde bienvenida, perfil y panel, también sin sesión/red.
- [x] Textos originales OFL y registro compartido de fuentes, diferido hasta abrir la vista.
- [x] Cuatro pruebas nuevas: textos completos, inicialización/configuración/red al 200 % y límites de rutas públicas. Batería completa: 371 PASS, análisis limpio.
- Las políticas publicadas, Firebase/Sentry, backend VII, dispositivos físicos y tiendas siguen pendientes. Esta entrega no sustituye políticas ni cierra la fase VIII.

### Continuación local IX — auditoría Android (02/11/2026)
- [x] Herramienta portable de firma real, identidad/versión/ABI, CRC/medios/fuentes y estabilidad del artefacto; 36 pruebas Python pasan.
- [x] Revisión de Codex, corrección R1 de Claude y ejecución contra ARM64/ARM32 reales: dev aprobado y producción rechazada por firma de pruebas.
- [x] Pruebas añadidas al workflow manual. Sin ejecutar CI en nube, sin publicar ni crear claves.
- La fase IX sigue abierta: firma de tienda, políticas/dominio, servicios, iOS y dispositivos reales pendientes.

### Continuación VIII y preparación IX — 08/11/2026

- [x] Preferencias de notificaciones, días, horas y horario silencioso; guardado confirmado por servidor y activación explícita del permiso.
- [x] Cola/worker HTTP v1, controles de acceso y pruebas; migración 20261102000600 y enviar-push desplegadas en desarrollo, sin Firebase activo.
- [x] Pantalla de privacidad/ayuda accesible sin sesión y eliminación sin exigir consentimiento, cuestionario o membresía vigente.
- [x] Integración Sentry mínima opcional, diferida y sin contenido personal; Firebase nativo con auto-inicio desactivado.
- [x] CI incluye pruebas push; preflight impide incluir credenciales exclusivas de servidor en la app.
- [ ] Firebase/APNs y Sentry reales, políticas definitivas publicadas, pruebas físicas y medición de rendimiento.
- [ ] Firma/cuentas de tiendas, iOS/TestFlight y beta real. Las fases VIII y IX no están cerradas por estos pendientes externos.

### Revisión visual y entrenamiento — 09/11/2026
- [x] Inicio negro/amarillo Portales con ocho tarjetas, fotografías propias comprimidas, menú y avisos reales.
- [x] Rutinas y detalle con fotografías reales de equipos, músculos, guía y seis demostraciones 3D locales existentes.
- [x] Asociación conservadora máquina–ejercicio, protección ante fallos de lectura y conservación de series al volver entre ejercicios.
- [x] Importación local privada de opciones Firebase Android desde el archivo facilitado; sin dependencia nueva.
- [ ] Configurar credencial FCM del servidor y probar recepción física. Este JSON no configura iOS ni tiendas.
- [ ] Confirmar PORTALES-002/004, continuar inventario y revisión de técnica por el entrenador.

### Optimización conservando funciones y calidad — 09/11/2026
- [x] Medición del APK por grupos y comprobación de duplicados reales.
- [x] Un original offline por receta, decodificación acotada en listas/detalle y eliminación de miniaturas redundantes del paquete.
- [x] Excluir posters sin uso y retirar sus propiedades Dart; conservar fotos reales, vídeos y fuentes.
- [x] Compresión PNG nativa sin pérdida comprobada por píxeles y metadatos.
- [x] Un filtro/favoritos por pasada y búsqueda vacía sin normalización redundante.
- [ ] Medición de fluidez, arranque y memoria en un teléfono físico de gama baja.

### Progreso y distribución semanal — 10/11/2026
- [x] Semana de siete días con imágenes anatómicas, colores de entrenamiento/recuperación y acceso al día real; respeta frecuencia y horario del socio.
- [x] Mantener IDs/ejercicios de las rutinas existentes, mostrar horario sugerido cuando falte y acceder a revisión del formulario desde Editar plan.
- [x] Progreso con racha real, total/mes de sesiones terminadas mediante HEAD exacto y fechas del gimnasio, gráfica/peso/meta y cálculo de avance para ganar o perder peso.
- [x] Registrar peso, medidas y fotos privadas con los flujos existentes; accesos a calendario, logros, récords e historial.
- [x] Meta persistida con controles de usuario/gimnasio y respuestas conservadas; cifras offline identificadas, errores recuperables y texto al 200 %.
- [ ] Comprobar estas vistas e instalación en teléfono físico con datos reales del gimnasio.

### Rediseño visual — Fase 9 Registrar (29/11/2026)

- [x] El botón central **+** abre un centro Registrar accesible con entrenamiento, peso, medidas, foto de progreso y comida, más el check-in existente.
- [x] Cada acción reutiliza el flujo real ya disponible; foto conserva la fecha del día y no se agregan tablas, migraciones ni dependencias.

### Fluidez y protección de sesiones — 10/11/2026
- [x] Índice de búsqueda reutilizable por catálogo, conserva filtros y orden diverso; búsqueda de 200 ms con borrado inmediato, contador y limpieza de filtros.
- [x] Descanso aislado: el tick no reconstruye fotos, vídeo, campos ni series. Anillo según duración real, pausa en rutas ocultas/segundo plano y recuperación por fecha límite.
- [x] Reintentos compartidos del formulario y entrenamiento solo en primer plano, sin solapamiento y con liberación de temporizadores/observadores.
- [x] Fallo al cargar sesión bloquea escrituras; registrar/terminar relee la versión actual y conserva series y fecha de cierre de otras pantallas.
- [ ] Medir FPS, arranque y memoria en un teléfono físico de gama baja; el benchmark local no sustituye esa medición.

### Base de entrenamiento y alimentación — 12/11/2026
- [x] Contrastar reglas vigentes con fuentes primarias; documentar evidencia, políticas del producto y límites del modelo.
- [x] Actividad de todo el día confirmada explícitamente, independiente de la frecuencia del gimnasio y sin reiniciar respuestas.
- [x] Respaldo introductorio con reparto adaptado, recuperación y conservación del plan del entrenador; sin cargas inventadas.
- [x] Enviar zonas/músculos del catálogo; revisar frecuencia, series previstas y recuperación sobre el calendario real o identificarlo como sugerido.
- [x] Excluir movilidad del recuento de fuerza y mostrar carencias del catálogo sin certificar cobertura muscular completa.
- [x] Comparar nutrientes previstos con metas, porciones y extras; guardia nutricional cuando el límite impide un déficit estimado.
- [x] Guardias IA de inventario operativo, cobertura, volumen y conservación del plan del entrenador; excluir plantillas de su cuota.
- [ ] Revisión profesional de rutinas completas por patrones/objetivos, cargas/progresión individuales y menús más allá de macronutrientes.
- [ ] Completar inventario operativo y revisar técnica de las demostraciones; prueba física en teléfono. Esta revisión no cierra esos pendientes.

### Vistas de comidas según referencia — 14/11/2026
- [x] Paleta negra y amarilla compartida por plan, recetario, preparación, detalle de comidas y despensa; tarjetas y compras coherentes.
- [x] Una preparación reutilizable para todas las recetas, con foto propia, dificultad, tiempo, porción, energía/macros, etiquetas y metas existentes.
- [x] Ingredientes ilustrados y consulta de composición por 100 g sin perder estados de pesado, gramos, fuentes ni extras personales.
- [x] Pasos numerados e ilustrados, distribución por ancho/texto y enlace funcional a tablas INS.
- [x] Favoritos existentes y copia de receta con cantidades de la porción indicada; catálogo perezoso adaptable y filtros conservados.
- [x] Verificación visual a 390 px, 320 px/texto 200 % y 1080 px; análisis limpio y 469 pruebas Flutter completas.
- [ ] Prueba de instalación y navegación del nuevo diseño en teléfono físico.

### Segunda optimización — 15/11/2026

- [x] Medir APK por grupos y comprimir ambos atlas sin pérdida de resolución ni RGBA; conservar PNG fuera del paquete.
- [x] Eliminar regex repetidas de ilustraciones, normalizar despensa una vez por catálogo y reutilizar búsqueda de extras entre reconstrucciones.
- [x] Diferir lista de compras hasta su apertura, conservando cantidades, selección y estados de pesado.
- [x] Comparar resultados con la versión anterior: 8.689 nombres y 192 búsquedas; medir ambas implementaciones en Dart AOT sobre Windows.
- [x] Análisis limpio, 471 pruebas, cinco capturas y auditoría nativa de ARM64/ARM32; todas las fotos/vídeos anteriores conservados.
- [ ] Medir memoria, arranque y fotogramas en modo profile sobre celular físico.

### Plan de mejoras — auditoría Android/iOS y seguridad (15/11/2026)
P0 — desbloquear el lanzamiento
- [ ] Primera compilación iOS en Codemagic (sin Podfile versionado; confirmar iOS mínimo del escáner QR). Requiere cuentas Apple Developer y Codemagic.
- [ ] Firebase iOS: `GoogleService-Info.plist`, llave APNs y credencial FCM del servidor; sin esto no hay push real.
- [ ] Prueba física Android + iPhone: QR, cámara, vídeos, push, modo avión, reanudación.
- [ ] Firma de producción: keystore de subida Android y `aps-environment=production`.
P1 — seguridad y robustez
- [x] Restringir CORS de las Edge Functions a los dominios del panel/app (hoy `*`). Hecho: variable `ALLOWED_ORIGIN`; falta definirla con el dominio real al desplegar.
- [ ] pgTAP contra Supabase real en el CI (hoy solo PGlite).
- [x] Revisión a fondo de `alta-socio` / `reserve_member_invitation` (permisos del actor, reservas huérfanas). Revisado: sin fallo de autorización; queda abierta la reserva `reserved` sin caducidad si la Edge cae antes de llamar a Auth.
- [x] Rate limit en `alta-socio` y `machine_by_qr`.
- [ ] Actualizar las 40 dependencias atrasadas por tandas (requiere autorización expresa).
- [ ] Sentry con DSN real en producción.
P2 — calidad
- [x] Decidir qué versionar de `work/`, `art_sources/` y atlas; commit de lo pendiente.
- [x] Mover el historial de entregas de `CONTEXTO.md` a `docs/historial/`.
- [ ] Evaluar descarga bajo demanda de fotos de recetas (APK ~96 MiB por ABI).
- [ ] Pruebas `integration_test` del flujo QR → login → consentimiento → cuestionario.
- [ ] Unificar ID de paquete Android/iOS antes de registrarlos en tiendas.
P3 — producto
- [x] Foto de progreso con cámara (botón «Tomar foto» con `image_picker`, dependencia autorizada el 15/11; falta probar permisos en teléfono real).
- [ ] Cerrar inventario de máquinas y filtrar catálogo IA por equipos aprobados.
- [ ] Medir arranque/fluidez en gama baja real.
- [x] Bloquear o soportar orientación horizontal también en Android.
Hecho en esta auditoría: [x] entitlements de push y `remote-notification` en iOS; [x] iPhone solo vertical; [x] `allowBackup=false` en Android; [x] prueba de validación de rutinas en el CI.


### Continuación funcional y escáner QR — 17/11/2026

- [x] Encuadre QR, enfoque, linterna y cambio de cámara disponibles según hardware; alternativa manual accesible.
- [x] Lectura solo de QR, selección de destino válido entre varios códigos y protección frente a aperturas duplicadas.
- [x] Cámara serializada y liberada al ocultarse/cerrarse; permiso denegado con recuperación explícita, sin solicitudes repetidas.
- [x] Análisis limpio, 492 pruebas Flutter; flujo QR de login/formulario conservado y texto al 200 %.
- [x] Adaptador local SQL `has_column` con prueba negativa y paso en CI manual; 49 migraciones y 25 suites PGlite pasan.
- [x] APK ARM64 y ARM32 del 17/11 compilados y auditados; 1.242 recursos anteriores idénticos y firma compatible con las entregas locales.
- [ ] Comprobación física de QR, cámara y reanudación; pgTAP real y activación remota de la migración de esfuerzo siguen pendientes.


### Biblioteca y registro unificado — 18/11/2026

- [x] Biblioteca permanente desde Entreno, con y sin rutina; 26 entradas exactas del MVP y variantes de gemelos separadas.
- [x] Búsqueda por nombres/músculos/equipo, filtros por zona y fichas locales con técnica y fuentes verificadas.
- [x] Vincular únicamente la demostración compatible del press de hombros en máquina; conservar como pendientes las variantes sin vídeo verificado.
- [x] Compartir validación/payload de series y selector de esfuerzo entre ficha y sesión, conservando borradores, bloqueos y límites.
- [x] Análisis sin incidencias, 506 pruebas completas y revisión visual de biblioteca/fichas a 320 px y texto al 200 %.
- [ ] Persistencia remota del esfuerzo: activar migración existente en un entorno autorizado y comprobar datos reales.
- [ ] APK actualizado y validación física de este bloque; las entregas del 17/11 conservan su contenido original.


### Propuesta según estado físico y equipo — 18/11/2026

- [x] Integrar referencias de pesas, martillo/curls, jalones, remos y abdomen con las seis máquinas fotografiadas, sin adivinar los dos tipos provisionales.
- [x] Estado actual y tiempo por sesión en el formulario, separados de la experiencia; compatibilidad conservadora con respuestas antiguas.
- [x] Ajustar dosis y complejidad por objetivo, nivel, retorno/inicio y tiempo; nunca inventar kilos por peso corporal.
- [x] Equipo operativo, disponibilidad de mancuernas/poleas confirmada por el usuario, firma de cambios y reimportación que respeta mantenimiento y datos del personal.
- [x] Generación determinista sin proveedor externo, aislamiento entre socios/gimnasios, idempotencia y conservación transaccional de la propuesta anterior.
- [x] Explicación y notas en la app, actualización explícita y acceso a la ficha compatible; preservar planes del entrenador y revisión ante limitaciones.
- [x] Análisis limpio, 514 pruebas Flutter, 51 migraciones/26 suites PGlite, 45 perfiles de dosis y frecuencias 1–7 verificados localmente.
- [x] Activadas las tres migraciones del plan en el proyecto vinculado de producción, con autorización expresa; nueve aserciones pgTAP reales y comprobación HTTP de autorización.
- [x] Habilitadas 001/003/005/006 tras confirmación expresa del usuario; 002/004 permanecen pendientes de identificación. Preservadas cuentas, respuestas, rutinas y recetas existentes.
- [x] APK actualizado ARM64/ARM32 del 18/11 compilado y auditado; fuentes y recursos verificados, firma compatible.
- [ ] Validación en celular físico y revisión operativa por entrenador.


### Entrega APK — 18/11/2026

- [x] Compilación de prueba con contador 20261118; ARM64 y ARM32 separados, sin sobrescribir entregas anteriores.
- [x] Auditoría nativa, firma, versión, binario nuevo y conservación exacta de los recursos existentes.
- [x] Guía breve de instalación y recorrido de pruebas en `release/PRUEBA_APK_2026_11_18.md`.
- [ ] Prueba del usuario en un teléfono físico.


### Distribución de entrenamiento y récords — 23/11/2026

- [x] Récords personales solo con series de trabajo; recálculo de récords existentes (`20261123000100`, prueba `personal_records_test.sql`).
- [x] Principiantes y retorno: máximo 4 días de fuerza; días extra de movilidad y recuperación.
- [x] Objetivo músculo (no cauteloso): segundo ejercicio de empuje en días de Torso y Empuje (~10 series semanales de pecho).
- [x] Ejercicios por sesión según tiempo (30→5, 45→6, 60→7, 75→8) con tope de 24 series por día.
- [x] Grasa y salud: indicación de 150 min semanales de cardio en el resumen (`20261123000200`, prueba `training_distribution_test.sql`). 30 suites PGlite en verde.
- [ ] Aplicar ambas migraciones en Supabase y validar con el entrenador.
- [ ] Evaluar método 3/7 y superseries antagonistas como técnicas opcionales (requiere descanso por serie en la app).

### Velocidad de Comidas — 23/11/2026

- [x] La semana guardada se valida con 4 búsquedas de recetas (una por tipo de comida) en vez de 28; mismas condiciones de validez y 4–7× más rápido en PGlite (`20261123000300`, prueba `weekly_nutrition_cache_test.sql`). 31 suites PGlite en verde.
- [x] La app muestra al instante el plan guardado en el teléfono y lo actualiza por detrás; si el servidor falla, conserva el visible (`cachedPlan`, prueba `nutrition_cached_plan_test.dart`).
- [ ] Ejecutar `scripts/verificar.ps1` (este entorno no tiene Flutter) y aplicar la migración en Supabase.
- [ ] Medir la apertura real en un teléfono físico contra Supabase.

### Variedad de comidas — 23/11/2026

- [x] Hechos de proteína/carbohidrato principal por familia de alimento INS (vista materializada que se refresca antes de armar la semana) y selector semanal v3 (`20261123200000`, `20261123200001`).
- [x] Catálogo reproducible de cenas ligeras: 203 recetas marcadas `cena_ligera` desde `scripts/build_nutrition_seed.py`; auditoría del catálogo en verde.
- [x] Reglas: receta sin repetir en la semana; carbohidrato base distinto en el día y máx. 4 por semana; proteína máx. 2 por día y 6 por semana; almuerzo y cena con proteína distinta; base de desayuno y de snack máx. 2 por semana. Si el catálogo no alcanza, se relaja en orden y se registra en `variety_relaxed`.
- [x] Prueba `weekly_variety_test.sql` (6 perfiles, oráculo independiente; falla con la clasificación por código) y `scripts/bench_weekly_nutrition.mjs`.
- [x] Benchmark en PGlite contra main, misma corrida: quinua 12→4, pollo 10→6 (omnívoro 3 días), 7/7 cenas ligeras, más proteínas distintas; armado de la semana más rápido en los 5 perfiles (p. ej. 17,7→7,7 s).
- [ ] Error medio de macros: 4 de 5 perfiles dentro del +10 % frente a main; alergia maní+leche queda en 15,6 % frente a 12,7 % (catálogo muy restringido). Validar con nutricionista.
- [ ] Ejecutar `scripts/verificar.ps1` y aplicar las migraciones en Supabase.

### Batidos con proteína — 24–25/11/2026

- [x] 55 recetas con proteína en polvo (whey ISO 90 y soya INS) leídas de `docs/recetas_batidos_proteina.md`: 18 reemplazan almuerzo o cena, 12 snacks, 15 postres y 10 desayunos (`20261124000100`). Catálogo: 1255 recetas.
- [x] Solo se eligen a mano: el plan base y la semana automática no ponen suplementos; máximo un batido de reemplazo por día; alergias, dieta y despensa siguen filtrando (prueba `protein_shake_replacements_test.sql`, 8 mutaciones detectadas).
- [x] 55 fotos originales con sus miniaturas y registro en `RECURSOS_FOTOGRAFICOS_RECETAS.json`.
- [ ] Regenerar 4 fotos: 13 (falta almendra), 18 (falta maní), 48 (3 galletas) y 34 (linaza).
- [ ] Revisión de la ficha por nutricionista.

### Revisión de bugs y lentitud — 27–28/11/2026

- [x] Bugs con prueba (`20261127000100`, `20261128200000`, `review_fixes_test.sql`, `retention_and_qr_test.sql`): la despensa ya no esconde la rutina; renovar antes de vencer no corta el acceso; reprogramar para hoy funciona de noche; el peso se guarda aunque el plan no se rehaga; no se sugieren suplementos; "Mis récords" muestra el ejercicio; riesgo de socios nuevos; QR únicos por gimnasio; texto `ENTRADA-<slug>`; "Comenzar otra sesión" en el detalle del ejercicio; mensajes de membresía vencida; un entrenamiento rechazado no bloquea la cola; orden de Inicio por cuenta.
- [x] Lentitud: alternativas de comida de 12 en 12; repositorios que no recargan todas las pestañas; zonas horarias una vez; Recetario con lo guardado primero y 3 consultas en vez de 26; con datos guardados se esperan 3–4 s en vez de 8–12; historial de 90 días.
- [x] Límites: 100 altas por hora por empleado, 120 consultas QR por minuto por IP y mensaje real del alta en el panel.
- [x] Migraciones de noviembre unidas en `20261123000100_mejoras_noviembre.sql` y aplicadas en Supabase (28/11). Falta desplegar `alta-socio` y `eliminar-cuenta`.
- [ ] Prueba con sesión iniciada en un teléfono real.

### Preparación para producción — 28/11/2026

- [x] Todo integrado en `main` (carpeta única); PATH de Flutter corregido; `dart format` en todo el código.
- [x] Codex: velocidad de Comidas (2× al abrir), avisos por socio y Logros con caché; revisado y corregido (plan base, logros por antigüedad, regla de riesgo única, pruebas de comportamiento).
- [x] Endurecimiento (`20261128300000`, `production_hardening_test.sql`): RLS en las tablas nuevas y guarda global para todas; selector de recetas interno; borrado en cascada; check-in idempotente; avisos programados >30 días y republicados; reprogramar exige membresía; eliminación borra el estado de logros. Push: reserva de 300 s y token por envío.
- [x] App: atrás de Android vuelve a Inicio; la bienvenida no pide "Entrar" con sesión; mensaje sin alternativas; panel admin con fin de membresía recalculado, renovación sin cortar y horas locales.
- [x] Modo demo (`test/demo/demo_main.dart`), guía `docs/PRODUCCION.md` y borradores legales `web/legal/`.
- [ ] (tú) Decisiones, Supabase prod, keystore, páginas legales publicadas y Play Console (ver `docs/PRODUCCION.md`).
- [x] Push antes de activarse: un 403 de configuración se reintenta en 1 h con token nuevo; cerrar sesión borra el token del servidor primero; al volver a la app no repite la red si registró hace <12 h. Pruebas de funciones con Node 24 (`--experimental-strip-types`).
- [x] QR de entrada que cambia cada 5 min, activable por gimnasio (`20261128400000`, `rotating_entrance_code_test.sql`, pantalla de recepción en el panel).
- [x] Recorrido en emulador (modo demo): navegación, letra al 200 %, plural del recetario.
- [x] Cuestionario recorrido completo en emulador: cada paso empieza arriba; campo de lesiones legible; "Prefiero evitar" separado de "Tengo alergia a"; resumen con nombres legibles; lista de alimentos vacía con reintento; sin aviso de borrador al terminar.
- [x] Fotos de progreso firmadas en una sola petición (antes una por foto, hasta 60); calendario de entrenamiento desde hace 2 semanas y máximo 120 sesiones.
- [x] Catálogo cargado en Supabase (1255 recetas, 55 con batido) y avisos del asesor corregidos (`20261128500000`: search_path en 7 funciones, 9 reglas sin recalcular por fila).
- [x] Peso: fotos de recetas a 480 px (de 51,5 a 19,4 MB); APK arm64 de 92 a 60 MB, todo sin internet.
- [x] Eliminaciones de cuenta a medias: `eliminar-cuenta` con `{action:'resume'}` (solo service_role) las termina; falta programarla en Supabase (ver `docs/PRODUCCION.md` §2.5).

### Rediseño UI/UX — Fase 6: Logros

- [x] Pantalla de Logros renovada: bloque de nivel derivado de insignias reales, cuadrícula accesible de 3 columnas y hoja de detalle con condición y fecha cuando existe; se conserva `refresh_my_achievements` como única fuente de estado.

### Auditoría 30/11/2026 — correcciones inmediatas (`docs/AUDITORIA_2026-11-30.md`)

- [x] Nutrición segura (`20261130000100`): IMC bajo pide revisión; obesidad con peso ajustado; grasa ≥ 25 % de la energía; carbohidratos ≥ 130 g.
- [x] Lesiones con "Sí/No" (`20261130000200`), contador "Paso X de Y" real y salida del cuestionario.
- [x] Progresión: salto por equipo (mancuerna 2, barra/cable 2,5, máquina 5 kg), sube tras una sesión completa sin "Al límite", baja ~10 % tras dos sesiones con repeticiones faltantes; el peso se precarga con la última serie ("Última vez: X kg × Y").
- [x] Corregir o borrar series y abandonar la sesión en curso (`20261130000300_workout_edits.sql`, `workout_edits_test.sql`): los récords se recalculan; una sesión terminada no cambia.
- [x] Confirmación antes de "Actualizar mi plan" y antes de cambiar una receta.
- [x] Aplicadas en Supabase `20261129000100…300` y `20261130000100…300` (30/11).
- [x] Límite de socios subido a 15 s (`20261201000100`, aplicado el 01/12): armar la semana tarda ~6 s.
- [x] Causa real del "Ocurrió un error" en Comidas: Supabase rechaza `UPDATE` sin `WHERE` desde la API y `ensure_recipe_variety_facts` tenía uno. Corregido en `20261201000200` con `safeupdate_test.sql`, aplicado en Supabase el 01/12.
- [ ] Acelerar `get_weekly_nutrition` (hoy ~6 s con plan nuevo) y volver al límite de 8 s.
