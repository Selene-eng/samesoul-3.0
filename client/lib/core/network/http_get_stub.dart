Future<String> getJsonCrossPlatform({
  required String url,
  Map<String, String> headers = const {},
}) async {
  throw UnsupportedError('当前平台不支持原生 HTTP GET');
}
