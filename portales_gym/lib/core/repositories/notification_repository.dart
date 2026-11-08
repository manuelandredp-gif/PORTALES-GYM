import '../errors/result.dart';
import '../models/notification_preferences.dart';

abstract interface class NotificationRepository {
  Future<Result<NotificationPreferences>> load(String member);
  Future<Result<NotificationPreferences>> save(
    String member,
    NotificationPreferences preferences,
  );
  Future<bool> available();
  Future<Result<void>> register(
    String member,
    String token,
    String platform,
    String installation,
  );
  Future<Result<void>> unregister(String member, String installation);
}
