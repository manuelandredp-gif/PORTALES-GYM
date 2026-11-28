import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/socio_resumen.dart';
import '../../../design_system/design_system.dart';
import '../auth/rol_panel.dart';
import 'socios_controller.dart';
import 'member_detail_screen.dart';
import 'new_member_dialog.dart';

/// Pantalla "Socios" del panel (§7): tabla con búsqueda. El alta, el detalle y
/// las membresías llegan en las siguientes tareas de la Fase III.
class SociosScreen extends ConsumerStatefulWidget {
  const SociosScreen({super.key});

  @override
  ConsumerState<SociosScreen> createState() => _SociosScreenState();
}

class _SociosScreenState extends ConsumerState<SociosScreen> {
  final _busqueda = TextEditingController();

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(sociosControllerProvider);
    final controlador = ref.read(sociosControllerProvider.notifier);
    final textos = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(AppEspaciado.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Socios', style: textos.headlineSmall)),
              SizedBox(
                width: 280,
                child: TextField(
                  controller: _busqueda,
                  onSubmitted: controlador.buscar,
                  decoration: InputDecoration(
                    hintText: 'Buscar por nombre o código',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _busqueda.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            tooltip: 'Limpiar búsqueda',
                            onPressed: () {
                              _busqueda.clear();
                              controlador.buscar('');
                            },
                          ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppEspaciado.l),
          FilledButton.icon(
            // Las altas son de dueño y administración (el servidor también lo exige).
            onPressed: ref.watch(rolPanelProvider).value == RolPanel.coach
                ? null
                : () async {
                    final saved = await showDialog<bool>(
                      context: context,
                      builder: (_) => const NewMemberDialog(),
                    );
                    if (saved == true && mounted) {
                      await controlador.buscar(estado.busqueda);
                    }
                  },
            icon: const Icon(Icons.person_add),
            label: const Text('Nuevo socio'),
          ),
          const SizedBox(height: AppEspaciado.m),
          CajaError(mensaje: estado.error?.mensaje),
          Expanded(child: _Contenido(estado: estado)),
          if (estado.total > 0)
            _PiegPaginacion(estado: estado, controlador: controlador),
        ],
      ),
    );
  }
}

/// Pie con el rango mostrado y los botones de página.
class _PiegPaginacion extends StatelessWidget {
  const _PiegPaginacion({required this.estado, required this.controlador});

  final SociosEstado estado;
  final SociosController controlador;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppEspaciado.m),
      child: Row(
        children: [
          Text(
            '${estado.desde}–${estado.hasta} de ${estado.total}',
            style: textos.bodySmall,
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Página anterior',
            onPressed: estado.hayPrevia ? controlador.paginaPrevia : null,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: 'Página siguiente',
            onPressed: estado.hayMas ? controlador.siguientePagina : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido({required this.estado});

  final SociosEstado estado;

  @override
  Widget build(BuildContext context) {
    if (estado.cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (estado.socios.isEmpty) {
      return _Vacio(hayBusqueda: estado.busqueda.trim().isNotEmpty);
    }
    return _TablaSocios(socios: estado.socios);
  }
}

class _TablaSocios extends StatelessWidget {
  const _TablaSocios({required this.socios});

  final List<SocioResumen> socios;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SingleChildScrollView(
        child: SizedBox(
          width: double.infinity,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Nombre')),
              DataColumn(label: Text('Código')),
              DataColumn(label: Text('Correo')),
              DataColumn(label: Text('Cuestionario')),
            ],
            rows: [
              for (final s in socios)
                DataRow(
                  cells: [
                    DataCell(
                      Text(s.nombreCompleto),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => MemberDetailScreen(memberId: s.id),
                        ),
                      ),
                    ),
                    DataCell(Text(s.codigo ?? '—')),
                    DataCell(Text(s.correo ?? '—')),
                    DataCell(_ChipEstado(hecho: s.onboardingHecho)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChipEstado extends StatelessWidget {
  const _ChipEstado({required this.hecho});

  final bool hecho;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final (color, texto) = hecho
        ? (AppColores.exito, 'Completo')
        : (AppColores.textoTenue, 'Pendiente');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          hecho ? Icons.check_circle : Icons.schedule,
          size: 16,
          color: color,
        ),
        const SizedBox(width: AppEspaciado.xs),
        Text(texto, style: textos.bodySmall?.copyWith(color: color)),
      ],
    );
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio({required this.hayBusqueda});

  final bool hayBusqueda;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hayBusqueda ? Icons.search_off : Icons.groups_outlined,
            size: 48,
            color: AppColores.textoTenue,
          ),
          const SizedBox(height: AppEspaciado.m),
          Text(
            hayBusqueda
                ? 'Ningún socio coincide con la búsqueda.'
                : 'Todavía no hay socios para mostrar.',
            style: textos.titleMedium,
            textAlign: TextAlign.center,
          ),
          if (!hayBusqueda) ...[
            const SizedBox(height: AppEspaciado.xs),
            Text(
              'Aparecerán aquí cuando des de alta a los socios del gimnasio.',
              style: textos.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
