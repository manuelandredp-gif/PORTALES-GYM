import 'package:flutter/material.dart';

import '../shared/licenses/app_licenses_page.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../design_system/design_system.dart';
import 'features/auth/rol_panel.dart';
import 'features/socios/socios_screen.dart';
import 'features/machines/admin_machines_screen.dart';
import 'features/nutrition/nutrition_admin_screen.dart';
import 'features/dashboard/admin_dashboard_screen.dart';
import 'features/notices/admin_notices_screen.dart';

/// Una entrada del menú lateral del panel.
class _Seccion {
  const _Seccion(this.etiqueta, this.icono, this.construir);
  final String etiqueta;
  final IconData icono;
  final Widget Function() construir;
}

/// Armazón del panel admin: menú lateral + barra superior con el rol y "salir".
/// La navegación es por estado (índice seleccionado); si más adelante hace falta
/// URLs/favoritos se migra a go_router.
class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key, required this.rol});

  final RolPanel rol;

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  int _indice = 0;

  // Getter de instancia (no estático) para poder pasar el rol a las secciones
  // que lo necesitan (p. ej. Nutrición, que oculta controles al coach).
  List<_Seccion> get _secciones => [
    _Seccion('Socios', Icons.groups_outlined, () => const SociosScreen()),
    _Seccion(
      'Nutrición',
      Icons.restaurant_menu_outlined,
      () => NutritionAdminScreen(rol: widget.rol),
    ),
    _Seccion(
      'Dashboard',
      Icons.dashboard_outlined,
      () => AdminDashboardScreen(rol: widget.rol),
    ),
    _Seccion(
      'Máquinas',
      Icons.fitness_center_outlined,
      () => AdminMachinesScreen(rol: widget.rol),
    ),
    _Seccion(
      'Avisos',
      Icons.campaign_outlined,
      () => AdminNoticesScreen(rol: widget.rol),
    ),
  ];

  Future<void> _salir() async {
    await ref.read(authRepositoryProvider).cerrarSesion();
    // El gate (AdminApp) vuelve al login al detectar que no hay sesión.
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              selectedIndex: _indice,
              onDestinationSelected: (i) => setState(() => _indice = i),
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppEspaciado.l),
                child: Image.asset(
                  'assets/images/logo.webp',
                  height: 40,
                  semanticLabel: 'Portales Gym',
                ),
              ),
              destinations: [
                for (final s in _secciones)
                  NavigationRailDestination(
                    icon: Icon(s.icono),
                    label: Text(s.etiqueta),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(
                children: [
                  _BarraSuperior(rol: widget.rol, onSalir: _salir),
                  const Divider(height: 1),
                  Expanded(child: _secciones[_indice].construir()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarraSuperior extends StatelessWidget {
  const _BarraSuperior({required this.rol, required this.onSalir});

  final RolPanel rol;
  final Future<void> Function() onSalir;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Container(
      height: 56,
      color: AppColores.fondoProfundo,
      padding: const EdgeInsets.symmetric(horizontal: AppEspaciado.xl),
      child: Row(
        children: [
          Expanded(
            child: Text('Portales Gym · Panel', style: textos.titleMedium),
          ),
          Chip(
            avatar: const Icon(Icons.badge_outlined, size: 18),
            label: Text(rol.etiqueta),
            backgroundColor: AppColores.superficie2,
            side: const BorderSide(color: AppColores.borde),
          ),
          const SizedBox(width: AppEspaciado.m),
          IconButton(
            tooltip: 'Licencias de la aplicación',
            icon: const Icon(Icons.info_outline),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AppLicensesPage()),
            ),
          ),
          OutlinedButton.icon(
            onPressed: onSalir,
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Salir'),
          ),
        ],
      ),
    );
  }
}
