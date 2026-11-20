import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../widgets/member_feature_widgets.dart';
import 'home_dashboard_preferences.dart';
import 'home_feature_card.dart';

class HomeDashboardPreferencesScreen extends ConsumerStatefulWidget {
  const HomeDashboardPreferencesScreen({super.key});
  @override
  ConsumerState<HomeDashboardPreferencesScreen> createState() =>
      _HomeDashboardPreferencesScreenState();
}

class _HomeDashboardPreferencesScreenState
    extends ConsumerState<HomeDashboardPreferencesScreen> {
  List<String>? _order;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (_order == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await saveHomeDashboardOrder(_order!);
      if (!mounted) return;
      ref.invalidate(homeDashboardOrderProvider);
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo guardar el orden.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(homeDashboardOrderProvider);
    _order ??= loaded.value;
    final order = _order;
    return Scaffold(
      appBar: AppBar(title: const Text('Personalizar inicio')),
      body: order == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Mantén y arrastra las tarjetas para ordenar tu Inicio.',
                  ),
                ),
                if (_error != null) Text(_error!),
                Expanded(
                  child: ReorderableListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: order.length,
                    onReorderItem: (from, to) => setState(() {
                      final id = order.removeAt(from);
                      order.insert(to, id);
                    }),
                    itemBuilder: (_, index) {
                      final destination = homeDestinations.firstWhere(
                        (item) => item.id == order[index],
                      );
                      return Card(
                        key: ValueKey(destination.id),
                        child: ListTile(
                          leading: Icon(destination.icon, color: memberGold),
                          title: Text(destination.title),
                          trailing: const Icon(Icons.drag_handle),
                        ),
                      );
                    },
                  ),
                ),
                SafeArea(
                  minimum: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Guardando…' : 'Guardar orden'),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
