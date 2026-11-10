# Auditoría de un APK Android ya compilado

`scripts/audit_android_artifact.py` revisa el **artefacto** (el `.apk`), no solo
la configuración. Complementa a `release_preflight.mjs`, que no se modificó.
Solo usa la biblioteca estándar de Python (3.10+). No instala nada, no usa red,
no extrae entradas del ZIP a disco ni ejecuta contenido del APK.

## Uso

Desde la raíz del repositorio (PowerShell; las rutas con espacios van entre comillas):

```text
python scripts/audit_android_artifact.py `
  --apk "portales_gym/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk" `
  --source-root . `
  --build-tools "C:/Users/<usuario>/AppData/Local/Android/Sdk/build-tools/36.0.0" `
  --java-home "C:/Program Files/Android/Android Studio/jbr" `
  --abi arm64-v8a --application-id <applicationId> --min-version-code <N> `
  --track dev [--expected-cert-sha256 <hex>] [--json]
```

| Opción | Significado |
|---|---|
| `--apk` | APK por ABI (`--split-per-abi`). Obligatoria. |
| `--source-root` | Raíz del repo; debe contener `portales_gym/`. Obligatoria. |
| `--build-tools` | Busca `aapt(.exe)` (o `aapt2`) y `lib/apksigner.jar`. |
| `--aapt`, `--apksigner-jar` | Rutas explícitas; prevalecen sobre `--build-tools`. |
| `--java-home` / `--java` | JDK para `apksigner.jar`; por defecto `JAVA_HOME`. |
| `--abi` | `arm64-v8a`, `armeabi-v7a`, `x86_64` o `x86`. Obligatoria. |
| `--application-id` | Paquete esperado. Obligatoria. |
| `--min-version-code` | versionCode mínimo. Con `--split-per-abi`, Flutter suma `1000 × código ABI` (armeabi-v7a=1, arm64-v8a=2, x86_64=4): build 1 en arm64 → 2001. |
| `--expected-cert-sha256` | SHA-256 del certificado firmante (admite `:` y mayúsculas). |
| `--track` | `dev` o `production`. |
| `--json` | Informe JSON (schema 1) en lugar de texto. |

Salida: **0** verificación correcta · **1** verificación fallida (también
herramientas ausentes, tiempo agotado o error interno: falla cerrado) ·
**2** argumentos inválidos.

`apksigner` se ejecuta como `java -jar apksigner.jar`, no mediante
`apksigner.bat`, para no pasar argumentos por `cmd.exe`. Todas las herramientas
reciben una lista de argumentos con `shell=False` y un límite de 300 s.

## Qué comprueba

