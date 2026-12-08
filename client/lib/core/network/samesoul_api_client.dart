import 'dart:async';
import 'dart:convert';
import '../agent/agent_runtime.dart';
import '../agent/http_post_stub.dart'
    if (dart.library.js_interop) '../agent/http_post_web.dart'
    if (dart.library.io) '../agent/http_post_io.dart';
import '../config/api_config.dart';
import '../state/app_state.dart';
import '../utils/phone_reminder_bridge.dart';
import 'http_get_stub.dart'
    if (dart.library.js_interop) 'http_get_web.dart'
    if (dart.library.io) 'http_get_io.dart';
import 'sse_post_stub.dart'
    if (dart.library.js_interop) 'sse_post_web.dart'
    if (dart.library.io) 'sse_post_io.dart';

/// Samesoul 3.0 生产 REST + SSE 流式 API 客户端（对接 Python FastAPI + LangGraph 后端）
class SamesoulApiClient {
  const SamesoulApiClient._();

  static Future<Map<String, dynamic>> fetchIntegrations(String baseUrl) async {
    final url = '${baseUrl.trim().replaceAll(RegExp(r'/+$'), '')}/v1/integrations';
    return jsonDecode(await getJsonCrossPlatform(url: url)) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> fetchCloudPcStatus(String base) async =>
      jsonDecode(await getJsonCrossPlatform(url: '${_trimmedBase(base)}/v1/cloud-pc/status')) as Map<String, dynamic>;

  static Future<Map<String, dynamic>> listCloudPcTasks(String base) async =>
      jsonDecode(await getJsonCrossPlatform(url: '${_trimmedBase(base)}/v1/cloud-pc/tasks?session_id=main')) as Map<String, dynamic>;

  static Future<Map<String, dynamic>> fetchCloudPcTask(String base, String id) async =>
      jsonDecode(await getJsonCrossPlatform(url: '${_trimmedBase(base)}/v1/cloud-pc/tasks/${Uri.encodeComponent(id)}')) as Map<String, dynamic>;

  static Future<Map<String, dynamic>> cancelCloudPcTask(String base, String id) async =>
      jsonDecode(await postJsonCrossPlatform(url: '${_trimmedBase(base)}/v1/cloud-pc/tasks/${Uri.encodeComponent(id)}/cancel', headers: const {'Content-Type': 'application/json'}, body: '{}')) as Map<String, dynamic>;

  static Future<Map<String, dynamic>> checkHealth(String baseUrl) async {
    final raw = await getJsonCrossPlatform(url: SamesoulApiConfig.health(baseUrl));
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> fetchBootstrap(String baseUrl) async {
    final raw = await getJsonCrossPlatform(url: SamesoulApiConfig.bootstrap(baseUrl));
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static String _trimmedBase(String baseUrl) => baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  static Future<Map<String, dynamic>> fetchMemoryNotes(String baseUrl) async {
    final raw = await getJsonCrossPlatform(url: '${_trimmedBase(baseUrl)}/v1/memory/notes');
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> createMemoryNote(
    String baseUrl, {
    required String folderId,
    required String folderName,
    required String title,
    required String content,
  }) async {
    final raw = await postJsonCrossPlatform(
      url: '${_trimmedBase(baseUrl)}/v1/memory/notes',
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'folder_id': folderId,
        'folder_name': folderName,
        'title': title,
        'content': content,
      }),
    );
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateMemoryNoteRemote(
    String baseUrl,
    String noteId, {
    String? title,
    String? content,
  }) async {
    final raw = await postJsonCrossPlatform(
      url: '${_trimmedBase(baseUrl)}/v1/memory/notes/${Uri.encodeComponent(noteId)}/update',
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'title': ?title, 'content': ?content}),
    );
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> deleteMemoryNoteRemote(String baseUrl, String noteId) async {
    final raw = await postJsonCrossPlatform(
      url: '${_trimmedBase(baseUrl)}/v1/memory/notes/${Uri.encodeComponent(noteId)}/delete',
      headers: const {'Content-Type': 'application/json'},
      body: '{}',
    );
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> clearChatMessagesRemote(
    String baseUrl, {
    String sessionId = 'main',
  }) async {
    final raw = await postJsonCrossPlatform(
      url: '${_trimmedBase(baseUrl)}/v1/chat/messages/clear?session_id=${Uri.encodeComponent(sessionId)}',
      headers: const {'Content-Type': 'application/json'},
      body: '{}',
    );
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static AgentTurnTrace parseTraceMap(
    Map<String, dynamic> traceMap, {
    String fallbackInstruction = '',
  }) {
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
    return AgentTurnTrace(
      engineMode: (traceMap['engine_mode'] ?? 'FastAPI + LangGraph').toString(),
      checkpointId: traceMap['checkpoint_id']?.toString(),
      checkpointerBackend: traceMap['checkpointer_backend']?.toString(),
      userInstruction: (traceMap['user_instruction'] ?? fallbackInstruction).toString(),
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
  }

  static String _skillsUrl(String baseUrl, [String suffix = '']) =>
      '${baseUrl.trim().replaceAll(RegExp(r'/+$'), '')}/v1/skills$suffix';

  static String integrationError(Object error) {
    final text = error.toString();
    final start = text.indexOf('{');
    if (start >= 0) {
      try {
        final detail =
            (jsonDecode(text.substring(start))
                as Map<String, dynamic>)['detail'];
        if (detail is String) return detail;
        if (detail is List) return '请检查技能标识、名称、描述和工作流的填写格式';
      } catch (_) {}
    }
    return '无法保存或读取技能，请检查后端连接后重试';
  }

  static Future<Map<String, dynamic>> fetchSkills(String baseUrl) async =>
      jsonDecode(await getJsonCrossPlatform(url: _skillsUrl(baseUrl)))
          as Map<String, dynamic>;

  static Future<Map<String, dynamic>> fetchSkillDetail(
    String baseUrl,
    String slug,
  ) async =>
      jsonDecode(
            await getJsonCrossPlatform(
              url: _skillsUrl(baseUrl, '/${Uri.encodeComponent(slug)}'),
            ),
          )
          as Map<String, dynamic>;

  static Future<Map<String, dynamic>> _skillPost(
    String baseUrl,
    String suffix,
    Map<String, dynamic> body,
  ) async =>
      jsonDecode(
            await postJsonCrossPlatform(
              url: _skillsUrl(baseUrl, suffix),
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode(body),
            ),
          )
          as Map<String, dynamic>;

  static Future<Map<String, dynamic>> createSkill(
    String baseUrl, {
    required String name,
    required String title,
    required String description,
    required String instructions,
  }) => _skillPost(baseUrl, '', {
    'name': name,
    'title': title,
    'description': description,
    'instructions': instructions,
  });

  static Future<Map<String, dynamic>> importSkill(
    String baseUrl,
    String markdown,
  ) => _skillPost(baseUrl, '/import', {'markdown': markdown});

  static Future<Map<String, dynamic>> setSkillAuthorized(
    String baseUrl,
    String slug,
    bool authorized,
  ) => _skillPost(baseUrl, '/${Uri.encodeComponent(slug)}/state', {
    'authorized': authorized,
  });

  static Future<Map<String, dynamic>> verifyConnector(
    String baseUrl,
    String id,
  ) async {
    final raw = await postJsonCrossPlatform(
      url: SamesoulApiConfig.verifyConnector(baseUrl, id),
      headers: const {'Content-Type': 'application/json'},
      body: '{}',
    );
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> fetchCheckpoints(String baseUrl, String sessionId) async {
    final raw = await getJsonCrossPlatform(url: SamesoulApiConfig.checkpoints(baseUrl, sessionId));
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Map<String, dynamic> _buildTurnPayload({
    required SamesoulAppState state,
    required String userText,
    required bool isSideChat,
    String? quotedTitle,
    String? quotedEmoji,
    String? quotedContext,
  }) {
    return <String, dynamic>{
      'session_id': isSideChat ? 'side' : 'main',
      'user_text': userText,
      'is_side_chat': isSideChat,
      'disabled_skill_ids': [
        for (final skill in state.skillsMarket)
          if (!skill.authorized) skill.slug,
      ],
      'quoted_title': ?quotedTitle,
      'quoted_emoji': ?quotedEmoji,
      'quoted_context': ?quotedContext,
      if (state.llmApiKey.trim().isNotEmpty) ...{
        'llm_base_url': state.llmBaseUrl.trim(),
        'llm_model': state.llmModelName.trim(),
        'llm_api_key': state.llmApiKey.trim(),
      },
    };
  }

  static AgentTurnResult _parseDonePayload(
    SamesoulAppState state,
    Map<String, dynamic> data,
    String fallbackInstruction,
  ) {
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
      genMedia = GeneratedMediaItem.fromJson(m);
      state.generatedMediaItems.insert(0, genMedia);
      if (genMedia.isPendingTask && genMedia.taskId != null) {
        state.startVideoTaskPolling(genMedia);
      }
    }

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
      if (st['auto_sync_phone'] == true) {
        final phoneItem = PhoneReminderItem(
          taskId: (st['id'] ?? 'st_phone').toString(),
          title: (st['raw_title'] ?? st['title'] ?? '日程提醒').toString(),
          fireDate: (st['fire_date'] ?? '2026-12-04').toString(),
          hour: (st['hour'] as num?)?.toInt() ?? 9,
          minute: (st['minute'] as num?)?.toInt() ?? 0,
          repeatRule: (st['repeat_rule'] ?? 'NONE').toString(),
          isAlarm: st['is_alarm'] != false,
        );
        unawaited(PhoneReminderBridge.autoSyncIfNativeMobile(phoneItem));
      }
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
      checkpointId: traceMap['checkpoint_id']?.toString(),
      checkpointerBackend: traceMap['checkpointer_backend']?.toString(),
      userInstruction: (traceMap['user_instruction'] ?? fallbackInstruction).toString(),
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

    final rawBadges = (data['source_badges'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .where((s) => s.isNotEmpty)
        .toList();

    return AgentTurnResult(
      replyText: (data['reply_text'] ?? '').toString(),
      tag: (data['tag'] ?? 'FastAPI + LangGraph').toString(),
      trace: trace,
      richWidgetType: data['rich_widget_type']?.toString(),
      actionLabel: data['action_label']?.toString(),
      actionRoute: data['action_route']?.toString(),
      generatedMedia: genMedia,
      leadBubbleText: data['lead_bubble_text']?.toString(),
      sourceBadges: rawBadges,
      followUpBubbleText: data['follow_up_bubble_text']?.toString(),
      userReactionEmoji: data['user_reaction_emoji']?.toString(),
    );
  }

  /// SSE 逐字流式调用 `POST /v1/chat/stream`，实时回调前置动作气泡、阶段状态与每个 token 片段
  static Future<AgentTurnResult> streamRemoteTurn({
    required SamesoulAppState state,
    required String userText,
    required bool isSideChat,
    String? quotedTitle,
    String? quotedEmoji,
    String? quotedContext,
    void Function(String leadText)? onLeadBubble,
    void Function(String stageLabel)? onStage,
    void Function(String delta)? onTokenDelta,
  }) async {
    final payload = _buildTurnPayload(
      state: state,
      userText: userText,
      isSideChat: isSideChat,
      quotedTitle: quotedTitle,
      quotedEmoji: quotedEmoji,
      quotedContext: quotedContext,
    );

    Map<String, dynamic>? doneJson;
    await for (final frame in postSseStreamCrossPlatform(
      url: SamesoulApiConfig.chatStream(state.backendBaseUrl),
      headers: const {'Content-Type': 'application/json', 'Accept': 'text/event-stream'},
      body: jsonEncode(payload),
    )) {
      if (frame.event == 'lead_bubble') {
        final obj = jsonDecode(frame.data) as Map<String, dynamic>;
        final lead = (obj['text'] ?? '').toString();
        if (lead.isNotEmpty) onLeadBubble?.call(lead);
      } else if (frame.event == 'stage') {
        final obj = jsonDecode(frame.data) as Map<String, dynamic>;
        onStage?.call((obj['label'] ?? '').toString());
      } else if (frame.event == 'tool') {
        final obj = jsonDecode(frame.data) as Map<String, dynamic>;
        onStage?.call('🔧 ${obj['tool_name']} · ${obj['result_summary']}');
      } else if (frame.event == 'token') {
        final obj = jsonDecode(frame.data) as Map<String, dynamic>;
        final delta = (obj['delta'] ?? '').toString();
        if (delta.isNotEmpty) onTokenDelta?.call(delta);
      } else if (frame.event == 'done') {
        doneJson = jsonDecode(frame.data) as Map<String, dynamic>;
      }
    }

    if (doneJson == null) {
      throw Exception('SSE 流结束但未收到 done 帧');
    }
    return _parseDonePayload(state, doneJson, userText);
  }

  static Future<AgentTurnResult> executeRemoteTurn({
    required SamesoulAppState state,
    required String userText,
    required bool isSideChat,
    String? quotedTitle,
    String? quotedEmoji,
    String? quotedContext,
  }) async {
    final payload = _buildTurnPayload(
      state: state,
      userText: userText,
      isSideChat: isSideChat,
      quotedTitle: quotedTitle,
      quotedEmoji: quotedEmoji,
      quotedContext: quotedContext,
    );

    final raw = await postJsonCrossPlatform(
      url: SamesoulApiConfig.chatTurn(state.backendBaseUrl),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return _parseDonePayload(state, data, userText);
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

  /// 直接调用 `POST /v1/videos/tasks` 创建 Seedance 2.5 全模态生视频异步任务
  static Future<Map<String, dynamic>> createVideoTask({
    required String baseUrl,
    required Map<String, dynamic> body,
  }) async {
    final raw = await postJsonCrossPlatform(
      url: SamesoulApiConfig.videoTasks(baseUrl),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  /// 轮询查询单个 Seedance 视频生成任务状态 `GET /v1/videos/tasks/{taskId}`
  static Future<Map<String, dynamic>> fetchVideoTask({
    required String baseUrl,
    required String taskId,
  }) async {
    final raw = await getJsonCrossPlatform(
      url: SamesoulApiConfig.videoTaskDetail(baseUrl, taskId),
    );
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  /// 取消仍在排队的视频任务，并读取服务商确认的最终状态。
  static Future<Map<String, dynamic>> cancelVideoTask({
    required String baseUrl,
    required String taskId,
  }) async {
    final raw = await postJsonCrossPlatform(
      url: '${SamesoulApiConfig.videoTaskDetail(baseUrl, taskId)}/cancel',
      headers: const {'Content-Type': 'application/json'},
      body: '{}',
    );
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  /// 基于成功样片生成正式视频。
  static Future<Map<String, dynamic>> promoteDraftVideo({
    required String baseUrl,
    required String taskId,
    String resolution = '720p',
    String outputFormat = 'mp4',
  }) async {
    final raw = await postJsonCrossPlatform(
      url: SamesoulApiConfig.promoteDraftVideo(baseUrl, taskId),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'resolution': resolution,
        'output_format': outputFormat,
        'watermark': false,
      }),
    );
    return jsonDecode(raw) as Map<String, dynamic>;
  }
}
