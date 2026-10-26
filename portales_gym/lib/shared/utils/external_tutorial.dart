import 'package:flutter/services.dart';

Uri? tutorialUri(String value) {
  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.hasPort ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  String? id;
  if (uri.host == 'www.youtube.com' || uri.host == 'youtube.com') {
    if (uri.path != '/watch') return null;
    id = uri.queryParameters['v'];
  } else if (uri.host == 'youtu.be' && uri.pathSegments.length == 1) {
    id = uri.pathSegments.single;
  }
  return id != null && RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id) ? uri : null;
}

/// Platform handlers open the publisher's app/browser; no rehosting or playback
/// scraping. Web/unsupported platforms retain an explicit copy-link fallback.
Future<bool> openTutorial(String value) async {
  final uri = tutorialUri(value);
  if (uri == null) return false;
  try {
    return await const MethodChannel('pe.portalesgym/external_tutorial')
            .invokeMethod<bool>('open', uri.toString()) ??
        false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}
