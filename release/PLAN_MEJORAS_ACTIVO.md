# Plan de mejoras activo

Actualizado el 30/11/2026. Registro de trabajo local y requisitos de publicación.

## 0. Correcciones de la auditoría del 30/11/2026

| Área | Corrección y criterio de aceptación | Estado |
|---|---|---|
| Progresión de cargas | Solo se sugiere al cerrar la sesión, tras dos sesiones terminadas y completas, con repeticiones objetivo, esfuerzo fácil, misma carga e incremento registrado para el equipo. Máximo 10 % por sugerencia. La ficha y la sesión usan las repeticiones prescritas. | Probada en local. Falta verificar y cargar los incrementos del equipo de cada sede en `training_metadata.weight_increment_kg`. |
| Metas calóricas | Mantenimiento y otros objetivos neutrales usan el gasto estimado. Si el piso lo supera, la app solicita revisión. Pérdida de grasa admite un déficit reducido. Músculo requiere revisión si el piso supera el superávit calculado. La app también retira de la vista los planes guardados con un conflicto detectable. | Probada con perfiles sintéticos en Dart y SQL local. |
| Sustitución de receta | La app abre la semana vigente. El servidor verifica fecha de la sede, día, plan activo y receta mostrada antes de sustituir. | Probada en SQL local. Las sustituciones editan la plantilla vigente. Los clientes anteriores conservan sus RPC durante la transición. El cliente actualizado depende de la nueva migración. |
| Recetas y extras | El catálogo muestra carbohidratos totales sin usarlos para comparar con la meta energética. La comparación relativa entre días usa totales en ambos lados. Un fallo de extras mantiene visibles las recetas y ofrece reintentar. | Probada con datos sintéticos. Queda pendiente incorporar carbohidratos disponibles con procedencia y cobertura verificadas. |
| Baja y publicación | Los borradores describen la baja de membresías dentro de la app. Se verificaron la baja sintética, la matriz RLS local y el preflight. | Parcial por dependencias externas de publicación. |
| Cuestionario y navegación | Once pantallas para nuevos socios. La propuesta usa días, experiencia, estado y tiempo. Se conservan las alertas de salud y alergias. Los borradores anteriores mantienen su recorrido. Comidas tiene acceso directo y las acciones rápidas están en Hoy. | Implementada. Falta validar con principiantes y en dispositivos físicos. |

### Requisitos de publicación pendientes

| Requisito | Comprobación |
|---|---|
| Configuración del candidato | Preflight encuentra `portales_gym/config/beta.json` o `prod.json` para la pista y entorno correspondientes. |
| Identificadores y cuentas | Titular aprueba los identificadores, confirma el tipo de cuenta Google Play y verifica Apple Developer Program. |
| Firma | Configurar y verificar clave de subida Android y firma iOS en Codemagic. |
| Páginas legales | Completar y revisar los borradores, resolver el tratamiento de registros administrativos externos y registrar las URLs HTTPS verificadas. |
| Candidato instalable | Probar cámara, sesión, sincronización y permisos por rol en teléfonos físicos. Verificar el target y el tamaño de descarga del AAB. |

`node scripts/release_preflight.mjs --track production --platform all` informó ocho bloqueos. La pista beta Android informó seis. Las pruebas usan perfiles ficticios, bases en memoria y respuestas HTTP simuladas. Flutter pasó 569 pruebas y el preflight pasó 12 pruebas Node. La corrida SQL detectó una repetición de receta en el perfil con alergia a maní y leche. La selección normal ahora excluye recetas usadas y el respaldo registra cualquier relajación. Pasaron las repeticiones de variedad y caché semanal con las 1.255 recetas, y la regresión de sustitución y exclusiones con datos sintéticos.

## 1. Entrenamiento y progreso

18/11: motor local de propuesta según objetivo, experiencia, estado actual,
tiempo y equipo operativo. Mancuernas/poleas confirmadas por el usuario; dos
máquinas provisionales siguen fuera de asignación. Las tres migraciones se activaron por autorización expresa en el proyecto
vinculado de producción; pgTAP real y conservación de datos verificados. El
usuario confirmó operativas 001/003/005/006; 002/004 siguen pendientes.
Ver `ENTRENAMIENTO_PERSONALIZADO_2026_11_18.md`.


- [x] Mostrar rachas, logros y el siguiente hito de constancia.
- [x] Biblioteca permanente con las 26 entradas del MVP, fichas y filtros.
- [x] Unificar esfuerzo por serie en ficha y sesión; sugerir una carga sin alterar el plan.
- [x] Migración de esfuerzo activada por autorización expresa en el proyecto vinculado; persistencia e idempotencia comprobadas con pgTAP real y rollback.
- [ ] Comprobar una sesión completa en teléfono con el APK nuevo.
- [x] Mostrar una revisión consolidada al terminar una sesión con varios
  ejercicios, sin reutilizar recomendaciones de la sesión anterior.

## 2. Catálogo y demostraciones

- [x] Mantener seis demostraciones MP4 para cuatro tipos de equipo confirmados; dos equipos fotografiados siguen provisionales.
- [x] Evitar vínculos inventados para ejercicios ambiguos o equipo provisional.
- [ ] Confirmar físicamente los dos equipos provisionales y ampliar vídeos
  únicamente con evidencia y licencia verificadas.

## 3. Nutrición y datos

- [x] Probar aritmética de calorías/macros, límites y horarios del cuestionario;
  rechazar sexo no reconocido o edad fraccionaria antes de estimar un plan.
- [ ] Contrastar una muestra de planes generados contra un entrenador/nutricionista.
- [ ] Medir búsqueda y recetario de 1.200 recetas en un teléfono físico.

## 4. Calidad de beta

- [x] Convertir nuevas fotos privadas de progreso a WebP.
- [ ] Ejecutar la batería Flutter completa y la matriz SQL tras aplicar la nueva
  migración.
- [ ] Prueba física Android: cámara, QR, videos, modo sin red, texto al 200 % y
  rendimiento.
- [ ] Configurar firma, URLs legales, push real y beta cerrada.

## Criterio de seguridad

Las recomendaciones de carga son orientativas: la app nunca incrementa pesos
automáticamente y se detiene ante dolor o necesidad de revisión profesional.
