import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:samesoul_3_0/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:samesoul_3_0/core/providers/samesoul_providers.dart';
import 'package:samesoul_3_0/core/state/app_state.dart';

void main() {
  testWidgets('Samesoul 3.0 Today-aligned 5-tab floating dock, task templates, memory folders, and intimacy hub', (tester) async {
    tester.view.physicalSize = const Size(428, 926);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 首页形象有持续呼吸动画，使用固定帧推进，避免 pumpAndSettle 永久等待。
    Future<void> render() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
    }
    await tester.pumpWidget(ProviderScope(
      overrides: [samesoulRootStateProvider.overrideWith((ref) => SamesoulAppState(autoSync: false)..todayPrimaryView = 1)],
      child: const Samesoul3App(),
    ));
    await render();

    // 验证底部五栏导航（聊天 · 今日 · 任务 · 记忆 · 小同）与新消息悬浮胶囊
    expect(find.text('聊天'), findsWidgets);
    expect(find.text('今日'), findsWidgets);
    expect(find.text('任务'), findsWidgets);
    expect(find.text('记忆'), findsWidgets);
    expect(find.text('小同'), findsWidgets);
    expect(find.text('新消息'), findsOneWidget);

    // 切换至「今日」页，验证早晚间简报编辑页（每天 08:15 / 每天 22:20 + 设置内容偏好）
    await tester.tap(find.text('今日').last);
    await render();
    expect(find.text('编辑简报 ›'), findsOneWidget);
    await tester.tap(find.text('编辑简报 ›'));
    await render();
    expect(find.text('早间简报'), findsOneWidget);
    expect(find.text('晚间简报'), findsOneWidget);
    expect(find.text('每天 08:15'), findsOneWidget);
    expect(find.text('每天 22:20'), findsOneWidget);
    expect(find.text('设置内容偏好'), findsNWidgets(2));
    await tester.pageBack();
    await render();

    // 切换至「任务」页，验证 10 大类个人任务模板库与定时切换
    await tester.tap(find.text('任务').last);
    await render();
    expect(find.text('试试这些任务'), findsOneWidget);
    expect(find.text('先看今天的优先清单'), findsOneWidget);
    await tester.tap(find.text('🕒 定时'));
    await render();
    expect(find.text('为你推荐'), findsOneWidget);

    // 切换至「记忆」页，验证 Today 模块 + 低保真 4 子栏
    await tester.tap(find.text('记忆').last);
    await render();
    expect(find.text('我的档案'), findsOneWidget);
    expect(find.text('随身记录'), findsOneWidget);
    expect(find.text('日记报告'), findsOneWidget);
    expect(find.text('资料库'), findsOneWidget);
    expect(find.text('我对小周的了解'), findsOneWidget);
    await tester.drag(find.text('我对小周的了解'), const Offset(0, -420));
    await render();
    expect(find.text('关于小周与人物页'), findsOneWidget);

    // 切换至「小同」主页，验证家庭空间、官方硬件商城、连接应用、连接聊天工具与能力中心入口
    await tester.tap(find.text('小同').last);
    await render();
    expect(find.text('家庭空间'), findsOneWidget);
    expect(find.text('官方硬件商城'), findsOneWidget);
    expect(find.text('连接应用'), findsOneWidget);
    expect(find.text('连接聊天工具'), findsOneWidget);
    expect(find.text('专家 · 技能 · 连接器'), findsOneWidget);
  });
}
