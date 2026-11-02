# Robustez — revisión local del 2 de noviembre de 2026

Este registro corresponde al bloque independiente de la fase VIII. No certifica
la fase VII, el despliegue remoto ni una beta en dispositivos físicos.

| ID | Prioridad | Hallazgo | Corrección / evidencia |
|---|---|---|---|
| VIII-01 | Alta | Historial y récords podían recurrir a datos guardados tras una denegación del servidor. | Las respuestas PostgREST de error no usan caché. Pruebas de denegación y recuperación sin red en `training_resilience_test.dart`. |
| VIII-02 | Alta | El formulario de series podía conservar el estado editable de la cuenta anterior. | Estado nuevo por identidad y repositorio del gimnasio; prueba de cambio de cuenta y guardado sin reutilizar series ajenas. |
| VIII-03 | Alta | La caché de entrenamiento solo distinguía al socio, no al gimnasio. | Caché y nuevas escrituras separadas por socio/gimnasio. Las rutinas antiguas solo se recuperan si incluyen el gimnasio correcto; las series pendientes antiguas se conservan y pasan por validación del servidor. |
| VIII-04 | Media | Rutina, historial, ficha QR y entrada no tenían todos un límite explícito de espera. | Límites de consulta; reintento manual en proveedores de entrenamiento y máquinas. No se reenvían entradas automáticamente desde la UI. |
| VIII-05 | Media | Una respuesta de login tardía podía aceptarse si se limitaba únicamente la espera del formulario. | Límite de autenticación en transporte, incluidos encabezados y cuerpo, antes de que GoTrue acepte la sesión. Prueba de respuesta tardía sin sesión creada. |
| VIII-06 | Media | Una respuesta inválida de rutina podía reemplazar la copia válida antes de su validación. | Se interpreta el modelo antes de guardar. Prueba de respuesta incompleta seguida de carga offline de la última rutina válida. |
| VIII-07 | Media | Un segundo llamante de sincronización podía terminar antes de que acabara el envío activo. | Los llamantes esperan el mismo drenaje; una edición nueva no se elimina al confirmar una versión anterior. |
| VIII-08 | Media | Volver del segundo plano dependía de esperar al siguiente intervalo de sincronización. | Reintento al reanudar la app, sin superposición y con liberación del observador. |
| VIII-09 | Media | Algunas vistas de entrenamiento llamaban «Sin conexión» a cualquier fallo y no ofrecían reintento. | Mensaje de negocio diferenciado y reintento explícito; comprobación a 200 % en pantalla pequeña. |

## Pendientes de integración y comprobación externa

- Integrar y revisar la rama de Claude de la fase VII antes de declarar el
  conjunto listo. No aplicar automáticamente migraciones o borrado de cuentas.
- Firebase, push real, Sentry y dominio/legal no están configurados. El usuario
  confirmó que se continúe con el trabajo local; no se simula su funcionamiento.
- Medir arranque, fluidez y consumo en teléfono físico. Una prueba de widgets
  o una compilación web no sustituyen esas mediciones.
- La meta histórica de descarga menor de 25 MB no está demostrada: los recursos
  incluidos ocupan 70.049.798 bytes, conservando las 1.200 fotos offline exigidas
  por el usuario. No se eliminan fotos para aparentar cumplirla. El tamaño de
  descarga de Play se mide por separado cuando exista un AAB en Play Console.
- Dos máquinas siguen provisionales y el inventario permanece abierto.
