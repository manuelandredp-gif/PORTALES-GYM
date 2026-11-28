import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/gym_notice.dart';
import '../../../design_system/design_system.dart';
import 'admin_notices_providers.dart';

final _format = DateFormat('dd/MM/yyyy HH:mm');

enum _Publish { ahora, programar, borrador }

/// Crea o edita un aviso. Devuelve `true` si el servidor lo guardó.
class NoticeEditorDialog extends ConsumerStatefulWidget {
  const NoticeEditorDialog({super.key, this.initial, required this.audience});
  final AdminNotice? initial;
  final Map<NoticeSegment, int> audience;
  @override
  ConsumerState<NoticeEditorDialog> createState() => _NoticeEditorDialogState();
}

class _NoticeEditorDialogState extends ConsumerState<NoticeEditorDialog> {
  late final GymNotice? _n = widget.initial?.notice;
  late final _title = TextEditingController(text: _n?.title);
  late final _body = TextEditingController(text: _n?.body);
  late final _image = TextEditingController(text: _n?.imageUrl);
  late NoticeType _type = _n?.type ?? NoticeType.aviso;
  late NoticeSegment _segment = widget.initial?.segment ?? NoticeSegment.todos;
  late _Publish _publish = switch (widget.initial?.status) {
    NoticeStatus.borrador => _Publish.borrador,
    NoticeStatus.programado => _Publish.programar,
    _ => _Publish.ahora,
  };
  late DateTime? _publishAt = widget.initial?.status == NoticeStatus.programado
      ? _n?.publishAt.toLocal()
      : null;
  late DateTime? _startsAt = _n?.startsAt?.toLocal();
  late DateTime? _endsAt = _n?.endsAt?.toLocal();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _image.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime? current) async {
    final now = DateTime.now();
    final first = now.subtract(const Duration(days: 1));
    final last = now.add(const Duration(days: 365));
    // Un aviso ya empezado puede tener fecha anterior al rango: sin acotar, el selector falla.
    final initial = current == null || current.isBefore(first)
        ? now
        : current.isAfter(last)
        ? last
        : current;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (date == null || !mounted) return current;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current ?? now),
    );
    if (time == null) return current;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _save() async {
    final draft = NoticeDraft(
      type: _type,
      title: _title.text,
      body: _body.text,
      imageUrl: _image.text,
      segment: _segment,
      isDraft: _publish == _Publish.borrador,
      // Editar uno ya publicado conserva su fecha original.
      publishAt: _publish == _Publish.programar
          ? _publishAt
          : widget.initial?.status == NoticeStatus.publicado
          ? _n?.publishAt
          : null,
      startsAt: _type == NoticeType.aviso ? null : _startsAt,
      endsAt: _type == NoticeType.aviso ? null : _endsAt,
    );
    final problems = [
      if (_publish == _Publish.programar && _publishAt == null)
        'Elige la fecha de publicación.',
      ...draft.problems(),
    ];
    if (problems.isNotEmpty) {
      setState(() => _error = problems.first);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref
        .read(adminNoticeRepositoryProvider)
        .save(_n?.id, draft);
    if (!mounted) return;
    if (result.esExito) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _saving = false;
      _error = result.falloOnull!.mensaje;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_n == null ? 'Nuevo aviso' : 'Editar aviso'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<NoticeType>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Tipo'),
              items: [
                for (final t in NoticeType.values)
                  DropdownMenuItem(value: t, child: Text(t.label)),
              ],
              onChanged: _saving ? null : (t) => setState(() => _type = t!),
            ),
            const SizedBox(height: AppEspaciado.m),
            TextField(
              controller: _title,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            TextField(
              controller: _body,
              maxLength: 4000,
              minLines: 3,
              maxLines: 8,
              decoration: const InputDecoration(labelText: 'Texto (opcional)'),
            ),
            TextField(
              controller: _image,
              decoration: const InputDecoration(
                labelText: 'Imagen https (opcional)',
              ),
            ),
            const SizedBox(height: AppEspaciado.m),
            DropdownButtonFormField<NoticeSegment>(
              initialValue: _segment,
              decoration: const InputDecoration(labelText: 'Audiencia'),
              items: [
                for (final s in NoticeSegment.values)
                  DropdownMenuItem(
                    value: s,
                    child: Text('${s.label} (${widget.audience[s] ?? 0} hoy)'),
                  ),
              ],
              onChanged: _saving ? null : (s) => setState(() => _segment = s!),
            ),
            const Padding(
              padding: EdgeInsets.only(top: AppEspaciado.xs),
              child: Text(
                'La audiencia se evalúa cuando cada socio abre la app (membresía y riesgo de ese momento).',
              ),
            ),
            if (_type != NoticeType.aviso) ...[
              const SizedBox(height: AppEspaciado.m),
              _DateRow(
                label: 'Empieza',
                value: _startsAt,
                onPick: () async {
                  final v = await _pick(_startsAt);
                  if (mounted) setState(() => _startsAt = v);
                },
              ),
              _DateRow(
                label: 'Termina (opcional)',
                value: _endsAt,
                onPick: () async {
                  final v = await _pick(_endsAt ?? _startsAt);
                  if (mounted) setState(() => _endsAt = v);
                },
                onClear: _endsAt == null
                    ? null
                    : () => setState(() => _endsAt = null),
              ),
            ],
            const SizedBox(height: AppEspaciado.m),
            RadioGroup<_Publish>(
              groupValue: _publish,
              onChanged: (v) {
                if (!_saving) setState(() => _publish = v!);
              },
              child: const Column(
                children: [
                  RadioListTile(
                    value: _Publish.ahora,
                    title: Text('Publicar al guardar'),
                  ),
                  RadioListTile(
                    value: _Publish.programar,
                    title: Text('Programar publicación'),
                  ),
                  RadioListTile(
                    value: _Publish.borrador,
                    title: Text('Guardar como borrador (no lo ve nadie)'),
                  ),
                ],
              ),
            ),
            if (_publish == _Publish.programar)
              _DateRow(
                label: 'Se publica',
                value: _publishAt,
                onPick: () async {
                  final v = await _pick(_publishAt);
                  if (mounted) setState(() => _publishAt = v);
                },
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: AppEspaciado.m),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColores.alertaTexto),
                ),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Guardando…' : 'Guardar'),
      ),
    ],
  );
}

class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.label,
    required this.value,
    required this.onPick,
    this.onClear,
  });
  final String label;
  final DateTime? value;
  final VoidCallback onPick;
  final VoidCallback? onClear;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.event),
    title: Text(label),
    subtitle: Text(value == null ? 'Sin fecha' : _format.format(value!)),
    trailing: Wrap(
      children: [
        if (onClear != null)
          IconButton(
            tooltip: 'Quitar $label',
            onPressed: onClear,
            icon: const Icon(Icons.clear),
          ),
        TextButton(onPressed: onPick, child: const Text('Elegir')),
      ],
    ),
  );
}
