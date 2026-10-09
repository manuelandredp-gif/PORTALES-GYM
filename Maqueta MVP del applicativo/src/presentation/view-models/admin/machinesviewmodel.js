/**
 * MachinesViewModel — vista "Máquinas y QR": tarjetas por máquina con su QR y estado de video.
 * Responsabilidad única: presentación de máquinas y acciones de demostración (toast).
 */
const MachinesViewModel = {
  build({ state: s, data, setState, say }) {
    const Qr = typeof QrPatternPreview !== 'undefined' ? QrPatternPreview : require('./QrPatternPreview');

    return {
      machines: data.machines.map((m, i) => {
        const hasVideo = !!(s.vids[m.code] || m.hasVideo);
        return {
          t: m.name, code: m.code, scans: m.scans,
          qr: Qr.cells(i + 2).map(on => ({ cls: on ? 'is-on' : '' })),
          delay: (0.04 * i).toFixed(2) + 's',
          vidLabel: hasVideo ? 'Video cargado' : 'Subir video',
          vidCls: hasVideo ? 'has-video' : 'needs-video',
          qrDown: () => say('QR de ' + m.name + ' listo para imprimir (PDF A5).'),
          video: () => {
            setState({ vids: Object.assign({}, s.vids, { [m.code]: true }) });
            say('Video asignado a ' + m.name + '.');
          }
        };
      }),
      addMachine: () => say('Nueva máquina: se genera el QR y queda pendiente el video.')
    };
  }
};

if (typeof window !== 'undefined') {
  window.MachinesViewModel = MachinesViewModel;
}
if (typeof module !== 'undefined' && module.exports) {
  module.exports = MachinesViewModel;
}
