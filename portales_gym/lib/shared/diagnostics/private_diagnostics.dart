import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Reconstruct, never blacklist: a health-app error may contain credentials,
/// measurements or signed photo URLs in any property of the original event.
SentryEvent minimalDiagnosticEvent(SentryEvent event) => SentryEvent(
  eventId: event.eventId,
  timestamp: event.timestamp,
  level: SentryLevel.error,
  message: SentryMessage('Unexpected application error'),
  fingerprint: [event.tags?['component'] == 'flutter' ? 'flutter' : 'dart'],
  tags: {
    'component': event.tags?['component'] == 'flutter' ? 'flutter' : 'dart',
  },
  release: 'portales-gym@1.0.0',
  environment:
      const String.fromEnvironment('ENTORNO', defaultValue: 'dev') == 'prod'
      ? 'production'
      : 'development',
);

bool validDiagnosticsDsn(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      uri.scheme == 'https' &&
      uri.userInfo.isNotEmpty &&
      !uri.userInfo.contains(':') &&
      RegExp(r'^o\d+\.ingest(?:\.(?:us|de))?\.sentry\.io$')
          .hasMatch(uri.host) &&
      RegExp(r'^/\d+$').hasMatch(uri.path) &&
      !uri.hasQuery &&
      !uri.hasFragment;
}

/// Pure-Dart transport deliberately avoids native crash/session/replay
/// integrations until their payloads can meet the same allowlist contract.
/// Called after the first frame; absent DSN leaves existing handlers untouched.
Future<void> startPrivateDiagnostics(String dsn) async {
  if (!validDiagnosticsDsn(dsn)) return;
  try {
    await Sentry.init((options) {
      options.dsn = dsn;
      options.sendDefaultPii = false;
      options.maxBreadcrumbs = 0;
      options.tracesSampleRate = 0;
      options.integrations.clear();
      options.beforeSend = (event, hint) => minimalDiagnosticEvent(event);
    }).timeout(const Duration(seconds: 8));
    final previousFlutter = FlutterError.onError;
    FlutterError.onError = (details) {
      previousFlutter?.call(details);
      unawaited(_report('flutter'));
    };
    final previousPlatform = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      unawaited(_report('dart'));
      return previousPlatform?.call(error, stack) ?? false;
    };
  } catch (_) {
    // Optional diagnostics must not prevent startup or alter authentication.
  }
}

Future<void> _report(String component) async {
  try {
    await Sentry.captureEvent(SentryEvent(tags: {'component': component}));
  } catch (_) {
    // No error recursion and no raw exception in remote logging.
  }
}
