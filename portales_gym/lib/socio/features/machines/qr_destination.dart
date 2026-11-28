/// Internal destinations only: scanned content never opens an external URL.
String? qrLocation(String raw) {
  final value = raw.trim();
  // Texto impreso bajo el QR de la entrada: ENTRADA-<slug del gimnasio>.
  final entrance = RegExp(
    r'^ENTRADA-([a-z0-9-]{2,80})$',
    caseSensitive: false,
  ).firstMatch(value);
  if (entrance != null) return '/entrada/${entrance[1]!.toLowerCase()}';
  if (RegExp(r'^[A-Za-z0-9_-]{3,80}$').hasMatch(value)) return '/m/$value';
  final uri = Uri.tryParse(value);
  if (uri == null) return null;
  return RegExp(r'^/(m|entrada)/[A-Za-z0-9_-]{2,80}$').hasMatch(uri.path)
      ? uri.path
      : null;
}

/// A capture can contain several codes; an unrelated first code must not hide
/// a valid gym code in the same camera frame.
String? firstGymQr(Iterable<String?> values) {
  for (final raw in values) {
    final destination = raw == null ? null : qrLocation(raw);
    if (destination != null) return destination;
  }
  return null;
}
