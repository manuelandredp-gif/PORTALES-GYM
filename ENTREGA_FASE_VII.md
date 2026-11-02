# Entrega Fase VII — progreso, avisos, métricas, retención y eliminación de cuenta

Rama `feat/fase-vii-claude` · worktree `C:\Users\Manuel_Dongo\Documents\Codex\2026-11-02\portales-claude-fase-vii` · base `8b41cb5` (rama `feat/fases-iii-vi`) · 2026-11-02 · autor: Claude.

> **Fase VII no cerrada.** Nada se desplegó: ni migraciones, ni Edge Function, ni datos. Ninguno de los tres criterios de salida está demostrado contra Supabase real. Lo verificado es local (PGlite, Node con dobles, pruebas de widgets).

## 1. Aislamiento
- Estado registrado antes de tocar nada: rama `feat/fases-iii-vi`, commit `8b41cb5`, 10 archivos Dart modificados sin commit (formato de Codex: `failure.dart`, `result.dart`, `auth_repository.dart`, `member_card_screen.dart`, …) y `work/` sin seguimiento. **No se trasladaron ni se tocaron**; esta rama no modifica ninguno de esos 10 archivos.
- Sin push, sin producción, sin dependencias nuevas, sin cambios de SDK ni de `pubspec`.

## 2. Qué funciona (con el tipo de prueba que lo respalda)

| Área | Implementado | Respaldado por |
|---|---|---|
| Progreso | Peso: se reutiliza `WeightHistoryPanel`/`record_member_weight` sin cambios. Medidas (cintura, cadera, pecho, brazo, muslo, % grasa) con validación local y en servidor, una fila por día, historial, gráfico por medida y borrado confirmado. Fotos privadas: galería → reducción a ≤1280 px PNG (sin EXIF/ubicación) → subida al bucket privado con la sesión del socio → `register_progress_photo` comprueba ruta propia y objeto existente; límite 60; URLs firmadas de 1 h; borrado archivo→fila. Caché local para ver medidas sin conexión. | PGlite `progress_tracking_test.sql`; Flutter `progress_panels_test.dart`, `photo_compressor_test.dart`, `phase7_models_test.dart` |
| Avisos (app) | `/avisos` (filtros por tipo, «Nuevo», recuento sin leer, vacío, error, sin conexión con lista guardada) y `/avisos/:id` (marca leído solo si el servidor acepta). Acceso desde Inicio con número de no leídos. | PGlite `notices_publishing_test.sql`; Flutter `notices_test.dart` |
| Avisos (panel) | Lista con estado (borrador/programado/publicado/archivado), audiencia, lecturas y tasa (fórmula del MVP); crear, editar (conserva fecha original), programar, borrador, archivar. Coach: solo lectura en RLS; el panel no le ofrece publicar. | PGlite; Flutter `phase7_admin_test.dart` |
| Dashboard / retención / asistencia | `admin_dashboard(días)`: socios activos, visitas hoy, presentes estimados (llegadas de 90 min, fórmula del MVP), adherencia media, riesgo alto/medio, vencen en 7 días, asistencia diaria, llegadas por día×hora (niveles del MVP), lista de riesgo. Reglas configurables en `gym_retention_rules`; guardar siempre deja **pendiente de validación**; solo `owner` valida. Sin aforo en BD → no se muestra % de ocupación. | PGlite `retention_metrics_test.sql`; Flutter |
| Eliminar cuenta | `/perfil/eliminar`: casilla + palabra «ELIMINAR» + última confirmación. Edge `eliminar-cuenta` (JWT del propio usuario, confirmación exacta, solo rol socio) → `begin_member_account_deletion` (bloqueo inmediato, borrado de salud/personales, anonimiza asistencia, IA e invitaciones) → barrido de carpeta de fotos y avatar → `auth.admin.deleteUser` → `finish_member_account_deletion`. Idempotente ante reintentos. App: limpia caché y cola local solo de ese usuario, cierra sesión y va al login. | PGlite `account_deletion_test.sql` (fixtures desechables, simula la cascada de Auth); Node `account_deletion_test.ts` (7 pruebas con dobles); Flutter `delete_account_test.dart` |

