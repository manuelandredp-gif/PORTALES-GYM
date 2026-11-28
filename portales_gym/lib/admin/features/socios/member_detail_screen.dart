import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../auth/rol_panel.dart';
import '../operations/admin_operations_providers.dart';

/// Estado que ve recepción: la base no pasa sola a `vencida` cuando termina.
String membershipStatusLabel(Map<String, dynamic> row, DateTime today) {
  final day = DateTime.utc(today.year, today.month, today.day);
  final start = DateTime.tryParse('${row['starts_on']}');
  final end = DateTime.tryParse('${row['ends_on']}');
  final status = '${row['status']}';
  if (status == 'suspendida') return 'Suspendida';
  if (end != null && end.isBefore(day)) return 'Vencida';
  if (start != null && start.isAfter(day)) return 'Programada';
  return status == 'vencida' ? 'Vencida' : 'Activa';
}

class MemberDetailScreen extends ConsumerStatefulWidget {
  const MemberDetailScreen({super.key, required this.memberId});
  final String memberId;
  @override
  ConsumerState<MemberDetailScreen> createState() => _MemberDetailScreenState();
}

class _MemberDetailScreenState extends ConsumerState<MemberDetailScreen> {
  final _start = TextEditingController(text: _iso(DateTime.now()));
  final _end = TextEditingController();
  String? _plan, _message;
  int? _durationDays;
  bool _startEdited = false;
  int _formKey = 0;

  /// Fecha AAAA-MM-DD sin hora: sumar días en UTC evita que el horario de
  /// verano del navegador mueva el fin un día.
  static String _iso(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).toIso8601String().substring(0, 10);

  static DateTime? _date(String text) {
    final d = DateTime.tryParse(text.trim());
    return d == null ? null : DateTime.utc(d.year, d.month, d.day);
  }

  void _recomputeEnd() {
    final start = _date(_start.text);
    if (start == null || _durationDays == null) return;
    _end.text = _iso(start.add(Duration(days: _durationDays! - 1)));
  }

  /// Fin de la membresía vigente más larga (activa o por vencer), si hay.
  DateTime? _currentEnd() {
    final rows = ref
        .read(
          adminMemberRowsProvider((
            table: 'memberships',
            member: widget.memberId,
          )),
        )
        .value;
    final today = _date(_iso(DateTime.now()))!;
    DateTime? currentEnd;
    for (final row in rows ?? const <Map<String, dynamic>>[]) {
      final end = _date('${row['ends_on']}');
      if (['activa', 'por_vencer'].contains(row['status']) &&
          end != null &&
          !end.isBefore(today) &&
          (currentEnd == null || end.isAfter(currentEnd))) {
        currentEnd = end;
      }
    }
    return currentEnd;
  }

  /// Renovar sin cortar: si hay una membresía vigente, el inicio propuesto es
  /// el día siguiente a su fin (solo si el personal no escribió otra fecha).
  void _suggestRenewalStart() {
    if (_startEdited) return;
    final currentEnd = _currentEnd();
    if (currentEnd != null) {
      _start.text = _iso(currentEnd.add(const Duration(days: 1)));
    }
  }

