import 'dart:js_interop';
import 'sse_event.dart';

@JS('fetch')
external JSPromise<_JsSseResponse> _jsFetch(JSString input, _JsSseInit init);

extension type _JsSseInit._(JSObject _) implements JSObject {
  external factory _JsSseInit({
    JSString method,
    JSObject headers,
    JSString body,
  });
}

extension type _JsSseResponse._(JSObject _) implements JSObject {
  external bool get ok;
  external int get status;
  external _JsReadableStream? get body;
  external JSPromise<JSString> text();
}

extension type _JsReadableStream._(JSObject _) implements JSObject {
  external _JsStreamReader getReader();
}

extension type _JsStreamReader._(JSObject _) implements JSObject {
  external JSPromise<_JsReadChunk> read();
}

extension type _JsReadChunk._(JSObject _) implements JSObject {
  external bool get done;
  external JSUint8Array? get value;
}

@JS('TextDecoder')
extension type _JsTextDecoder._(JSObject _) implements JSObject {
  external factory _JsTextDecoder([JSString label]);
  external JSString decode([JSUint8Array? input, _JsDecodeOptions? options]);
}

extension type _JsDecodeOptions._(JSObject _) implements JSObject {
  external factory _JsDecodeOptions({bool stream});
}

Stream<SseFrame> postSseStreamCrossPlatform({
  required String url,
  required Map<String, String> headers,
  required String body,
}) async* {
  final jsHeaders = headers.jsify() as JSObject;
  final resp = await _jsFetch(
    url.toJS,
    _JsSseInit(method: 'POST'.toJS, headers: jsHeaders, body: body.toJS),
  ).toDart;

  if (!resp.ok) {
    final errText = (await resp.text().toDart).toDart;
    throw Exception('SSE HTTP ${resp.status}: $errText');
  }

  final streamBody = resp.body;
  if (streamBody == null) {
    final fullText = (await resp.text().toDart).toDart;
    final (frames, _) = parseSseBuffer('$fullText\n\n');
    for (final f in frames) {
      yield f;
    }
    return;
  }

  final reader = streamBody.getReader();
  final decoder = _JsTextDecoder('utf-8'.toJS);
  String pending = '';

  while (true) {
    final chunk = await reader.read().toDart;
    if (chunk.done) break;
    if (chunk.value != null) {
      final decoded = decoder.decode(chunk.value, _JsDecodeOptions(stream: true)).toDart;
      final (frames, rest) = parseSseBuffer('$pending$decoded');
      pending = rest;
      for (final f in frames) {
        yield f;
      }
    }
  }

  final flushed = decoder.decode().toDart;
  final tailText = '$pending$flushed';
  if (tailText.trim().isNotEmpty) {
    final (frames, _) = parseSseBuffer('$tailText\n\n');
    for (final f in frames) {
      yield f;
    }
  }
}
