import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/member_context.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../design_system/design_system.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(memberContextProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('No se pudo cargar tu perfil.')),
        data: (member) => ProfileForm(key: ValueKey(member.id), member: member),
      );
}

class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({super.key, required this.member});
  final MemberContext member;
  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  late final _name = TextEditingController(text: widget.member.name);
  late final _phone = TextEditingController(text: widget.member.phone ?? '');
  bool _busy = false;
  String? _message;
  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final result = await ref
        .read(memberRepositoryProvider)
        .updateProfile(name: _name.text, phone: _phone.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = result.falloOnull?.mensaje ?? 'Perfil guardado.';
    });
    if (result.esExito) ref.invalidate(memberContextProvider);
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    final result = await ref.read(authRepositoryProvider).cerrarSesion();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = result.falloOnull?.mensaje;
    });
    if (result.esExito) ref.invalidate(memberContextProvider);
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text('Mi perfil', style: Theme.of(context).textTheme.headlineMedium),
      Text(widget.member.email),
      Text('Gimnasio: ${widget.member.gymName}'),
      const SizedBox(height: 24),
      CampoTexto(etiqueta: 'Nombre completo', controller: _name),
      const SizedBox(height: 16),
      CampoTexto(
        etiqueta: 'Teléfono',
        controller: _phone,
        keyboardType: TextInputType.phone,
      ),
      const SizedBox(height: 20),
      if (_message != null) Text(_message!),
      BotonPrimario(texto: 'Guardar perfil', cargando: _busy, onPressed: _save),
      const SizedBox(height: 16),
      OutlinedButton(
        onPressed: _busy ? null : _logout,
        child: const Text('Cerrar sesión'),
      ),
    ],
  );
}
