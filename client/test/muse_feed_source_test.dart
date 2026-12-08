import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:samesoul_3_0/core/state/app_state.dart';
import 'package:samesoul_3_0/features/chat/muse_feed_source.dart';

Future<void> tapSource(WidgetTester tester, MuseFeedPost post) async {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.byKey(ValueKey('feed-source-${post.id}')),
  );
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(
      baseOffset: post.leadText.length,
      extentOffset: post.leadText.length + post.linkText!.length,
    ),
  );
  expect(boxes, isNotEmpty);
  // 点击换行后的部分，覆盖截图里跨两行的蓝色文字。
  final box = boxes.length > 1 ? boxes[1] : boxes.first;
  await tester.tapAt(paragraph.localToGlobal(box.toRect().center));
  await tester.pumpAndSettle();
}

Future<void> showPost(WidgetTester tester, MuseFeedPost post) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(width: 260, child: MuseFeedSourceText(post: post)),
      ),
    ),
  );
}

MuseFeedPost article(String url) => MuseFeedPost(
  id: 'article',
  iconEmoji: '📄',
  iconBg: Colors.white,
  title: '公开资料测试',
  leadText: '来源：',
  linkText: '查阅原文',
  sourceUrl: url,
  tailText: '。',
  timeLabel: '',
  sourceInfo: '用户提供的文章',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  late List<Uri> opened;
  late bool succeeds;

  setUp(() {
    opened = [];
    succeeds = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'launch') {
            opened.add(Uri.parse((call.arguments as Map)['url'] as String));
            return succeeds;
          }
          return true;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  for (final id in ['mf_1', 'mf_3', 'mf_4', 'mf_5']) {
    testWidgets('$id blue text opens source details and an explicit search', (
      tester,
    ) async {
      final state = SamesoulAppState(autoSync: false);
      addTearDown(state.dispose);
      final post = state.museFeedPosts.firstWhere((post) => post.id == id);
      await showPost(tester, post);
      await tapSource(tester, post);
      expect(find.text('动态来源'), findsOneWidget);
      expect(find.text('内置示例内容，尚未核验其中的新闻或数据。'), findsOneWidget);
      expect(find.text('这条动态尚未附带原文链接，可搜索相关资料。'), findsOneWidget);
      expect(opened, isEmpty);
      await tester.tap(find.text('搜索相关资料'));
      await tester.pumpAndSettle();
      expect(opened.single.host, 'www.bing.com');
      expect(opened.single.queryParameters['q'], post.title);
      expect(find.text('动态来源'), findsNothing);
    });
  }

  testWidgets('a supplied original URL opens exactly that article', (
    tester,
  ) async {
    final post = article('https://example.com/article?id=42');
    await showPost(tester, post);
    await tapSource(tester, post);
    expect(opened.single.toString(), post.sourceUrl);
    expect(find.text('动态来源'), findsNothing);
  });

  testWidgets(
    'a launch failure offers the original URL for copying and retrying',
    (tester) async {
      succeeds = false;
      final post = article('https://example.com/article?id=42');
      await showPost(tester, post);
      await tapSource(tester, post);
      expect(find.text('无法打开原文，请重试或复制链接后在浏览器打开。'), findsOneWidget);
      expect(find.text('复制链接'), findsOneWidget);
      expect(find.text('打开原文'), findsOneWidget);
      expect(find.text('搜索相关资料'), findsNothing);
    },
  );

  testWidgets('unsupported URL schemes never execute from feed text', (
    tester,
  ) async {
    final post = article('javascript:alert(1)');
    await showPost(tester, post);
    await tapSource(tester, post);
    expect(opened, isEmpty);
    expect(find.text('动态来源'), findsOneWidget);
    expect(find.text('搜索相关资料'), findsOneWidget);
  });
}
