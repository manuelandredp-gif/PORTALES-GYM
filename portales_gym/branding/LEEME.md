# branding/

Imágenes **fuente** del ícono y de la pantalla de carga. **No** se incluyen dentro de la app
(no están en `flutter: assets:`), solo las usan los generadores:

| Archivo | Lo usa | Para |
|---|---|---|
| `logo.png` (1024×1024, sin transparencia) | `flutter_launcher_icons.yaml` | Ícono iOS, web y Android antiguo |
| `icono_foreground.png` (logo al 62 % sobre transparente) | ambos `.yaml` | Ícono adaptativo Android y splash de Android 12+ |
| `splash_logo.png` (logo al 60 % sobre transparente) | `flutter_native_splash.yaml` | Pantalla de carga |

La imagen que sí va dentro de la app es `assets/images/logo.webp` (480×480, ~20 KB).

**Al recibir el logo original del gimnasio (1024×1024, ideal con fondo transparente):** reemplazar estos archivos y ejecutar
`dart run flutter_launcher_icons` y `dart run flutter_native_splash:create`.
