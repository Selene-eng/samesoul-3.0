import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/app_state.dart';

export 'backend_gateway_provider.dart';
export 'chat_session_provider.dart';
export 'me_and_mall_provider.dart';
export 'memory_and_media_provider.dart';
export 'navigation_provider.dart';
export 'work_and_sentinel_provider.dart';

/// 根状态容器（供 6 大分模块 Riverpod Notifier / Provider 按域切片订阅与写入，消除全量重绘）
final samesoulRootStateProvider = ChangeNotifierProvider<SamesoulAppState>((ref) {
  return SamesoulAppState();
});
