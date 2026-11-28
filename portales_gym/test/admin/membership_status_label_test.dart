import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/admin/features/socios/member_detail_screen.dart';

void main() {
  final today = DateTime(2026, 11, 28);
  Map<String, dynamic> row(String start, String end, String status) => {
    'starts_on': start,
    'ends_on': end,
    'status': status,
  };

  test('el estado mostrado sale de las fechas, no solo de la columna', () {
    // Terminó ayer pero la base aún dice "activa".
    expect(
      membershipStatusLabel(row('2026-10-28', '2026-11-27', 'activa'), today),
      'Vencida',
    );
    // Termina hoy: sigue vigente (fin inclusive).
    expect(
      membershipStatusLabel(row('2026-10-29', '2026-11-28', 'activa'), today),
      'Activa',
    );
    expect(
      membershipStatusLabel(row('2026-11-29', '2026-12-28', 'activa'), today),
      'Programada',
    );
    expect(
      membershipStatusLabel(
        row('2026-11-01', '2026-12-01', 'suspendida'),
        today,
      ),
      'Suspendida',
    );
  });
}
