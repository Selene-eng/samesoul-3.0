import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:samesoul_3_0/core/agent/video_intent.dart';
import 'package:samesoul_3_0/core/state/app_state.dart';
import 'package:samesoul_3_0/features/chat/media_generation_widgets.dart';

GeneratedMediaItem video({
  String status = 'queued',
  String? url,
  String? error,
}) => GeneratedMediaItem(
  id: 'video-test',
  isVideo: true,
  title: '小猫在窗边晒太阳',
  prompt: '小猫在窗边晒太阳',
  artPreset: 'empress_heroine',
  createdTime: '刚刚',
  taskId: 'task-test',
  status: status,
  networkUrl: url,
  errorMessage: error,
);

void main() {
  test('vague requests with prefixes and parameters still need a theme', () {
    for (final text in [
      '我想生成个视频',
      '我要生成视频',
      '请帮我做一个5秒的横屏视频',
      '给我制作一个1080p有声视频',
    ]) {
      expect(isBareVideoRequest(text), isTrue, reason: text);
    }
    expect(isBareVideoRequest('生成一个小猫打哈欠的视频'), isFalse);
  });

  test('only successful HTTP video output is playable', () {
    expect(
      video(
        status: 'succeeded',
        url: 'https://example.com/video.mp4',
      ).hasPlayableVideoUrl,
      isTrue,
    );
    for (final item in [
      video(status: 'succeeded'),
      video(url: 'https://example.com/video.mp4'),
      video(status: 'failed', url: 'https://example.com/video.mp4'),
      video(status: 'succeeded', url: 'javascript:alert(1)'),
    ]) {
      expect(item.hasPlayableVideoUrl, isFalse);
    }
  });

  test('offline flow clarifies theme and never creates a fake video', () async {
    final state = SamesoulAppState(autoSync: false)
      ..backendEnabled = false
      ..llmApiKey = '';
    addTearDown(state.dispose);
    state.chatMessages.clear();
    final mediaCount = state.generatedMediaItems.length;
    await state.sendChatMessage('我想生成个视频');
    expect(state.chatMessages.last.text, contains('想做什么主题的视频'));
    await state.sendChatMessage('小猫在窗边晒太阳');
    expect(state.chatMessages.last.text, contains('视频未提交'));
    expect(state.generatedMediaItems.length, mediaCount);
    expect(
      state.chatMessages.where(
        (m) => m.standaloneMedia != null || m.fileAttachment != null,
      ),
      isEmpty,
    );
  });

  test('MP4 attachment appears exactly once after a real result', () {
    final state = SamesoulAppState(autoSync: false);
    addTearDown(state.dispose);
    state.chatMessages
      ..clear()
      ..add(ChatMessage(isUser: false, text: '', standaloneMedia: video()));
    state.generatedMediaItems
      ..clear()
      ..add(video());
    state.replaceGeneratedMediaItem(video(status: 'running'));
    expect(state.chatMessages.where((m) => m.fileAttachment != null), isEmpty);
    state.replaceGeneratedMediaItem(
      video(status: 'failed', error: 'service rejected'),
    );
    expect(state.chatMessages.where((m) => m.fileAttachment != null), isEmpty);
    final result = video(
      status: 'succeeded',
      url: 'https://example.com/actual.mp4',
    );
    state.replaceGeneratedMediaItem(result);
    state.replaceGeneratedMediaItem(result);
    final files = state.chatMessages
        .where((m) => m.fileAttachment != null)
        .toList();
    expect(files, hasLength(1));
    expect(
      files.single.fileAttachment!.linkedMedia!.networkUrl,
      result.networkUrl,
    );
    expect(files.single.fileAttachment!.sizeLabel, isNot(contains('67 KB')));
  });

  for (final status in [
    'queued',
    'running',
    'failed',
    'expired',
    'succeeded',
    'cancelled',
  ]) {
    testWidgets(
      'video $status without URL shows honest state without artwork or playback',
      (tester) async {
        final state = SamesoulAppState(autoSync: false);
        addTearDown(state.dispose);
        await tester.pumpWidget(
          SamesoulScope(
            notifier: state,
            child: MaterialApp(
              home: Scaffold(
                body: GeneratedMediaChatCard(
                  item: video(
                    status: status,
                    error: status == 'failed' ? '提交失败' : null,
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.byType(VideoTaskStatus), findsOneWidget);
        expect(find.byType(MediaPresetCanvas), findsNothing);
        expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(find.textContaining('67 KB'), findsNothing);
        expect(
          find.text('取消排队'),
          status == 'queued' ? findsOneWidget : findsNothing,
        );
        if (status == 'running') {
          expect(find.text('已开始生成，暂不支持中途取消'), findsOneWidget);
        }
        if (status == 'cancelled') expect(find.text('已取消排队'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
