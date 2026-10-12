# Datos de catálogo (Fase III)

Separa claramente lo que es **demo**, **plantilla** y **bloqueado**.

| Archivo | Tipo | Estado |
|---|---|---|
| `alimentos_demo.sql` | **Demo** (del MVP) | 14 alimentos + 12 sustituciones de ejemplo. Base nutricional **por porción** (no por 100 g), **no** verificada contra INS 2023. Idempotente. |
| `ejercicios_PLANTILLA.csv` | **Plantilla** | Sin datos. Llenar tras identificar el equipo real del gimnasio. |
| `maquinas_PLANTILLA.csv` | **Plantilla** | Sin datos. Llenar tras fotografiar cada máquina. |

## Bloqueos externos (no se pueden cerrar sin insumos)
- **Catálogo real de alimentos (150–200, por 100 g):** requiere confirmar la fuente
  (Tablas Peruanas INS 2023) y su licencia. No se inventan filas.
- **Ejercicios y máquinas reales:** requieren `fotos_maquinas/` (fotos de frente,
  de costado y placa de marca) + aprobación del inventario. Las imágenes de
  ejercicios con licencia (free-exercise-db / wger) necesitan `media_license`,
  `media_author` y `source` por recurso.

## Multi-gimnasio y `qr_code`
`machines.qr_code` es hoy **UNIQUE global**, pero el formato `GYM-001…` se pensó
por catálogo de cada gimnasio → colisión al añadir un 2.º gimnasio. Mitigación
recomendada sin romper enlaces ya emitidos: usar un `qr_code` con **prefijo por
gimnasio** (p. ej. `PORTALES-<slug>-001`) para que sea único a nivel global y
siga identificando la máquina dentro de su gimnasio. (Pendiente de decidir e
implementar en Fase VI; ver reporte.)

## Cómo cargar la demo (requiere acceso a la BD)
```bash
# Local (Docker) o dev. El gimnasio y los planes los crea seed.sql primero.
psql "$DATABASE_URL" -f supabase/seed/seed.sql
psql "$DATABASE_URL" -f supabase/seed/datos/alimentos_demo.sql
```
