import 'package:clock/clock.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _zonesInitialized = false;
DateTime gymToday(Clock clock, {String timezone = 'America/Lima'}) {
  if (!_zonesInitialized) {
    tzdata.initializeTimeZones();
    _zonesInitialized = true;
  }
  return tz.TZDateTime.from(clock.now(), tz.getLocation(timezone));
}