## 3. Pruebas negativas incluidas
- **Entre gimnasios:** socio/admin de B no lee progreso, fotos, avisos, dashboard ni reglas de A; admin B no edita ni archiva avisos de A; Storage de otra carpeta invisible y sin escritura.
- **Entre usuarios:** RPC con `p_member` ajeno → 42501; `notice_visible_to` no es ejecutable por clientes (evita sondear audiencia/riesgo de otro socio); lectura directa de `notices` solo devuelve los dirigidos.
- **Roles:** coach lee medidas de su socio pero nunca fotos; admin tampoco ve fotos; coach y socio no ven dashboard ni cambian reglas; admin no valida reglas (solo owner); socio/coach no publican; el personal no puede darse de baja desde la app.
- **Escrituras directas** a `progress_entries`, `progress_photos`, `notices`, `notice_reads` → `insufficient_privilege`.
- **Eliminación:** el cliente no ejecuta las RPC de baja ni lee `account_deletions`; la cuenta bloqueada no lee avisos ni escribe; otro socio conserva sus datos; la cascada de `auth.users` no queda bloqueada por FKs.
- **Mutaciones:** se alteraron temporalmente 4 controles (sondeo de audiencia, vencidos en riesgo, peso sin borrar, sin comprobar objeto en Storage) y cada suite los detectó.

## 4. Pendiente (no está hecho ni verificado)
1. **Desplegar** las 4 migraciones y `eliminar-cuenta` en dev con dry-run y autorización; correr las 4 suites con pgTAP real (`supabase test db`).
2. Demostrar los criterios de salida en dev: aviso publicado visible en la app; dashboard con datos reales; cuenta de prueba desechable eliminada que no puede volver a entrar y cuya carpeta de fotos queda vacía. **No usar cuentas reales (Diego Mamani incluido).**
3. Validación del dueño de las reglas de riesgo (tarea humana).
4. Materializar métricas / `pg_cron`: no se hizo; medir primero `admin_dashboard`, `list_my_notices` y la política RLS de `notices` (evalúa `member_risk_snapshot` para avisos «en_riesgo») con volumen real.
5. Teléfono real: elegir foto de galería, orientación EXIF tras el redimensionado, tamaño final del PNG, URLs firmadas y cierre de sesión tras borrar el usuario.
6. Decisión del dueño: JPEG/WebP con pérdida requeriría una dependencia (p. ej. `image`, ya transitiva vía `pdf`); hoy se sube PNG reducido (≤1,9 MB). Cámara directa requeriría `image_picker` (no agregado).
7. Cola offline de medidas/fotos (§6.2 «registro local; fotos se suben luego»): hoy requieren conexión y lo dicen; la lectura sí funciona sin conexión.
8. Push al publicar (Fase VIII): `notice_audience_members(p_notice)` (solo service_role) ya devuelve la audiencia; `push_sent_at` sin usar.
9. «Marcar contactado» en retención y «máquinas más escaneadas» (no hay registro de escaneos): no implementados.
10. `lib/admin/widgets/proximamente.dart` quedó sin uso.

## 5. Archivos
**Migraciones nuevas (no desplegadas):** `supabase/migrations/20261102000100_progress_tracking.sql`, `…0200_retention_metrics.sql`, `…0300_notices_publishing.sql`, `…0400_account_deletion.sql`.
**SQL tests nuevos:** `supabase/tests/{progress_tracking,retention_metrics,notices_publishing,account_deletion}_test.sql`. **Modificado:** `rls_escrituras_test.sql` (la foto directa ahora debe fallar; se registra por RPC).
**Edge:** `supabase/functions/eliminar-cuenta/index.ts`, `_shared/account_deletion.ts`, `_shared/account_deletion_test.ts`.
**Flutter nuevos:** `lib/core/models/{progress,gym_notice,gym_dashboard}.dart`; `lib/core/repositories/{progress,notice,gym_metrics,account_deletion}_repository.dart`; `lib/data/repositories/{rpc_failures,supabase_progress_repository,supabase_notice_repository,supabase_gym_metrics_repository,supabase_account_deletion_repository}.dart`; `lib/data/services/photo_compressor.dart`; `lib/socio/features/progress/*`; `lib/socio/features/notices/*`; `lib/socio/features/profile/delete_account_screen.dart`; `lib/admin/features/notices/*`; `lib/admin/features/dashboard/*`.
**Flutter modificados (cambios mínimos):** `routing/socio_router.dart` (3 rutas), `admin/admin_shell.dart` (2 secciones), `home_screen.dart` (acceso «Avisos»), `profile_screen.dart` (botón eliminar), `history_screen.dart` (2 paneles), `data/local/local_database.dart` (`forgetAccount`).
**Pruebas Flutter nuevas:** `test/core/models/phase7_models_test.dart`, `test/data/photo_compressor_test.dart`, `test/socio/{progress_panels,notices,delete_account}_test.dart`, `test/admin/features/phase7_admin_test.dart`, `test/support/phase7_fakes.dart`.
**Dependencias:** ninguna.

