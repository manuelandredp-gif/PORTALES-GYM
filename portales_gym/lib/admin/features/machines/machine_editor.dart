import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';

import 'machine_evidence_panel.dart';

import '../operations/admin_operations_providers.dart';

class MachineEditor extends ConsumerStatefulWidget {
  const MachineEditor({super.key, this.machine});
  final Map<String, dynamic>? machine;
  @override
  ConsumerState<MachineEditor> createState() => _MachineEditorState();
}

class _MachineEditorState extends ConsumerState<MachineEditor> {
  late final _name = TextEditingController(text: widget.machine?['name'] ?? '');
  late final _code = TextEditingController(
    text: widget.machine?['qr_code'] ?? '',
  );
  late final _brand = TextEditingController(
    text: widget.machine?['brand_model'] ?? '',
  );
  late final _instructions = TextEditingController(
    text: widget.machine?['instructions'] ?? '',
  );
  late final _video = TextEditingController(
    text: widget.machine?['video_url'] ?? '',
  );
  late String _zone = widget.machine?['zone'] ?? 'piernas',
      _status = widget.machine?['status'] ?? 'operativa';
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    for (final controller in [_name, _code, _brand, _instructions, _video]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final result = await ref.read(adminOperationsProvider).call(
      'admin_save_machine',
      {
        'p_id': widget.machine?['id'],
        'p_name': _name.text.trim(),
        'p_code': _code.text.trim(),
        'p_zone': _zone,
        'p_status': _status,
        'p_brand': _brand.text.trim(),
        'p_instructions': _instructions.text.trim(),
        'p_video': _video.text.trim(),
      },
    );
    if (!mounted) return;
    if (result.esExito) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = result.falloOnull?.mensaje;
      });
    }
  }

  Future<void> _upload() async {
    setState(() => _busy = true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['mp4'],
      );
      if (file == null) return;
      final size = await file.length();
      if (size == null || size > 20971520) {
        if (mounted) {
          setState(() => _error = 'Selecciona un MP4 de hasta 20 MB.');
        }
        return;
      }
      final bytes = await file.readAsBytes();
      final result = await ref.read(adminOperationsProvider).uploadVideo(bytes);
      if (!mounted) return;
      setState(() {
        _error = result.falloOnull?.mensaje;
        if (result.esExito) _video.text = result.valorOnull!;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo abrir el archivo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.machine == null ? 'Nueva máquina' : 'Editar máquina'),
    content: SizedBox(
      width: 600,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null) Text(_error!),
            if (widget.machine?['inventory_evidence'] case final Map evidence
                when evidence.isNotEmpty)
              MachineEvidencePanel(
                evidence: Map<String, dynamic>.from(evidence),
              ),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nombre'),
              maxLength: 120,
            ),
            TextField(
              controller: _code,
              decoration: const InputDecoration(
                labelText: 'Código QR único, por ejemplo PORTALES-001',
                // Misma regla que el servidor: ^[A-Za-z0-9_-]{3,80}$.
                helperText:
                    'Mínimo 3 caracteres: letras, números, guion o guion bajo.',
              ),
              maxLength: 80,
            ),
            TextField(
              controller: _brand,
              decoration: const InputDecoration(labelText: 'Marca / modelo'),
              maxLength: 120,
            ),
            DropdownButtonFormField<String>(
              initialValue: _zone,
              decoration: const InputDecoration(labelText: 'Zona'),
              items: [
                for (final zone in [
                  'pecho',
                  'espalda',
                  'hombros',
                  'brazos',
                  'core',
                  'piernas',
                ])
                  DropdownMenuItem(value: zone, child: Text(zone)),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _zone = value!),
            ),
            DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Estado'),
              items: [
                for (final status in [
                  'por_verificar',
                  'operativa',
                  'mantenimiento',
                ])
                  DropdownMenuItem(value: status, child: Text(status)),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _status = value!),
            ),
            TextField(
              controller: _instructions,
              maxLines: 4,
              maxLength: 5000,
              decoration: const InputDecoration(
                labelText: 'Instrucciones de uso',
              ),
            ),
            TextField(
              controller: _video,
              decoration: const InputDecoration(
                labelText: 'URL HTTPS del video propio (opcional)',
              ),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _upload,
              icon: const Icon(Icons.upload_file),
              label: const Text('Subir video MP4 propio (máximo 20 MB)'),
            ),
            const Text(
              'Prepara un video de 30–45 segundos en 720p, grabado por tu gimnasio.',
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(_busy ? 'Guardando…' : 'Guardar'),
      ),
    ],
  );
}
