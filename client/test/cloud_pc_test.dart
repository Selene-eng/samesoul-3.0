import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:samesoul_3_0/core/state/app_state.dart';
import 'package:samesoul_3_0/core/agent/agent_runtime.dart';

void main() {
  test(
    'cloud device starts disconnected and follows backend verification and failure',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      var connected = true;
      var fail = false;
      final subscription = server.listen((request) async {
        await request.drain<void>();
        request.response.headers.contentType = ContentType.json;
        request.response.statusCode = fail ? 503 : 200;
        request.response.write(
          jsonEncode({
            'connected': connected,
            'execution_mode': 'local_linux',
            'message': connected ? '本机 Linux 就绪' : '执行环境不可用',
          }),
        );
        await request.response.close();
      });
      final state = SamesoulAppState(autoSync: false);
      state.backendBaseUrl = 'http://127.0.0.1:${server.port}';
      addTearDown(() async {
        state.dispose();
        await subscription.cancel();
        await server.close(force: true);
      });
      final cloud = state.deviceNodes.firstWhere(
        (d) => d.deviceType == 'cloud_pc',
      );
      expect(cloud.connected, false);
      expect(await state.refreshCloudPcStatus(), true);
      expect(cloud.connected, true);
      expect(cloud.statusText, '本机 Linux 就绪');
      connected = false;
      expect(await state.refreshCloudPcStatus(), false);
      expect(cloud.connected, false);
      connected = true;
      await state.refreshCloudPcStatus();
      fail = true;
      expect(await state.refreshCloudPcStatus(), false);
      expect(cloud.connected, false);
    },
  );

  test(
    'offline cloud requests never fabricate success or playable demo cards',
    () async {
      final state = SamesoulAppState(autoSync: false)..backendEnabled = false;
      addTearDown(state.dispose);
      for (final prompt in [
        '@云电脑 帮我做个贪吃蛇小游戏',
        '调研黄金市场生成文档',
        '规划出差机票和酒店',
        '降噪耳机表格对比',
      ]) {
        final result = await SamesoulAgentRuntime.executeTurn(
          state: state,
          userText: prompt,
        );
        expect(result.replyText, contains('未执行'));
        expect(result.richWidgetType, isNull);
        expect(result.trace.toolCalls, isEmpty);
      }
    },
  );
}
