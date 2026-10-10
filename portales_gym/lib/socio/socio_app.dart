import 'package:flutter/material.dart';

import '../data/supabase/supabase_init.dart';
import '../design_system/design_system.dart';

/// Raíz visual de la app del socio: tema e (desde la semana 4) rutas.
class SocioApp extends StatelessWidget {
  const SocioApp({super.key, required this.estadoConexion});

  final EstadoConexion estadoConexion;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Portales Gym',
      debugShowCheckedModeBanner: false,
      theme: TemaSocio.oscuro,
      home: _PantallaArranque(estadoConexion: estadoConexion),
    );
  }
}

/// PROVISIONAL (semana 1): comprueba el tema y la conexión con Supabase.
/// Se reemplaza por el login en la semana 2.
class _PantallaArranque extends StatelessWidget {
  const _PantallaArranque({required this.estadoConexion});

  final EstadoConexion estadoConexion;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppEspaciado.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: Image.asset(
                  'assets/images/logo.webp',
                  height: 160,
                  semanticLabel: 'Portales Gym',
                ),
              ),
              const SizedBox(height: AppEspaciado.xs),
              Text(
                'Tacna · Solo para socios',
                style: textos.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppEspaciado.xxxl),
              _TarjetaConexion(estado: estadoConexion),
              const Spacer(),
              FilledButton(
                onPressed: estadoConexion == EstadoConexion.conectado ? () {} : null,
                child: const Text('Entrar'),
              ),
              const SizedBox(height: AppEspaciado.m),
              OutlinedButton(
                onPressed: () {},
                child: const Text('Consultar una máquina sin sesión'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TarjetaConexion extends StatelessWidget {
  const _TarjetaConexion({required this.estado});

  final EstadoConexion estado;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    final (icono, color, titulo, detalle) = switch (estado) {
      EstadoConexion.conectado => (
          Icons.check_circle,
          AppColores.exito,
          'Conectado a Supabase',
          'El servidor respondió correctamente.',
        ),
      EstadoConexion.sinConfigurar => (
          Icons.settings,
          AppColores.acento,
          'Falta configurar Supabase',
          'Completa SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY en config/dev.json.',
        ),
      EstadoConexion.sinRespuesta => (
          Icons.cloud_off,
          AppColores.alerta,
          'Supabase no responde',
          'Revisa tu internet y que la URL y la publishable key de config/dev.json sean correctas.',
        ),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppEspaciado.l),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icono, color: color),
            const SizedBox(width: AppEspaciado.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: textos.titleMedium),
                  const SizedBox(height: AppEspaciado.xxs),
                  Text(detalle, style: textos.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
