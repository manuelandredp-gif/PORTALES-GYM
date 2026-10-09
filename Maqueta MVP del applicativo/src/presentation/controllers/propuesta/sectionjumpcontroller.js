/**
 * SectionJumpController — navegación por secciones de la propuesta.
 * Responsabilidad única: el selector de sección (ir / seguir el scroll) y el botón
 * que salta al simulador de ROI.
 */
document.addEventListener('DOMContentLoaded', () => {
  const select = document.getElementById('sectionJump');
  const jumpRoiBtn = document.getElementById('jumpRoiBtn');

  if (select) {
    select.addEventListener('change', (e) => {
      const el = document.getElementById(e.target.value);
      if (el) el.scrollIntoView({ behavior: 'smooth', block: 'start' });
    });

    const sections = Array.from(document.querySelectorAll('section.page[id]'));
    window.addEventListener('scroll', () => {
      const scrollPos = window.scrollY + 120;
      for (let i = sections.length - 1; i >= 0; i--) {
        if (sections[i].offsetTop <= scrollPos) {
          if (select.value !== sections[i].id) select.value = sections[i].id;
          break;
        }
      }
    });
  }

  if (jumpRoiBtn) {
    jumpRoiBtn.addEventListener('click', () => {
      const sim = document.getElementById('interactive-roi-sim') || document.getElementById('sec-09');
      if (sim) sim.scrollIntoView({ behavior: 'smooth', block: 'center' });
    });
  }
});
