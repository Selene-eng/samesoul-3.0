import 'dart:convert';
import 'dart:io';

Future<String> postJsonCrossPlatform({
  required String url,
  required Map<String, String> headers,
  required String body,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
  try {
    final req = await client.postUrl(Uri.parse(url));
    headers.forEach(req.headers.set);
    req.add(utf8.encode(body));
    final resp = await req.close().timeout(const Duration(seconds: 40));
    final respBody = await resp.transform(utf8.decoder).join();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException('HTTP ${resp.statusCode}: $respBody');
    }
    return respBody;
  } finally {
    client.close(force: true);
  }
}
