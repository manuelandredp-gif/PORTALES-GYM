import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../operations/admin_operations_providers.dart';
import 'machine_editor.dart';
import 'machine_exercises_dialog.dart';
import 'reception_code_screen.dart';
import '../auth/rol_panel.dart';

class AdminMachinesScreen extends ConsumerStatefulWidget {
  const AdminMachinesScreen({super.key, required this.rol});
  final RolPanel rol;
  @override
  ConsumerState<AdminMachinesScreen> createState() =>
      _AdminMachinesScreenState();
}

class _AdminMachinesScreenState extends ConsumerState<AdminMachinesScreen> {
  final _base = TextEditingController(
    text: const String.fromEnvironment('PUBLIC_APP_URL'),
  );
  String? _message;
  bool _printing = false;
  @override
  void dispose() {
    _base.dispose();
    super.dispose();
  }

  Future<void> _print(List<Map<String, dynamic>> machines) async {
    final base = Uri.tryParse(_base.text.trim());
    if (base == null || base.scheme != 'https' || base.host.isEmpty) {
      setState(
        () => _message = 'Introduce la URL HTTPS de la app del socio para que el QR funcione sin instalarla.',
      );
      return;
    }
    setState(() => _printing = true);
    try {
      final document = pw.Document();
      document.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (_) => [
            pw.Text(
              'Máquinas · Consulta instrucciones antes de entrenar',
              style: pw.TextStyle(fontSize: 18),
            ),
            pw.SizedBox(height: 20),
            pw.Wrap(
              spacing: 20,
              runSpacing: 20,
              children: [
                for (final machine in machines)
                  pw.Container(
                    width: 230,
                    padding: const pw.EdgeInsets.all(16),
                    decoration: pw.BoxDecoration(border: pw.Border.all()),
                    child: pw.Column(
                      children: [
                        pw.Text(
                          machine['name'],
                          style: pw.TextStyle(fontSize: 16),
                        ),
                        pw.SizedBox(height: 12),
                        pw.BarcodeWidget(
                          barcode: pw.Barcode.qrCode(),
                          data: publicAppLink(
                            _base.text,
                            machine['qr_path'] as String? ??
                                '/m/${Uri.encodeComponent(machine['qr_code'])}',
                          ),
                          width: 140,
                          height: 140,
                        ),
                        pw.SizedBox(height: 12),
                        pw.Text(machine['qr_code']),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
      final bytes = await document.save();
      await Printing.layoutPdf(
        onLayout: (_) => Future.value(bytes),
        name: 'maquinas-qr.pdf',
      );
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'No se pudo abrir la impresión del PDF.');
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _edit(Map<String, dynamic>? row) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => MachineEditor(machine: row),
    );
    if (saved == true) ref.invalidate(adminRowsProvider('machines'));
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text('Máquinas y QR', style: Theme.of(context).textTheme.headlineMedium),
      const Text(
        'Carga las máquinas reales de tu gimnasio. El QR es único en toda la plataforma; usa un prefijo propio.',
      ),
      FilledButton.icon(
        onPressed: widget.rol == RolPanel.coach ? null : () => _edit(null),
        icon: const Icon(Icons.add),
        label: const Text('Agregar máquina'),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _base,
        decoration: const InputDecoration(
          labelText: 'URL pública de la app del socio (HTTPS)',
        ),
      ),
      if (_message != null) Text(_message!),
      ref
          .watch(adminRowsProvider('gyms'))
          .when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const Text(
              'No se pudo consultar el gimnasio para imprimir la entrada.',
            ),
            data: (gyms) => gyms.isEmpty
                ? const SizedBox.shrink()
                : OutlinedButton.icon(
                    onPressed: _printing
                        ? null
                        : () => _print([
                            {
                              'name': 'Entrada · ${gyms.first['name']}',
                              'qr_code': 'ENTRADA-${gyms.first['slug']}',
                              'qr_path': '/entrada/${gyms.first['slug']}',
                            },
                          ]),
                    icon: const Icon(Icons.qr_code),
                    label: const Text('Imprimir QR de la entrada'),
                  ),
          ),
      OutlinedButton.icon(
        onPressed: widget.rol == RolPanel.coach
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ReceptionCodeScreen(publicAppUrl: _base.text),
                ),
              ),
        icon: const Icon(Icons.qr_code_2),
        label: const Text('Pantalla de recepción (QR que cambia)'),
      ),
      ref
          .watch(adminRowsProvider('machines'))
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => FilledButton(
              onPressed: () => ref.invalidate(adminRowsProvider('machines')),
              child: const Text('Reintentar'),
            ),
            data: (rows) => Column(
              children: [
                if (rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No hay máquinas cargadas.'),
                  ),
                for (final row in rows)
                  Card(
                    child: ListTile(
                      title: Text(row['name']),
                      subtitle: Text('${row['qr_code']} · ${row['status']}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Vincular ejercicios',
                            icon: const Icon(Icons.fitness_center),
                            onPressed: widget.rol == RolPanel.coach
                                ? null
                                : () => showDialog<void>(
                                    context: context,
                                    builder: (_) => MachineExercisesDialog(
                                      machineId: row['id'] as String,
                                    ),
                                  ),
                          ),
                          IconButton(
                            tooltip: 'Editar máquina',
                            icon: const Icon(Icons.edit),
                            onPressed: widget.rol == RolPanel.coach
                                ? null
                                : () => _edit(row),
                          ),
                        ],
                      ),
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: rows.isEmpty || _printing
                      ? null
                      : () => _print(rows),
                  icon: const Icon(Icons.print),
                  label: const Text('Imprimir QR en A4'),
                ),
              ],
            ),
          ),
    ],
  );
}
