# Fuentes de ilustraciones

Los dos PNG son los originales generados del diseño de comidas del 14/11/2026.
Se conservan aquí para edición futura. Esta carpeta no está declarada en pubspec
y no se incluye en la aplicación.

El APK utiliza sus equivalentes WebP sin pérdida en `assets/images/`.
Conversión con cwebp 1.6.0: `-lossless -exact -m 6 -q 100 -mt`.
No se recortan ni redimensionan. `-exact` conserva incluso el RGB invisible.
Ejecutar `python scripts/audit_nutrition_atlases.py` desde la raíz para comprobar
dimensiones, bytes RGBA y ausencia de PNG duplicados en el directorio de assets.
La herramienta necesita Pillow en el equipo de desarrollo, ya usado por las
auditorías de medios. No introduce dependencias en la app.
