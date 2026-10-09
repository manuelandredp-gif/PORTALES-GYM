/**
 * AdminState — estado inicial de presentación del panel admin.
 * Responsabilidad única: declarar la forma del estado. Sin lógica.
 */
const AdminState = {
  initial() {
    return {
      view: 'panel',
      range: 'hoy',
      query: '',
      toast: '',
      vids: {},
      nuevo: false,
      form: { t: '', tipo: 'evento', cupos: '30', publico: 'Todos los socios' }
    };
  }
};

if (typeof window !== 'undefined') {
  window.AdminState = AdminState;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = AdminState;
}
