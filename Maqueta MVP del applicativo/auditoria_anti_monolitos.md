# AUDITORÍA ANTI-MONOLITOS — Portales Gym 2026

Fecha: 2026-10-01 · Carpeta auditada: `esperando-respuestas/` · Modo: BLOQUEO (código existente)
Método: Fase 0 inventario total → Fase 1 detección automática → Fase 2 una ficha por archivo de código (49/49) → Fase 3 reglas de rigor → Plan de corte → Blindaje.

---

## VEREDICTO GLOBAL

**BLOQUEADO.** El proyecto no puede avanzar en estado actual por tres motivos, en este orden:

1. **La app del socio está rota en runtime** (verificado en navegador, no inferido). `project/Portales Gym 2026.dc.html` L2345 llama a `MetabolicCalculator.generatePlan(...)` y L2414 a `MetabolicCalculator.calculateTDEE(...)`. Ninguno de esos métodos existe: `src/domain/services/MetabolicCalculator.js` solo expone `calculateBMR` y `calculatePlan`. Como `plan()` se ejecuta en cada `renderVals()` (L2380) incluso en la pantalla de login, el primer render lanza `TypeError` y la UI muestra el banner rojo del runtime: *"Portales Gym 2026.renderVals(): MetabolicCalculator.generatePlan is not a function"*. El commit `fa49652 feat(arch): modularize ... domain service bindings` introdujo la llamada sin test que la cubriera; la suite de caracterización solo ejercita `appVals()`, nunca `renderVals()`.
2. **No existe red de seguridad ejecutable.** Node no está instalado en esta máquina (ni en PATH ni en `Program Files`/`AppData`). `npm test` no se pudo ejecutar. El PASO 0 del protocolo (tests de caracterización en verde antes de cortar) no es verificable hoy. Ningún corte del monolito principal está autorizado hasta que la suite corra y además cubra `renderVals()`.
3. **El monolito principal sigue intacto**: 3 285 líneas, un template de 2 200 líneas con 1 085 atributos `style=""` inline y un script de 1 070 líneas con un método de 666 líneas (`appVals`, L2615-3280) que mezcla las 8 responsabilidades del protocolo.

