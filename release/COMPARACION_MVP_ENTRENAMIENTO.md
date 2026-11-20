# Comparación de entrenamiento: MVP y aplicación Flutter

Fecha inicial: 2026-11-16. Revisión y corrección: 2026-11-18.
Fuente de referencia: `Maqueta MVP del applicativo/project/data/gymdata.js`.

## Lo que incluía la maqueta

- Tres distribuciones de ejemplo: Push/Pull/Legs, Torso/Pierna y Cuerpo
  completo.
- Veintiséis entradas en el catálogo general `CATALOG` y veintidós nombres
  únicos dentro de las plantillas `TPL`, con series, repeticiones y cargas de ejemplo.
- El panel Flutter contiene veintiuna etiquetas traducidas. Las dos variantes
  `Calf Press (Machine)` y `Standing Calf Raise (Machine)` no tienen entradas
  diferenciadas en ese panel. No equivale a portar íntegramente el catálogo.
- Tres opciones de esfuerzo: Fácil, Justo y Al límite.
- Datos estáticos y pesos de muestra; no validaba inventario físico, usuario ni
  equipo disponible.

La maqueta no contiene GIFs ni vídeos de ejercicios. Sólo incorpora capturas,
imágenes de banner/comidas y los nombres de las rutinas.

## Qué aporta la aplicación real

| Área | Estado | Diferencia relevante |
|---|---|---|
| Rutinas | Implementada | Se generan y validan por socio/gimnasio; no se reutilizan entre cuentas. |
| Catálogo MVP | Parcial: panel de referencia | Los 21 nombres son chips sin ficha propia y solo aparecen cuando no existe rutina. Falta una biblioteca permanente con los 26 movimientos del catálogo general. |
| Máquinas | Parcial, basada en evidencia | Seis máquinas con foto y seis MP4; dos equipos continúan provisionales. |
| Enlaces ejercicio-máquina | Seguro | Movimientos ambiguos, de barra, cable o mancuerna no inventan una máquina. |
| Registro de series | Parcial: dos flujos desiguales | `workout_screen.dart` añade `rpe`; `exercise_detail_screen.dart` registra peso/repeticiones sin ese campo. Hay que unificar ambos antes de considerar completa la progresión. |
| Progresión de carga | Implementada localmente | Recomienda, nunca cambia peso automáticamente; datos incompletos/dañados bloquean la subida. |
| Rachas y premios | Implementados | Racha, siguiente hito, logros calculados por servidor y vistas de progreso. |

## Pendientes para equivalencia operativa

1. Convertir el panel de ejemplos en una biblioteca accesible también con rutina,
   con fichas e identidad propia para las 26 entradas; diferenciar las variantes
   de pantorrillas. Las fichas solo deben vincular demostraciones compatibles.
2. Unificar el esfuerzo por serie en las dos pantallas de registro y completar
   su persistencia remota mediante la migración existente y una prueba real.
3. Confirmar físicamente los dos equipos provisionales antes de añadirles un
   vínculo o demostración.
4. Grabar o licenciar demostraciones adicionales; no sustituirlas por GIFs no
   existentes en la maqueta.
5. Validar con entrenador las cargas iniciales: las de la maqueta eran sólo
   ejemplos y no se trasladan a socios reales.

Los cuatro nombres del catálogo general que no están en las plantillas son
`Incline Bench Press (Barbell)`, `Push Up`, `Pull Up (Assisted)` y
`Hanging Leg Raise`. Esta diferencia se refiere al catálogo de referencia;
no afirma que un generador o una rutina individual nunca puedan incluirlos.

Comparación ampliada: `COMPARACION_MVP_ESTADO_REAL_2026_11_18.md`.


## Actualización local posterior — 18/11/2026

La biblioteca de 26 fichas ya está implementada y permanece accesible con rutina.
Ambos registradores comparten validación y guardan esfuerzo. Esto reemplaza los
pendientes locales 1 y 2 descritos en el corte anterior; la persistencia remota de
esfuerzo continúa pendiente. Ver `BIBLIOTECA_ENTRENAMIENTO_2026_11_18.md` para
validación y límites. No hay vídeos nuevos ni confirmación de equipos provisionales.
