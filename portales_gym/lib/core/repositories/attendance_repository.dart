import '../errors/result.dart';

abstract interface class AttendanceRepository {
  Future<Result<List<DateTime>>> visits({
    required String memberId,
    required String gymId,
    required DateTime since,
    required DateTime until,
  });
}
