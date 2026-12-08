import 'dart:convert';
import '../agent/http_post_stub.dart'
    if (dart.library.io) '../agent/http_post_io.dart'
    if (dart.library.js_interop) '../agent/http_post_web.dart';
import 'http_get_stub.dart'
    if (dart.library.io) 'http_get_io.dart'
    if (dart.library.js_interop) 'http_get_web.dart';

class PersonalInputException implements Exception {
  const PersonalInputException(this.message);
  final String message;
}

class PersonalApi {
  PersonalApi(String baseUrl)
    : baseUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
  final String baseUrl;

  String url(String path) => '$baseUrl$path';
  Future<Map<String, dynamic>> get(String path) async =>
      jsonDecode(await getJsonCrossPlatform(url: url('/v1/personal$path')))
          as Map<String, dynamic>;
  Future<Map<String, dynamic>> post(
    String path, [
    Map<String, dynamic> body = const {},
  ]) async =>
      jsonDecode(
            await postJsonCrossPlatform(
              url: url('/v1/personal$path'),
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode(body),
            ),
          )
          as Map<String, dynamic>;

  static String errorMessage(Object error) {
    if (error is PersonalInputException) return error.message;
    final text = error.toString();
    final index = text.indexOf('{');
    if (index >= 0) {
      try {
        final detail = (jsonDecode(text.substring(index)) as Map)['detail'];
        if (detail is String) return detail;
        if (detail is List) return '请检查填写内容和文件格式';
      } catch (_) {}
    }
    return '暂时无法连接个人服务，请检查后端地址并重试';
  }
}
