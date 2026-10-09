# DEBT.md — Deuda arquitectónica registrada

Reglas: cada entrada tiene dueño, motivo arquitectónico y condición de salida. Una excepción que no esté aquí **y** firmada en el archivo es una violación del Protocolo Anti-Monolitos. Auditoría de referencia: `AUDITORIA_ANTI_MONOLITOS.md` (2026-10-01).

## Excepciones firmadas (runtime / vendor)

| Archivo | Líneas | Tipo | Motivo | Condición de salida |
|---|---|---|---|---|
| `project/vendor/dc-runtime.js` | 1 917 | runtime/engine | Runtime "dc" de Claude Design, generado desde `dc-runtime/src/*.ts`. 8 subsistemas acoplados por diseño (parser, compilador, evaluador, factoría React, carga externa, helmet, CSS base, boot). Contiene CSS como string e `innerHTML` propios de un compilador de templates. | Sustituir el runtime de prototipo por el framework de producción elegido para la app (la vista deja de depender de `<x-dc>`). |
| `project/vendor/ios-frame.jsx` | 356 | vendor/starter | Marco de dispositivo iOS. 7 componentes y CSS-in-JS en un archivo; lo regenera `copy_starter_component`. Solo se usa `IOSDevice`. | Reemplazar por un marco CSS propio (`styles/components/device-frame.css`) o dividir cuando se congele la versión. |
| `project/vendor/browser-window.jsx` | 131 | vendor/starter | Ventana Chrome simulada para el panel admin. 5 componentes, CSS-in-JS. | Misma condición que `ios-frame.jsx`. |

## Deuda de datos

| Qué | Dónde | Decisión | Pendiente |
|---|---|---|---|
| Catálogos y seeds en módulo JS (`PortalesGymData`) | `project/data/gymData.js` (261 líneas) | Formato único: **JSON en `src/infrastructure/data/`**. `foods.json`, `substitutes.json`, `leaderboard.json` son el esquema canónico (objetos con claves, no arrays posicionales). | PASO 6 / ficha #12: la vista deja de leer `_GD.FOODS/SUBS/LEADERS` y consume los JSON; `gymData.js` se divide en los JSON listados en la ficha y desaparece. Hasta entonces los tres JSON no tienen consumidor. |

## Decisiones tomadas (2026-10-01)

1. `enhance-proposal.js` **retirado**. Estaba roto (leía `Propuesta_Portales_Gym_2026.original.html` desde cwd y el archivo vivía en `archive/`). `Propuesta_Portales_Gym_2026.html` es la fuente y se divide según la ficha #3.
2. Formato de datos único: JSON (ver tabla anterior).
3. `project/uploads/fitness-trainer-main/` eliminado: 0 referencias en el proyecto.

## Composition roots inline (requisito del runtime, pendiente de aplicar en PASO 3/6)

`support.js → parseDcDocument()` exige en el documento raíz un `<x-dc>` con el template y un `<script type="text/x-dc" data-dc-script>` inline. Cuando se divida el monolito, ese bloque queda en `views/app/index.html` y `views/admin/index.html` con ≤ 10 líneas, sin lógica, con la excepción firmada del protocolo.

## Convergencias al SSOT registradas en PASO 2 (2026-10-01)

Al extraer el CSS, los tokens locales de cada página se mapearon al SSOT y se aceptaron estas diferencias visuales mínimas (todas verificadas en navegador):

| Página | Token local → SSOT | Antes → Después |
|---|---|---|
| Hub (`index.html`) | `--text` → `--tx` | `#f4f4f6` → `#f4f4f5` |
| Hub | `--muted` → `--tx-muted` | `#8c8c94` → `#86868c` |
| Hub | `--surface-card` → `--s2` | `#15161d` → `#1a1a1d` |
| Hub | `--acc-hover` → `--acc-bright` | `#ffe229` → `#FFD600` |
| Hub | `--acc-glow` (45 %) → **nuevo** `--acc-glow-strong` | sin cambio |
| Admin | `--s2` | `#191a1d` → `#1a1a1d` |
| Admin | `--el` → `--shadow-card` | `0 10px 30px .55` → `0 10px 34px .65` |
| Admin | `--line` → `--border` | `rgba(255,255,255,.07)` → `.08` |

