# Portales Gym

App del **socio** (Android + iOS) y **panel administrador** (web) para Portales
Gym (Tacna, Perú), multi-gimnasio desde el día 1 (`gym_id` + RLS).

> Docs: [CONTEXTO.md](CONTEXTO.md) (empezar aquí) · [ARQUITECTURA.md](ARQUITECTURA.md) (especificación) · [PLAN_IMPLEMENTACION_FASES.md](PLAN_IMPLEMENTACION_FASES.md) (estado).

## Stack

- **Flutter 3.47.6 / Dart 3.13.5** — una sola base para la app y el panel.
- **Supabase** — Auth, Postgres, Storage, RLS, Edge Functions.
- Paquetes: `supabase_flutter`, `flutter_riverpod`, `http`.

## Estructura (2 niveles)

```
portales_gym/lib/
  main.dart / main_admin.dart   entradas: app del socio / panel admin (web)
  socio/ admin/                 funciones del socio / panel (login, shell, socios)
  core/ data/                   contratos, modelos y repositorios (Supabase)
  design_system/ shared/        tokens, temas, widgets; config y utilidades
supabase/                       migraciones, semilla y pruebas RLS del backend
Maqueta MVP del applicativo/    referencia (no se modifica)
```

## Requisitos

- Flutter 3.47.6 (con Android Studio para Android).
- `portales_gym/config/dev.json` con `SUPABASE_URL` y `SUPABASE_PUBLISHABLE_KEY`
  (fuera de Git; usa `config/example.json` como plantilla).

## Cómo correr (desde `portales_gym/`)

```bash
flutter pub get

# App del socio (emulador Android o Chrome)
flutter run -t lib/main.dart --dart-define-from-file=config/dev.json

# Panel admin (web)
flutter run -d chrome -t lib/main_admin.dart --dart-define-from-file=config/dev.json
```

## Pruebas y análisis (desde `portales_gym/`)

```bash
flutter analyze    # análisis estático (debe salir sin problemas)
flutter test       # suite de pruebas (34 en verde)
```

Antes de cada commit corre `scripts/verificar.sh` (o `scripts/verificar.ps1` en
Windows): ejecuta análisis + pruebas y falla si algo está rojo.

## Backend

Migraciones, semilla y prueba RLS en `supabase/`; cómo aplicarlas y activar el
hook del token: [supabase/README.md](supabase/README.md).
