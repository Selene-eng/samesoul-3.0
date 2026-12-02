Future<String> postJsonCrossPlatform({
  required String url,
  required Map<String, String> headers,
  required String body,
}) {
  throw UnsupportedError('Platform HTTP client not available');
}
