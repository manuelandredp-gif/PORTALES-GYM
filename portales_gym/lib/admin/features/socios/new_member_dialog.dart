import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../shared/utils/validadores.dart';
import '../operations/admin_operations_providers.dart';

class NewMemberDialog extends ConsumerStatefulWidget {
  const NewMemberDialog({super.key});
  @override
  ConsumerState<NewMemberDialog> createState() => _NewMemberDialogState();
}

class _NewMemberDialogState extends ConsumerState<NewMemberDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _email = TextEditingController(),
      _code = TextEditingController();
  // Misma petición si se reintenta con los mismos datos (no duplica el alta);
  // nueva si el personal corrige algo tras un fallo.
  String _request = const Uuid().v4();
  String? _sent;
  bool _busy = false;
  String? _message;
  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final data = [_name.text.trim(), _email.text.trim(), _code.text.trim()];
    final key = data.join('|');
    if (_sent != null && _sent != key) _request = const Uuid().v4();
    _sent = key;
    setState(() => _busy = true);
    final result = await ref.read(adminOperationsProvider).invite({
      'request_id': _request,
      'full_name': _name.text.trim(),
      'email': _email.text.trim(),
      'member_code': _code.text.trim(),
    });
    if (!mounted) return;
    if (result.esExito) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _message = result.falloOnull?.mensaje;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Dar de alta a un socio'),
    content: SizedBox(
      width: 500,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Se creará su cuenta y se enviará la invitación a su correo. Después asigna la membresía desde su detalle.',
              ),
              if (_message != null) Text(_message!),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Nombre completo'),
                validator: (v) =>
                    v != null && v.trim().length >= 2 && v.length <= 120
                    ? null
                    : 'Revisa el nombre.',
              ),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Correo'),
                validator: Validadores.correo,
              ),
              TextFormField(
                controller: _code,
                decoration: const InputDecoration(labelText: 'Código de socio'),
                validator: (v) =>
                    v != null && RegExp(r'^[A-Za-z0-9_-]{2,30}$').hasMatch(v)
                    ? null
                    : 'Usa 2–30 letras, números o guiones.',
              ),
            ],
          ),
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
        child: Text(_busy ? 'Creando…' : 'Crear y enviar invitación'),
      ),
    ],
  );
}