| Id | Comprobación |
|---|---|
| `SIG_TOOL`, `SIG_VERIFY` | `apksigner verify --verbose --print-certs` termina en 0, imprime `Verifies`, usa v2/v3 y hay **exactamente un** firmante sin líneas de rotación de clave. La firma nunca se infiere del nombre del archivo o del alias. |
| `SIG_CERT` | El SHA-256 del certificado real coincide con el esperado. En `production` el esperado es obligatorio y el certificado de pruebas actual (`f9bd28f5…8b1fbc`) se rechaza como argumento y como firma real, aunque se renombre la clave o el APK. En `dev` sin esperado solo se avisa. |
| `AAPT_TOOL`, `ID_PACKAGE`, `VER_CODE`, `ABI_BADGING`, `DEBUGGABLE` | `aapt dump badging`: paquete, versionCode ≥ mínimo, `native-code` igual a la ABI pedida y sin `alt-native-code`; depurable falla en `production` y avisa en `dev`. |
| `ZIP_OPEN`, `ZIP_NAMES` | ZIP legible; sin nombres duplicados, vacíos, con NUL, `\`, absolutos, `.`/`..`; sin colisiones por mayúsculas/normalización Unicode en `assets/flutter_assets/`, `lib/`, `META-INF/`, `classes*` y el manifiesto. |
| `ZIP_CRC` | Una sola pasada en streaming sobre todas las entradas: valida CRC y calcula SHA-256 de cada una. |
| `ABI_ZIP` | `lib/` contiene una única ABI (la pedida) con `libflutter.so` y `libapp.so`. |
| `NO_3D_SOURCES` | Ninguna entrada `.blend`, `.blend1` o `.fbx`. |
| `MEDIA_RECIPES` | Las 2400 imágenes (detalle + miniatura) de `RECURSOS_FOTOGRAFICOS_RECETAS.json` existen y son idénticas por SHA-256; no sobran imágenes en `assets/images/recipes/`. |
| `MEDIA_VIDEOS` | Los 6 MP4 de `RECURSOS_ANIMACIONES_MAQUINAS.json`: fuente igual al hash declarado y APK igual a la fuente; sin MP4 extra. |
| `MEDIA_MACHINE_THUMBS` | Las 6 miniaturas de `assets/images/machines/` idénticas; sin extras. |
| `ARTIFACT_STABLE` | El APK no cambió durante la auditoría: tras el hash inicial, `apksigner`, `aapt` y la lectura del ZIP se compara la identidad de la ruta (dispositivo, inode/índice de archivo, tamaño, mtime) y la del descriptor abierto; al final se recalcula el SHA-256 por la ruta. Cualquier diferencia falla y el resto del informe no es fiable. |
| `FONTS_OFL`, `FONTS_OFL_TEXT`, `FONTS_TTF` | `OFL-Inter.txt` y `OFL-BigShoulders.txt` presentes, idénticos y con el texto de la SIL Open Font License; los TTF de `assets/fonts/` idénticos. |

El informe muestra recuentos reales (`zip_entries`, bytes descomprimidos,
bibliotecas nativas, medios coincidentes), el SHA-256 y tamaño del APK, y datos
públicos del firmante (DN y SHA-256 del certificado). No muestra rutas locales
de la fuente, configuraciones, `dart-define` ni contraseñas: la herramienta no
lee `config/*.json` ni `key.properties`.

El APK se abre una vez y ese descriptor queda abierto hasta el final: de él salen
el SHA-256 inicial y la pasada única del ZIP, así los medios comprobados son los
del archivo cuyo hash se informa. Al final se relee la ruta en streaming para el
SHA-256 de cierre (tres lecturas secuenciales, nunca el APK entero en memoria);
`aapt` y `apksigner` lo leen por su cuenta.

## Estabilidad del artefacto

Si una compilación reemplaza o reescribe el APK durante la auditoría, la firma,
los metadatos y los medios podrían pertenecer a versiones distintas. Lo que se
detecta:

- **Modificación en sitio** (p. ej. añadir `res/added.xml`): cambian tamaño/mtime
  de la ruta y del descriptor → `ARTIFACT_STABLE` falla en la etapa siguiente.
- **Modificación en sitio restaurando tamaño y mtime**: la detecta el SHA-256 final.
- **Reemplazo por otro archivo** (rename/`os.replace`): cambia el inode/índice de
  la ruta. En Windows, además, el descriptor abierto impide reemplazar o borrar el
  APK; la herramienta que lo intente falla y la auditoría también.

Límites: no se bloquea la escritura en sitio (no hay API portable en la
biblioteca estándar). Un proceso con permiso de escritura que modifique el
contenido y lo restaure exactamente entre dos comprobaciones, o que manipule a
propósito los metadatos del sistema de archivos, no es detectable por este
método. La comprobación protege contra cambios accidentales (una compilación en
curso), no contra un atacante local: audita en una carpeta que nadie esté
escribiendo y conserva el SHA-256 informado para compararlo con lo que se sube.

## Límites

- No es una certificación de Google Play ni de iOS, ni una auditoría de
  seguridad completa, ni prueba en un teléfono físico. No mide tamaño de
  descarga de Play ni valida AAB.
- Con rotación de clave (v3.1) o varios firmantes falla cerrado: revisar a mano.
- Los tests usan ZIP temporales y un runner que simula `aapt`/`apksigner`: un
  certificado de fixture **no** demuestra la firma de un APK real.
- Los recuentos 2400/6/6 están fijados en `Expectations`; si el catálogo cambia
  a propósito, actualizar la constante y su documentación en el mismo commit.

## Pruebas

```text
python -m unittest discover -s scripts -p "audit_android_artifact_test.py" -v
```

Actualización 09/11/2026: el grupo de imágenes de máquinas comprende 12 archivos: seis posters 3D existentes y seis fotografías reales nuevas; se comparan por SHA-256 con la fuente. Los ocho fondos fotográficos del inicio se verifican además en la entrega visual.

Optimización posterior (09/11/2026): el paquete actual contiene 1.200 originales de recetas y seis fotografías reales de máquinas. La auditoría verifica sus SHA-256 y rechaza miniaturas o posters sobrantes en el APK; los 2.400 archivos fotográficos de receta siguen en fuente y son comprobados por audit_recipe_media.py. Las seis demostraciones permanecen intactas.
