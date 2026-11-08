# Entrega — Notificaciones push del servidor (Fase VIII, backend)

Rama `feat/notificaciones-servidor` (desde `093fd45`) · 2 de noviembre de 2026 · Claude.

**Estado:** código y pruebas locales. **Nada desplegado ni activado.** No existe
proyecto Firebase, credencial FCM, cron ni secreto en Vault. No se envió ninguna
notificación real ni se tocó Supabase dev/producción, cuentas o la cuenta de Diego.

## 1. Archivos

| Archivo | Contenido |
|---|---|
| `supabase/migrations/20261102000600_notification_delivery.sql` | Preferencias, dispositivos, cola de eventos/entregas, RPC del socio y del worker, triggers |
| `supabase/tests/notification_delivery_test.sql` | 12 bloques pgTAP con fixtures desechables y `ROLLBACK` |
| `supabase/functions/enviar-push/index.ts` | Edge Function (`verify_jwt=true`) |
| `supabase/functions/_shared/push_config.ts` | Validación de `FCM_SERVICE_ACCOUNT_JSON`, URL fijas |
| `supabase/functions/_shared/fcm_oauth.ts` | JWT RS256 → token OAuth2, caché y single-flight |
| `supabase/functions/_shared/fcm_send.ts` | Payload mínimo y clasificación de respuestas FCM |
| `supabase/functions/_shared/push_worker.ts` | Orquestación con puertos inyectables, petición estricta, comparación service_role |
| `supabase/functions/_shared/push_test.ts` | 9 pruebas Node sin red |
| `supabase/config.toml` | `[functions.enviar-push] verify_jwt = true` |

## 2. Contrato Flutter (nombres exactos)

1. `get_my_notification_preferences(p_member uuid) → jsonb`
   `{gym_id, enabled, avisos, recordatorios, plan_listo, quiet_from, quiet_to, reminder_at, reminder_days}`.
   Sin fila devuelve los valores por defecto **sin escribir**: `enabled=false`,
   `avisos=true`, `recordatorios=false`, `plan_listo=true`, `quiet_from="22:00"`,
   `quiet_to="07:00"`, `reminder_at="18:00"`, `reminder_days=[1,3,5]` (ISO 1=lunes … 7=domingo).
   Horas `"HH:MM"`; `quiet_from`/`quiet_to` ambas `null` = sin horario silencioso.
2. `save_my_notification_preferences(p_member uuid, p_values jsonb) → jsonb` (mismo JSON).
   Guardado parcial sobre el valor vigente. Rechaza (SQLSTATE `22023`) claves fuera de la
   lista, tipos distintos (booleanos JSON, horas texto `HH:MM`), un solo extremo del horario
   silencioso, inicio = fin, `reminder_at` nulo, días fuera de 1–7, repetidos, no enteros o
   texto, y `recordatorios=true` con días vacíos. Devuelve los días ordenados.
3. `register_my_push_token(p_member uuid, p_token text, p_platform text, p_installation_id uuid) → void`.
   `android|ios`, token de 20–4096 caracteres sin espacios ni controles, instalación UUID.
   Exige preferencias guardadas con `enabled=true` (si no: SQLSTATE `55000`). Token e
   instalación son globalmente únicos: un cambio de cuenta en el mismo teléfono **traslada**
   la fila a la cuenta/gimnasio actual y cambia su versión (`registration`); el token nunca
   queda en A y B. Las entregas pendientes del dueño anterior se cancelan.
4. `unregister_my_push_token(p_member uuid, p_installation_id uuid) → void`. Idempotente; solo
   borra si la instalación pertenece a esa cuenta y gimnasio.
5. Edge `enviar-push`: `POST {"action":"status"}` con JWT de usuario válido → `200 {"available": boolean}`.
   `available=false` si no hay credencial válida; nunca detalles.

