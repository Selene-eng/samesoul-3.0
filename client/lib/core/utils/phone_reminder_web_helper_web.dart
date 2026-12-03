import 'dart:js_interop';

@JS('document.createElement')
external JSObject _createElement(JSString tagName);

@JS('document.body.appendChild')
external JSAny? _appendChild(JSObject node);

@JS('document.body.removeChild')
external JSAny? _removeChild(JSObject node);

@JS('URL.createObjectURL')
external JSString _createObjectUrl(JSObject blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(JSString url);

@JS('navigator.userAgent')
external JSString get _userAgent;

@JS('window.location.assign')
external void _locationAssign(JSString url);

@JS('Blob')
extension type _JsBlob._(JSObject _) implements JSObject {
  external factory _JsBlob(JSArray<JSAny> parts, JSObject options);
}

extension type _HtmlAnchor._(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
}

void triggerWebIcsDownload(String filename, String icsContent) {
  final blob = _JsBlob(
    <JSAny>[icsContent.toJS].toJS,
    <String, Object?>{'type': 'text/calendar;charset=utf-8'}.jsify()! as JSObject,
  );
  final blobUrl = _createObjectUrl(blob);
  final anchor = _createElement('a'.toJS) as _HtmlAnchor;
  anchor.href = blobUrl.toDart;
  anchor.download = filename;
  _appendChild(anchor);
  anchor.click();
  _removeChild(anchor);
  _revokeObjectUrl(blobUrl);
}

void openWebUrlOrScheme(String url) {
  if (url.trim().isEmpty) return;
  _locationAssign(url.toJS);
}

String detectWebMobilePlatform() {
  final ua = _userAgent.toDart.toLowerCase();
  if (ua.contains('iphone') || ua.contains('ipad') || ua.contains('ipod')) {
    return 'ios';
  }
  if (ua.contains('android')) {
    return 'android';
  }
  return 'desktop';
}
