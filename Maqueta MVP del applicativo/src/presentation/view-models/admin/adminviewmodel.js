/**
 * AdminViewModel — compone el view-model completo del panel admin a partir de los parciales.
 * Responsabilidad única: orquestar; no calcula ni decide nada por sí mismo.
 * ctx = { state, data, setState, say }
 */
const AdminViewModel = {
  FRAME: { w: 1180, h: 720, tabs: [{ title: 'Panel · Portales Gym' }] },

  build(ctx) {
    const g = (name, rel) => (typeof globalThis[name] !== 'undefined' ? globalThis[name] : require(rel));
    const Nav = g('AdminNavViewModel', './AdminNavViewModel');
    const Panel = g('PanelViewModel', './PanelViewModel');
    const Members = g('MembersViewModel', './MembersViewModel');
    const Machines = g('MachinesViewModel', './MachinesViewModel');
    const Notices = g('NoticesAdminViewModel', './NoticesAdminViewModel');
    const Retention = g('RetentionViewModel', './RetentionViewModel');

    return Object.assign(
      { w: AdminViewModel.FRAME.w, h: AdminViewModel.FRAME.h, toast: ctx.state.toast, tabs: AdminViewModel.FRAME.tabs },
      Nav.build(ctx),
      Panel.build(ctx),
      Members.build(ctx),
      Machines.build(ctx),
      Notices.build(ctx),
      Retention.build(ctx)
    );
  }
};

if (typeof window !== 'undefined') {
  window.AdminViewModel = AdminViewModel;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = AdminViewModel;
}
