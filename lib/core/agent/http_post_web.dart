import 'dart:js_interop';

@JS('fetch')
external JSPromise<_JSResponse> _jsFetch(JSString url, _JSRequestInit init);

extension type _JSRequestInit._(JSObject _) implements JSObject {
  external factory _JSRequestInit({
    JSString method,
    JSObject headers,
    JSString body,
  });
}

extension type _JSResponse._(JSObject _) implements JSObject {
  external bool get ok;
  external int get status;
  external JSPromise<JSString> text();
}

@JS('JSON.parse')
external JSObject _jsonParse(JSString jsonStr);

Future<String> postJsonCrossPlatform({
  required String url,
  required Map<String, String> headers,
  required String body,
}) async {
  final escapedEntries = headers.entries
      .map((e) => '"${e.key.replaceAll('"', '\\"')}":"${e.value.replaceAll('"', '\\"')}"')
      .join(',');
  final jsHeaders = _jsonParse('{$escapedEntries}'.toJS);
  final init = _JSRequestInit(
    method: 'POST'.toJS,
    headers: jsHeaders,
    body: body.toJS,
  );
  final resp = await _jsFetch(url.toJS, init).toDart;
  final text = (await resp.text().toDart).toDart;
  if (!resp.ok) {
    throw Exception('HTTP ${resp.status}: $text');
  }
  return text;
}
