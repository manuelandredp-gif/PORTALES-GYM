import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design_system/design_system.dart';
import '../../../shared/utils/validadores.dart';
import 'admin_auth_controller.dart';

/// Login del panel admin (Flutter Web). Solo entra el staff (owner/admin/coach);
/// la verificación del rol la hace [AdminAuthController].
class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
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
    // El gate (AdminApp) muestra el panel solo si la cuenta es staff; aquí no
    // navegamos a mano.
    await ref
        .read(adminAuthControllerProvider.notifier)
        .entrar(correo: _correo.text, password: _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(adminAuthControllerProvider);
    final textos = Theme.of(context).textTheme;

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppEspaciado.xxl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(AppEspaciado.xxl),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Image.asset(
                        'assets/images/logo.webp',
                        height: 72,
                        semanticLabel: 'Portales Gym',
                      ),
                      const SizedBox(height: AppEspaciado.m),
                      Text(
                        'Panel de administración',
                        style: textos.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppEspaciado.xs),
                      Text(
                        'Solo para el personal del gimnasio.',
                        style: textos.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppEspaciado.xxl),
                      CajaError(mensaje: estado.error?.mensaje),
                      CampoTexto(
                        etiqueta: 'Correo',
                        controller: _correo,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [
                          AutofillHints.username,
                          AutofillHints.email,
                        ],
                        validator: Validadores.correo,
                        onChanged: (_) => ref
                            .read(adminAuthControllerProvider.notifier)
                            .limpiarError(),
                      ),
                      const SizedBox(height: AppEspaciado.l),
                      CampoTexto.password(
                        etiqueta: 'Contraseña',
                        controller: _password,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        validator: Validadores.password,
                        onChanged: (_) => ref
                            .read(adminAuthControllerProvider.notifier)
                            .limpiarError(),
                        onSubmitted: (_) => _entrar(),
                      ),
                      const SizedBox(height: AppEspaciado.xl),
                      BotonPrimario(
                        texto: 'Entrar al panel',
                        cargando: estado.cargando,
                        onPressed: _entrar,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
