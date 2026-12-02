import 'sse_event.dart';

Stream<SseFrame> postSseStreamCrossPlatform({
  required String url,
  required Map<String, String> headers,
  required String body,
}) async* {
  throw UnsupportedError('当前平台不支持原生 SSE 流式请求');
}