Las cuatro RPC usan `p_member` = `auth.uid()` (bloquea respuestas A→B) y requieren perfil vivo,
gimnasio activo y rol `socio` (personal recibe `42501`; `unregister` vale para cualquier
cuenta propia). `push_tokens` no es legible ni escribible por `authenticated`;
`notification_preferences` solo se lee (RLS propia) y se escribe por RPC. Sin cola en
cliente: el guardado es online y confirmado.

**Para la app (Codex):** borrar el token FCM local y llamar `unregister` al cerrar sesión o
cambiar de cuenta; al abrir una notificación validar `data.recipient == auth.uid()` y
`data.kind ∈ {notice, plan, reminder}`; `notice_id` solo con `kind=notice`. El payload no
contiene rutas ni URLs. `enabled` es la intención del socio: sin token/Firebase no se promete entrega.

## 3. Modelo de datos

- `notification_preferences`: + `enabled` (def. false), `reminder_at` (18:00),
  `reminder_days smallint[]` ({1,3,5}); `recordatorios` pasa a def. false; quiet por defecto
  22:00–07:00. Checks de par completo/distinto y días válidos.
- `push_tokens`: + `installation_id` (único parcial), `registration uuid` (versión), índice único
  global de `token`, checks de plataforma y forma (`NOT VALID`: filas heredadas se conservan pero
  nunca reciben, porque la expansión exige `installation_id`).
- `notification_events`: un evento por `dedupe_key` (`notice:<id>`, `plan:routine|nutrition:<id>`,
  `reminder:<socio>:<fecha local>`), `due_at`, `expires_at`, estado `pendiente|expandido|descartado`.
- `notification_deliveries`: una por (evento, socio, instalación); `pendiente|enviando|enviada|fallida|cancelada`,
  `attempts ≤ 5`, `next_attempt_at`, `lease_id`/`lease_expires_at`, `last_error` (código corto),
  `token_registration` reclamada.
- RLS activa y sin privilegios para `anon`/`authenticated` en eventos y entregas.
- Preflight: la migración aborta (sin borrar nada) si hay tokens repetidos entre cuentas o
  horarios silenciosos incompletos.

## 4. Productores, worker y garantías

- **Avisos:** trigger en `notices` (insert/cambio de borrador, archivo o `publish_at`). Borradores
  y archivados no generan evento; un aviso programado se expande al llegar `publish_at`;
  reprogramar mueve el evento si aún no se expandió. La audiencia se resuelve al expandir con
  `notice_audience_members` y se revalida al reclamar con `notice_visible_to`.
- **Planes:** trigger `AFTER INSERT ... WHEN (new.active)` en `routines` y `nutrition_plans`.
  Las lecturas/cachés (`weekly_nutrition`, `get_recipe_plan`) no insertan planes.
- **Recordatorios:** `notification_generate_reminders` crea el del día ISO elegido a la hora local
  del gimnasio (zona IANA de `gyms.timezone`), dentro de las 3 h siguientes; incluye la víspera si
  cruza la medianoche. Un worker detenido no genera atrasados.
- **Sin backfill:** la migración no crea eventos históricos; eventos vencidos se descartan
  (aviso 3 días, plan 7 días, recordatorio 18 h) y los de más de 30 días se purgan.
- **Filtros (al expandir y otra vez al reclamar):** `enabled` + flag del tipo, perfil no
  eliminado, rol socio, gimnasio activo, mismo gimnasio en preferencias/token, membresía vigente
  para planes y recordatorios, audiencia actual para avisos, token aún con la versión reclamada.
- **Horario silencioso:** `notification_next_allowed_at(tz, from, to, at)` en hora local del
  gimnasio, con ventanas normales y que cruzan la medianoche; la entrega se pospone a la
  próxima ventana permitida (no se pierde ni se envía de noche).
