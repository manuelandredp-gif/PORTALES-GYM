# Optimización sin reducir funciones — 09/11/2026

Base: a8ad00a, APK ARM64 de 105.740.325 bytes (100,84 MiB) y ARM32 de 101.479.069 bytes (96,78 MiB). Medición ZIP: recetas 66.035.748 bytes, bibliotecas ARM64 29.234.600 y vídeos 2.328.438. No hay fotos duplicadas byte por byte.

## Cambios

- El paquete usa un único original de 720 × 480 por receta. Las listas siguen decodificando a 360 px y el detalle a 720 px con Image.asset/ResizeImage y la caché de Flutter. No hay recompresión, descarga adicional ni recorte de esos originales. Las 1.200 miniaturas de fuente quedan disponibles para otras herramientas, pero no se empaquetan: 13.974.834 bytes menos.
- Se excluyen los seis posters 3D que ya no se presentan, manteniendo las seis fotos reales y los seis vídeos. Se eliminan renderThumbnail/thumbnail sin consumidores: 101.086 bytes menos. Las fuentes de animación y posters se conservan en el repositorio.
- 25 PNG de Android recompresos sin pérdida: 107.560 bytes menos. Misma resolución, RGBA exacto y ausencia de metadatos confirmada antes/después. Los dos PNG que no mejoraban se conservaron.
- Catálogo: un filtro y una lectura de favoritos por pasada, sin lista intermedia; la búsqueda vacía no normaliza nombres innecesariamente. Se conserva el orden diversificado y todos los criterios de búsqueda.
- Dependencias, SDK, código de nutrición, permisos, datos del servidor, idiomas, letras y funciones intactos.

El presupuesto de decodificación en listas se mantiene; ahora el codec lee el original de mayor calidad en vez del archivo auxiliar. Falta medir tiempos de carga, memoria y fluidez en teléfono real; no se afirman FPS ni mejoras de arranque sin esa prueba.

## Verificación

Pruebas de las 1.200 asociaciones offline y del flujo recetario → búsqueda → detalle, tamaños de decodificación y letra al 200 %. Auditoría real de ambos APK: firma/código/ABI/CRC, SHA-256 de originales, fotos y vídeos; originales y vídeos deben coincidir también con el APK anterior. La auditoría rechaza auxiliares que vuelvan a entrar al paquete. Se conservan los nueve cambios locales previos del usuario.

Contador de compilación 20261110, con desplazamiento por ABI. El informe de entrega añade el ahorro efectivo medido en los APK finales, sin confundir el tamaño del instalador con el espacio total que Android utilice al instalar.
