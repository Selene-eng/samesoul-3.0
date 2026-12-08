import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:samesoul_3_0/core/network/personal_api.dart';
import 'package:samesoul_3_0/features/personal/personal_features_screen.dart';
import 'package:samesoul_3_0/features/personal/pcm_recorder.dart';

class FakePersonalApi extends PersonalApi {
  FakePersonalApi() : super('http://localhost:8000');
  bool enabled = true;
  bool failSave = false;
  final calls = <String>[];
  @override
  Future<Map<String, dynamic>> get(String path) async {
    calls.add(path);
    if (path == '/settings') {
      return {
        'memory_enabled': enabled,
        'history_enabled': true,
        'wake_enabled': false,
        'wake_word': 'Hi，samesoul',
      };
    }
    if (path == '/speaker/status') {
      return {'ready': false, 'message': '尚未配置旧版语音服务和账号授权'};
    }
    return {
      'total': 1,
      'items': [
        {'id': 'n1', 'title': '食物偏好', 'content': '我不吃花生', 'pinned': false},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> post(
    String path, [
    Map<String, dynamic> body = const {},
  ]) async {
    calls.add(path);
    if (failSave) throw Exception('HTTP 503: {"detail":"保存失败，请重试"}');
    if (body.containsKey('memory_enabled')) {
      enabled = body['memory_enabled'] as bool;
    }
    return {};
  }
}

void main() {
  albumTests();
  test('WAV framing preserves mono PCM and reports exact sizes', () {
    final pcm = Uint8List.fromList([1, 0, 2, 0, 255]);
    final wav = pcmToWav(pcm);
    final header = ByteData.sublistView(wav);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(header.getUint32(4, Endian.little), 40);
    expect(header.getUint32(24, Endian.little), 16000);
    expect(header.getUint32(40, Endian.little), 4);
    expect(wav.sublist(44), [1, 0, 2, 0]);
  });

  testWidgets(
    'memory switch saves remotely and failed save retains last confirmed value',
    (tester) async {
      final api = FakePersonalApi();
      await tester.pumpWidget(
        MaterialApp(
          home: PersonalFeaturesScreen(baseUrl: api.baseUrl, api: api),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('我不吃花生'), findsOneWidget);
      api.failSave = true;
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(find.text('保存失败，请重试'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
      api.failSave = false;
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(api.enabled, isFalse);
      expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
      expect(api.calls, contains('/settings'));
    },
  );

  testWidgets(
    'speaker page cannot enroll when actual provider is unavailable',
    (tester) async {
      final api = FakePersonalApi();
      await tester.pumpWidget(
        MaterialApp(
          home: PersonalFeaturesScreen(
            baseUrl: api.baseUrl,
            api: api,
            initialIndex: 2,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('尚未配置旧版语音服务和账号授权'), findsOneWidget);
      expect(find.text('选择样本并登记'), findsNothing);
      expect(api.calls, isNot(contains('/speaker/profiles')));
    },
  );

  testWidgets('memory screen fits a phone with enlarged system text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = FakePersonalApi();
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.8)),
          child: child!,
        ),
        home: PersonalFeaturesScreen(baseUrl: api.baseUrl, api: api),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class FakeAlbumApi extends FakePersonalApi {
  bool failNextPage = false;
  String category = '家人';
  String album = 'album1';
  final mutations = <Map<String, dynamic>>[];

  Map<String, dynamic> photo(String id, String title) => {
    'id': id,
    'title': title,
    'kind': 'photo',
    'note': '陪妈妈过生日',
    'transcript': '',
    'pinned': false,
    'file_url': '/v1/personal/assets/$id/file',
    'category': category,
    'occurred_on': '2026-12-01',
    'timeline_date': '2026-12-01',
    'date_source': 'manual',
    'album_id': album,
    'memory_note_id': null,
  };

  @override
  Future<Map<String, dynamic>> get(String path) async {
    if (path == '/albums') {
      calls.add(path);
      return {
        'items': [
          {'id': 'album1', 'title': '家庭相册', 'photo_count': 2, 'note': ''},
          {'id': 'album2', 'title': '旅行相册', 'photo_count': 0, 'note': ''},
        ],
      };
    }
    if (path.startsWith('/assets?')) {
      calls.add(path);
      final params = Uri.parse(path).queryParameters;
      if (params['kind'] == 'recording') return {'total': 0, 'items': []};
      final next = params['offset'] != '0';
      if (next && failNextPage) {
        throw Exception('HTTP 503: {"detail":"加载失败，请重试"}');
      }
      return {
        'total': 2,
        'items': [next ? photo('p2', '第二张照片') : photo('p1', '第一张照片')],
        'has_more': !next,
        'next_offset': next ? null : 1,
        'categories': [
          {'name': category, 'count': 2},
        ],
      };
    }
    return super.get(path);
  }

  @override
  Future<Map<String, dynamic>> post(
    String path, [
    Map<String, dynamic> body = const {},
  ]) async {
    calls.add(path);
    mutations.add({'path': path, ...body});
    if (path == '/assets/organize') {
      category = body['category'] as String? ?? category;
      album = body['album_id'] as String? ?? album;
    }
    return {};
  }
}

Future<void> openAlbum(
  WidgetTester tester,
  FakeAlbumApi api, {
  bool largeText = false,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(largeText ? 1.8 : 1)),
        child: child!,
      ),
      home: PersonalFeaturesScreen(
        baseUrl: api.baseUrl,
        api: api,
        initialIndex: 3,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> reveal(WidgetTester tester, Finder target) async {
  final scrollable = find
      .descendant(
        of: find.byKey(const ValueKey('personal-library-photo')),
        matching: find.byType(Scrollable),
      )
      .first;
  if (target.evaluate().isEmpty) {
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      target,
      300,
      scrollable: scrollable,
      maxScrolls: 40,
    );
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void albumTests() {
  testWidgets(
    'album paging retries without losing the first page and groups dates',
    (tester) async {
      final api = FakeAlbumApi();
      await openAlbum(tester, api);
      expect(api.calls.any((path) => path.contains('sort=timeline')), isTrue);
      final more = find.text('加载更多');
      await reveal(tester, more);
      api.failNextPage = true;
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(find.text('第一张照片'), findsOneWidget);
      api.failNextPage = false;
      await reveal(tester, more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      await reveal(tester, find.text('第二张照片'));
      expect(find.text('第二张照片'), findsOneWidget);
      expect(api.calls.where((path) => path.contains('offset=1')).length, 2);
      await reveal(tester, find.text('已加载 2 / 2 条'));
      expect(find.text('已加载 2 / 2 条'), findsOneWidget);
      expect(find.text('2026-12-01'), findsOneWidget);
      expect(find.text('加载更多'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'batch classification and move use selected photo IDs and clear selection',
    (tester) async {
      final api = FakeAlbumApi();
      await openAlbum(tester, api);
      await reveal(tester, find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('批量分类'));
      await tester.tap(find.text('批量分类'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, '分类'), '生日');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(api.mutations.single['ids'], ['p1']);
      expect(api.category, '生日');
      await reveal(tester, find.text('已选 0 张'));
      expect(find.text('已选 0 张'), findsOneWidget);
      await reveal(tester, find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('移动到相册'));
      await tester.tap(find.text('移动到相册'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('旅行相册'));
      await tester.pumpAndSettle();
      expect(api.mutations.last['album_id'], 'album2');
      expect(api.mutations.last['ids'], ['p1']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'photo memory requires a review dialog and invalid calendar dates stay unsaved',
    (tester) async {
      final api = FakeAlbumApi();
      await openAlbum(tester, api);
      await reveal(tester, find.text('核对并存入记忆'));
      await tester.tap(find.text('核对并存入记忆'));
      await tester.pumpAndSettle();
      expect(api.mutations, isEmpty);
      await tester.enterText(find.widgetWithText(TextField, '记忆内容'), '妈妈喜欢海边');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(api.mutations.single, {
        'path': '/assets/p1/remember',
        'confirmed': true,
        'content': '妈妈喜欢海边',
      });
      await reveal(tester, find.text('编辑'));
      await tester.tap(find.text('编辑'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, '照片日期（YYYY-MM-DD，留空用上传日期）'),
        '2026-02-30',
      );
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(api.mutations.length, 1);
      await reveal(tester, find.text('请填写有效的照片日期，例如 2026-12-08'));
      expect(find.text('请填写有效的照片日期，例如 2026-12-08'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('album controls fit phone width at 1.8 system text scale', (
    tester,
  ) async {
    final api = FakeAlbumApi();
    await openAlbum(tester, api, largeText: true);
    await reveal(tester, find.byType(Checkbox));
    expect(tester.takeException(), isNull);
  });
}
