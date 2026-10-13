import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../design_system/design_system.dart';
import '../../../../shared/utils/validadores.dart';
import '../application/auth_controller.dart';

import 'package:go_router/go_router.dart';

/// Pantalla para definir una nueva contraseña tras abrir el enlace de
/// recuperación (evento passwordRecovery de Supabase) (§6.2).
class NuevaClaveScreen extends ConsumerStatefulWidget {
  const NuevaClaveScreen({super.key});

  @override
  ConsumerState<NuevaClaveScreen> createState() => _NuevaClaveScreenState();
}

class _NuevaClaveScreenState extends ConsumerState<NuevaClaveScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmar = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _confirmar.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final ok = await ref
        .read(authControllerProvider.notifier)
        .definirNuevaPassword(_password.text);
    if (!mounted || !ok) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Contraseña actualizada.')));
    context.go('/inicio');
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(authControllerProvider);
    final textos = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Portales Gym')),
      body: GymBackdrop(
        image: GymImages.security,
        child: SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(AppEspaciado.xxl),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const GymHero(
                      accent: 'tu cuenta',
                      eyebrow: 'NUEVA CONTRASEÑA',
                      image: GymImages.security,
                      title: 'Protege tu cuenta',
                      icon: Icons.shield_outlined,
                      description: 'Elige una contraseña que solo tú conozcas.',
                    ),
                    Text(
                      'Crea tu nueva contraseña (mínimo ${Validadores.passwordMinimo} caracteres).',
                      style: textos.bodyMedium,
                    ),
                    const SizedBox(height: AppEspaciado.xxxl),
                    CajaError(mensaje: estado.error?.mensaje),
                    CampoTexto.password(
                      etiqueta: 'Nueva contraseña',
                      controller: _password,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.newPassword],
                      validator: Validadores.password,
                      onChanged: (_) => ref
                          .read(authControllerProvider.notifier)
                          .limpiarError(),
                    ),
                    const SizedBox(height: AppEspaciado.l),
                    CampoTexto.password(
                      etiqueta: 'Repite la contraseña',
                      controller: _confirmar,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      validator: (v) =>
                          Validadores.confirmarPassword(v, _password.text),
                      onSubmitted: (_) => _guardar(),
                    ),
                    const SizedBox(height: 28),
                    BotonPrimario(
                      texto: 'Guardar contraseña',
                      cargando: estado.cargando,
                      onPressed: _guardar,
                    ),
                    const SizedBox(height: AppEspaciado.l),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
