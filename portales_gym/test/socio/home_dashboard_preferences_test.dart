import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/socio/features/home/presentation/home_dashboard_preferences.dart';

void main() {
  test('keeps valid saved order and appends missing cards once', () {
    final order = completeHomeOrder([
      'progress',
      'progress',
      'unknown',
      'routines',
    ]);
    expect(order.take(2), ['progress', 'routines']);
    expect(order, hasLength(8));
    expect(order.toSet(), hasLength(8));
  });

  test('maps a saved order to every visible destination', () {
    final destinations = orderedHomeDestinations(['profile', 'routines']);
    expect(destinations.first.id, 'profile');
    expect(destinations[1].id, 'routines');
    expect(destinations, hasLength(8));
  });
}
