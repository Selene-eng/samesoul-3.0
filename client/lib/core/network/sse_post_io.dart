import 'dart:convert';
import 'dart:io';
import 'sse_event.dart';

Stream<SseFrame> postSseStreamCrossPlatform({
  required String url,
  required Map<String, String> headers,
  required String body,
}) async* {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final uri = Uri.parse(url);
    final req = await client.postUrl(uri);
    headers.forEach(req.headers.set);
    req.add(utf8.encode(body));
    final resp = await req.close();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final errBody = await resp.transform(utf8.decoder).join();
      throw HttpException('SSE HTTP ${resp.statusCode}: $errBody');
    }

    String pending = '';
    await for (final chunk in resp.transform(utf8.decoder)) {
      final (frames, rest) = parseSseBuffer('$pending$chunk');
      pending = rest;
      for (final f in frames) {
        yield f;
      }
    }
    if (pending.trim().isNotEmpty) {
      final (tailFrames, _) = parseSseBuffer('$pending\n\n');
      for (final f in tailFrames) {
        yield f;
      }
    }
  } finally {
    client.close(force: true);
  }
}
