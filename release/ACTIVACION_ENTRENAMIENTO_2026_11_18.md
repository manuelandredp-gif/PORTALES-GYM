# Plan autorizado y activado

Destino detectado: Portales Gym, `qvfjbrertdkamahnxugt`, entorno `production`
según Supabase CLI. La autorización anterior del chat se limitaba a desarrollo;
el usuario posteriormente autorizó expresamente estas tres migraciones en ese
destino. Se ejecutaron y verificaron. No se desplegaron Edge Functions.

La simulación del 18/11 enumera exactamente estas tres migraciones pendientes:

1. `20261116000100_workout_set_effort.sql`: esfuerzo opcional por serie y su
   persistencia en la función existente de sincronización. Compatibilidad con
   las series antiguas que no tenían esfuerzo.
2. `20261118000100_personalized_training_catalog.sql`: metadatos y catálogo
   revisado por gimnasio, importación idempotente de seis máquinas fotografiadas
   de Portales y disponibilidad confirmada de mancuernas/poleas. No reactiva
   equipos que el personal haya puesto en mantenimiento, no confirma los dos
   tipos provisionales ni sustituye fotos o vídeos.
3. `20261118000200_personalized_training_engine.sql`: contexto de prescripción,
   selección por objetivo/estado/nivel/tiempo, validación de equipo operativo,
   recuperación, autorización del socio y protección de planes del entrenador.

La aplicación nueva consume directamente la RPC, por lo que desplegar la Edge
Function no es necesario para activar la propuesta en esa versión del cliente.
No se publican tiendas ni se configuran proveedores externos. No se borran
cuentas, respuestas, recetas o sesiones; la rutina activa solo se sustituye por
petición explícita del socio, al finalizar correctamente la transacción.

Comprobaciones tras autorizar: historial de las tres migraciones, funciones y
permisos, catálogo y estados de inventario conservados, suite pgTAP transaccional
con usuarios de prueba (rollback), llamada desde el cliente autorizado y
conservación de la rutina del entrenador. El APK y la comprobación en teléfono
son pasos separados de la activación del servidor.

Evidencia local: `work/personalized-training-2026-11-18/remote-dry-run.log` y
`release/ENTRENAMIENTO_PERSONALIZADO_2026_11_18.md`.


Resultado final: tres migraciones aplicadas, nueve aserciones pgTAP reales con
rollback aprobadas, HTTP anónimo bloqueado y datos previos conservados. Tras una
confirmación adicional del usuario se habilitaron solo las máquinas 001/003/005/006;
002/004 siguen pendientes. Ver `ENTRENAMIENTO_PERSONALIZADO_2026_11_18.md`.
