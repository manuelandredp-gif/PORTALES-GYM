import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../design_system/design_system.dart';
import '../../../../shared/utils/validadores.dart';
import '../application/auth_controller.dart';

/// Pantalla para pedir el correo de recuperación de contraseña (§6.2).
class RecuperarClaveScreen extends ConsumerStatefulWidget {
  const RecuperarClaveScreen({super.key});

  @override
  ConsumerState<RecuperarClaveScreen> createState() =>
      _RecuperarClaveScreenState();
}

class _RecuperarClaveScreenState extends ConsumerState<RecuperarClaveScreen> {
  final _formKey = GlobalKey<FormState>();
  final _correo = TextEditingController();
  bool _enviado = false;

  @override
  void dispose() {
    _correo.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final ok = await ref
        .read(authControllerProvider.notifier)
        .enviarRecuperacion(_correo.text);
    if (!mounted || !ok) return;
    setState(() => _enviado = true);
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
              child: _enviado
                  ? _Enviado(correo: _correo.text.trim())
                  : Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const GymHero(
                            accent: 'tu acceso',
                            image: GymImages.security,
                            title: 'Recupera tu acceso',
                            icon: Icons.lock_outline,
                            description: 'Te ayudamos a volver a tu cuenta.',
                          ),
                          Text(
                            'Te enviaremos un enlace a tu correo para crear una nueva contraseña.',
                            style: textos.bodyMedium,
                          ),
                          const SizedBox(height: AppEspaciado.xxxl),
                          CajaError(mensaje: estado.error?.mensaje),
                          CampoTexto(
                            etiqueta: 'Correo',
                            iconoInicio: Icons.mail_outline,
                            controller: _correo,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.email],
                            validator: Validadores.correo,
                            onChanged: (_) => ref
                                .read(authControllerProvider.notifier)
                                .limpiarError(),
                            onSubmitted: (_) => _enviar(),
                          ),
                          const SizedBox(height: 28),
                          BotonPrimario(
                            texto: 'Enviar enlace',
                            cargando: estado.cargando,
                            onPressed: _enviar,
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

class _Enviado extends StatelessWidget {
  const _Enviado({required this.correo});
  final String correo;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 28),
        Icon(
          Icons.mark_email_read_outlined,
          color: Theme.of(context).colorScheme.secondary,
          size: 56,
        ),
        const SizedBox(height: AppEspaciado.l),
        Text(
          'Revisa tu correo',
          style: textos.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppEspaciado.s),
        Text(
          'Si $correo tiene una cuenta, le llegará un enlace para restablecer la contraseña.',
          style: textos.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 28),
        BotonPrimario(
          texto: 'Volver a iniciar sesión',
          onPressed: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: AppEspaciado.l),
      ],
    );
  }
}
