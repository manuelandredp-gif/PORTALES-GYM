import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/gym_dashboard.dart';
import '../../../core/repositories/gym_metrics_repository.dart';
import '../../../data/repositories/supabase_gym_metrics_repository.dart';

final gymMetricsRepositoryProvider = Provider<GymMetricsRepository>(
  (_) => SupabaseGymMetricsRepository(Supabase.instance.client),
);

final gymDashboardProvider = FutureProvider.autoDispose
    .family<GymDashboard, int>((ref, days) async {
      final result = await ref
          .watch(gymMetricsRepositoryProvider)
          .dashboard(days);
      if (result.falloOnull != null) throw result.falloOnull!;
      return result.valorOnull!;
    }, retry: (_, _) => null);
