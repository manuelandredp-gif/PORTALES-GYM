/// Only owner-supplied HTTPS documents may be opened externally. No links are
/// inferred from message payloads or silently substituted with draft policies.
class PublicDocuments {
  const PublicDocuments({
    this.privacy = '',
    this.terms = '',
    this.deletion = '',
    this.support = '',
  });
  factory PublicDocuments.fromEnvironment() => const PublicDocuments(
    privacy: String.fromEnvironment('PRIVACY_POLICY_URL'),
    terms: String.fromEnvironment('TERMS_URL'),
    deletion: String.fromEnvironment('ACCOUNT_DELETION_URL'),
    support: String.fromEnvironment('SUPPORT_URL'),
  );
  final String privacy, terms, deletion, support;

  static Uri? safeUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        uri.host.isEmpty ||
        !uri.host.contains('.') ||
        uri.host.endsWith('.local') ||
        uri.host.endsWith('.localhost') ||
        uri.host.endsWith('.example') ||
        uri.host.endsWith('.invalid') ||
        uri.host == 'example.com' ||
        uri.host.contains('tu-dominio') ||
        RegExp(r'^[\d.:]+$').hasMatch(uri.host) ||
        uri.fragment.isNotEmpty) {
      return null;
    }
    return uri;
  }
}
