import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:samesoul_3_0/core/state/app_state.dart';

GeneratedMediaItem video({String status = 'queued'}) => GeneratedMediaItem(
  id: 'video-test',
  isVideo: true,
  title: '小猫视频',
  prompt: '小猫在窗边',
  artPreset: 'empress_heroine',
  createdTime: '刚刚',
  taskId: 'task-test',
  status: status,
);

void main() {
  test(
    'bootstrap restores video tasks and resumes polling after reload',
    () async {
      final polled = Completer<void>();
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final subscription = server.listen((request) async {
        await request.drain<void>();
        request.response.headers.contentType = ContentType.json;
        if (request.uri.path == '/v1/bootstrap') {
          request.response.write(
            jsonEncode({
              'generated_media': [
                {
                  'id': 'saved-video',
                  'is_video': true,
                  'title': '已保存的小猫视频',
                  'prompt': '小猫在窗边',
                  'art_preset': 'empress_heroine',
                  'task_id': 'saved-task',
                  'status': 'queued',
                },
              ],
            }),
          );
        } else if (request.uri.path == '/v1/videos/tasks/saved-task') {
          request.response.write(jsonEncode({'status': 'cancelled'}));
          if (!polled.isCompleted) polled.complete();
        } else {
          request.response.write(
            jsonEncode({'status': 'healthy', 'checkpoints': []}),
          );
        }
        await request.response.close();
      });
      final state = SamesoulAppState(autoSync: false)
        ..backendBaseUrl = 'http://127.0.0.1:${server.port}';
      try {
        expect(await state.syncWithBackend(), isTrue);
        expect(
          state.generatedMediaItems.where((m) => m.id == 'saved-video'),
          hasLength(1),
        );
        await polled.future.timeout(const Duration(seconds: 6));
        // 等待轮询消费刚返回的状态。
        for (
          var i = 0;
          i < 20 &&
              state.generatedMediaItems
                      .firstWhere((m) => m.id == 'saved-video')
                      .status !=
                  'cancelled';
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(
          state.generatedMediaItems
              .firstWhere((m) => m.id == 'saved-video')
              .status,
          'cancelled',
        );
      } finally {
        state.dispose();
        await subscription.cancel();
        await server.close(force: true);
      }
    },
  );

  for (final outcome in ['cancelled', 'running', 'network-failure']) {
    test('cancel API reflects $outcome and blocks repeated clicks', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final release = Completer<void>();
      final requests = <String>[];
      final subscription = server.listen((request) async {
        requests.add('${request.method} ${request.uri.path}');
        await request.drain<void>();
        await release.future;
        request.response.headers.contentType = ContentType.json;
        if (outcome == 'network-failure') {
          request.response.statusCode = 502;
          request.response.write(jsonEncode({'detail': '暂未确认取消成功'}));
        } else {
          request.response.write(
            jsonEncode({
              'task': {'status': outcome},
              'cancelled': outcome == 'cancelled',
              'message': outcome == 'cancelled'
                  ? '视频已取消排队。'
                  : '视频已开始生成，当前视频服务不支持中途取消。',
            }),
          );
        }
        await request.response.close();
      });
      final state = SamesoulAppState(autoSync: false)
        ..backendEnabled = true
        ..backendBaseUrl = 'http://127.0.0.1:${server.port}';
      state.generatedMediaItems
        ..clear()
        ..add(video());
      state.chatMessages
        ..clear()
        ..add(ChatMessage(isUser: false, text: '', standaloneMedia: video()));
      try {
        final pending = state.cancelVideoTask(video());
        expect(state.cancellingVideoTasks, contains('task-test'));
        expect(await state.cancelVideoTask(video()), contains('正在确认取消'));
        release.complete();
        final message = await pending;
        expect(requests, ['POST /v1/videos/tasks/task-test/cancel']);
        expect(state.cancellingVideoTasks, isEmpty);
        expect(
          state.generatedMediaItems.single.status,
          outcome == 'network-failure' ? 'queued' : outcome,
        );
        expect(
          state.chatMessages.single.standaloneMedia!.status,
          state.generatedMediaItems.single.status,
        );
        if (outcome == 'cancelled') {
          expect(message, contains('已取消排队'));
          state.replaceGeneratedMediaItem(video(status: 'running'));
          expect(state.generatedMediaItems.single.status, 'cancelled');
        } else {
          expect(message, isNot(contains('已取消排队')));
        }
        expect(
          state.chatMessages.where((m) => m.fileAttachment != null),
          isEmpty,
        );
      } finally {
        state.dispose();
        await subscription.cancel();
        await server.close(force: true);
      }
    });
  }
}
