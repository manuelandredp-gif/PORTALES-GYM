import 'dart:async';

import 'package:http/http.dart' as http;

/// Bound authentication at the transport layer, before GoTrue can accept a
/// late login response. Timing out signInWithPassword itself is insufficient:
/// its SDK continuation could still create a session after the UI reports failure.
/// Other endpoints keep their streaming behavior and existing per-operation limits.
class AuthDeadlineClient extends http.BaseClient {
  AuthDeadlineClient(this._inner, {this.timeout = const Duration(seconds: 15)});
  final http.Client _inner;
  final Duration timeout;
  final _active = <Completer<void>>{};

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!request.url.path.startsWith('/auth/v1/')) return _inner.send(request);
    final abort = Completer<void>();
    _active.add(abort);
    if (request is http.Abortable) {
      unawaited(
        request.abortTrigger?.then((_) {
          if (!abort.isCompleted) abort.complete();
        }),
      );
    }
    try {
      final forwarded = _AbortableForward(request, abort.future);
      // Auth JSON responses are small. Buffering here also bounds a stalled
      // response body, not only the wait for response headers.
      final response =
          await (() async {
            final streamed = await _inner.send(forwarded);
            return http.Response.fromStream(streamed);
          })().timeout(
            timeout,
            onTimeout: () {
              if (!abort.isCompleted) abort.complete();
              throw TimeoutException(
                'Authentication request timed out',
                timeout,
              );
            },
          );
      return http.StreamedResponse(
        Stream.value(response.bodyBytes),
        response.statusCode,
        headers: response.headers,
        contentLength: response.bodyBytes.length,
        request: request,
        reasonPhrase: response.reasonPhrase,
        isRedirect: response.isRedirect,
        persistentConnection: response.persistentConnection,
      );
    } finally {
      _active.remove(abort);
    }
  }

  @override
  void close() {
    for (final abort in _active.toList()) {
      if (!abort.isCompleted) abort.complete();
    }
    _inner.close();
  }
}

class _AbortableForward extends http.BaseRequest with http.Abortable {
  _AbortableForward(http.BaseRequest source, this.abortTrigger)
    : _body = source.finalize(),
      super(source.method, source.url) {
    headers.addAll(source.headers);
    contentLength = source.contentLength;
    followRedirects = source.followRedirects;
    maxRedirects = source.maxRedirects;
    persistentConnection = source.persistentConnection;
  }
  final http.ByteStream _body;
  @override
  final Future<void> abortTrigger;
  @override
  http.ByteStream finalize() {
    super.finalize();
    return _body;
  }
}
