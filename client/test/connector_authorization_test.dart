import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:samesoul_3_0/core/state/app_state.dart';

void main() {
  test('Bailian reconnect verifies remotely while status refresh only reads state', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    var connected = false;
    var fail = false;
    var verifyCalls = 0;
    final subscription = server.listen((request) async {
      await request.drain<void>();
      request.response.headers.contentType = ContentType.json;
      if (request.uri.path == '/v1/connectors/aliyun_bailian_runtime/verify') {
        verifyCalls++;
        connected = !fail;
        request.response.statusCode = fail ? 503 : 200;
        request.response.write(jsonEncode({'connected': connected}));
      } else if (request.uri.path == '/v1/integrations') {
        request.response.write(jsonEncode({
          'mcp': {'connected': connected},
          'connectors': [],
        }));
      } else {
        request.response.statusCode = 404;
      }
      await request.response.close();
    });
    final state = SamesoulAppState(autoSync: false);
    state.backendBaseUrl = 'http://127.0.0.1:${server.port}';
    addTearDown(() async {
      state.dispose();
      await subscription.cancel();
      await server.close(force: true);
    });
    expect(await state.refreshIntegrations(), true);
    expect(verifyCalls, 0);
    final connector = state.appConnectors.firstWhere((c) => c.id == 'aliyun_bailian_runtime');
    expect(connector.connected, false);
    expect(await state.toggleAppConnector(connector.id), '百炼 AutoMCP 连接已验证');
    expect(connector.connected, true);
    expect(verifyCalls, 1);
    fail = true;
    await state.toggleAppConnector(connector.id);
    expect(connector.connected, false);
    expect(verifyCalls, 2);
  });

  test('cloud connections require backend confirmation and failures clear authorization', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    var connected = false;
    var fail = false;
    var verifyCalls = 0;
    final subscription = server.listen((request) async {
      await request.drain<void>();
      request.response.headers.contentType = ContentType.json;
      if (request.uri.path.endsWith('/verify')) {
        verifyCalls++;
        request.response.statusCode = fail ? 503 : 200;
        request.response.write(jsonEncode({'connected': connected, 'message': connected ? '真实调用已验证' : '需要账号授权'}));
      } else if (request.uri.path == '/v1/bootstrap') {
        request.response.write(jsonEncode({'integrations': {'skills': [], 'connectors': [{'id': 'cld_amap', 'connected': connected, 'message': '真实调用已验证'}]}}));
      } else {
        request.response.write('{}');
      }
      await request.response.close();
    });
    final state = SamesoulAppState(autoSync: false);
    state.backendBaseUrl = 'http://127.0.0.1:${server.port}';
    addTearDown(() async {
      state.dispose();
      await subscription.cancel();
      await server.close(force: true);
    });
    expect(state.appConnectors.where((c) => c.tier == 'cloud').any((c) => c.connected), false);
    final map = state.appConnectors.firstWhere((c) => c.id == 'cld_amap');
    final intimacy = state.intimacyScore;
    expect(await state.toggleAppConnector('cld_amap'), '需要账号授权');
    expect(map.connected, false);
    connected = true;
    expect(await state.toggleAppConnector('cld_amap'), '真实调用已验证');
    expect(map.connected, true);
    fail = true;
    await state.toggleAppConnector('cld_amap');
    expect(map.connected, false);
    expect(state.intimacyScore, intimacy);
    expect(verifyCalls, 3);
    expect(state.appConnectors.firstWhere((c) => c.id == 'cld_gmail').connected, false);
  });
}
