# Guía para salir a producción — Portales Gym

Estado al 28/11/2026: el código está listo y verificado (todo en `main`). Lo que falta depende de decisiones
y cuentas del dueño. Sigue los pasos en orden; cada uno dice quién lo hace y cómo comprobarlo.

Comprobación general en cualquier momento:

```powershell
node scripts/release_preflight.mjs --track production --platform android
```

Lista los bloqueos sin mostrar claves.

## 1. Decisiones (dueño)

1. **ID definitivo de la app.** Hoy es `pe.portalesgym.portales_gym`. Google Play lo fija con la primera subida
   y no se puede cambiar. Si lo apruebas, marca `identity.confirmed_by_owner: true` en `release/release_manifest.json`.
2. **Cuenta de Google Play:** personal u organización (gimnasio). Una cuenta personal nueva exige una prueba
   cerrada de 12 personas durante 14 días antes de publicar. Regístralo en `stores.play_account_type`.
3. **Membresías al eliminar una cuenta:** hoy se borran junto con el socio, mientras que las entradas se conservan
   sin nombre. Si contabilidad necesita el historial, hay que anonimizarlas en vez de borrarlas.

## 2. Supabase de producción (dueño, unos 30 minutos)

El proyecto actual (`qvfj…`) es de **desarrollo**: así está registrado en `release_manifest.json`.

1. Crea el proyecto `portales-prod` en supabase.com (región São Paulo: es la más cercana a Lima).
2. Copia `portales_gym/config/example.json` a `portales_gym/config/prod.json` y completa `SUPABASE_URL`,
   `SUPABASE_PUBLISHABLE_KEY` y `ENTORNO: "prod"`. **Ese archivo no va a Git** (ya está ignorado).
3. Aplica la base y el catálogo:

   ```powershell
   npx supabase link --project-ref <ref-de-prod>
   npx supabase db push
   ```

   Después ejecuta `supabase/seed/nutrition/catalog.sql` en el editor SQL del proyecto (1255 recetas).
4. Despliega las funciones:

   ```powershell
   npx supabase functions deploy alta-socio eliminar-cuenta generar-rutina generar-nutricion enviar-push
   ```

5. Crea el gimnasio, el plan de membresía y el primer usuario `owner` (ver `release/BETA_LOCAL.md`).
   Programa también la tarea que termina las eliminaciones de cuenta interrumpidas (el socio cerró la app tras
   un error): en el panel de Supabase, **Integrations → Cron → Create job**, cada hora (`0 * * * *`), tipo
   *Supabase Edge Function* `eliminar-cuenta`, método POST, cuerpo `{"action":"resume"}` y cabecera
   `Authorization: Bearer <service_role key>`. Responde cuántas terminó (`completed`) y cuántas siguen
   pendientes (`failed`).
6. Antes de `db push`, revisa qué está aplicado con `npx supabase migration list`. Las migraciones nuevas van de
   `20261123000100` a `20261128400000`; si el servidor ya tiene alguna posterior, `db push` las rechaza y hay que
   usar `--include-all`.
7. **Desarrollo también necesita las migraciones nuevas**, desde `20261123000100`. Sin ellas, la app de prueba
   no muestra los batidos ni las correcciones del servidor. Usa el mismo `npx supabase db push` con el proyecto
   de desarrollo enlazado.

## 3. Clave de firma de Android (dueño, una sola vez)

```powershell
keytool -genkeypair -v -keystore portales-upload.jks -keyalg RSA -keysize 4096 -validity 10000 -alias upload
```

Crea `portales_gym/android/key.properties` (ignorado por Git):

```
storePassword=...
keyPassword=...
keyAlias=upload
storeFile=C:\\ruta\\segura\\portales-upload.jks
```

Respalda el `.jks` y sus contraseñas en 3 lugares (gestor de contraseñas y dos copias offline). Si se pierde,
no podrás actualizar la app. Activa Play App Signing en la primera subida.

## 4. Páginas legales (dueño)

Los borradores están en `web/legal/` (`privacidad.html` y `eliminar-cuenta.html`, cada una con su estilo incluido):

1. Completa los campos `[COMPLETAR]`: razón social, RUC, domicilio, correo y plazos.
2. Hazlas revisar por un abogado. La app trata datos de salud, que son datos sensibles según la Ley 29733.
3. Publícalas en tu dominio con https (sirve un hosting estático: Netlify, GitHub Pages o el de tu dominio).
4. Pon las URL en `release/release_manifest.json` (`urls.privacy_policy`, `urls.account_deletion`, `urls.support`)
   y en `config/prod.json` (`PRIVACY_POLICY_URL`, `ACCOUNT_DELETION_URL`, `SUPPORT_URL`).
