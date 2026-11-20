import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'home_feature_card.dart';

const _defaultOrder = [
  'routines',
  'nutrition',
  'progress',
  'attendance',
  'card',
  'achievements',
  'notices',
  'profile',
];

List<String> completeHomeOrder(Iterable<String> saved) {
  final seen = <String>{};
  return [
    for (final id in saved)
      if (_defaultOrder.contains(id) && seen.add(id)) id,
    for (final id in _defaultOrder)
      if (seen.add(id)) id,
  ];
}

List<HomeDestination> orderedHomeDestinations(Iterable<String> saved) {
  final byId = {
    for (final destination in homeDestinations) destination.id: destination,
  };
  return [for (final id in completeHomeOrder(saved)) byId[id]!];
}

final homeDashboardOrderProvider = FutureProvider<List<String>>((ref) async {
  try {
    final value = await Supabase.instance.client.rpc(
      'my_dashboard_preferences',
    );
    return completeHomeOrder((value as List).whereType<String>());
  } catch (_) {
    return completeHomeOrder(const []);
  }
});

Future<void> saveHomeDashboardOrder(List<String> order) =>
    Supabase.instance.client.rpc(
      'save_my_dashboard_preferences',
      params: {'p_card_order': completeHomeOrder(order)},
    );
