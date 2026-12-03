import 'dart:js_interop';

@JS('fetch')
external JSPromise<_JsFetchResponse> _jsFetch(JSString input, _JsFetchInit init);

extension type _JsFetchInit._(JSObject _) implements JSObject {
  external factory _JsFetchInit({JSString method, JSObject headers});
}

extension type _JsFetchResponse._(JSObject _) implements JSObject {
  external bool get ok;
  external int get status;
  external JSPromise<JSString> text();
}

Future<String> getJsonCrossPlatform({
  required String url,
  Map<String, String> headers = const {},
}) async {
  final jsHeaders = headers.jsify() as JSObject;
  final resp = await _jsFetch(
    url.toJS,
    _JsFetchInit(method: 'GET'.toJS, headers: jsHeaders),
  ).toDart;
  final text = (await resp.text().toDart).toDart;
  if (!resp.ok) {
    throw Exception('HTTP ${resp.status}: $text');
  }
  return text;
}
