import 'dart:convert';
import '../agent/agent_runtime.dart';
import '../agent/http_post_stub.dart'
    if (dart.library.js_interop) '../agent/http_post_web.dart'
    if (dart.library.io) '../agent/http_post_io.dart';
import '../config/api_config.dart';
import '../state/app_state.dart';
import 'http_get_stub.dart'
    if (dart.library.js_interop) 'http_get_web.dart'
    if (dart.library.io) 'http_get_io.dart';

/// Samesoul 3.0 生产 REST API 客户端（对接 Python FastAPI + LangGraph 后端）
class SamesoulApiClient {
  const SamesoulApiClient._();

  static Future<Map<String, dynamic>> checkHealth(String baseUrl) async {
    final raw = await getJsonCrossPlatform(url: SamesoulApiConfig.health(baseUrl));
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> fetchBootstrap(String baseUrl) async {
    final raw = await getJsonCrossPlatform(url: SamesoulApiConfig.bootstrap(baseUrl));
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<AgentTurnResult> executeRemoteTurn({
    required SamesoulAppState state,
    required String userText,
    required bool isSideChat,
    String? quotedTitle,
    String? quotedEmoji,
    String? quotedContext,
  }) async {
    final payload = <String, dynamic>{
      'session_id': isSideChat ? 'side' : 'main',
      'user_text': userText,
      'is_side_chat': isSideChat,
      'quoted_title': ?quotedTitle,
      'quoted_emoji': ?quotedEmoji,
      'quoted_context': ?quotedContext,
      if (state.llmApiKey.trim().isNotEmpty) ...{
        'llm_base_url': state.llmBaseUrl.trim(),
        'llm_model': state.llmModelName.trim(),
        'llm_api_key': state.llmApiKey.trim(),
      },
    };

    final raw = await postJsonCrossPlatform(
      url: SamesoulApiConfig.chatTurn(state.backendBaseUrl),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final traceMap = data['trace'] as Map<String, dynamic>;
    final rawLogs = (traceMap['tool_calls'] as List<dynamic>? ?? const []);

    final toolLogs = [
      for (final item in rawLogs)
        AgentToolCallLog(
          toolName: ((item as Map<String, dynamic>)['tool_name'] ?? '').toString(),
          argumentsJson: (item['arguments_json'] ?? '{}').toString(),
          resultSummary: (item['result_summary'] ?? '').toString(),
          scopeLock: (item['scope_lock'] ?? '').toString(),
        ),
    ];

    GeneratedMediaItem? genMedia;
    if (data['generated_media'] is Map<String, dynamic>) {
      final m = data['generated_media'] as Map<String, dynamic>;
      genMedia = GeneratedMediaItem(
        id: (m['id'] ?? '').toString(),
        isVideo: m['is_video'] == true,
        title: (m['title'] ?? '').toString(),
        prompt: (m['prompt'] ?? '').toString(),
        artPreset: (m['art_preset'] ?? 'cute_trio').toString(),
        createdTime: (m['created_time'] ?? '刚刚 · 后端生成').toString(),
        durationSeconds: (m['duration_seconds'] as num?)?.toInt() ?? 6,
        networkUrl: m['network_url']?.toString(),
      );
      state.generatedMediaItems.insert(0, genMedia);
    }

    // 同步服务端 LangGraph 执行产生的状态增量回客户端内存态
    final deltas = data['state_deltas'] as Map<String, dynamic>? ?? const {};
    final updatedTitle = data['updated_preferred_title']?.toString();
    if (updatedTitle != null && updatedTitle.isNotEmpty) {
      state.userPreferredTitle = updatedTitle;
    }
    if (deltas['new_approval'] is Map<String, dynamic>) {
      final ap = deltas['new_approval'] as Map<String, dynamic>;
      state.approvals.insert(
        0,
        ApprovalItem(
          id: (ap['id'] ?? 'ap_remote').toString(),
          title: (ap['title'] ?? '').toString(),
          source: (ap['source'] ?? 'FastAPI + LangGraph Sentinel').toString(),
          gateTag: (ap['gate_tag'] ?? '对外动作门禁 · 等你点头').toString(),
          draftPreview: ap['draft_preview']?.toString(),
        ),
      );
    }
    if (deltas['new_scheduled_task'] is Map<String, dynamic>) {
      final st = deltas['new_scheduled_task'] as Map<String, dynamic>;
      state.addSandboxWatchTask((st['title'] ?? '服务端定时任务').toString());
    }
    if (deltas['new_for_you'] is Map<String, dynamic>) {
      final fy = deltas['new_for_you'] as Map<String, dynamic>;
      state.addDynamicForYouRecommendation(
        emoji: (fy['emoji'] ?? '🧭').toString(),
        title: (fy['title'] ?? '新推荐').toString(),
        body: (fy['body'] ?? '').toString(),
        ctaLabel: (fy['cta_label'] ?? '展开详情').toString(),
        ctaDraftPrompt: (fy['cta_label'] ?? '展开详情').toString(),
        inlineTags: (fy['tags'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      );
    }
    if (deltas['new_promise'] is Map<String, dynamic>) {
      final pr = deltas['new_promise'] as Map<String, dynamic>;
      state.promises.insert(
        0,
        PromiseItem(
          id: (pr['id'] ?? 'pr_remote').toString(),
          title: (pr['title'] ?? '').toString(),
          subtitle: (pr['subtitle'] ?? '来自 FastAPI 后端同步').toString(),
          isMine: true,
        ),
      );
    }

    final trace = AgentTurnTrace(
      engineMode: (traceMap['engine_mode'] ?? 'FastAPI + LangGraph').toString(),
      userInstruction: (traceMap['user_instruction'] ?? userText).toString(),
      historyTurnCount: (traceMap['history_turn_count'] as num?)?.toInt() ?? 0,
      historyPreview: (traceMap['history_preview'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      injectedTools: (traceMap['injected_tools'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      recalledContextItems: (traceMap['recalled_context_items'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      activePreferenceMemory: (traceMap['active_preference_memory'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      toolCalls: toolLogs,
      taskResultSummary: traceMap['task_result_summary']?.toString(),
      followUpSuggestions: (traceMap['follow_up_suggestions'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
      assembledPayloadPreview: (traceMap['assembled_payload_preview'] ?? '{}').toString(),
    );

    return AgentTurnResult(
      replyText: (data['reply_text'] ?? '').toString(),
      tag: (data['tag'] ?? 'FastAPI + LangGraph').toString(),
      trace: trace,
      richWidgetType: data['rich_widget_type']?.toString(),
      actionLabel: data['action_label']?.toString(),
      actionRoute: data['action_route']?.toString(),
      generatedMedia: genMedia,
      followUpBubbleText: data['follow_up_bubble_text']?.toString(),
      userReactionEmoji: data['user_reaction_emoji']?.toString(),
    );
  }

  static Future<void> syncApprovalResolution({
    required String baseUrl,
    required String approvalId,
    required bool approved,
  }) async {
    try {
      await postJsonCrossPlatform(
        url: SamesoulApiConfig.resolveApproval(baseUrl, approvalId),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'approved': approved}),
      );
    } catch (_) {}
  }

  static Future<void> syncForYouFeedback({
    required String baseUrl,
    required String itemId,
    required bool isLike,
  }) async {
    try {
      await postJsonCrossPlatform(
        url: SamesoulApiConfig.forYouFeedback(baseUrl, itemId),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'is_like': isLike}),
      );
    } catch (_) {}
  }
}
