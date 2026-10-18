import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/attendance_history.dart';
import '../../../core/repositories/attendance_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/supabase_attendance_repository.dart';

final attendanceRepositoryProvider = Provider<AttendanceRepository>(
  (_) => SupabaseAttendanceRepository(Supabase.instance.client),
);
final attendanceControllerProvider =
    AsyncNotifierProvider.autoDispose<
      AttendanceController,
      AttendanceViewState
    >(AttendanceController.new, retry: (_, _) => null);

class AttendanceController extends AsyncNotifier<AttendanceViewState> {
  @override
  Future<AttendanceViewState> build() async {
    final uid = await ref.watch(identidadSesionProvider.future);
    if (!ref.mounted) throw const SesionNecesaria();
    final member = await ref.watch(memberContextProvider.future);
    if (!ref.mounted) throw const SesionNecesaria();
    if (uid == null || member.id != uid) throw const SesionNecesaria();
    final now = gymToday(
      ref.watch(clockProvider),
      timezone: member.gymTimezone,
    );
    final first = DateTime.utc(now.year, now.month - 11, 1);
    final repository = ref.watch(attendanceRepositoryProvider);
    final result = await repository.visits(
      memberId: uid,
      gymId: member.gymId,
      since: first.subtract(const Duration(days: 1)),
      until: DateTime.utc(now.year, now.month, now.day + 2),
    );
    if (!ref.mounted || ref.read(identidadSesionProvider).value != uid) {
      throw const SesionNecesaria();
    }
    if (result.falloOnull != null) throw result.falloOnull!;
    final days = result.valorOnull!.map(
      (instant) => gymToday(Clock.fixed(instant), timezone: member.gymTimezone),
    );
    return AttendanceViewState(
      history: AttendanceHistory(days: days, today: now),
    );
  }

  void moveMonth(int direction) {
    final current = state.value;
    if (current == null || ![-1, 1].contains(direction)) return;
    if (direction < 0 && !current.canPrevious ||
        direction > 0 && !current.canNext) {
      return;
    }
    final month = DateTime.utc(
      current.month.year,
      current.month.month + direction,
    );
    state = AsyncData(
      AttendanceViewState(
        history: current.history,
        month: month,
        selected: month,
      ),
    );
  }

  void selectDay(DateTime date) {
    final current = state.value;
    if (current == null || date.isAfter(current.history.today)) return;
    state = AsyncData(
      AttendanceViewState(
        history: current.history,
        month: current.month,
        selected: date,
      ),
    );
  }
}
