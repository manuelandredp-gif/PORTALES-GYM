# Portales Gym — instrucciones para Claude

**Stack:** Flutter 3.47.6 / Dart 3.13.5 · Supabase (Auth, Postgres, RLS, Storage,
Edge Functions) · Riverpod · multi-gimnasio (`gym_id` + RLS). App del socio
(`lib/main.dart`) y panel admin web (`lib/main_admin.dart`) comparten la base.

## Antes de explorar
- Lee `CONTEXTO.md` primero (resume el proyecto y las carpetas). No recorras archivo por archivo.
- `ARQUITECTURA.md` es largo: busca la sección con Grep, no lo leas entero.
- No leas `Maqueta MVP del applicativo/project/vendor|styles|scripts/`, ni `portales_gym/build|.dart_tool|android|ios/` salvo que la tarea lo exija.

## Skills activas (en `.claude/skills/`, tooling local no versionado)
- **flutter-conventions-index**: punto de entrada para cualquier trabajo Flutter; enruta a la skill específica.
- Código: `flutter-architecture`, `state-management-riverpod`, `error-handling-typed-results`, `widget-composition`, `async-safety`, `dart3-idioms-and-coding-standards`, `naming-conventions`.
- Calidad/diseño: `lint-and-style-config`, `testing-strategy`, `design-system-structure`, `accessibility-as-code`.
- `rust-skills`: conservada por instrucción; N/A (no hay código Rust).

## Verificación (antes de cada commit, desde `portales_gym/`)
- `bash ../scripts/verificar.sh` (o `scripts/verificar.ps1` en Windows) → corre `flutter analyze` + `flutter test`; debe salir en verde.
- Al terminar una tarea del plan, marca su casilla en `PLAN_IMPLEMENTACION_FASES.md` y actualiza `CONTEXTO.md` si cambia la estructura.

## Prohibiciones
- Nada de claves en Git (`config/dev.json`, `prod.json`, keystore, `*.pem`, llaves de Apple/Firebase).
- No agregar dependencias ni cambiar versiones de SDK sin pedirlo.
- `flutter pub …` y `dart run …` corren en el equipo real; el APK se compila desde Android Studio.
