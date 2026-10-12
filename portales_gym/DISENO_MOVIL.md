# Diseño móvil de Portales Gym

Autorizado el 12 de octubre de 2026. El MVP conserva su función de referencia de producto; no gobierna las decisiones visuales.

## Dirección

Acero oscuro, tiza y amarillo del gimnasio. La sesión de entrenamiento es la acción protagonista; comidas, QR y datos de cuenta quedan en un segundo nivel. Las pesas se reservan al acceso. No hay números de progreso inventados, fotos de platos no verificadas ni animaciones añadidas al arranque.

Big Shoulders para títulos deportivos e Inter para instrucciones y controles. Ambas familias se cargan desde los archivos existentes. Se respeta el tamaño de letra del sistema.

## Sistema

`design_system/theme/tema_socio.dart` define temas móviles oscuro y claro, colores semánticos, tipografía y componentes Material. `MobileStyle` concentra los valores adicionales; las pantallas los leen desde ThemeExtension. El panel administrativo mantiene su tema. Los temas se construyen una sola vez.

`MobilePage` proporciona desplazamiento y margen seguro; `MobileHeading` crea jerarquía; `MobileFeaturePanel` resuelve contraste de texto/iconos/controles dentro de una pieza clara o amarilla; `MobileActionRow` mantiene acciones secundarias legibles; `MobileEmptyState` explica cómo comenzar.

Las superficies interactivas usan Material para no ocultar las respuestas táctiles. El consentimiento mantiene texto y checkbox desplazables y acciones inferiores fijas, con SafeArea. Los formularios de acceso permiten desplazamiento con teclado.

## Verificación

`test/socio/mobile_redesign_test.dart` recorre vistas de acceso, cuestionario, miembro y detalles con tamaños 360×800 y 320×568/texto al 200 %. Comprueba navegación, ausencia de planes, teclado y accesibilidad de inicio/alimentación/perfil. Las pruebas existentes conservan login, retorno QR, persistencia y aislamiento.

Los repositorios de `test/support/preview_repositories.dart` son escenarios visuales de ejemplo, no catálogos reales ni datos de usuarios. Para guardar renders se define LAYOUT_PREVIEW_DIR al ejecutar flutter test; sin esa variable no se escriben imágenes. El render no sustituye a la validación en un teléfono físico de cámara, teclado nativo y reproducción.