- **Claim/ack (solo `service_role`):** `notification_claim_deliveries(limit ≤ 100, lease 30–600 s)`
  usa `FOR UPDATE SKIP LOCKED` y un lease UUID por entrega; dos workers no reciben la misma.
  `notification_ack_delivery(id, lease, outcome, error, retry_after)` ignora (`stale`) acuses con
  lease antiguo. `retry`: backoff 60·2^(n−1) s (máx. 1 h) o `Retry-After` si es mayor; al 5.º
  intento, `fallida`. `invalid_token` (UNREGISTERED) retira el token **solo** si sigue siendo el
  mismo registro (id, socio, gimnasio, `registration`): un token trasladado durante el `await`
  no se borra.
- **No hay exactly-once:** si FCM aceptó y se perdió el acuse, el lease vence y se reintenta. El
  `collapse_key`/`tag`/`apns-collapse-id` = id de la entrega agrupa el duplicado en el dispositivo.
- **Borrado de cuenta:** un trigger en `profiles` (al fijar `deleted_at`) elimina eventos y
  entregas del socio; `begin_member_account_deletion` ya borra tokens y preferencias; las FK
  caen en cascada con Auth. No hay FK hacia rutinas/planes, así que `begin`/`finish` no se bloquean.
  No se modificó ninguna función de la Fase VII.

## 5. Edge `enviar-push`

- `status`: valida el JWT con `auth.getUser`; responde `{available}` (forma de la credencial +
  importación local de la llave; sin red).
- `worker`: el bearer debe ser exactamente `SUPABASE_SERVICE_ROLE_KEY` (comparación en tiempo
  constante); un JWT de socio o de un admin de cualquier sede recibe `403`. Orden:
  credencial válida → token OAuth → `notification_worker_prepare` → claim → envío → ack.
  Sin credencial o sin token OAuth responde `503` **antes** de preparar o reclamar.
- OAuth2: JWT RS256 (`iss`=client_email, `scope`=`https://www.googleapis.com/auth/firebase.messaging`,
  `aud`=`https://oauth2.googleapis.com/token`), POST a esa URL fija; `token_uri` del JSON se
  ignora. Timeout 10 s, `redirect:'error'`, caché hasta 60 s antes de vencer y single-flight.
- FCM: `https://fcm.googleapis.com/v1/projects/{project_id}/messages:send` (project_id validado).
  `UNREGISTERED` → retirar token; `401` → invalida caché y reintenta; `429`/`5xx`/red/timeout →
  reintento con `Retry-After`; 400/403/404 sin UNREGISTERED → fallida sin tocar el token.
- Payload: título `Portales Gym`, cuerpo genérico por tipo, `data` = `{kind, recipient[, notice_id]}`.
- Lote 50, lease 120 s, concurrencia 5. La respuesta solo trae contadores; no se registran tokens.

## 6. Verificación realizada

| Comprobación | Resultado |
|---|---|
| `node --experimental-strip-types --test supabase/functions/_shared/push_test.ts supabase/functions/_shared/account_deletion_test.ts` | **19/19 PASS** (9 nuevas: credencial, RS256 verificado con la llave pública, caché/single-flight, timeouts, payload sin PII, UNREGISTERED/429/5xx/401/permanentes, 503 sin claim, acuses viejos, sin tokens en salida) |
| `node scripts/check_database.mjs` (PGlite) | **NO EJECUTADO**: este worktree no tiene `scripts/node_modules` y la sesión no tuvo permiso para `npm ci` ni para leer el del checkout principal. La migración y `notification_delivery_test.sql` **no se han corrido** en ningún motor. |
| Flutter (`scripts/verificar.ps1` / `verificar.sh`) | **NO EJECUTADO**: la sesión no tuvo permiso para lanzar `flutter`. No se modificó ningún archivo de `portales_gym/`, `pubspec` ni CI. |
| `git diff --check` | PASS |

**Pendiente obligatorio antes de integrar:** `npm ci` en `scripts/` (versión fijada 0.5.8) y
`node scripts/check_database.mjs`; debe imprimir `PASS notification_delivery_test.sql` y seguir
pasando `account_deletion_test.sql` y las demás suites. Después, pgTAP real en dev solo tras
revisión de Codex.

## 7. Activación futura (no realizada)

