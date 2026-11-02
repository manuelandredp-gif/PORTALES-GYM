# Entrega — auditoría portable de APK Android (fase IX, bloque local)

Fecha: 02/11/2026 · Rama `feat/audit-apk-claude` desde `2b57a9d` · Sin push ni despliegue.

## Qué se entrega

- `scripts/audit_android_artifact.py`: CLI en Python estándar que audita un APK
  ya compilado. Uso, comprobaciones y límites en `release/AUDITORIA_ANDROID.md`.
- `scripts/audit_android_artifact_test.py`: 36 pruebas `unittest` con ZIP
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

## Corrección R1 de Codex — estabilidad del artefacto

Codex reprodujo un falso positivo: el SHA-256 se calculaba al inicio y un
runner que añadía `res/added.xml` al invocar `aapt` dejaba `passed=True` con un
hash que ya no correspondía al archivo final. Corrección (`ArtifactGuard`):

- Un descriptor abierto toda la auditoría; el SHA-256 inicial y la lectura del
  ZIP salen de él (medios y hash informado son del mismo archivo).
- Tras cada etapa (hash, `apksigner`, `aapt`, ZIP) se comparan identidad de la
  ruta (dispositivo, inode, tamaño, mtime) y del descriptor; al final se
  recalcula el SHA-256 por la ruta en streaming. Diferencia → `ARTIFACT_STABLE`
  falla (código 1).
- Pruebas nuevas: reproducción de R1 (append en sitio durante `aapt`), cambio en
  sitio conservando tamaño y mtime (lo detecta el SHA final, con CRC intacto),
  reemplazo real con `os.replace` (en Windows lo impide el descriptor abierto:
  la herramienta falla con PermissionError y la auditoría no pasa), reemplazo
  simulado por otro inode con igual tamaño/mtime, y artefacto estable con
  SHA-256 informado igual al final.
- Límites documentados en `release/AUDITORIA_ANDROID.md`: no bloquea escritura
  en sitio; un proceso que modifique y restaure el contenido entre
  comprobaciones o manipule metadatos a propósito no es detectable.

## Evidencia

| Comando (desde la raíz del worktree salvo indicación) | Resultado |
|---|---|
| `python -m unittest discover -s scripts -p "audit_android_artifact_test.py"` | 36 pruebas OK (tras R1) |
| Lógica de medios contra la fuente real (APK simulado con los mismos bytes) | recetas 2400/2400, MP4 6/6, miniaturas 6/6, OFL 2/2, TTF 6/6, sin .blend/.fbx |
| `flutter analyze` (en `portales_gym/`) | No issues found |
| `flutter test` (en `portales_gym/`) | 367 pruebas, All tests passed (rama base sin el trabajo de licencias de Codex) |

`scripts/verificar.ps1` y `verificar.sh` no pudieron lanzarse en esta sesión
(el entorno exigía una aprobación no disponible); se ejecutaron por separado sus
pasos equivalentes (`flutter pub get` implícito, `flutter analyze`, `flutter test`).

## Lo que quedó pendiente al entregar Claude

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

## Aceptación posterior de Codex (02/11/2026)

Codex reprodujo un falso positivo en el primer corte: al reescribir el ZIP
durante `aapt`, la auditoría aprobaba un archivo con hash distinto del informado.
Se solicitó R1 a Claude; su corrección quedó revisada e integrada. Las 36 pruebas
Python pasan en la rama integrada. Flutter conserva sus 371 pruebas aprobadas;
el bloque de auditoría no modifica Dart, dependencias ni SDK.

Se ejecutó la versión corregida con **aapt y apksigner reales** sobre los dos APK
de licencias entregados: ARM64 (20263103) y ARM32 (20262103). Ambos dev salen con
0, firma/identidad/ABI/medios/OFL correctos y `ARTIFACT_STABLE` aprobado.
La ejecución `production` sobre el mismo ARM64 sale con 1 y rechaza el
certificado de pruebas real. En esa prueba negativa se suministró un fingerprint
esperado ficticio; no se creó ni utilizó ninguna clave privada de producción.

Informes en `outputs` de la tarea Codex:
`auditoria-apk-licencias-arm64.json`, `auditoria-apk-licencias-arm32.json` y
`auditoria-produccion-rechazo-esperado.json`. Los dos APK conservan sus 2400
imágenes de recetas, seis MP4, seis miniaturas, dos OFL y seis fuentes TTF.
Esto verifica archivos locales, no servicios de Supabase ni dispositivos físicos.
La prueba Python se añadió al workflow manual; ese workflow no se ejecutó en nube.