Pendiente PASO 4: `project/css/portales-app.css` define `riseIn` con 18px frente a los 14px de `src/design/animations.css`; al absorber sus keyframes hay que elegir uno (o nombrar dos).

## PASO 3 (2026-10-01) — decisiones y excepciones añadidas

- **Admin carga sus datos por fetch**: `AdminDataRepository` lee 7 JSON tras el montaje; el primer render muestra listas vacías durante milisegundos. Si molesta, la alternativa es un `<script type="application/json">` inline (datos en la vista, violación H) o un paso de build; se prefirió fetch.
- **`ChurnRiskService` no existe**: el nivel de riesgo (`Alto`/`Medio`) viene etiquetado en `risk.json`; la vista solo lo colorea. Si algún día se calcula a partir de días sin venir, nace el servicio con su test.
- **Preferencia de lectura de la propuesta**: ahora `portales_gym_v2:propuesta_view_mode` vía `StorageAdapter`. La clave antigua `portales_propuesta_view_mode` no se migra (prototipo).
- **Excepciones firmadas nuevas**: composition root inline del Admin (10 líneas, comentario `//` dentro del script) y `setProperty('--reading-progress')` en `ReadingProgressController.js`.
- **`src/design/palette.js`** duplica 6 colores de `tokens.css` para los view-models (el runtime dc recibe colores como valores). Es deuda de SSOT asumida hasta que los `style="{{ x.bg }}"` del template se conviertan en clases/`data-state` (segunda mitad del PASO 2, tras PASO 6).

## PASO 4 (2026-10-01) — decisiones

- **`src/design/legacy-aliases.css`** es deuda transitoria declarada: mapea los nombres cortos que usan los templates dc (`--mut`, `--disp`, `--el`, `--el2`, `--line`, `--a5…--a22`, `--accTx*`, `--c2a*`, `--c2tx`, `--warnBg/Tx`) a los tokens canónicos nuevos de `tokens.css` (`--tx-muted`, `--font-disp`, `--shadow-card`, `--shadow-sheet`, `--acc-a*`, `--acc-text*`, `--c2-a*`, `--c2-text`, `--warn-bg/text`). Se borra cuando los `style=""` del template pasen a clases (PASO 5/6); hasta entonces es el único sitio con esos nombres.
- **`riseIn` unificado en 18px** (antes 18px en la app y 14px en el panel admin). Delta visual en el admin: 4px más de desplazamiento en una animación de 0,4 s.
- **`!important` restantes y por qué**: `styles/app/device-responsive.css` (7, firmado: vence estilos inline de `vendor/ios-frame.jsx` y del template; cae con el marco iOS a CSS) y `styles/propuesta/{mobile-reading,print}.css` (64, heredados del generador retirado; se revisan al convertir los 168 `style=""` de la Propuesta en clases). `simulator-layout.css` perdió sus 7 por especificidad + orden de cascada, verificado en navegador a 400px y 1200px.
- **Código muerto detectado al cortar**: `.vip-perspective/.vip-flipper/.vip-face/.vip-back/.vip-flipped/.gold-shimmer/.gold-border` (0 usos en templates) eliminados; `--a5` y `--accMid` no tienen consumidor pero se conservan como tokens.

## PASO 5 parcial y cierre para demo (2026-10-01)

- **Admin: PASO 5 completo.** 0 estilos estáticos inline; 6 atributos `style` con solo `--pct`/`--delay` (excepción firmada).
- **App del socio: PASO 5 pendiente.** 1 085 `style=""` (102 dinámicos) siguen en `project/Portales Gym 2026.dc.html`; se convierten junto con la división del monolito (PASO 6, ficha #1), porque sus valores salen de `appVals()`.
- **Despliegue**: el sitio es estático; `server.js` es opcional (solo `/api/config`). Ver `DEPLOY.md`.
