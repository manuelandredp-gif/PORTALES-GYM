# Entrega — auditoría portable de APK Android (fase IX, bloque local)

Fecha: 02/11/2026 · Rama `feat/audit-apk-claude` desde `2b57a9d` · Sin push ni despliegue.

## Qué se entrega

- `scripts/audit_android_artifact.py`: CLI en Python estándar que audita un APK
  ya compilado. Uso, comprobaciones y límites en `release/AUDITORIA_ANDROID.md`.
- `scripts/audit_android_artifact_test.py`: 31 pruebas `unittest` con ZIP
  temporales, runner inyectable que simula `aapt`/`apksigner`, y rutas con
  espacios en fuente, herramientas, JDK y APK.
- No se modificaron Flutter, `release_preflight.mjs`, `CONTEXTO.md`,
  `PLAN_IMPLEMENTACION_FASES.md`, SDK ni dependencias.

## Decisiones

- **Firma real**: `java -jar build-tools/lib/apksigner.jar verify --verbose --print-certs`
  (sin `apksigner.bat`, para no pasar argumentos por `cmd.exe`). Exige `Verifies`,
  esquema v2/v3 y un único firmante; rotación de clave o varios firmantes → falla.
- **Producción**: `--expected-cert-sha256` obligatorio; el certificado de pruebas
  `f9bd28f5…8b1fbc` se rechaza como esperado (código 2, aunque se escriba con `:`
  o mayúsculas) y como firma real (código 1). APK depurable → falla.
- **ZIP**: una sola pasada en streaming (CRC + SHA-256 por entrada), sin extraer.
  Se rechazan duplicados y rutas ambiguas. En Windows `zipfile` convierte `\`
  en `/` al leer; se valida `orig_filename` para no ocultarlo (lo detectó un test).
  Las colisiones por mayúsculas solo se exigen en rutas auditadas, porque AGP
  puede ofuscar `res/` con nombres que solo difieren en mayúsculas.
- **Medios**: la lista sale de `RECURSOS_FOTOGRAFICOS_RECETAS.json`,
  `RECURSOS_ANIMACIONES_MAQUINAS.json` y los directorios de máquinas/fuentes; se
  compara SHA-256 fuente↔APK y se señalan faltantes, alterados y sobrantes.
- **Fallo cerrado**: herramienta ausente, error de arranque, tiempo agotado o
  excepción interna → código 1, nunca 0.

## Evidencia

| Comando (desde la raíz del worktree salvo indicación) | Resultado |
|---|---|
| `python -m unittest discover -s scripts -p "audit_android_artifact_test.py"` | 31 pruebas OK |
| Lógica de medios contra la fuente real (APK simulado con los mismos bytes) | recetas 2400/2400, MP4 6/6, miniaturas 6/6, OFL 2/2, TTF 6/6, sin .blend/.fbx |
| `flutter analyze` (en `portales_gym/`) | No issues found |
| `flutter test` (en `portales_gym/`) | 367 pruebas, All tests passed (rama base sin el trabajo de licencias de Codex) |

`scripts/verificar.ps1` y `verificar.sh` no pudieron lanzarse en esta sesión
(el entorno exigía una aprobación no disponible); se ejecutaron por separado sus
pasos equivalentes (`flutter pub get` implícito, `flutter analyze`, `flutter test`).

## No comprobado

- **No se ejecutó contra un APK real**: no hay APK compilado en el worktree, no se
  compiló (por instrucción) y la sesión no tenía acceso de lectura a
  `Sdk/build-tools/36.0.0`. El formato de salida de `aapt`/`apksigner` se basa en
  la salida documentada; si una versión difiere, la herramienta falla cerrado.
  Codex debe ejecutarla contra los APK reales (`dev` con
  `--expected-cert-sha256 f9bd28f5…` y, cuando exista la clave de subida,
  `production` con su certificado).
- No es certificación de Play/iOS, auditoría de seguridad completa ni prueba física.
  Los certificados de fixture no demuestran ninguna firma real.
- No se crearon keystores, cuentas, tokens ni claves.