5. Inscribe el banco de datos personales ante la Autoridad Nacional de Protección de Datos Personales.

## 5. Compilar el candidato

Desde `portales_gym/`, con Android Studio o desde la terminal:

```powershell
powershell -File ..\scripts\verificar.ps1
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=config/prod.json
```

Guarda `build/symbols`: sin esa carpeta no se pueden leer los errores de la versión ofuscada.

Si en esta PC Gradle falla con *Unable to establish loopback connection* o con la caché de Kotlin, usa:

```powershell
$env:JAVA_TOOL_OPTIONS='-Djdk.net.unixdomain.tmpdir=C:\Temp'
flutter build appbundle ... -P kotlin.compiler.execution.strategy=in-process -P kotlin.incremental=false
```

## 6. Google Play (dueño)

1. Sube el `.aab` a **Prueba interna** e instálalo en un teléfono real.
2. Completa la seguridad de los datos con `release/FICHA_Y_DATOS_BORRADOR.md`. No declares "no se recopilan datos".
3. Clasificación de contenido IARC, enlace de eliminación de cuenta y política de privacidad.
4. Beta con 10 a 15 socios durante 2 semanas y luego lanzamiento por etapas.

## 7. Notificaciones push (opcional, no bloquea)

Requieren un proyecto de Firebase, `google-services.json` en `android/app/` (ignorado por Git) y los secretos de la
cuenta de servicio en la función `enviar-push`. Hasta entonces la app funciona sin push.

- Si Firebase responde 403 por configuración (permiso o API desactivada), los envíos se reintentan cada hora
  (hasta 5 veces) en vez de perderse: hay unas horas para corregirlo.
- Al cerrar sesión, la app borra primero el token del servidor.
- Pruebas de las funciones (Node 24, sin Deno):
  `node --experimental-strip-types --test supabase/functions/_shared/*_test.ts`.

## 8. Probar sin contraseña: modo demo

`portales_gym/test/demo/demo_main.dart` abre la app real con una sesión y datos simulados, sin servidor.
Sirve para revisar pantallas en un emulador o teléfono:

```powershell
flutter run -t test/demo/demo_main.dart
flutter run -t test/demo/demo_main.dart --dart-define=DEMO_CUESTIONARIO=true
```

La segunda línea empieza por el cuestionario inicial.

## 9. Pendientes conocidos (no bloquean)

- Regenerar 4 fotos de batidos: la 13 y la 18 no muestran alérgenos de su receta (almendra y maní), la 48 debe
  tener 3 galletas y en la 34 falta la linaza.
- Fotos de recetas desde Supabase Storage (con caché en el teléfono) para bajar el peso de la app; ver §11.

## 10. Código de entrada en recepción (recomendado)

El QR impreso de la entrada es fijo: con él, un socio puede registrar asistencia desde su casa e inflar rachas,
logros y estadísticas. El panel trae una pantalla para dejar en recepción, en una tablet o un monitor:

1. Panel admin → **Máquinas** → **Pantalla de recepción (QR que cambia)**. El código cambia cada 5 minutos; se
   acepta también el anterior, por si alguien escanea justo al cambiar.
2. Cuando la pantalla esté instalada, activa **Exigir este código**. Desde ese momento el QR impreso ya no registra
   asistencia; solo vale el de la pantalla. Se puede desactivar en cualquier momento.
3. La recepción puede seguir registrando entradas a mano desde la ficha del socio.

## 11. Peso de la app (decisiones)

APK release para teléfonos arm64: **102,7 MB**. Google Play acepta hasta 200 MB, así que no bloquea la publicación.

| Parte | MB | Opción para reducir | Contra |
|---|---|---|---|
| Fotos de recetas (1255) | 51,5 | Servirlas desde Supabase Storage con caché | Sin conexión, las recetas nunca abiertas se ven sin foto |
| Lector de QR incluido (ML Kit) | 13,4 | `dev.steenbakker.mobile_scanner.useUnbundled=true` en `android/gradle.properties` | Teléfonos sin Google Play Services (varios Huawei) no podrán escanear; el primer escaneo descarga el modelo |
| Flutter + código de la app | 20,3 | — | — |

Opción intermedia para las fotos: volver a comprimirlas desde los originales (`work/recipe-photo-replacement`) a
unos 25 KB cada una. Ahorra cerca de 20 MB, pero hay que revisar la calidad visual antes.
