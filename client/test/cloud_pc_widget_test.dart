import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:samesoul_3_0/core/state/app_state.dart';
import 'package:samesoul_3_0/features/chat/chat_screens.dart';

void main() {
  testWidgets('chat bubble renders real task descriptor as a visible card', (
    tester,
  ) async {
    final state = SamesoulAppState(autoSync: false);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      SamesoulScope(
        notifier: state,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ChatBubbleItem(
                msg: ChatMessage(
                  isUser: false,
                  text: 'Linux 任务已提交',
                  richWidgetType: 'cloud_pc_task:pc_test',
                ),
                theme: state.homeTheme,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Linux 任务 ·'), findsOneWidget);
    expect(find.byTooltip('刷新任务'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
