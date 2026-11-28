import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../operations/admin_operations_providers.dart';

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

  /// Renovar sin cortar: si hay una membresía vigente, el inicio propuesto es
  /// el día siguiente a su fin (solo si el personal no escribió otra fecha).
  void _suggestRenewalStart() {
    if (_startEdited) return;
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
    await _call('admin_save_membership', {
      'p_member': widget.memberId,
      'p_plan': _plan,
      'p_start': _start.text,
      'p_end': _end.text,
      'p_status': _status,
    });
  }

  Future<void> _call(String name, Map<String, Object?> params) async {
    setState(() => _busy = true);
    final result = await ref.read(adminOperationsProvider).call(name, params);
    if (!mounted) return;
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
  }

  @override
  Widget build(BuildContext context) => Scaffold(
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
                  for (final row in rows)
                    ListTile(
                      title: Text('${row['starts_on']} → ${row['ends_on']}'),
                      subtitle: Text(row['status']),
                    ),
                ],
              ),
            ),
        ref
            .watch(adminRowsProvider('membership_plans'))
            .when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const Text('No hay planes disponibles.'),
              data: (rows) => DropdownButtonFormField<String>(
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
                onChanged: _busy
                    ? null
                    : (value) {
                        final row = rows.firstWhere((r) => r['id'] == value);
                        setState(() {
                          _plan = value;
                          _durationDays = (row['duration_days'] as num).toInt();
                          _suggestRenewalStart();
                          _recomputeEnd();
                        });
                      },
              ),
            ),
        TextField(
          controller: _start,
          decoration: const InputDecoration(labelText: 'Inicio (AAAA-MM-DD)'),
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
          initialValue: _status,
          decoration: const InputDecoration(labelText: 'Estado'),
          items: [
            for (final s in ['activa', 'por_vencer', 'vencida', 'suspendida'])
              DropdownMenuItem(value: s, child: Text(s)),
          ],
          onChanged: _busy ? null : (value) => setState(() => _status = value!),
        ),
        if (_message != null) Text(_message!),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text('Guardar nueva membresía'),
        ),
        const SizedBox(height: 24),
        Text('Asistencia', style: Theme.of(context).textTheme.titleLarge),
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
