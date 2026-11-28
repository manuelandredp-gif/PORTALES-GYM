import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/gym_dashboard.dart';
import '../../../design_system/design_system.dart';
import '../auth/rol_panel.dart';
import 'dashboard_providers.dart';

/// Reglas (con su estado de validación) y socios en riesgo.
class RetentionSection extends ConsumerWidget {
  const RetentionSection({super.key, required this.data, required this.rol});
  final GymDashboard data;
  final RolPanel rol;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = data.rules;
    final textos = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: AppColores.superficie1,
          child: Padding(
            padding: const EdgeInsets.all(AppEspaciado.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppEspaciado.m,
                  runSpacing: AppEspaciado.s,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Reglas de riesgo', style: textos.titleMedium),
                    Chip(
                      avatar: Icon(
                        rules.validatedByOwner
                            ? Icons.verified_outlined
                            : Icons.pending_outlined,
                        size: 18,
                      ),
                      label: Text(
                        rules.isDefault
                            ? 'Propuesta inicial · ${rules.statusLabel.toLowerCase()}'
                            : rules.statusLabel,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppEspaciado.s),
                Text(
                  'Alto: ${rules.highDays}+ días sin venir o adherencia menor a ${rules.highAdherencePct} %. '
                  'Medio: ${rules.mediumDays}+ días o adherencia menor a ${rules.mediumAdherencePct} %. '
                  'Adherencia = visitas / días planificados (rutina activa o cuestionario) en ${rules.windowDays} días.',
                ),
                if (!rules.validatedByOwner)
                  const Padding(
                    padding: EdgeInsets.only(top: AppEspaciado.s),
                    child: Text(
                      'Estos umbrales no están aprobados: úsalos como orientación hasta que el dueño los valide.',
                      style: TextStyle(color: AppColores.acentoTexto),
                    ),
                  ),
                const SizedBox(height: AppEspaciado.m),
                Wrap(
                  spacing: AppEspaciado.m,
                  children: [
                    OutlinedButton(
                      onPressed: rol == RolPanel.coach
                          ? null
                          : () => _editRules(context, ref, rules),
                      child: const Text('Editar reglas'),
                    ),
                    if (rol == RolPanel.owner &&
                        !rules.validatedByOwner &&
                        !rules.isDefault)
                      FilledButton(
                        onPressed: () => _validate(context, ref),
                        child: const Text('Validar como dueño'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppEspaciado.l),
        Text(
          'Socios en riesgo (${data.atRisk.length})',
          style: textos.titleMedium,
        ),
        const SizedBox(height: AppEspaciado.s),
        if (data.atRisk.isEmpty)
          const Text('Ningún socio activo cumple las reglas de riesgo.')
        else
          for (final m in data.atRisk) _RiskRow(member: m),
      ],
    );
  }

  Future<void> _editRules(
    BuildContext context,
    WidgetRef ref,
    RetentionRules rules,
  ) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => RulesEditorDialog(initial: rules),
    );
    if (saved == true) ref.invalidate(gymDashboardProvider);
  }

  Future<void> _validate(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Validar reglas de riesgo'),
        content: const Text(
          'Confirmas como dueño que estos umbrales son los que el gimnasio usará. Cualquier cambio posterior volverá a quedar pendiente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Validar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final result = await ref
        .read(gymMetricsRepositoryProvider)
        .validateRulesAsOwner();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(result.falloOnull?.mensaje ?? 'Reglas validadas.'),
      ),
    );
    if (result.esExito) ref.invalidate(gymDashboardProvider);
  }
}

class _RiskRow extends StatelessWidget {
  const _RiskRow({required this.member});
  final MemberRisk member;
  @override
  Widget build(BuildContext context) {
    final high = member.level == RiskLevel.alto;
    final last = member.lastVisit == null
        ? 'sin visitas registradas'
        : 'última visita ${DateFormat('dd/MM/yyyy').format(member.lastVisit!)}';
    final adherence = member.adherencePct == null
        ? 'sin plan para medir adherencia'
        : 'adherencia ${member.adherencePct} % (${member.visits}/${member.planned})';
    return Card(
      color: high ? AppColores.alertaFondo : AppColores.superficie1,
      child: ListTile(
        leading: Icon(
          high ? Icons.warning_amber_rounded : Icons.error_outline,
          color: high ? AppColores.alertaTexto : AppColores.acentoTexto,
        ),
        title: Text(
          '${member.fullName}${member.memberCode == null ? '' : ' · ${member.memberCode}'}',
        ),
        subtitle: Text(
          'Riesgo ${member.level.label.toLowerCase()} · ${member.daysSince} días · $last · $adherence',
        ),
      ),
    );
  }
}

class RulesEditorDialog extends ConsumerStatefulWidget {
  const RulesEditorDialog({super.key, required this.initial});
  final RetentionRules initial;
  @override
  ConsumerState<RulesEditorDialog> createState() => _RulesEditorDialogState();
}

class _RulesEditorDialogState extends ConsumerState<RulesEditorDialog> {
  late final _high = TextEditingController(text: '${widget.initial.highDays}');
  late final _medium = TextEditingController(
    text: '${widget.initial.mediumDays}',
  );
  late final _highAdh = TextEditingController(
    text: '${widget.initial.highAdherencePct}',
  );
  late final _mediumAdh = TextEditingController(
    text: '${widget.initial.mediumAdherencePct}',
  );
  late int _window = widget.initial.windowDays;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_high, _medium, _highAdh, _mediumAdh]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final values = [
      _high,
      _medium,
      _highAdh,
      _mediumAdh,
    ].map((c) => int.tryParse(c.text.trim())).toList();
    if (values.contains(null)) {
      setState(
        () => _error = 'Completa todos los valores con números enteros.',
      );
      return;
    }
    final rules = RetentionRules(
      highDays: values[0]!,
      mediumDays: values[1]!,
      highAdherencePct: values[2]!,
      mediumAdherencePct: values[3]!,
      windowDays: _window,
      validatedByOwner: false,
      isDefault: false,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref
        .read(gymMetricsRepositoryProvider)
        .saveRules(rules);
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

  Widget _number(TextEditingController c, String label) => TextField(
    controller: c,
    enabled: !_saving,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(labelText: label),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Reglas de riesgo'),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Al guardar, las reglas quedan pendientes de validación del dueño.',
            ),
            const SizedBox(height: AppEspaciado.m),
            _number(_high, 'Riesgo alto: días sin venir'),
            _number(_medium, 'Riesgo medio: días sin venir'),
            _number(_highAdh, 'Riesgo alto: adherencia menor a (%)'),
            _number(_mediumAdh, 'Riesgo medio: adherencia menor a (%)'),
            const SizedBox(height: AppEspaciado.m),
            DropdownButtonFormField<int>(
              initialValue: _window,
              decoration: const InputDecoration(
                labelText: 'Periodo para la adherencia',
              ),
              items: const [
                DropdownMenuItem(value: 14, child: Text('14 días')),
                DropdownMenuItem(value: 28, child: Text('28 días')),
                DropdownMenuItem(value: 56, child: Text('56 días')),
              ],
              onChanged: _saving ? null : (v) => setState(() => _window = v!),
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
        child: Text(_saving ? 'Guardando…' : 'Guardar como propuesta'),
      ),
    ],
  );
}