Requisitos del usuario: proyecto Firebase propio, app Android/iOS registrada, clave APNs subida
a Firebase para iOS y una cuenta de servicio con rol mínimo *Firebase Cloud Messaging API Admin*.

1. Revisión de Codex y `check_database.mjs` en verde; aplicar la migración en **dev**
   (`supabase db push` o SQL Editor) y correr `notification_delivery_test.sql` con pgTAP.
2. Desplegar la función: `supabase functions deploy enviar-push` (respeta `verify_jwt=true`).
3. Comprobar `{"action":"status"}` con un JWT de prueba → `{"available":false}`; y
   `{"action":"worker"}` con service_role → `503` sin filas reclamadas.
4. Guardar la credencial **solo** como secreto de Edge (nunca en Git ni en `config/*.json`):
   `supabase secrets set FCM_SERVICE_ACCOUNT_JSON="$(cat cuenta-servicio.json)"` y borrar el archivo local.
5. Repetir el paso 3: `available:true`; el worker devuelve contadores (`claimed` 0 si no hay cola).
6. Programar el ciclo (pg_cron + pg_net) guardando la service_role en Vault, p. ej. cada minuto:

   ```sql
   select vault.create_secret('<SERVICE_ROLE_KEY>', 'enviar_push_service_role');
   select cron.schedule('enviar-push-worker', '* * * * *', $$
     select net.http_post(
       url := 'https://<project-ref>.supabase.co/functions/v1/enviar-push',
       headers := jsonb_build_object('Content-Type','application/json','Authorization',
         'Bearer '||(select decrypted_secret from vault.decrypted_secrets where name='enviar_push_service_role')),
       body := '{"action":"worker"}'::jsonb,
       timeout_milliseconds := 30000);
   $$);
   ```

   Si el proyecto usa las nuevas claves `sb_secret_…` (no JWT), `verify_jwt=true` las rechaza:
   usar la service_role JWT heredada o adaptar la comparación antes de activar.
7. Prueba con dos teléfonos y cuentas desechables: aviso a todos/activos, programado, plan nuevo,
   recordatorio, horario silencioso, cambio de cuenta en el mismo teléfono y desinstalación
   (UNREGISTERED). Retirar fixtures al terminar.
8. Desactivar: `select cron.unschedule('enviar-push-worker');` y/o `supabase secrets unset FCM_SERVICE_ACCOUNT_JSON`
   (el worker vuelve a responder 503 sin reclamar).

## 8. Límites y decisiones

- Sin Firebase no hay entrega posible; nada aquí afirma que una notificación haya llegado.
- PGlite no valida RLS/Auth reales; la suite SQL está escrita para pgTAP real pero aún no corrió.
- Solo socios reciben/registran (el panel de personal es web y no tiene push en este bloque).
- Filas heredadas de `push_tokens` sin `installation_id` se conservan y no reciben; se reemplazan
  al registrarse el mismo token desde la app nueva.
- `notices.push_sent_at` (columna antigua) no se usa; el estado vive en `notification_events`.
- El worker procesa como máximo 20 eventos y 50 entregas por invocación; con ~412 socios y un
  aviso a todos, vaciar la cola lleva varios ciclos de un minuto.

## Integración y revisión Codex — 08/11/2026

Aplicada en Supabase de desarrollo tras simulación real con ROLLBACK. Corregidas tres comprobaciones del fixture SQL (lectura privilegiada de token, orden de acuse y lectura posterior, columna status calificada). Los 12 bloques pgTAP pasan antes y después; los datos anteriores mantienen sus huellas. La Edge admite la credencial exacta inyectada o verifica el bearer con PostgREST mediante notification_days_valid, función pura concedida exclusivamente a service_role; esto resuelve la diferencia entre la credencial rotada del entorno alojado y el JWT legado del proyecto, sin confiar en claims decodificados ni consumir la cola para autenticar. HTTP real: anónimo 401 y worker autorizado 503 sin FCM. No hay cron ni credenciales FCM y no se envió push.