## 6. Comandos ejecutados y resultados reales
Todo en local (Windows, Flutter 3.47.6, Node 24.13.0). **Ninguna ejecución contra Supabase real.**

| Comando | Resultado |
|---|---|
| `cd scripts && node check_database.mjs` (PGlite, sin pgTAP real) | 43 migraciones OK; `catalog_reimport_idempotent` PASS; 1125 alimentos / 1200 recetas; **21/21 suites PASS** (17 previas + 4 nuevas). La primera corrida falló en `rls_escrituras_test.sql` (escritura directa de foto) → aserción actualizada al nuevo diseño → PASS. |
| Mutaciones temporales en copia aislada (4) | Las 4 detectadas por su suite (`Sondeó audiencia ajena`, `Activos: 7`, `Quedan datos en member_weight_history`, `Registró foto inexistente`). |
| `node --test supabase/functions/_shared/account_deletion_test.ts` (dobles) | 7/7 PASS. `deno check` no ejecutado (Deno no instalado). |
| `flutter analyze` | No issues found. |
| `flutter test` (suite completa) | **326 PASS**, 0 fallos (incluye 40 nuevas: modelos 10, compresor 3, progreso 6, avisos 7, eliminación 5, panel 9). |
| `flutter test … --dart-define=LAYOUT_PREVIEW_DIR=…` | 27 PASS y 15 capturas generadas. |

Tipos de verificación: **local** (PGlite con stubs de auth/storage; Node; widgets), **con dobles** (repositorios falsos, Storage/Auth simulados), **servidor real: ninguna**.

## 7. Capturas
Renders de pruebas de widgets con dobles (no dispositivo, no servidor): `C:\Users\Manuel_Dongo\Documents\Codex\2026-11-02\fase-vii-capturas\index.html`. Generar de nuevo con:
`flutter test test/socio/progress_panels_test.dart test/socio/notices_test.dart test/socio/delete_account_test.dart test/admin/features/phase7_admin_test.dart --dart-define=LAYOUT_PREVIEW_DIR=<carpeta>`

## 8. Para Codex: revisar e integrar
1. `git log 8b41cb5..feat/fase-vii-claude` y revisar por commit (SQL → Edge → cliente → docs).
2. La rama no toca tus 10 archivos con cambios locales; un `merge` o `cherry-pick` sobre `feat/fases-iii-vi` no debería chocar con ellos. Posibles roces con tu trabajo de fase VIII: `socio_router.dart`, `admin_shell.dart`, `home_screen.dart`, `local_database.dart`.
3. `cd scripts && node check_database.mjs` (43 migraciones + 21 suites); `node --test supabase/functions/_shared/account_deletion_test.ts`; `bash scripts/verificar.sh`.
4. `index.ts` de `eliminar-cuenta` no se comprobó con `deno check` (Deno no está instalado aquí). Revisar tipos y desplegar con `verify_jwt` activo.
5. Al desplegar: aplicar las 4 migraciones en orden (0300 depende de `member_risk_snapshot` de 0200), `NOTIFY pgrst, 'reload schema'`, y probar con cuentas desechables.
6. Integración Fase VIII: push al publicar con `notice_audience_members`; estados sin conexión para medidas/fotos; medición de rendimiento de métricas antes de materializar.

## 9. Corrección de la revisión de Codex (R1–R4, base `8c6dd62`)

Commits nuevos (sin reescribir los anteriores, sin push ni despliegue):
`315340a` R1 · `835c016` R2 · `b3ae5e5` R3/R4 SQL · `7b62721` R3/R4 cliente · y este informe.

