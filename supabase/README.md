# Backend Supabase — Portales Gym

> **Estado vigente (02/11/2026):** se aplicaron exclusivamente las cinco
> migraciones `20261102000100`–`20261102000500` en desarrollo
> (`qvfjbrertdkamahnxugt`) y se desplegó `eliminar-cuenta` v1, ACTIVE,
> con verificación JWT habilitada. Cinco suites pgTAP y pruebas HTTP de
> Auth/RPC/Storage/eliminación con fixtures desechables pasan. Los datos previos
> y las 1.200 recetas se conservaron. Ver `ENTREGA_SUPABASE_DEV_2026_11_02.txt`.
> Los apartados históricos siguientes no son instrucciones para volver a aplicar
> migraciones, resetear datos o sembrar usuarios en el proyecto remoto.

Esquema, seguridad (RLS) y Storage de la Fase II. Todo está en migraciones
versionadas; **nunca** se cambian tablas a mano en prod (§12.2).

## Estructura
```
supabase/
├── migrations/   ← esquema por pasos (se aplican en orden por su fecha)
├── seed/         ← datos de desarrollo (seed.sql) y, en Fase III, datos/*.csv
└── tests/        ← prueba de seguridad RLS (pgTAP)
```

## Migraciones (en orden)
| Archivo | Qué crea |
|---|---|
| `…120000_enums_and_helpers` | Enums (§4.4), `set_updated_at()` y lectores de claims del JWT |
| `…120100_core` | `gyms`, `profiles`, `membership_plans`, `memberships` |
| `…120200_catalogs` | `exercises`, `machines`, `machine_exercises`, `foods`, `food_substitutes`, `pantry_items` |
| `…120300_member` | onboarding, rutinas, sesiones, PR, nutrición, progreso, check-ins |
| `…120400_comms_control` | avisos, tokens push, preferencias, `ai_generations`, `audit_log` |
| `…120500_triggers` | `updated_at` en todas las tablas + récord personal automático |
| `…120600_indexes` | índices de `gym_id` y compuestos `(member_id, fecha)` (§16.5) |
| `…120700_auth_hook` | Custom Access Token Hook (mete `gym_id` y `user_role` en el JWT) |
| `…120800_rls` | políticas RLS tabla por tabla (§4.6) + `machine_by_qr()` para visitantes |
| `…120900_storage` | buckets `progress-photos` (privado), `avatars`, `notice-banners`, `machine-videos` |
| `…121000_rls_gym_id_escrituras` | **(nueva)** añade `gym_id = auth_gym_id()` a las escrituras del socio para que no pueda escribir filas con el `gym_id` de otro gimnasio. Aditiva (solo endurece). **Pendiente de aplicar/validar en dev** |

## Cómo aplicarlo (CLI vía `npx`, Node ya instalado)
`config.toml` ya está generado y `project_id = portales-gym`. Proyecto dev:
ref `qvfjbrertdkamahnxugt` (Ohio).

```bash
# Autenticarse y enlazar (una vez). Pide la contraseña de la BD al enlazar.
npx supabase@latest login
npx supabase@latest link --project-ref qvfjbrertdkamahnxugt

# Aplicar las migraciones al proyecto dev
npx supabase@latest db push
```

Validación local opcional (requiere Docker Desktop corriendo; la primera vez
descarga imágenes):
```bash
npx supabase@latest db reset   # migraciones + seed/seed.sql en local
npx supabase@latest test db    # prueba RLS: debe dar 0 fugas
```

## Paso manual tras aplicar: habilitar el hook
El Custom Access Token Hook no se activa solo. Dos opciones:

- **Local:** en `supabase/config.toml` agregar
  ```toml
  [auth.hook.custom_access_token]
  enabled = true
  uri = "pg-functions://postgres/public/custom_access_token_hook"
  ```
- **Dev/prod (Dashboard):** Authentication → Hooks → *Custom Access Token* →
  elegir `public.custom_access_token_hook` y habilitar.

Sin este paso, `gym_id` y `user_role` **no** entran al token y todas las
políticas RLS devuelven vacío (es la señal típica de que falta activarlo).

## Semilla de desarrollo (`seed/seed.sql`)
Solo para `dev`/local. Crea Portales Gym, sus 3 planes y 2 socios de prueba:

| Correo | Rol | Contraseña |
|---|---|---|
| `diego@portales.test` | socio | `portales123` |
| `rosa@portales.test`  | admin | `portales123` |

Los catálogos reales (ejercicios, alimentos, máquinas) se cargan en la Fase III.

## Prueba de seguridad (`tests/rls_matriz_test.sql` + `tests/rls_escrituras_test.sql`)

Validación local adicional (2026-10-12): `npm test --prefix scripts` desde la raíz
usa PGlite en memoria, con stubs de Auth/Storage y un adaptador estricto de
assertions. Aplica las 29 migraciones, carga 1125 alimentos y 50 recetas, prueba
reimportación idempotente y ejecuta ocho suites SQL, incluyendo selección por
despensa y vínculos/registro desde QR. No conecta al proyecto remoto ni reemplaza
`supabase test db` con Auth/Storage reales.

Migraciones nuevas pendientes de aplicar al entorno de desarrollo: `0015`
precalcula despensa; `0016` añade RPC de vínculos máquina–ejercicio y destinos
de entrenamiento; `0017` valida el modo de entrenamiento del cuestionario y
normaliza `cuerpo_completo` a `full_body`. La aplicación muestra fallback si
el backend aún no dispone de esas RPC.
`rls_matriz_test.sql` monta 2 gimnasios y 4 usuarios (socio, admin y coach del
Gym A; socio del Gym B) y verifica 16 casos de LECTURA de la matriz §4.6.
`rls_escrituras_test.sql` (nuevo, 4 casos) comprueba las ESCRITURAS: que un socio
no pueda crear/mover filas propias con el `gym_id` de otro gimnasio (valida la
migración `…121000`).

### Validación BLOQUEADA (falta Docker Desktop)
`supabase db reset` y `supabase test db` necesitan Docker, que no está instalado
en el entorno actual. Para retomarlo en un equipo con Docker:
```bash
# 1) Aplicar la migración nueva al proyecto dev
npx supabase@latest db push                 # aplica …121000_rls_gym_id_escrituras

# 2) Correr la matriz RLS + las escrituras en local (requiere Docker corriendo)
npx supabase@latest db reset                # migraciones + seed en local
npx supabase@latest test db                 # debe dar 0 fallos (lecturas y escrituras)
```
