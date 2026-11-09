import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

enum PushPermission { granted, denied, notAsked }

abstract interface class PushDeviceService {
  bool get configured;
  Stream<Map<String, dynamic>> get opened;
  Stream<Map<String, dynamic>> get foreground;
  Stream<String> get refreshed;
  Future<void> prepare();
  Future<PushPermission> permission({bool request = false});
  Future<String?> token();
  Future<void> reset();
  Future<void> dispose();
}

/// Messaging is accessed only after saved opt-in and server availability.
/// Android may initialize Firebase Core from native resources at process start;
/// token auto-init and analytics collection remain disabled in the manifest.
class FirebasePushDeviceService implements PushDeviceService {
  final _opened = StreamController<Map<String, dynamic>>.broadcast();
  final _foreground = StreamController<Map<String, dynamic>>.broadcast();
  final _refreshed = StreamController<String>.broadcast();
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  FirebaseMessaging? _messaging;

  static const _project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _sender = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const _key = String.fromEnvironment('FIREBASE_API_KEY');
  String get _appId => defaultTargetPlatform == TargetPlatform.iOS
      ? const String.fromEnvironment('FIREBASE_IOS_APP_ID')
      : const String.fromEnvironment('FIREBASE_ANDROID_APP_ID');

  @override
  bool get configured =>
      !kIsWeb &&
      const [
        TargetPlatform.android,
        TargetPlatform.iOS,
      ].contains(defaultTargetPlatform) &&
      [_project, _sender, _key, _appId].every(
        (s) => s.isNotEmpty && !s.contains('PEGA-') && !s.contains('TU-'),
      );
  @override
  Stream<Map<String, dynamic>> get opened => _opened.stream;
  @override
  Stream<Map<String, dynamic>> get foreground => _foreground.stream;
  @override
  Stream<String> get refreshed => _refreshed.stream;

  @override
  Future<void> prepare() async {
    if (!configured || _messaging != null) return;
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: _key,
        appId: _appId,
        messagingSenderId: _sender,
        projectId: _project,
        iosBundleId: defaultTargetPlatform == TargetPlatform.iOS
            ? 'pe.portalesgym.portalesGym'
            : null,
      ),
    );
    _messaging = FirebaseMessaging.instance;
    await _messaging!.setAutoInitEnabled(false);
    // Avoid a duplicate OS banner while the app presents its own generic notice.
    await _messaging!.setForegroundNotificationPresentationOptions();
    _subscriptions.add(
      FirebaseMessaging.onMessageOpenedApp.listen(
        (message) => _opened.add(message.data),
      ),
    );
    _subscriptions.add(
      FirebaseMessaging.onMessage.listen(
        (message) => _foreground.add(message.data),
      ),
    );
    _subscriptions.add(
      // Keep registration-token mode, matching the HTTP v1 worker contract.
      // FID registration is a separate opt-in native mode, not interchangeable.
      // ignore: deprecated_member_use
      _messaging!.onTokenRefresh.listen(_refreshed.add, onError: (Object _) {}),
    );
    final initial = await _messaging!.getInitialMessage();
    if (initial != null) _opened.add(initial.data);
  }

  @override
  Future<PushPermission> permission({bool request = false}) async {
    final messaging = _messaging;
    if (messaging == null) return PushPermission.notAsked;
    final settings = request
        ? await messaging.requestPermission()
        : await messaging.getNotificationSettings();
    return switch (settings.authorizationStatus) {
      AuthorizationStatus.authorized ||
      AuthorizationStatus.provisional => PushPermission.granted,
      AuthorizationStatus.denied => PushPermission.denied,
      _ => PushPermission.notAsked,
    };
  }

  @override
  Future<String?> token() async {
    if (_messaging == null) return null;
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        await _messaging!.getAPNSToken() == null) {
      return null;
    }
    // Keep auto-init off: explicitly obtain/refresh a token only for opt-in.
    // ignore: deprecated_member_use
    return _messaging!.getToken();
  }

  @override
  Future<void> reset() async {
    if (_messaging == null) return;
    await _messaging!.setAutoInitEnabled(false);
    // ignore: deprecated_member_use
    await _messaging!.deleteToken();
  }

  @override
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _opened.close();
    await _foreground.close();
    await _refreshed.close();
  }
}