| Hallazgo | Corrección | Prueba |
|---|---|---|
| **R1** borrado de Storage incompleto | `listTree` recorre subcarpetas y pagina (offset/limit, orden por nombre); límites explícitos `pageSize/maxPages/maxObjects/maxDepth/maxSweeps`. Agotar un límite, un nombre extraño o un objeto que reaparece → `StorageLimitError` → 502 `retry`, sin `deleteUser` ni `deleted:true`. Avatar: solo `{member_id}.{jpg,jpeg,png,webp}` exactos, en todas las páginas, y se comprueba que no quede. | Node con dobles (10/10): carpetas anidadas, >1 página (pageSize 2), avatar en página posterior, parecidos (`{id}-copia.jpg`, `{id}.jpg.bak`, otro socio, `{id}x/`) intactos, agotamiento de páginas/objetos/profundidad y objeto persistente sin falso éxito. |
| **R2** cambio de cuenta durante la baja | La pantalla captura la cuenta al abrir y la revalida antes y después del diálogo; el repositorio exige `expectedMemberId`, lee identidad y token **juntos** y fija `Authorization`; devuelve `AccountDeletionReceipt(memberId)`. La limpieza local usa solo ese id; si la sesión ya es otra, no se cierra ni se anuncia la baja. El texto «Tu cuenta no se modificó» se sustituyó por «No pudimos confirmar si la cuenta se eliminó…». | `MockClient` real: con la respuesta retenida y cambio A→B, el comprobante es de A y **la cabecera enviada es la de A** (antes salía con el token de B: `functions.invoke` lee el token tras un `await`; fallo real encontrado por esta prueba). Widgets: A→B con éxito de A → B sin `cerrarSesion`, sin limpiar `member-b`, `member-a` y `member-a:gym-a` limpios; cambio durante la confirmación → no se envía nada. |
| **R3** registro de foto incierto | `addPhoto` anota la ruta (UUID estable) en `progress_pending_photos` antes de subir; ante timeout/red conserva archivo y entrada; `load()` reconcilia: si la foto ya figura se descarta la entrada, si no se reintenta `register_progress_photo` con la misma ruta; solo un rechazo `22023/42501` borra el archivo. SQL: el reintento de una ruta ya registrada devuelve el estado **antes** del control de cupo. | `MockClient` + SQLite: confirmación tardía (registro hecho, respuesta perdida) sin DELETE y reconciliada sin segundo registro; timeout y reintento con la misma ruta; rechazo explícito con DELETE. PGlite: reintento con 60 fotos devuelve 60 sin error. |
| **R4** identidad/gimnasio en caché | Ámbito local `uid:gym_id` (ya cubierto por `forgetAccount`); el `gym_id` viene del servidor (`get_my_progress`, cada aviso) y debe coincidir con el contexto cargado; sin conexión solo se lee la copia de ese gimnasio. `photoUrl`, `addPhoto`, `deletePhoto`, `markRead` y `load` revalidan socio+gimnasio tras cada espera; rutas de foto fuera de `{gym}/{uid}/` se rechazan sin petición. Providers (`readInScope`, `MyNoticesController`) descartan resultados si el contexto cambió. | `MockClient` + SQLite (11): copia por uid/gimnasio y no reutilizada con otro gimnasio, respuesta del servidor con otro `gym_id`, mismo uid cambia de gimnasio durante la espera, URL firmada retenida + cambio de cuenta, `markRead` retenido + cambio, avisos de otro gimnasio no se guardan. |

**Comandos y resultados reales (todo local; ninguna verificación contra Supabase):**
- `node --test supabase/functions/_shared/account_deletion_test.ts` → 10/10 PASS (dobles).
- `node scripts/check_database.mjs` (PGlite) → 43 migraciones, 21/21 suites PASS, incluida la nueva aserción R3.
- `flutter analyze` → No issues found. `flutter test` → **343 PASS** (17 nuevas: 11 de ámbito, 4 del repositorio de baja, 2 de widgets R2).
- **Bloqueo:** `deno check supabase/functions/eliminar-cuenta/index.ts` no se pudo ejecutar (Deno no está instalado y no se instalan runtimes). El adaptador `list` ahora pasa `limit/offset/search/sortBy` y marca carpetas con `id === null`; revisar sus tipos con ese comando.

**Notas para la segunda revisión:**
- Las migraciones 0100 y 0300 se modificaron en commit nuevo porque nunca se desplegaron; si alguna ya se hubiera aplicado en algún entorno, convertir el cambio en migración incremental.
- La política `avatars_write` permite subir cualquier nombre que contenga el uid (`position(uid in name)>0`); la baja solo borra los nombres exactos que exige R1. Convendría restringir la política a `{gym}/{uid}.{ext}` para que no puedan existir avatares fuera de ese patrón.
- Fase VII sigue **no cerrada**: criterios de salida pendientes de despliegue autorizado y prueba con cuentas desechables.
