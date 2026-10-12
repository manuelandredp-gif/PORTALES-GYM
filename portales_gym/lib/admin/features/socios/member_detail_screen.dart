import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../operations/admin_operations_providers.dart';

class MemberDetailScreen extends ConsumerStatefulWidget {
  const MemberDetailScreen({super.key, required this.memberId});
  final String memberId;
  @override
  ConsumerState<MemberDetailScreen> createState() => _MemberDetailScreenState();
}

class _MemberDetailScreenState extends ConsumerState<MemberDetailScreen> {
  final _start = TextEditingController(
    text: DateTime.now().toIso8601String().substring(0, 10),
  );
  final _end = TextEditingController();
  String? _plan, _message;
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
                        setState(() => _plan = value);
                        final row = rows.firstWhere((r) => r['id'] == value);
                        final start = DateTime.tryParse(_start.text);
                        if (start != null) {
                          _end.text = start
                              .add(
                                Duration(
                                  days:
                                      (row['duration_days'] as num).toInt() - 1,
                                ),
                              )
                              .toIso8601String()
                              .substring(0, 10);
                        }
                      },
              ),
            ),
        TextField(
          controller: _start,
          decoration: const InputDecoration(labelText: 'Inicio (AAAA-MM-DD)'),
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
                      title: Text(row['checked_in_at']),
                      subtitle: Text(row['method']),
                    ),
                ],
              ),
            ),
      ],
    ),
  );
}
