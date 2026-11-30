import 'package:clock/clock.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _zonesInitialized = false;

/// Carga una sola vez la base de zonas horarias para toda la app.
void ensureTimeZones() {
  if (_zonesInitialized) return;
  tzdata.initializeTimeZones();
  _zonesInitialized = true;
}

DateTime gymToday(Clock clock, {String timezone = 'America/Lima'}) =>
    gymDateAt(clock.now(), timezone: timezone);

DateTime gymDateAt(DateTime instant, {String timezone = 'America/Lima'}) {
  ensureTimeZones();
  return tz.TZDateTime.from(instant, tz.getLocation(timezone));
}