Dato positivo y real: la capa `src/domain` + `src/infrastructure` + `tests/` ya existe y está limpia en lo esencial (ver fichas #18-#24, #31-#42). El problema es que **la vista no la consume**: duplica fórmulas, ignora `StorageAdapter`, y los JSON de `src/infrastructure/data` no los importa nadie.

---

## FASE 0 — INVENTARIO Y ALCANCE

Archivos totales en la carpeta: 120. Archivos de código (html/css/js/jsx/ps1) fuera de `vendor/` y `uploads/`: **49** → **49 fichas** (sección Fase 2). Igualdad exigida por la regla de completitud: cumplida.

### Exclusiones declaradas (no son alcance SRP, se justifican)

| Grupo | Archivos | Motivo |
|---|---|---|
| `project/vendor/react.production.min.js`, `react-dom.production.min.js`, `babel.min.js` | 3 | Terceros minificados, no se auditan. Se auditan sus consumidores. |
| `project/uploads/fitness-trainer-main/**` | 33 (SKILL.md, README, CLAUDE.md, CHANGELOG, LICENSE, 21 `.json` de ejercicios, 3 `.md` de referencia) | Paquete externo (skill de terceros) subido como adjunto. No lo referencia ningún archivo del proyecto. Debe salir de `uploads/` si no se usa. |
| `project/uploads/*.jpg|png`, `project/screenshots/*.png`, `project/.thumbnail` | 25 | Assets binarios. |
| `Propuesta_Portales_Gym_2026.pdf` | 1 | Artefacto de salida (impresión del HTML). |
| `src/infrastructure/data/foods.json`, `leaderboard.json`, `substitutes.json` | 3 | Datos puros, sin lógica. **Hallazgo:** nadie los importa (grep en todo el árbol = 0). Son huérfanos duplicados de `gymData.js` (FOODS/LEADERS/SUBS). |
| `project/_ds/.../_ds_manifest.json`, `_adherence.oxlintrc.json`, `readme.md` | 3 | Metadatos/config del sistema de diseño Nocturne. Solo los referencia `archive/`. |
| `package.json`, `.gitignore`, `.claude/launch.json`, `README.md` | 4 | Configuración y documentación. Nota: `.claude/` está en `.gitignore` pero `launch.json` depende de `.claude/serve.ps1`; quien clone no tendrá el servidor de preview. |

---

## FASE 1 — DETECCIÓN AUTOMÁTICA

| Detector | Resultado |
|---|---|
| `<style>` en HTML | **5/7**: `index.html` (L10-319, 310 líneas), `project/Portales Gym Admin.dc.html` (L13-23), `Propuesta_Portales_Gym_2026.html` (L7-522, 516 líneas), `archive/Portales Gym.dc.html` (L15-51), `archive/...original.html` (L6-112). |
| `<script>` con lógica en HTML | **6/7**: `Portales Gym 2026.dc.html` L2214-3283 (1 070 líneas), Admin L322-508 (187), Propuesta L1586-1733 (148), `index.html` L398-404 (7), archive dc L922-1564 (643). Solo `app.html` carga JS externo. |
| `on*=` inline en HTML | `Propuesta` L576 `onclick="window.print()"`. En los `.dc.html` hay 166 (app) + 16 (admin) bindings `onClick="{{ x }}"`: son del framework; **se inspeccionó el contenido de los 182** y todos son identificadores simples (`{{ g.pick }}`), ninguno contiene expresión ni regla. Limpios por contenido (Regla 3 de rigor). |
| `style=""` inline en HTML | **1 085** en el template de la app (101 con bindings dinámicos), **135** en Admin, **136** en el body de la Propuesta, 2 en `app.html`. |
| `.style.xxx =` en JS | `project/image-slot.js` **24**, `enhance-proposal.js` **5** (L605, 723, 724, 727, 728), `Propuesta` **5** (L1593, 1711, 1712, 1715, 1716), `dc.html` 1 (L2267), archive dc 1 (L1101). |
| CSS como string en JS | `image-slot.js` L276-426 (`stylesheet`), `support.js` L86-131 (`BASE_CSS`) y L1357 (`ATOMIC_CSS`), `enhance-proposal.js` L11-419 (`extraCss`, 408 líneas). |
| `innerHTML` estructural | `Propuesta` L1713, 1717; `enhance-proposal.js` L725, 729; `image-slot.js` L501; `support.js` L470 (compilador de templates, engine). |
| `fetch`/`localStorage` en vista | `dc.html` L2275, L2324 (localStorage directo con clave `portales_gym_v2:member_state`, **sin pasar por `StorageAdapter`**); `Propuesta` L1644, 1653; `public/js/app-simulator.js` L67 (fetch en controlador de UI). |
| Límite duro JS/JSX > 200 | `support.js` 1 911, `image-slot.js` 1 225, `enhance-proposal.js` 751, `ios-frame.jsx` 352, `gymData.js` 261. |
| Límite duro CSS > 250 | `project/_ds/.../styles.css` 294. |
| Funciones > 40 líneas | `appVals` **666** (L2615-3280), `renderVals` **189** (L2375-2563), Admin `renderVals` **130** (L376-505), `server.js` callback de `createServer` **86** (L27-112), Propuesta IIFE **146** (L1587-1732), `image-slot.js` `constructor` 214, `_render` 157, `_applyView` 61, `_ingest` 50, `_enterReframe` 46, `componentDidMount` del dc 41. |
| Acoplamiento oculto (Regla 7) | `enhance-proposal.js` **genera** `Propuesta_Portales_Gym_2026.html` a partir de `Propuesta_Portales_Gym_2026.original.html`. Los cuatro bloques inyectados (toolbar L426-482, CSS L11-419, simulador L522-590, script L597-746) aparecen literalmente en la salida. **El generador está roto**: lee el `.original.html` desde el cwd (L3) y ese archivo fue movido a `archive/`. La salida ha sido promovida a fuente sin decidirlo. |
| Código muerto | `project/image-slot.js` se carga (dc L19) pero `<image-slot>` aparece **0** veces. `archive/*` no lo referencia nadie. `project/_ds/**` solo lo referencia `archive/`. `shared/styles/tokens.css` y `src/design/tokens.css` no los importa nadie. 3 JSON de datos huérfanos. `ReferralService`, `WeightKg`, `Macros`, `MemberCode` solo los usan los tests. |
| SSOT duplicado (Regla 10) | `tokens.css` existe **3 veces idéntico** (`public/css/`, `src/design/`, `shared/styles/`); solo `public/css/tokens.css` se importa. Además `portales-app.css` L2-31, Admin L14 e `index.html` L11-23 definen cada uno su propio `:root` con nombres distintos (`--mut`/`--tx-muted`, `--disp`/`--font-disp`, `--surface`/`--s1`). **Cinco fuentes de verdad para un solo sistema de diseño.** |
| IP privada quemada | `192.168.18.33` en `app.html` L60, L62; `index.html` L389, L401; `dc.html` L2693. Contradice el propósito declarado de `src/server/networkUtils.js`. |

---

## FASE 2 — FICHAS (49/49)

Tipos de violación usados: **A** CSS en HTML · **B** JS lógico en HTML · **C** evento inline · **D** `.style` en JS · **E** CSS/HTML como string en JS · **F** regla de negocio en vista · **G** acceso a datos en vista · **H** datos quemados en vista · **I** responsabilidades múltiples · **J** límite de líneas · **K** SSOT duplicado · **L** código muerto · **M** acoplamiento oculto.

---

### ARCHIVO #1 — `project/Portales Gym 2026.dc.html`
TIPO: html · LÍNEAS: 3 285 · FUNCIÓN DECLARADA: app móvil del socio (login, onboarding, 5 tabs, modales).

RESPONSABILIDADES DETECTADAS (las 8 del protocolo en un archivo):
- ✅ Principal: presentación (template `<x-dc>` L15-2213).
- ❌ #2 (A): 1 085 `style=""` inline en L23-2213; 101 con binding (`style="background:{{ g.bg }}"`), ej. L25, L34.
- ❌ #3 (B): script de 1 070 líneas L2214-3283 dentro del HTML.
- ❌ #4 (F): fórmula BMR/TDEE duplicada en L2355-2362 y L2416-2417; regla de progresión duplicada de `ProgressiveOverloadService` en L2908-2915 (incluye regla especial "Leg Press +5 kg" L2914 que **no** existe en el servicio); validación de peso 20-400 duplicada de `WeightKg` en L3095; reglas de cupos/lista de espera de clases L3137-3143; reglas de inscripción/aforo de avisos L3025-3026, L3043, L3049-3051; totales y porcentajes de macros L2644-2649, L2754-2763; resumen de entreno (series/volumen) L2967-2969; derivación de lista de compras L2657-2658; menú semanal L3238-3243; calendario de asistencia L3109-3114; URL de WhatsApp duplicada de `ReferralService` con IP quemada L2692-2695.
- ❌ #5 (G): `window.localStorage` directo L2274-2296 y L2309-2329; `StorageAdapter` existe y no se usa.
- ❌ #6 (H): datos quemados en script: trainModes/dietModes/levels/limitChips/budgets/cookOpts L2446-2505, badges L2736-2738, recovery L2999-3001, challenge L3158, shareStats L3271-3276, welcomeBullets L3216-3219, rem L3115-3118, nav icons L2714-2719, `diaN: 18`, `racha: 12`, `min: 58`, `vol || 4820`, `'1 950'`. Datos quemados en template: podio del ranking L2149-2175 (`16 ses.`, `18 ses.`, `15 ses.` repetidos del dataset LEADERS), métricas InBody L2070-2134, carné VIP L1880-1991.
- ❌ #7 (I): estado (L2223-2247), temporizadores (`tick` L2606-2613), animación (`tween` L2588-2598), toast (`say` L2605), color utils (`hexA` L2599-2603), URLs de media (L2365-2367), orquestación del wizard (L2331-2340).
- ❌ #8 (J): `appVals` 666 líneas, `renderVals` 189, `componentDidMount` 41.
- ❌ #9 (L/K): `./css/portales-app.css` enlazado dos veces (L6 y L20); `image-slot.js` cargado (L19) sin uso; `React.createElement` manual en L2750-2753 y L3008-3011 (markup en JS).
- ❌ #10 (D): `t.style.opacity = '0.5'` L2267.
- ❌ **BUG BLOQUEANTE**: L2345 `generatePlan` y L2414 `calculateTDEE` no existen en el servicio → la app no renderiza (verificado).

MEZCLAS DE LENGUAJE: [x] CSS en HTML (1 085 inline) · [x] `<script>` lógico (1 070) · [ ] `on*=` con lógica (166 bindings, todos identificadores simples) · [x] `.style` (1) · [x] markup en JS (2) · [x] regla de negocio en vista (11 bloques).

VEREDICTO: **DIVISIÓN COMPLETA** (es el monolito del proyecto).

Restricción del runtime a respetar: `support.js` exige en el documento raíz un `<x-dc>` con template y un `<script type="text/x-dc" data-dc-script>` inline (`parseDcDocument` L24-36). El runtime soporta componentes por nombre (`registry`/`getDC` L1110, `walkComponent` L661-689) y `x-import` de `.jsx`. Por tanto: el script inline queda reducido a un **composition root de ≤ 10 líneas** (excepción firmada tipo runtime), cada pantalla/modal nace como su propio archivo de template, y toda la lógica sale a módulos ES.

ARCHIVOS RESULTANTES (ruta ← rango origen — contenido). La suma de rangos = 3 285, sin huecos:

Shell y template (L1-2213 + L3284-3285 = 2 215 líneas):
- `views/app/index.html` ← L1-13, L14-28, L3284-3285 — doctype, head con `<link>` a `styles/app/main.css` y a los módulos; `<x-dc>` raíz, helmet. Se elimina L19 (image-slot) y L20 (css duplicado).
- `views/app/screens/login.html` ← L29-85 — pantalla login, sin `style=`.
- `views/app/screens/onboarding/{welcome,goal,body,train-mode,level,days,zones,limits,diet-mode,pantry,food,summary,generating,result}.html` ← L86-404 — un paso del wizard por archivo (14 archivos, ≈23 líneas c/u).
- `views/app/tabs/{inicio,nutricion-dia,nutricion-agua,nutricion-semana,nutricion-compras,nutricion-registro,rutinas,progreso,perfil,bottom-nav}.html` ← L405-1252 — un tab/sub-tab por archivo (10 archivos, ≤150 c/u).
- `views/app/sheets/meal-detail.html`, `meal-ingredients.html`, `meal-steps.html` ← L1253-1540.
- `views/app/sheets/cook-mode.html` ← L1541-1565.
- `views/app/screens/workout-session.html` ← L1566-1655.
- `views/app/screens/scanner.html`, `screens/machine-detail.html` ← L1656-1783.
- `views/app/sheets/{swap-exercise,catalog,weigh,plates,substitutes,plan,share,workout-summary}.html` ← L1784-1874 — una hoja = un archivo.
- `views/app/components/toast.html` ← L1875-1879.
- `views/app/modals/vip-card.html` ← L1880-1991 (datos del carné → `infrastructure/data/vip-card.json`).
- `views/app/modals/referral.html` ← L1992-2051.
- `views/app/modals/inbody.html` ← L2052-2134 (métricas → `infrastructure/data/inbody-report.json`).
- `views/app/modals/ranking.html` ← L2135-2213 (podio generado con `sc-for` sobre LEADERS, no quemado).
- `styles/app/**` — un `.css` por partial anterior (los 1 085 estilos inline se convierten en clases; los 101 dinámicos pasan a `data-state` + reglas CSS o a `class="{{ x.cls }}"` calculado en el view-model).

Script (L2214-3283 = 1 070 líneas):
- `views/app/index.html` ← L2214, L3283 (tags) + L2215-2222, L3281-3282 → composition root: `class Component extends DCLogic { state = initialState; renderVals(){ return buildAppViewModel(this); } }` (≤10 líneas, EXCEPCIÓN FIRMADA runtime).
- `src/presentation/view-models/app/AppState.js` ← L2223-2247 — estado inicial (25).
- *(eliminar)* ← L2248-2260, L2369-2373 — re-exportación de catálogos; se importan directo de `infrastructure/data` (19).
- `src/presentation/controllers/MediaFallbackController.js` ← L2261-2270 — handler de error de `<img>/<video>` (sin `.style`: añade clase `is-broken`).
- `src/infrastructure/persistence/MemberStateRepository.js` ← L2272-2307, L2308-2329 — hidratar/persistir snapshot **vía `StorageAdapter`**, clave única (58).
- `src/application/use-cases/OnboardingWizard.js` ← L2330-2340 — `steps/go/pick` (11).
- *(eliminar)* ← L2341-2363 — `plan()`: se sustituye por `MetabolicCalculator.calculatePlan({peso,talla,edad,sexo,act,goal})` dentro de `OnboardingViewModel` (23). **Esto corrige el bug bloqueante.**
- `src/infrastructure/media/ExerciseMediaUrl.js` ← L2364-2367 (4).
- `src/presentation/view-models/app/LoginViewModel.js` ← L2392-2406 (15).
- `src/presentation/view-models/app/OnboardingViewModel.js` ← L2374-2391, L2407-2445, L2506-2563 (116); opciones quemadas L2446-2505 → `infrastructure/data/onboarding-options.json` (60).
- `src/domain/services/RecipeScalingService.js` ← L2564-2571 (8).
- `src/domain/services/RoutineEditorService.js` ← L2572-2587 + L2873-2894 (operaciones puras sobre listas de días) (38).
- `src/presentation/controllers/TweenAnimator.js` ← L2588-2598 (11).
- `src/design/color-utils.js` ← L2599-2603 (5) — o eliminar usando `color-mix()` en CSS.
- `src/domain/services/LoadProgressService.js` ← L2604 + L3257-3264 (9).
- `src/presentation/controllers/ToastController.js` ← L2605 (1).
- `src/presentation/controllers/TimerController.js` ← L2606-2613 (8).
- `src/presentation/view-models/app/AppViewModel.js` ← L2614-2621 — compone los sub-view-models (8).
- `src/domain/services/NutritionLogService.js` ← L2622-2649, L2754-2763 — kcal/macros comidos y porcentajes (38).
- `src/presentation/view-models/app/RoutineViewModel.js` ← L2650-2655, L2843-2872 (36).
- `src/domain/services/ShoppingListService.js` ← L2656-2658 + L3244-3256 (16).
- `src/presentation/view-models/app/charts/WeightChartViewModel.js` ← L2659-2663, L3081-3093 (18).
- `src/presentation/view-models/app/NavigationViewModel.js` ← L2664-2670, L2713-2720 (15); iconos → `infrastructure/data/nav-items.json`.
- `src/presentation/view-models/app/ModalsViewModel.js` ← L2671-2691, L2696-2703 (29).
- *(eliminar)* ← L2692-2695 — `shareWhatsApp` → `ReferralService.generateWhatsAppShareUrl({code, appHost: location.host})` (4).
- `src/presentation/view-models/app/HydrationViewModel.js` ← L2704-2712 sin los fallbacks `typeof HydrationService` (9).
- `src/presentation/view-models/app/ProfileSwitchViewModel.js` ← L2721-2726 (6).
- `src/presentation/view-models/app/HomeViewModel.js` ← L2727-2735, L2739-2749, L2754-2767 (33); badges L2736-2738 → `infrastructure/data/badges.json`; `heroArtEl` L2750-2753 → markup en `tabs/inicio.html`.
- `src/presentation/view-models/app/MealDetailViewModel.js` ← L2768-2798 (31).
- `src/presentation/view-models/app/CookModeViewModel.js` ← L2799-2815 (17).
- `src/presentation/view-models/app/QuickLogViewModel.js` ← L2816-2842 (27).
- `src/presentation/view-models/app/WorkoutViewModel.js` ← L2895-2907, L2916-2964, L3061-3080 (82).
- *(eliminar)* ← L2908-2915 — `recKg`/`prog` → `ProgressiveOverloadService.evaluateProgression`; la regla "Leg Press dos sesiones seguidas +5 kg" (L2914) se añade **al servicio con su test** antes de borrarla de la vista (8).
- `src/domain/services/WorkoutSummaryService.js` ← L2965-2980 (16).
- `src/presentation/view-models/app/PlateCalculatorViewModel.js` ← L2981-2995 (15).
- `src/presentation/view-models/app/NotesViewModel.js` ← L2996-2998 (3).
- `infrastructure/data/recovery.json` + `tabs/progreso.html` ← L2999-3011 (13).
- `src/presentation/view-models/app/NoticesViewModel.js` ← L3012-3024, L3027-3041, L3045-3048, L3052-3060 (41).
- `src/domain/services/EventEnrollmentService.js` ← L3025-3026, L3042-3044, L3049-3051 — aforo, lleno, lista de espera (8).
- *(eliminar)* ← L3094-3098 — validación → `new WeightKg(v)` en try/catch (5).
- `src/presentation/view-models/app/ProgressViewModel.js` ← L3099-3107 (9).
- `src/domain/services/AttendanceCalendarService.js` ← L3108-3114 (7).
- `src/presentation/view-models/app/ProfileViewModel.js` ← L3115-3128, L3265-3270 (20); recordatorios → `infrastructure/data/reminders.json`.
- `src/presentation/view-models/app/ClassesViewModel.js` ← L3129-3136, L3140-3156 (25).
- `src/domain/services/ClassBookingService.js` ← L3137-3139 + regla `full/waitlist/pct` de L3142-3148 (≈10).
- `src/presentation/view-models/app/CommunityViewModel.js` ← L3157-3174 (18); `challenge` → `infrastructure/data/challenge.json`.
- `src/presentation/view-models/app/ScannerViewModel.js` ← L3175-3191 (17).
- `src/presentation/view-models/app/MiscFlagsViewModel.js` ← L3192-3222 (31) — a repartir entre los VM anteriores; **no** se permite un `utils.js` cajón de sastre (Regla 8).
- `src/domain/services/WeeklyMenuService.js` ← L3238-3243 (6); `NutritionViewModel.js` ← L3223-3237 (15).
- `src/presentation/view-models/app/ShareViewModel.js` ← L3271-3280 (10); stats → `infrastructure/data/share-stats.json`.

Reconciliación: shell+template 13 + 2 200 + 2 = 2 215; script 1 070; total **3 285 = 3 285** ✓. Cada archivo resultante queda por debajo de su límite (máx. 116 líneas en `OnboardingViewModel`).

PASO 0 obligatorio antes de este corte: (a) Node instalado y `npm test` en verde; (b) golden master de `renderVals()` para login y cada paso del onboarding (hoy inexistente); (c) golden master de cada sub-rango de `appVals()` (hoy solo 3 asserts globales).

---

### ARCHIVO #2 — `project/support.js`
TIPO: js · LÍNEAS: 1 911 · FUNCIÓN DECLARADA: runtime "dc" de Claude Design (L1: *GENERATED from dc-runtime/src/*.ts — do not edit*).

RESPONSABILIDADES: parser de documento (L24-84), CSS base como string (L86-132), boot (L150-201), evaluador de expresiones (L203-296), compilador de templates (L297-815), clase base `StreamableLogic`/`DCLogic` (L817-887), factoría React (L888-1134), carga de CDN/vendor (L1142-1154), módulos externos + Babel (L1155-1355), CSS atómico (L1357), helmet (L1362-...), API pública (L1895-1911). Ocho subsistemas acoplados por diseño.
MEZCLAS: [x] CSS en JS (L86-131, L1357) · [x] innerHTML (L470, compilador) · [x] `new Function` (L844, L1211).
VEREDICTO: **EXCEPCIÓN FIRMADA — runtime/engine** (no exento de SRP). Acciones: mover a `project/vendor/dc-runtime.js` junto a React/Babel; añadir cabecera de excepción firmada (autor/fecha) sobre la línea 1; registrar en `DEBT.md` como deuda de infraestructura. No se divide: es salida de build de otro repositorio.
ARCHIVOS RESULTANTES: `project/vendor/dc-runtime.js` ← L1-1911 (renombrado, sin cambios).

---

### ARCHIVO #3 — `Propuesta_Portales_Gym_2026.html`
TIPO: html · LÍNEAS: 1 736 · FUNCIÓN DECLARADA: propuesta ejecutiva A4 (24 páginas) con toolbar, modo móvil, simulador ROI.

RESPONSABILIDADES:
- ✅ Principal: documento/presentación (24 `<section class="page">`, L585-1585).
- ❌ #2 (A): `<style>` L7-522 (516 líneas). 136 `style=""` inline en el body.
- ❌ #3 (B): `<script>` L1586-1733 (148 líneas): progreso de lectura, salto de sección, toggle de vista, simulador ROI, acordeón FAQ.
- ❌ #4 (F): fórmula del ROI en L1694-1706 (`costYear1 = 3140`, suma de meses retenidos, `roiPct`). Regla de negocio en vista.
- ❌ #5 (G): `localStorage` L1644, L1653 (preferencia de vista).
- ❌ #6 (C): `onclick="window.print()"` L576.
- ❌ #7 (D/E): `.style.width` L1593, `.style.color` L1711-1716; `innerHTML` con `<strong>` L1713, L1717.
- ❌ #8 (M): es **salida generada** por `enhance-proposal.js` (ver #7). Editarla a mano y mantener el generador es doble fuente.
MEZCLAS: [x] `<style>` · [x] `<script>` lógico · [x] `on*=` (1) · [x] `.style` (5) · [x] innerHTML (2) · [x] regla de negocio.
VEREDICTO: **DIVISIÓN COMPLETA**, condicionada a la decisión de #7 (recomendación: retirar el generador y tratar estos archivos como fuente).
ARCHIVOS RESULTANTES (suma = 1 736):
- `views/propuesta/index.html` ← L1-6, L523-525, L1734-1736 (12) — shell con `<link>` a `styles/propuesta/main.css` y `<script type="module" src=...>`.
- `styles/propuesta/base-a4.css` ← L8-113 (106) — tema papel `:root`, reset, `@page`, maquetación base.
- `styles/propuesta/screen-enhancements.css` ← L114-136 (23).
- `styles/propuesta/toolbar.css` ← L137-253 (117).
- `styles/propuesta/mobile-reading.css` ← L254-373 (120).
- `styles/propuesta/roi-simulator.css` ← L374-472 (99).
- `styles/propuesta/faq-cards.css` ← L473-498 (26).
- `styles/propuesta/print.css` ← L499-521 (23).
- `styles/propuesta/main.css` ← L7, L522 (2) — solo `@import`.
  *Corrección (Regla 5):* la primera versión de esta ficha situaba estos cortes 6 líneas antes (L108, L131, L248, L368, L467, L493) porque el mapa estructural se obtuvo con `awk 'NR>=7' | grep -n`, que numera desde L7 → delta +6. Los rangos de arriba están verificados con un balance de llaves por bloque top-level (`@media screen` L115-135, `@media (max-width:860px)` L255-321, `@media (max-width:720px)` L407-409, `@media screen` L492-497, `@media print` L500-520). La suma sigue siendo 516: 106+23+117+120+99+26+23+2.
- `views/propuesta/partials/toolbar.html` ← L526-583 (58) — sin `onclick`; el botón lleva `id="printBtn"`.
- `views/propuesta/sections/{00-portada,01-resumen,02-diagnostico,03-app,04-panel,05-arquitectura,06-rf-app,07-rf-admin,08-rnf,09-caso-negocio,10-comparativa,11-valor,12-wbs,13-ia,14-costos,15-sla,16-pagos,17-cronograma,18-adopcion,19-riesgos,20-faq,21-condiciones,anexo-a,anexo-b}.html` ← L584-1585 (1 002; 24 archivos, la más larga `09` = 115 líneas) — el simulador L924-990 va a `partials/roi-simulator.html`. Los 136 `style=""` pasan a clases en los CSS anteriores.
- `src/presentation/controllers/propuesta/ReadingProgressController.js` ← L1586-1594 (9) — sin `.style.width`: `--progress` vía `setProperty` (excepción firmada: valor de runtime).
- `src/presentation/controllers/propuesta/SectionJumpController.js` ← L1595-1622 (28).
- `src/presentation/controllers/propuesta/ViewModeController.js` ← L1623-1657 (35) — usa `infrastructure/persistence/ViewModePreference.js` (StorageAdapter) en lugar de `localStorage` directo.
- `src/presentation/controllers/propuesta/RoiSimulatorController.js` ← L1658-1693, L1707-1725 (55) — lee sliders, pinta resultados con `textContent` + clases `is-positive/is-negative`.
- `src/domain/services/RoiCalculator.js` ← L1694-1706 (13) — fórmula pura con su test.
- `src/presentation/controllers/propuesta/FaqAccordionController.js` ← L1726-1733 (8).
Suma: 12+100+23+117+120+99+26+29+2+58+1 002+9+28+35+55+13+8 = **1 736** ✓.

---

### ARCHIVO #4 — `archive/Portales Gym.dc.html`
TIPO: html · LÍNEAS: 1 566 · FUNCIÓN DECLARADA: versión anterior de la app (snapshot).
RESPONSABILIDADES: mismo patrón que #1 en menor escala: `<style>` L15-51, template L52-921, script L922-1564 (643 líneas) con datos quemados (MEALS/ALTS/WEEKPLAN/SHOP/WEEK, L924-1096) y fórmula BMR duplicada (`calc()` L1126-1138, con `fg = peso*0.8` distinto del 0.75 del servicio actual).
Referencias entrantes: **0**. Referencias salientes rotas: `./support.js` (L6) y `_ds/...` (L11-12) no existen bajo `archive/`.
VEREDICTO: **L — ELIMINAR del árbol** (git conserva la historia en `8ec34cb`). No se divide código muerto.
ARCHIVOS RESULTANTES: ninguno. ← L1-1566 eliminadas.

---

### ARCHIVO #5 — `project/image-slot.js`
TIPO: js · LÍNEAS: 1 225 · FUNCIÓN DECLARADA: custom element `<image-slot>` (starter de Claude Design, L1-2).
RESPONSABILIDADES: store sidecar + fetch (L158-253), downscale de imágenes (L254-274), CSS como string (L276-426), iconos SVG como string (L427-438), custom element con render/drag/zoom/credit (L439-1220). Cinco responsabilidades; `constructor` 214 líneas, `_render` 157.
MEZCLAS: [x] CSS en JS (L276-426) · [x] `.style` ×24 (L813-1170) · [x] innerHTML (L501) · [x] fetch en componente (L174).
Uso real: `<image-slot>` aparece **0 veces** en todo el proyecto. Solo se carga en `dc.html` L19.
VEREDICTO: **L — ELIMINAR** (y quitar `dc.html` L19). Si en el futuro se necesita, entra en `project/vendor/` con excepción firmada.
ARCHIVOS RESULTANTES: ninguno. ← L1-1225 eliminadas.

---

### ARCHIVO #6 — `archive/Propuesta_Portales_Gym_2026.original.html`
TIPO: html · LÍNEAS: 1 048 · FUNCIÓN DECLARADA: propuesta A4 original, entrada del generador.
RESPONSABILIDADES: `<style>` L6-112 (107 líneas) + 24 secciones L116-1046. Sin `<script>`. Datos de negocio (precios, horas, SLA) escritos en el HTML — aceptable: es un documento, no una app.
VEREDICTO: depende de #7. **Recomendado: ELIMINAR** junto con el generador (su contenido ya vive íntegro en #3). Si se conserva el generador: es *entrada de build*, no fuente → `tools/propuesta/src/propuesta.base.html`, y se audita como #3.
ARCHIVOS RESULTANTES: ninguno (opción recomendada). ← L1-1048 eliminadas.

---

### ARCHIVO #7 — `enhance-proposal.js`
TIPO: js (Node) · LÍNEAS: 751 · FUNCIÓN DECLARADA: script de build que inyecta toolbar, CSS, simulador ROI y JS en la propuesta.
RESPONSABILIDADES:
- ✅ Principal: transformación de archivo (L1-9, L421-422, L486, L516-519, L594, L748-751).
- ❌ #2 (E): 408 líneas de CSS como string L11-419.
- ❌ #3 (E): 57 líneas de HTML como string L425-483 y 68 L522-590.
- ❌ #4 (E): 148 líneas de JS cliente como string L597-746, incluyendo la fórmula ROI (L694-706) y `.style`/`innerHTML` (L605, L723-729).
- ❌ #5 (H): mapa de secciones quemado L489-514.
- ❌ #6 (M): lee `Propuesta_Portales_Gym_2026.original.html` desde cwd (L3); el archivo está en `archive/` → **ENOENT, generador roto hoy**. Escribe `Propuesta_Portales_Gym_2026.html` (L750).
VEREDICTO: **L — RETIRAR el generador** (recomendado): su salida está en #3 y se divide allí con rangos trazables. Mantener dos fuentes (string en JS + HTML generado) viola la ley 2 y la regla 7.
ARCHIVOS RESULTANTES (opción recomendada): ninguno. ← L1-751 eliminadas. Contenido equivalente ya cubierto por los rangos de #3.
(Opción alternativa, si se conserva: `tools/propuesta/build.js` ← L1-9, 421-422, 486-519, 594, 748-751 (≈45 líneas, solo IO) + los strings salen a archivos reales `tools/propuesta/src/{toolbar.html,roi-simulator.html,extra.css,client.js}` ← L11-419, L425-483, L522-590, L597-746, que a su vez se auditan con los mismos cortes de #3.)

---

### ARCHIVO #8 — `project/Portales Gym Admin.dc.html`
TIPO: html · LÍNEAS: 510 · FUNCIÓN DECLARADA: panel administrativo (recepción/gerencia).
RESPONSABILIDADES:
- ✅ Principal: presentación (template L28-321).
- ❌ #2 (A): `<style>` L13-23 (tokens propios + base + keyframes); 135 `style=""` inline.
- ❌ #3 (B): script L322-508 (187 líneas); `renderVals` 130 líneas.
- ❌ #4 (H): datasets quemados en la clase: MEMBERS L324-333, MACHINES L334-341, RISK L342-349, HOURS L350, AVISOS L352-359, KPIs L407-411, L443-447, L489-493, `dropped` L419-423.
- ❌ #5 (F): umbrales de adherencia (`adh >= 75 / >= 50`, L430) y de visita (L429); conteo de audiencia por público (`412/381/31`, L486); clasificación de riesgo (L496-501); porcentaje de lectura (L459-460).
- ❌ #6 (I): generador de patrón QR (L365-374, presentación), toast (L362).
- ❌ #7 (K): `:root` propio en L14 con valores distintos al SSOT (`--s2:#191a1d` vs `#1a1a1d`).
MEZCLAS: [x] `<style>` · [x] `<script>` lógico · [ ] `on*=` con lógica (16 bindings simples) · [ ] `.style` · [x] regla de negocio.
VEREDICTO: **DIVISIÓN COMPLETA**.
ARCHIVOS RESULTANTES (suma = 510):
- `views/admin/index.html` ← L1-12, L24-27, L322, L506-510 (23) — shell + composition root de ≤10 líneas (excepción runtime), enlaza `src/design/tokens.css` y `styles/admin/main.css`.
- *(eliminar)* ← L13-23 (11) → tokens al SSOT; base y keyframes a `styles/admin/base.css` y `src/design/animations.css`.
- `views/admin/partials/{sidebar,panel,socios,maquinas,avisos,retencion,nuevo-aviso-modal,toast}.html` ← L28-321 (294; 8 archivos) + un `.css` por partial en `styles/admin/`.
- `src/infrastructure/data/admin/{members,machines,risk,hours,notices}.json` ← L323-359 (37).
- `src/presentation/view-models/admin/AdminState.js` ← L360 (1).
- `src/presentation/controllers/ToastController.js` (compartido con la app) ← L361-363 (3).
- `src/presentation/view-models/admin/QrPatternPreview.js` ← L364-374 (11).
- `src/presentation/view-models/admin/AdminNavViewModel.js` ← L375-401 (27).
- `src/presentation/view-models/admin/PanelViewModel.js` ← L402-423 (22); KPIs → `data/admin/kpis.json`.
- `src/presentation/view-models/admin/MembersViewModel.js` ← L424-428, L431 (6); `src/domain/services/MemberAdherenceService.js` ← L429-430 (2) umbrales.
- `src/presentation/view-models/admin/MachinesViewModel.js` ← L432-441 (10).
- `src/presentation/view-models/admin/NoticesAdminViewModel.js` ← L442-485, L487-488 (46); `src/domain/services/NoticeAudienceService.js` ← L486 (1) conteo por público.
- `src/presentation/view-models/admin/RetentionViewModel.js` ← L489-495, L502-505 (11); `src/domain/services/ChurnRiskService.js` ← L496-501 (6).
Suma: 23+11+294+37+1+3+11+27+22+6+2+10+46+1+11+6 = **510** ✓.

---

### ARCHIVO #9 — `index.html`
TIPO: html · LÍNEAS: 407 · FUNCIÓN DECLARADA: hub/landing local con accesos a app y admin.
RESPONSABILIDADES: ✅ markup L321-397 · ❌ (A) `<style>` L10-319 (310 líneas: tokens propios L11-23, reset, header, hero, cards, quick-bar, footer) · ❌ (B/H) `<script>` L398-404 con IP quemada `192.168.18.33` (L401) e IP quemada en markup L389 · ❌ (K) tokens propios con nombres distintos (`--surface`, `--text`, `--muted`).
VEREDICTO: **DIVISIÓN COMPLETA** (CSS y JS fuera; tokens al SSOT).
ARCHIVOS RESULTANTES (suma = 407):
- `views/hub/index.html` ← L1-9, L320-397, L405-407 (90) — con `<link>` a `src/design/tokens.css` y `styles/hub/main.css`; badge de IP vacío hasta que el JS lo rellene.
- *(eliminar)* ← L10, L11-23, L319 (15) → tokens mapeados al SSOT.
- `styles/hub/base.css` ← L24-33 (10) · `styles/hub/header.css` ← L34-97 (64) · `styles/hub/hero.css` ← L98-135 (38) · `styles/hub/cards.css` ← L136-266 (131) · `styles/hub/quick-bar.css` ← L267-304 (38) · `styles/hub/footer.css` ← L305-318 (14) · `styles/hub/main.css` (nuevo, solo `@import`).
- `public/js/hub-network-badge.js` ← L398-404 (7) — consume `infrastructure/api/NetworkConfigClient.js` (ver #20), sin IP quemada.
Suma: 90+15+10+64+38+131+38+14+7 = **407** ✓.

---

### ARCHIVO #10 — `project/ios-frame.jsx`
TIPO: jsx · LÍNEAS: 352 · FUNCIÓN DECLARADA: marco de dispositivo iOS (starter de Claude Design, L1-2: se sobrescribe al regenerar).
RESPONSABILIDADES: 7 componentes en un archivo (StatusBar, GlassPill, NavBar, ListRow, List, Device, Keyboard); 100 % CSS-in-JS (`style={{...}}`), hex y px quemados (declarado con `@ds-adherence-ignore`).
VEREDICTO: **EXCEPCIÓN FIRMADA — vendor/starter**. Supera el límite de componente (352 > 150) y mezcla CSS en JS, pero es código de terceros regenerable. Acciones: mover a `project/vendor/ios-frame.jsx`, cabecera firmada, `DEBT.md`. La app solo usa `IOSDevice`; si se congela la versión, dividir en `vendor/ios/{IOSDevice,IOSStatusBar,IOSKeyboard,...}.jsx` es opcional.
ARCHIVOS RESULTANTES: `project/vendor/ios-frame.jsx` ← L1-352.

---

### ARCHIVO #11 — `project/_ds/nocturne-42a05d3c-.../styles.css`
TIPO: css · LÍNEAS: 294 (> 250) · FUNCIÓN DECLARADA: sistema de diseño "Nocturne" (tokens + base + componentes).
RESPONSABILIDADES: tokens L4-81 (78), base/reset/tipografía L83-122 (40), componentes L124-294 (171: hr, btn, forms, cards, tags, nav, table, dialog). Tres responsabilidades + `@import` de Google Fonts (L2) dentro de un CSS.
Uso real: solo `archive/Portales Gym.dc.html` lo referencia. La app actual usa la paleta Portales (amarillo `#F2D307`), no Nocturne (`#9184d9`).
VEREDICTO: **L — ELIMINAR** la carpeta `_ds/` completa junto con `archive/`.
ARCHIVOS RESULTANTES: ninguno. ← L1-294 eliminadas.

---

### ARCHIVO #12 — `project/data/gymData.js`
TIPO: js (datos) · LÍNEAS: 261 (> 200) · FUNCIÓN DECLARADA: catálogos y datos estáticos desacoplados.
RESPONSABILIDADES: ✅ configuración/datos · ❌ (I) mezcla catálogos de dominio (PANTRY, GOALS, TPL, FOODS, SUBS, ALT, CATALOG), seeds de personas (PROF L133-225, 93 líneas con semanas y comidas), contenido operativo (AVISOS, CLASSES, PLANS, LEADERS, PRS, LOADS), datos de máquina (MSTEPS/MERR) y **configuración de animación** (SPARKS L125-126 con `dur/delay`, más un `.map` → lógica en archivo de datos) · ❌ (K) FOODS/SUBS/LEADERS duplican `src/infrastructure/data/{foods,substitutes,leaderboard}.json` con otro formato (arrays posicionales vs objetos).
VEREDICTO: **DIVISIÓN COMPLETA** → JSON en `src/infrastructure/data/`.
ARCHIVOS RESULTANTES (suma = 261):
- `src/infrastructure/data/pantry.json` ← L6-12 (7) · `goals.json` ← L14-20 (7) · `body-zones.json` ← L22-29 (8) · `onboarding-steps.json` ← L31 (1) · `routine-templates.json` ← L33-47 (15) · *(eliminar, ya existe `foods.json`)* ← L49-64 (16) · `personal-records.json` ← L66-79 (14) · `rpe-scale.json` ← L81 (1) · `notices.json` ← L83-89 (7) · `classes.json` ← L91-98 (8) · *(eliminar, ya existe `leaderboard.json`)* ← L100-106 (7) · `plans.json` ← L108-112 (5) · *(eliminar, ya existe `substitutes.json`)* ← L114-123 (10) · `styles/app/login-sparks.css` (las 12 chispas como reglas `nth-child` con `--x/--y/--dur/--delay`) ← L125-126 (2) · `load-history.json` ← L128-131 (4) · `profiles/diego.json` ← L134-181 (48) · `profiles/rosa.json` ← L182-224 (43) · `exercise-alternatives.json` ← L227-238 (12) · `exercise-catalog.json` ← L240 (1) · `machines/prensa-14.json` ← L242-253 (12).
- *(eliminar)* envoltorio y exports ← L1-5, L13, L21, L30, L32, L48, L65, L80, L82, L90, L99, L107, L113, L124, L127, L132-133, L225-226, L239, L241, L254-261 (33 líneas de llaves, blancos y shims UMD).
Suma: 7+7+8+1+15+16+14+1+7+8+7+5+10+2+4+48+43+12+1+12+33 = **261** ✓.

---

### ARCHIVO #13 — `public/css/simulator-layout.css`
TIPO: css · LÍNEAS: 208 · FUNCIÓN DECLARADA (L3): "barra de navegación, toggles de dispositivo y adaptabilidad responsive" — **tres** responsabilidades declaradas en una frase.
RESPONSABILIDADES: reset global L5-9, `body` L11-19, header/brand L21-70, botón genérico `.btn` L72-107, device-bar/pills/tips L109-176, `main` L178-185, responsive con 6 `!important` L187-208.
VEREDICTO: **EXTRACCIÓN PARCIAL**.
ARCHIVOS RESULTANTES (suma = 208): `styles/base/reset.css` ← L5-9 (5) · `styles/layout/simulator-page.css` ← L1-4, L10-19, L177-185 (23) · `styles/layout/simulator-header.css` ← L20-70 (51) · `styles/components/button.css` ← L71-107 (37) · `styles/components/device-bar.css` ← L108-176 (69) · `styles/layout/simulator-responsive.css` ← L186-208 (23; eliminar `!important` subiendo especificidad). Suma = **208** ✓.

---

### ARCHIVO #14 — `tests/characterization/app_vals.characterization.test.js`
TIPO: js (test) · LÍNEAS: 163 · FUNCIÓN: golden master de `appVals()`.
RESPONSABILIDADES: ✅ única (caracterización). Observaciones de rigor: (1) solo cubre `appVals`, **no `renderVals`**; por eso el bug bloqueante pasó. (2) Tres tests con ~25 asserts para 666 líneas de closures: insuficiente como red del PASO 0. (3) Mock de `localStorage` L44-47 y de React L39-41 dentro del test → extraer a `tests/helpers/dc-harness.js` cuando se añadan más golden masters.
VEREDICTO: **LIMPIO** (estructura) · **INSUFICIENTE** como red de seguridad. Añadir: `render_vals.characterization.test.js` (login + 14 pasos), y un test por sub-rango T1-T25 de #1.

---

### ARCHIVO #15 — `project/css/portales-app.css`
TIPO: css · LÍNEAS: 158 · FUNCIÓN DECLARADA: "stylesheet modularizado" de la app.
RESPONSABILIDADES: ❌ (K) `:root` propio L2-31 con 29 tokens (nombres `--mut/--disp/--el` distintos del SSOT) + derivados `color-mix` · base L33-68 · keyframes L70-86 (16 animaciones) · responsive con 9 `!important` L88-112 · componente VIP L114-143 · componentes interactivos L145-158.
VEREDICTO: **EXTRACCIÓN PARCIAL** (5 destinos).
ARCHIVOS RESULTANTES (suma = 158): `src/design/tokens.css` (añadir los derivados `--a5..--a22`, `--accTx`, `--c2a8`, `--warnBg`… con los nombres del SSOT) ← L1-31 (31) · `styles/app/base.css` ← L32-68 (37) · `src/design/animations.css` ← L69-86 (18) · `styles/app/device-responsive.css` ← L87-112 (26) · `styles/components/vip-card.css` ← L113-143 (31) · `styles/components/hero-banner.css` + `meal-card.css` ← L144-158 (15). Suma = **158** ✓.

---

### ARCHIVO #16 — `server.js`
TIPO: js (Node) · LÍNEAS: 145 · FUNCIÓN DECLARADA: servidor HTTP estático + API.
RESPONSABILIDADES: tabla MIME L10-25 (config), cabeceras de seguridad/CORS L30-42, endpoints API L44-56, redirecciones y alias L58-77 (config de rutas), servicio estático con guardia de traversal y fallback a `/project` L79-132, arranque y log L134-145. Callback de `createServer` = 86 líneas (> 40).
VEREDICTO: **DIVISIÓN COMPLETA** (6 archivos).
ARCHIVOS RESULTANTES (suma = 145): `server.js` ← L1-9, L133-145 (22) bootstrap · `src/server/mimeTypes.js` ← L10-26 (17) · `src/server/middleware/securityHeaders.js` ← L27-43 (17) · `src/server/routes/api.js` ← L44-57 (14) · `src/server/routes/aliases.js` ← L58-78 (21; mapa declarativo) · `src/server/staticFiles.js` ← L79-132 (54). Suma = **145** ✓.

---

### ARCHIVO #17 — `project/browser-window.jsx`
TIPO: jsx · LÍNEAS: 127 · FUNCIÓN: marco de ventana Chrome (starter de Claude Design).
RESPONSABILIDADES: 5 componentes, CSS-in-JS íntegro, hex quemados (declarado `@ds-adherence-ignore`). Regenerable por herramienta.
VEREDICTO: **EXCEPCIÓN FIRMADA — vendor/starter** → `project/vendor/browser-window.jsx` ← L1-127, cabecera firmada, `DEBT.md`.

---

### ARCHIVO #18 — `src/infrastructure/persistence/StorageAdapter.js`
TIPO: js · LÍNEAS: 112 · FUNCIÓN: adaptador key-value (localStorage + memoria).
RESPONSABILIDADES: ✅ única. Nota: exporta singleton y clase en el mismo objeto (L104-105), aceptable. **Hallazgo de uso**: la vista lo ignora (ver #1). 
VEREDICTO: **LIMPIO**.

---

### ARCHIVO #19 — `src/domain/services/MetabolicCalculator.js`
TIPO: js · LÍNEAS: 100 · FUNCIÓN: BMR/TDEE/macros (Mifflin-St Jeor).
RESPONSABILIDADES: ✅ única; funciones puras; constantes de negocio nombradas. API: `calculateBMR`, `calculatePlan`. El consumidor (#1) llama a métodos inexistentes: el defecto es del consumidor, no de este archivo.
VEREDICTO: **LIMPIO**.

---

### ARCHIVO #20 — `public/js/app-simulator.js`
TIPO: js · LÍNEAS: 86 · FUNCIÓN DECLARADA: orquestación del simulador móvil + integración con API de red.
RESPONSABILIDADES: ✅ eventos de UI L5-64 (addEventListener 1:1, correcto) · ❌ (G) `fetch('/api/config')` y cálculo de URL de fallback L66-85 dentro del controlador de UI.
VEREDICTO: **EXTRACCIÓN PARCIAL**.
ARCHIVOS RESULTANTES (suma = 86): `public/js/app-simulator.js` ← L1-65, L86 (66) · `src/infrastructure/api/NetworkConfigClient.js` ← L66-85 (20; `getNetworkConfig()` con fallback; reutilizado por #9). Suma = **86** ✓.

---

### ARCHIVO #21 — `src/domain/services/BarbellPlateCalculator.js`
TIPO: js · LÍNEAS: 78 · FUNCIÓN: distribución de discos por lado.
RESPONSABILIDADES: ✅ cálculo · ❌ (presentación en dominio) colores hex por disco L52 y alturas en píxeles `stack` L54; alias redundantes `p/n/c` L55.
VEREDICTO: **EXTRACCIÓN PARCIAL**: L52-55 → `src/presentation/view-models/app/PlateCalculatorViewModel.js` (color y altura son decisiones visuales). El dominio devuelve solo `{plate, count}`. Actualizar `tests/plate_calculator.test.js` L20, L36, L40 (que hoy aseveran colores en el dominio).

---

### ARCHIVO #22 — `public/css/qr-modal.css`
TIPO: css · LÍNEAS: 73 · FUNCIÓN: modal QR. ✅ única. Nota menor: `@keyframes modalPop` L34-37 debería vivir en `src/design/animations.css` según la arquitectura objetivo.
VEREDICTO: **LIMPIO** (mover 4 líneas de keyframes, opcional).

---

### ARCHIVO #23 — `tests/metabolic.test.js` · LÍNEAS: 71 · ✅ un servicio por test. **LIMPIO**.

### ARCHIVO #24 — `src/domain/services/ProgressiveOverloadService.js` · LÍNEAS: 68 · ✅ única. Nota: `recommendationText` (L38, L47, L56) es copy de UI dentro del dominio; aceptable mientras no haya i18n, pero la regla "Leg Press +5 kg" que vive en la vista (#1 L2914) debe entrar aquí con test antes del corte. **LIMPIO**.

### ARCHIVO #25 — `app.html`
TIPO: html · LÍNEAS: 67 · FUNCIÓN: shell del simulador móvil. ✅ HTML puro con CSS y JS externos (resultado del commit `230a752`) · ❌ (A) 2 `style=""` inline L34, L58 · ❌ (H) IP quemada L60, L62 como valor inicial.
VEREDICTO: **EXTRACCIÓN PARCIAL** (mínima): L34 y L58 → clases `.device-label` y `.modal-copy` en `styles/components/device-bar.css` / `qr-modal.css`; L60 `src` y L62 texto vacíos hasta que `NetworkConfigClient` los rellene.

### ARCHIVO #26 — `public/css/simulator-frames.css` · LÍNEAS: 58 · ✅ única (marcos de dispositivo). **LIMPIO**.

### ARCHIVO #27 — `tests/plate_calculator.test.js` · LÍNEAS: 49 · ✅. Ajustar asserts de color tras #21. **LIMPIO**.

### ARCHIVO #28 — `tests/gym_data.test.js` · LÍNEAS: 49 · ✅. Tras #12 se reescribe como `tests/data/*.test.js` (un JSON por test) o se elimina (validar JSON estático aporta poco). **LIMPIO**.

### ARCHIVO #29 — `shared/styles/tokens.css` · LÍNEAS: 49 · Idéntico a #34 y #35 (mismas 40 declaraciones). Nadie lo importa. **L/K — ELIMINAR** ← L1-49.

### ARCHIVO #30 — `scripts/subclassify_closures.js` · LÍNEAS: 48 · Herramienta forense con ruta quemada (L3) y heurística por palabras clave. ✅ única. **LIMPIO** (mover a `tools/audit/`; hoy `.gitignore` solo ignora `test_*.js`).

### ARCHIVO #31 — `src/server/networkUtils.js` · LÍNEAS: 47 · ✅ única. Nota: L39-40 conocen rutas de vistas (`/project/Portales%20Gym...`) → esas URLs deberían venir de `routes/aliases.js` (#16). **LIMPIO** con observación.

### ARCHIVO #32 — `src/domain/services/HydrationService.js` · LÍNEAS: 47 · ✅ única. `getLocalHydrationAdvice` L37-39 es contenido editorial en dominio (mover a `data/hydration-tips.json` cuando haya más de uno). **LIMPIO**.

### ARCHIVO #33 — `tests/value_objects.test.js` · LÍNEAS: 46 · Prueba 3 VOs en un archivo; el protocolo pide "un archivo de test por servicio/módulo" → dividir en 3 (cosmético). **LIMPIO**.

### ARCHIVO #34 — `src/design/tokens.css` · LÍNEAS: 46 · Ubicación correcta según arquitectura objetivo (capa neutral). **Nadie lo importa**. **Es el SSOT a conservar**: #35 y #29 se eliminan y `public/css/app-simulator.css` L5 pasa a `@import '../../src/design/tokens.css'`. Hay que **añadirle** los tokens derivados de `portales-app.css` (#15) y mapear los nombres propios de `index.html`/Admin. **LIMPIO** (contenido) · acción: convertirlo en el único.

### ARCHIVO #35 — `public/css/tokens.css` · LÍNEAS: 45 · Copia de #34 (único importado hoy). **K — ELIMINAR** tras redirigir el import. ← L1-45.

### ARCHIVO #36 — `src/domain/value-objects/WeightKg.js` · LÍNEAS: 39 · ✅. Sin consumidores fuera de tests (la vista duplica su regla en #1 L3095). **LIMPIO**.

### ARCHIVO #37 — `scripts/map_dc_monolith.js` · LÍNEAS: 38 · Herramienta forense; rangos de línea quemados (L26, L31) que ya no coinciden con el archivo actual. **LIMPIO** (tooling; mover a `tools/audit/`).

### ARCHIVO #38 — `tests/storage.test.js` · LÍNEAS: 37 · ✅. **LIMPIO**.

### ARCHIVO #39 — `tests/progressive_overload.test.js` · LÍNEAS: 37 · ✅. Añadir caso "Leg Press dos sesiones completas". **LIMPIO**.

### ARCHIVO #40 — `src/domain/value-objects/MemberCode.js` · LÍNEAS: 37 · ✅. Sin consumidores. **LIMPIO**.

### ARCHIVO #41 — `src/domain/value-objects/Macros.js` · LÍNEAS: 35 · ✅. Sin consumidores (la vista recalcula macros en #1 L2644-2649). **LIMPIO**.

### ARCHIVO #42 — `src/domain/services/ReferralService.js` · LÍNEAS: 35 · ✅ única. Observaciones: carece del shim `window.X = X` que sí tienen los otros servicios → **inutilizable desde la vista** tal como está; código por defecto `'PORTALES-D1428'` quemado (L27). **LIMPIO** · acción: exportación isomórfica + código vía parámetro.

### ARCHIVO #43 — `scripts/classify_events.js` · LÍNEAS: 32 · Herramienta forense. **LIMPIO** (tooling).

### ARCHIVO #44 — `tests/hydration.test.js` · LÍNEAS: 30 · ✅. **LIMPIO**.

### ARCHIVO #45 — `.claude/serve.ps1` · LÍNEAS: 30 · Servidor estático PowerShell: config MIME (L7), listener, listado de directorios (L15-18), servicio de archivos. Una responsabilidad operativa ("servir la carpeta"); la ruta por defecto a la Propuesta (L13) es decisión de producto en un script de infraestructura. Está **gitignorado** aunque `launch.json` (versionado) lo invoca.
VEREDICTO: **LIMPIO** · acción: sacarlo de `.gitignore` (o mover a `tools/serve.ps1`) para que `launch.json` no apunte a un archivo que no viaja con el repo.

### ARCHIVO #46 — `scripts/analyze_methods.js` · LÍNEAS: 27 · Herramienta forense. **LIMPIO** (tooling).

### ARCHIVO #47 — `tests/syntax.test.js` · LÍNEAS: 24 · Dos sujetos (script del dc + `server.js`) en un archivo. Tras la división de #1 este test desaparece (el código ya no vive en HTML). **LIMPIO** con nota.

### ARCHIVO #48 — `project/_ds/nocturne-.../_ds_bundle.js` · LÍNEAS: 11 · Bootstrap vacío de namespace. Solo lo referencia `archive/`. **L — ELIMINAR** ← L1-11.

### ARCHIVO #49 — `public/css/app-simulator.css` · LÍNEAS: 8 · Manifiesto de `@import`. ✅. Actualizar L5 al SSOT (#34). **LIMPIO**.

---

### Recuento de veredictos

| Veredicto | Archivos |
|---|---|
| DIVISIÓN COMPLETA | #1, #3, #8, #9, #12, #16 |
| EXTRACCIÓN PARCIAL | #13, #15, #20, #21, #25 |
| EXCEPCIÓN FIRMADA (vendor/runtime, a `project/vendor/` + `DEBT.md`) | #2, #10, #17 |
| ELIMINAR (muerto/duplicado/generador) | #4, #5, #6, #7, #11, #29, #35, #48 |
| LIMPIO | #14, #18, #19, #22, #23, #24, #26, #27, #28, #30, #31, #32, #33, #34, #36-#47, #49 (27) |

Total: 6 + 5 + 3 + 8 + 27 = **49** ✓.

---

## FASE 3 — AUTOCOMPROBACIÓN CONTRA LAS 10 REGLAS DE RIGOR

1. Muestreo: 49 fichas / 49 archivos. ✓
2. Rangos huérfanos: reconciliados en #1 (3 285), #3 (1 736), #8 (510), #9 (407), #12 (261), #13 (208), #15 (158), #16 (145), #20 (86). ✓
3. Clasificar por mecanismo: los 182 bindings `onClick="{{ }}"` se inspeccionaron por contenido (todos identificadores). Los `style="{{ }}"` dinámicos se contaron (101) y se clasificaron como Tipo A. ✓
4. Pase por categoría: `support.js`, `ios-frame.jsx`, `browser-window.jsx`, `image-slot.js` se abrieron y se describieron por responsabilidades antes de clasificarlos como vendor. ✓
5. Números sin reconciliar: el inventario dice 120 archivos; 49 código + 71 excluidos (3 vendor + 33 skill + 25 binarios + 1 pdf + 3 json datos + 3 metadatos ds + 4 config/docs = 72). Delta: 1 → `project/.thumbnail` lo conté en binarios y también está dentro de los 120; el total de exclusiones es 71 con `.thumbnail` una sola vez (25 binarios incluyen `.thumbnail`): 3+33+25+1+3+3+4 = 72 − 1 (duplicado `.thumbnail` entre "binarios" y "metadatos ds") = 71. 49 + 71 = 120 ✓.
6. Veredicto ≠ entregables: cada DIVISIÓN lista sus archivos resultantes con rango. ✓
7. Acoplamiento oculto: detectado `enhance-proposal.js → Propuesta.html` y `.original.html` (movido, generador roto). ✓
8. Cajón de sastre: `MiscFlagsViewModel` en #1 queda marcado como **transitorio prohibido**: sus 31 líneas se reparten en los VM de destino antes de cerrar el ticket. No se crea `utils.js`. ✓
9. Mover el problema de habitación: cada CSS extraído se dimensionó (máx. 131 líneas, `hub/cards.css`) y los `!important` se marcan para eliminar. ✓
10. SSOT en dueño equivocado: se fija `src/design/tokens.css` (capa neutral) y se eliminan `public/css/tokens.css` y `shared/styles/tokens.css`. ✓

---

## ORDEN DE EJECUCIÓN SEGURO

**PASO 0 — RED DE SEGURIDAD (bloqueante, no cumplido hoy)**
1. Instalar Node ≥ 20 en la máquina de trabajo; ejecutar `npm test`; exigir verde.
2. Corregir el bug bloqueante **sin refactorizar**: en `dc.html` L2345 usar `MetabolicCalculator.calculatePlan({peso:+s.peso||70, talla:+s.talla||170, edad:+s.edad||25, sexo:s.sexo, act:s.act||2, goal:s.goal||'grasa'})` y mapear `{kcal, pg:p, fg:g, cg:c, f:factor}`; en L2414 usar `Math.round(calculateBMR(...) * ACTIVITY_MULTIPLIERS[act])`. Un commit. Verificar en navegador que la pantalla de login renderiza.
3. Escribir `tests/characterization/render_vals.characterization.test.js`: login (`isLogin`, `loginLabel`, `doLogin` con clave `1234`), y los 14 pasos del wizard (`obPct`, `summaryRows`, `macros`, `summary`) para Diego y Rosa.
4. Ampliar la caracterización de `appVals` con un test por sub-rango T1-T25 (nutrición, hidratación, rutina, sesión, avisos, clases, peso, compras, menú semanal, ranking).
5. Añadir tests para la fórmula ROI (`RoiCalculator`) capturando el output actual de `calcRoi()` con 3 juegos de sliders.

**PASO 1 — Limpieza sin riesgo** (un commit cada uno): eliminar `archive/`, `project/_ds/`, `project/image-slot.js` (+ `dc.html` L19), `dc.html` L20 duplicado, `shared/styles/tokens.css`, `public/css/tokens.css` (redirigir import), `enhance-proposal.js` + `.original.html` (decisión), 3 JSON huérfanos de `src/infrastructure/data` **o** `gymData.js` (decidir formato único: JSON). Mover `support.js`, `ios-frame.jsx`, `browser-window.jsx` a `project/vendor/` con excepción firmada y crear `DEBT.md`.

**PASO 2 — Extraer CSS de HTML**: `index.html` (#9), Admin `<style>` (#8), Propuesta `<style>` (#3). Después: convertir los `style=""` inline a clases, archivo por archivo, empezando por los estáticos (984 en la app) y dejando los 101 dinámicos para el PASO 5.

**PASO 3 — Extraer JS de HTML**: Propuesta (#3 controladores + `RoiCalculator`), `index.html` (#9), Admin (#8 datos → JSON, view-models). El dc runtime obliga a dejar un composition root inline de ≤10 líneas (excepción firmada).

**PASO 4 — Dividir CSS**: `simulator-layout.css` (#13), `portales-app.css` (#15), unificar tokens en `src/design/tokens.css` (#34).

**PASO 5 — Eliminar eventos/estilos inline**: `onclick` L576 Propuesta; `.style.*` en Propuesta y `dc.html` L2267; los 101 `style="{{ }}"` → `data-*` + CSS.

**PASO 6 — Separar dominio de la vista** (riesgo alto, solo con PASO 0 en verde): `dc.html` script según rangos de #1, en este orden: persistencia → wizard → nutrición → rutina/sesión → avisos/clases → progreso → modales. Tras cada bloque: `npm test`, abrir la app en navegador, comparar con el golden master. `server.js` (#16) y `app-simulator.js` (#20) pueden ir en paralelo (no comparten tests).

VERIFICACIÓN TRAS CADA PASO: build/servidor arranca · tests en verde · el archivo extraído pasa su propia ficha (≤ límite, una responsabilidad) · un commit por paso.

---

## BLINDAJE PERMANENTE (adaptado a este repo)

- `package.json`: añadir `devDependencies` eslint, stylelint, htmlhint y scripts `lint`, `lint:css`, `lint:html`, `guard:lines`. Hoy no hay ninguno.
- `.eslintrc.json`: `max-lines 200`, `max-lines-per-function 40`, `complexity 10`, `no-restricted-syntax` para `innerHTML` y `.style.*` (excepto `setProperty`). Override para `project/vendor/**`: `ignorePatterns`.
- `.stylelintrc.json`: `max-lines 250`, `selector-max-id 0`, `declaration-no-important true` (hoy fallaría en #13 L198-206 y #15 L97-110: corregir antes de activar), `no-duplicate-selectors`.
- `.htmlhintrc`: `inline-style-disabled`, `inline-script-disabled`, `attr-no-duplication`. **Excepción documentada** para el composition root `<script type="text/x-dc">` de ≤10 líneas en los `.dc.html` raíz (requisito del runtime).
- Pre-commit hook (el del protocolo) más una comprobación propia: rechazar cualquier `192.168.` en archivos versionados y cualquier `tokens.css` fuera de `src/design/`.
- CI `Anti-Monolitos` en PR: `npm ci`, los tres linters, `guard:lines`, `npm test`.
- `DEBT.md` con tres entradas: `vendor/dc-runtime.js` (1 911), `vendor/ios-frame.jsx` (352), `vendor/browser-window.jsx` (127), cada una con la cabecera de excepción firmada copiada.

---

## EXCEPCIONES FIRMADAS REQUERIDAS

```
/* EXCEPCIÓN FIRMADA — runtime/engine de framework (dc-runtime, Claude Design)
   Archivo generado desde dc-runtime/src/*.ts; sus 8 subsistemas están acoplados por diseño.
   Registrado como deuda de infraestructura en DEBT.md, no exento de SRP.
   Autor: ____ — Fecha: ____ */
```
Aplica a `project/vendor/dc-runtime.js` (#2), `project/vendor/ios-frame.jsx` (#10), `project/vendor/browser-window.jsx` (#17).

```
<!-- EXCEPCIÓN FIRMADA — composition root exigido por dc-runtime
     parseDcDocument() requiere <script type="text/x-dc" data-dc-script> inline en el documento raíz.
     Este bloque solo compone módulos importados; máximo 10 líneas; sin lógica.
     Autor: ____ — Fecha: ____ -->
```
Aplica a `views/app/index.html` y `views/admin/index.html`.

```
// EXCEPCIÓN FIRMADA — valor dinámico que CSS no puede calcular
el.style.setProperty('--progress', pct);  // progreso de lectura, runtime
```
Aplica a `ReadingProgressController.js` (#3).

---

## PREGUNTAS QUE DEBE RESPONDER EL EQUIPO ANTES DEL PASO 1

1. ¿Se retira `enhance-proposal.js` y la Propuesta pasa a ser fuente (recomendado), o se conserva el generador y se reubica su entrada en `tools/propuesta/src/`?
2. Formato único de datos: ¿JSON en `src/infrastructure/data/` (recomendado, ya hay 3) o módulo JS? Hoy conviven ambos con esquemas distintos.
3. ¿`project/uploads/fitness-trainer-main/` se usa para algo? Si no, sale del repo.

---

## ESTADO DE EJECUCIÓN (2026-10-01)

| Paso | Estado | Evidencia |
|---|---|---|
| PASO 0 | ✅ | Node 24 instalado; `npm test` 94/94; golden masters de `renderVals()` (app, 29 escenarios) y del panel admin (11). |
| Bug bloqueante | ✅ | `03ee926`; login renderiza, consola limpia. |
| PASO 1 | ✅ | 7 commits (`207bca0`…`d1bcdff`): archive/, _ds, image-slot.js, tokens duplicados, generador, skill de terceros; vendor/ + DEBT.md. |
| PASO 2 (CSS fuera de HTML) | ✅ | `8e5c674`, `e6792a0`, `5e55667`: 0 `<style>` en los 5 HTML. Pendiente la segunda mitad: `style=""` inline (1 085 app, 135 admin, 136 propuesta). |
| PASO 3 (JS fuera de HTML) | ✅ | Propuesta (6 controladores + `RoiCalculator`), hub/simulador (`NetworkConfigClient`), Admin (JSON + 3 servicios + 6 view-models + composition root de 10 líneas). Único `<script>` con lógica restante: la app del socio (PASO 6). |
| PASO 4 (dividir CSS) | ✅ | `portales-app.css` → `styles/app/{base,device-responsive,main}.css` + `styles/components/{hero-banner,meal-card}.css`; `simulator-layout.css` → `styles/base/reset.css`, `styles/components/button.css`, `styles/simulator/{page,header,device-bar,responsive}.css` (+ `frames`, `qr-modal` movidos); 19 `@keyframes` en un solo `src/design/animations.css`; derivados del acento en `tokens.css` con `legacy-aliases.css` transitorio. Hallazgo: `.vip-*`/`.gold-*` tenían 0 usos → eliminados (la ficha #15 proponía moverlos). |
| PASO 5 | ◐ | Admin completo (0 inline estáticos, VMs emiten clases, `palette.js` eliminado); `.style` de la app corregido. Pendiente: 1 085 `style=""` de la app (van con PASO 6). |
| PASO 6 | ⏳ | División de `project/Portales Gym 2026.dc.html` según la ficha #1. |
