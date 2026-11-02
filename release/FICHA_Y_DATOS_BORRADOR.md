# Borrador para revisión del dueño — no publicado

Nombre: Portales Gym

Descripción breve: Tu gimnasio, tus rutinas y tu alimentación, en un solo lugar.

Descripción: Consulta el entrenamiento asignado por tu gimnasio, registra tus
series y revisa tu progreso. Organiza tu alimentación con recetas, ingredientes
y porciones ajustadas. Lleva tu credencial de socio y consulta tu asistencia.
Las funciones disponibles dependen del gimnasio y de los servicios habilitados.
Los planes y cálculos nutricionales son orientativos y no garantizan resultados.

No anunciar push, pagos, asesoramiento médico, vídeos reales o servicios aún no
desplegados. Las demostraciones actuales son animaciones 3D, no grabaciones.

## Inventario para formularios de privacidad

| Datos | Uso en la app | Comprobación pendiente |
|---|---|---|
| Identidad, correo y teléfono | Cuenta y contacto con el gimnasio | Responsable, retención y soporte |
| Membresía y asistencia | Credencial y entradas | Retención estadística y anonimización |
| Salud declarada, peso, talla y objetivos | Personalización consentida | Base legal y política publicadas |
| Preferencias, despensa y comidas | Plan y cálculo nutricional | Declaración de datos en tiendas |
| Series, medidas y fotos de progreso | Seguimiento privado | Validación en producción y prueba física; dev verificado |
| Avatar | Perfil, bucket público según diseño actual | Explicar su visibilidad al dueño/usuario |
| Avisos y lectura | Comunicaciones del gimnasio | Revisión del dueño; push aún no configurado |
| Cachés y colas del dispositivo | Uso offline y sincronización | Prueba física de actualización/borrado |

Supabase recibe los datos necesarios para autenticación, base de datos y archivos.
No se añadieron SDK de anuncios, Firebase ni Sentry en este encargo. No declarar
«no se recopilan datos». El dueño debe revisar terceros, transferencias, retención
y las respuestas exactas de Data Safety/App Privacy antes de firmarlas.

Permisos declarados: Android INTERNET y CAMERA (hardware opcional). iOS declara
cámara para QR. La selección de archivos usa el selector del sistema; comprobar
comportamiento/privacidad en dispositivos reales. Revisar el manifiesto fusionado
del artefacto final, no únicamente el XML fuente.

La eliminación está implementada y verificada con fixtures en desarrollo;
su activación no constituye un despliegue de producción. No prometer plazos de
borrado, dirección de soporte ni URLs inexistentes. Faltan capturas reales
actuales y la revisión del dueño. Ver `ENTREGA_SUPABASE_DEV_2026_11_02.txt`.
