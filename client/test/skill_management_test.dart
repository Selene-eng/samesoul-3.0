import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:samesoul_3_0/core/state/app_state.dart';

void main() {
  late HttpServer server;
  late StreamSubscription<HttpRequest> subscription;
  late Map<String, dynamic> skill;
  late bool fail;
  late int stateWrites;
  Completer<void>? catalogStarted;
  Completer<void>? releaseCatalog;

  setUp(() async {
    skill = {
      'id': 'weekly-review',
      'name': 'weekly-review',
      'description': '每周复盘',
      'source': {'title': '每周复盘', 'origin': 'user'},
      'authorized': true,
    };
    fail = false;
    stateWrites = 0;
    catalogStarted = null;
    releaseCatalog = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    subscription = server.listen((request) async {
      final body = await request
          .cast<List<int>>()
          .transform(utf8.decoder)
          .join();
      request.response.headers.contentType = ContentType.json;
      Map<String, dynamic> result;
      if (fail) {
        request.response.statusCode = 503;
        result = {'detail': '技能保存失败，请检查服务端存储空间和目录权限'};
      } else if (request.uri.path.endsWith('/state')) {
        stateWrites++;
        skill['authorized'] = (jsonDecode(body) as Map)['authorized'];
        result = {'skill': skill};
      } else if (request.uri.path == '/v1/skills' && request.method == 'POST') {
        request.response.statusCode = 409;
        result = {'detail': '此技能标识已存在，请换一个标识'};
      } else if (request.uri.path == '/v1/skills') {
        // 保存请求开始时的快照，模拟响应途中用户又改变开关。
        result = {
          'skills': [Map<String, dynamic>.from(skill)],
        };
        catalogStarted?.complete();
        if (releaseCatalog != null) await releaseCatalog!.future;
      } else {
        result = {};
      }
      request.response.write(jsonEncode(result));
      await request.response.close();
    });
  });

  tearDown(() async {
    await subscription.cancel();
    await server.close(force: true);
  });

  SamesoulAppState state() {
    final value = SamesoulAppState(autoSync: false);
    value.backendBaseUrl = 'http://127.0.0.1:${server.port}';
    addTearDown(value.dispose);
    return value;
  }

  test('skill switch is restored from the server after reopening', () async {
    final first = state();
    expect(first.skillsMarket, isEmpty);
    await first.refreshSkills();
    expect(first.skillsMarket.single.authorized, isTrue);
    expect(
      await first.toggleSkillAuthorized('runtime_weekly-review'),
      contains('已停用'),
    );
    expect(first.skillsMarket.single.authorized, isFalse);
    final reopened = state();
    await reopened.refreshSkills();
    expect(reopened.skillsMarket.single.authorized, isFalse);
    expect(stateWrites, 1);
  });

  test(
    'failed saves preserve switch state and do not create phantom skills',
    () async {
      final app = state();
      await app.refreshSkills();
      await expectLater(
        app.addNewSkill(
          slug: 'weekly-review',
          title: '重复',
          desc: '重复',
          instructions: '重复',
        ),
        throwsA(anything),
      );
      expect(app.skillsMarket.length, 1);
      fail = true;
      expect(
        await app.toggleSkillAuthorized('runtime_weekly-review'),
        contains('技能保存失败'),
      );
      expect(app.skillsMarket.single.authorized, isTrue);
      expect(app.isSkillSaving('runtime_weekly-review'), isFalse);
      expect(stateWrites, 0);
    },
  );

  test('late catalog response cannot undo a confirmed switch change', () async {
    final app = state();
    await app.refreshSkills();
    catalogStarted = Completer<void>();
    releaseCatalog = Completer<void>();
    final refreshing = app.refreshSkills();
    await catalogStarted!.future;
    await app.toggleSkillAuthorized('runtime_weekly-review');
    releaseCatalog!.complete();
    await refreshing;
    expect(app.skillsMarket.single.authorized, isFalse);
    expect(app.skillsLoading, isFalse);
  });
}
