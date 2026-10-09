/**
 * FaqAccordionController — acordeón de preguntas frecuentes de la propuesta.
 * Responsabilidad única: alternar la clase .active de cada .faq al hacer clic.
 */
document.addEventListener('DOMContentLoaded', () => {
  document.querySelectorAll('.faq').forEach(item => {
    item.addEventListener('click', () => item.classList.toggle('active'));
  });
});