  String _status = 'activa';
  bool _busy = false;
  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_plan == null ||
        DateTime.tryParse(_start.text) == null ||
        DateTime.tryParse(_end.text) == null) {
      setState(
        () => _message = 'Selecciona el plan y fechas en formato AAAA-MM-DD.',
      );
      return;
    }
    // El servidor acorta la membresía vigente hasta el día anterior al nuevo inicio.
    final currentEnd = _currentEnd();
    final start = _date(_start.text)!;
    if (currentEnd != null && !start.isAfter(currentEnd)) {
      final day = DateFormat('dd/MM/yyyy');
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Acortar la membresía actual?'),
          content: Text(
            'La membresía vigente termina el ${day.format(currentEnd)}. '
            'Si la nueva empieza el ${day.format(start)}, la actual terminará '
            'el día anterior y el socio perderá esos días.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Acortar y guardar'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    final saved = await _call('admin_save_membership', {
      'p_member': widget.memberId,
      'p_plan': _plan,
      'p_start': _start.text,
      'p_end': _end.text,
      'p_status': _status,
    });
    if (saved && mounted) {
      // Formulario limpio: un segundo clic no repite la membresía.
      setState(() {
        _plan = null;
        _durationDays = null;
        _startEdited = false;
        _status = 'activa';
        _start.text = _iso(DateTime.now());
        _end.clear();
        _formKey++;
      });
    }
  }

  Future<bool> _call(String name, Map<String, Object?> params) async {
    setState(() => _busy = true);
    final result = await ref.read(adminOperationsProvider).call(name, params);
    if (!mounted) return false;
    setState(() {
      _busy = false;
      _message = result.esExito
          ? 'Operación guardada.'
          : result.falloOnull?.mensaje;
    });
    if (result.esExito) {
      ref.invalidate(
        adminMemberRowsProvider((
          table: 'memberships',
          member: widget.memberId,
        )),
      );
      ref.invalidate(
        adminMemberRowsProvider((table: 'check_ins', member: widget.memberId)),
      );
    }
    return result.esExito;
  }

  @override
  Widget build(BuildContext context) {
    // Membresías y entradas: solo dueño y administración (el servidor también lo exige).
    final canEdit = ref.watch(rolPanelProvider).value != RolPanel.coach;
    final membershipsReady = ref
        .watch(
          adminMemberRowsProvider((
            table: 'memberships',
            member: widget.memberId,
          )),
        )
        .hasValue;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle del socio')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          ref
              .watch(
                adminMemberRowsProvider((
                  table: 'profiles',
                  member: widget.memberId,
                )),
              )
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const Text('Perfil no disponible.'),
                data: (rows) => rows.isEmpty
                    ? const Text('Socio no autorizado.')
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rows.first['full_name'],
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          Text(
                            '${rows.first['member_code'] ?? 'Sin código'} · ${rows.first['email'] ?? ''}',
                          ),
                          Text(rows.first['phone'] ?? ''),
                        ],
                      ),
              ),
          const SizedBox(height: 24),
          Text('Membresías', style: Theme.of(context).textTheme.titleLarge),
          ref
              .watch(
                adminMemberRowsProvider((
                  table: 'memberships',
                  member: widget.memberId,
                )),
              )
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const Text('No se pudo cargar.'),
                data: (rows) => Column(
                  children: [
                    if (rows.isEmpty) const Text('Sin membresías registradas.'),
                    for (final row in rows)
                      ListTile(
                        title: Text(
                          '${_show(row['starts_on'])} → ${_show(row['ends_on'])}',
                        ),
                        subtitle: Text(
                          membershipStatusLabel(row, DateTime.now()),
                        ),
                      ),
                  ],
                ),
              ),
          if (!canEdit)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Las membresías y las entradas las registra la administración.',
              ),
            )
          else ...[
            ref
                .watch(adminRowsProvider('membership_plans'))
                .when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => const Text('No hay planes disponibles.'),
                  data: (rows) => rows.isEmpty
                      ? const Text(
                          'Este gimnasio aún no tiene planes de membresía. Pide al dueño que los cree.',
                        )
                      : DropdownButtonFormField<String>(
                          key: ValueKey('plan-$_formKey'),
                          initialValue: _plan,
                          decoration: const InputDecoration(
                            labelText: 'Plan de membresía',
                          ),
                          items: [
                            for (final row in rows)
                              DropdownMenuItem(
                                value: row['id'] as String,
                                child: Text(row['name']),
                              ),
                          ],
                          // Sin las membresías cargadas no se puede proponer un inicio sin cortes.
                          onChanged: _busy || !membershipsReady
                              ? null
                              : (value) {
                                  final row = rows.firstWhere(
                                    (r) => r['id'] == value,
                                  );
                                  setState(() {
                                    _plan = value;
                                    _durationDays =
                                        (row['duration_days'] as num).toInt();
                                    _suggestRenewalStart();
                                    _recomputeEnd();
                                  });
                                },
                        ),
                ),
            TextField(
              controller: _start,
              decoration: const InputDecoration(
                labelText: 'Inicio (AAAA-MM-DD)',
              ),
              onChanged: (_) => setState(() {
                _startEdited = true;
                _recomputeEnd();
              }),
            ),
            TextField(
              controller: _end,
              decoration: const InputDecoration(
                labelText: 'Fin inclusive (AAAA-MM-DD)',
              ),
            ),
            DropdownButtonFormField<String>(
              key: ValueKey('status-$_formKey'),
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Estado'),
              items: const [
                DropdownMenuItem(value: 'activa', child: Text('Activa')),
                DropdownMenuItem(
                  value: 'suspendida',
                  child: Text('Suspendida'),
                ),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _status = value!),
            ),
            if (_message != null) Text(_message!),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('Guardar nueva membresía'),
            ),
          ],
          const SizedBox(height: 24),
          Text('Asistencia', style: Theme.of(context).textTheme.titleLarge),
          if (canEdit)
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _call('admin_manual_check_in', {
                      'p_member': widget.memberId,
                    }),
              child: const Text('Registrar entrada desde recepción'),
            ),
          ref
              .watch(
                adminMemberRowsProvider((
                  table: 'check_ins',
                  member: widget.memberId,
                )),
              )
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const Text('No se pudo cargar asistencia.'),
                data: (rows) => Column(
                  children: [
                    if (rows.isEmpty) const Text('Sin entradas registradas.'),
                    for (final row in rows)
                      ListTile(
                        // Hora local de recepción, no la marca UTC del servidor.
                        title: Text(
                          DateFormat('dd/MM/yyyy HH:mm').format(
                            DateTime.parse('${row['checked_in_at']}').toLocal(),
                          ),
                        ),
                        subtitle: Text(row['method']),
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  static String _show(Object? iso) {
    final d = DateTime.tryParse('$iso');
    return d == null ? '$iso' : DateFormat('dd/MM/yyyy').format(d);
  }
}
