import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../design_system/design_system.dart';
import '../../../../shared/utils/validadores.dart';
import '../application/auth_controller.dart';
import '../../home/presentation/home_screen.dart';
import 'recuperar_clave_screen.dart';
import 'widgets/caja_error.dart';

/// Pantalla de inicio de sesión del socio (§6.2, feature auth).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _correo.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final ok = await ref.read(authControllerProvider.notifier).iniciarSesion(
          correo: _correo.text,
          password: _password.text,
        );
    if (!mounted || !ok) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(authControllerProvider);
    final textos = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Iniciar sesión')),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.all(AppEspaciado.xxl),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppEspaciado.l),
                      Image.asset(
                        'assets/images/logo.webp',
                        height: 96,
                        semanticLabel: 'Portales Gym',
                      ),
                      const SizedBox(height: AppEspaciado.s),
                      Text(
                        'Entra con el correo con el que te registró tu gimnasio.',
                        style: textos.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppEspaciado.xxxl),
                      CajaError(mensaje: estado.error?.mensaje),
                      CampoTexto(
                        etiqueta: 'Correo',
                        controller: _correo,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.username, AutofillHints.email],
                        validator: Validadores.correo,
                        onChanged: (_) => ref.read(authControllerProvider.notifier).limpiarError(),
                      ),
                      const SizedBox(height: AppEspaciado.l),
                      CampoTexto.password(
                        etiqueta: 'Contraseña',
                        controller: _password,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        validator: Validadores.password,
                        onChanged: (_) => ref.read(authControllerProvider.notifier).limpiarError(),
                        onSubmitted: (_) => _entrar(),
                      ),
                      const SizedBox(height: AppEspaciado.m),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: estado.cargando
                              ? null
                              : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const RecuperarClaveScreen(),
                                    ),
                                  ),
                          child: const Text('¿Olvidaste tu contraseña?'),
                        ),
                      ),
                      const Spacer(),
                      BotonPrimario(
                        texto: 'Entrar',
                        cargando: estado.cargando,
                        onPressed: _entrar,
                      ),
                      const SizedBox(height: AppEspaciado.l),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
