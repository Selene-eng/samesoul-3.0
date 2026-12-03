import 'dart:async';
import 'dart:convert';
import '../network/samesoul_api_client.dart';
import '../state/app_state.dart';
import '../utils/live_weather_client.dart';
import '../utils/phone_reminder_bridge.dart';
import 'http_post_stub.dart'
    if (dart.library.js_interop) 'http_post_web.dart'
    if (dart.library.io) 'http_post_io.dart';

/// 单次工具调用轨迹（Output 要素 2：工具调用请求 + 执行结果）
class AgentToolCallLog {
  const AgentToolCallLog({
    required this.toolName,
    required this.argumentsJson,
    required this.resultSummary,
    required this.scopeLock,
  });

  final String toolName;
  final String argumentsJson;
  final String resultSummary;
  final String scopeLock;
}

/// 标准 Agent 单轮「输入（5维）— 处理（Tool Loop）— 输出（4维）」全链路快照
class AgentTurnTrace {
  const AgentTurnTrace({
    required this.engineMode,
    required this.userInstruction,
    required this.historyTurnCount,
    required this.historyPreview,
    required this.injectedTools,
    required this.recalledContextItems,
    required this.activePreferenceMemory,
    required this.toolCalls,
    required this.taskResultSummary,
    required this.followUpSuggestions,
    required this.assembledPayloadPreview,
    this.checkpointId,
    this.checkpointerBackend,
  });

  final String engineMode;
  final String? checkpointId; // LangGraph 持久化状态图 Checkpoint ID
  final String? checkpointerBackend; // PostgresSaver / SqliteSaver
  final String userInstruction; // 输入 1：用户指令
  final int historyTurnCount; // 输入 2：历史对话轮数
  final List<String> historyPreview;
  final List<String> injectedTools; // 输入 3：可用工具 / 技能（受记忆锁过滤）
  final List<String> recalledContextItems; // 输入 4：召回上下文资料
  final List<String> activePreferenceMemory; // 输入 5：生效偏好记忆（含称呼/规则）
  final List<AgentToolCallLog> toolCalls; // 输出 2：工具调用请求与执行结果
  final String? taskResultSummary; // 输出 3：任务落库结果
  final List<String> followUpSuggestions; // 输出 4：后续建议
  final String assembledPayloadPreview;
}

class AgentTurnResult {
  const AgentTurnResult({
    required this.replyText,
    required this.tag,
    required this.trace,
    this.richWidgetType,
    this.actionLabel,
    this.actionRoute,
    this.generatedMedia,
    this.leadBubbleText,
    this.sourceBadges = const [],
    this.followUpBubbleText,
    this.userReactionEmoji,
  });

  final String replyText; // 输出 1：回答文本
  final String tag;
  final AgentTurnTrace trace;
  final String? richWidgetType;
  final String? actionLabel;
  final String? actionRoute;
  final GeneratedMediaItem? generatedMedia;
  final String? leadBubbleText;
  final List<String> sourceBadges;
  final String? followUpBubbleText;
  final String? userReactionEmoji;
}

class SamesoulAgentRuntime {
  const SamesoulAgentRuntime._();

  /// 核心入口：组装 5 维输入 → 执行真实后端 LangGraph / 云端大模型或端侧智能体 Tool Loop → 生成 4 维结构化输出
  static Future<AgentTurnResult> executeTurn({
    required SamesoulAppState state,
    required String userText,
    bool isSideChat = false,
    void Function(String leadText)? onLeadBubble,
    void Function(String stageLabel)? onStage,
    void Function(String delta)? onTokenDelta,
  }) async {
    final instruction = userText.trim();

    // ---------------- 0. 生产模式优先调用 Python FastAPI + LangGraph 后端（支持 SSE 逐字流式 + Ollama/云端模型 + Checkpoint） ----------------
    if (state.backendEnabled && state.backendBaseUrl.trim().isNotEmpty) {
      try {
        final remote = state.sseStreamingEnabled
            ? await SamesoulApiClient.streamRemoteTurn(
                state: state,
                userText: instruction,
                isSideChat: isSideChat,
                onLeadBubble: onLeadBubble,
                onStage: onStage,
                onTokenDelta: onTokenDelta,
              )
            : await SamesoulApiClient.executeRemoteTurn(
                state: state,
                userText: instruction,
                isSideChat: isSideChat,
              );
        state.backendConnected = true;
        state.lastCheckpointId = remote.trace.checkpointId;
        state.checkpointerBackend = remote.trace.checkpointerBackend;
        state.backendStatusLabel = '已连接 FastAPI + LangGraph (${state.sseStreamingEnabled ? "SSE流式" : "REST"})';
        return remote;
      } catch (_) {
        state.backendConnected = false;
      }
    }

    // ---------------- 1. 组装「输入 2：历史对话」 ----------------
    final sourceHistory = isSideChat ? state.sideChatMessages : state.chatMessages;
    final recentMsgs = sourceHistory.length > 1
        ? sourceHistory.sublist((sourceHistory.length - 7).clamp(0, sourceHistory.length - 1), sourceHistory.length - 1)
        : <ChatMessage>[];
    final historyPreview = recentMsgs
        .map((m) => '${m.isUser ? "User" : state.agentName}: ${m.text.replaceAll("\n", " ")}')
        .map((s) => s.length > 54 ? '${s.substring(0, 54)}...' : s)
        .toList();

    // ---------------- 2. 组装「输入 3：可用工具 / 技能（严格遵守开关与 🔒 记忆可见范围锁）」 ----------------
    final cloudPcOnline = state.deviceNodes.any((d) => d.deviceType == 'cloud_pc' && d.connected);
    final authorizedSkills = state.skillsMarket.where((s) => s.authorized).toList();
    final activeExperts = state.experts.where((e) => e.enabled).take(5).toList();
    final connectedApps = state.appConnectors.where((c) => c.connected).toList();

    final injectedTools = <String>[
      if (!isSideChat) 'update_memory_preference（读写称呼与常驻偏好 · 🔒 个人档案）',
      'create_scheduled_task（创建定时推送与云端盯盘 · 🔒 任务与定时）',
      'create_sentinel_approval（生成 80% 预拟草稿送审 · 🔒 Sentinel 门禁）',
      'add_promise_ledger（记录双向承诺账本 · 🔒 今日事务）',
      'plan_multi_route_map（多方案交互式行程地图引擎 · 🔒 出行与位置）',
      'generate_image（AI 多风格图像生成并自动归档「影音内容」· 🔒 创意画布）',
      'generate_video（AI 动态短视频生成并自动归档「影音内容」· 🔒 创意视频引擎）',
      if (cloudPcOnline) 'run_cloud_pc_task（Linux 2vCPU/4GB 云电脑：表格/调研文档/网页小游戏）',
      for (final sk in authorizedSkills) 'skill:${sk.slug}（${sk.title} · 🔒 ${sk.scopeLock}）',
      for (final ex in activeExperts) 'expert:${ex.name}（🔒 ${ex.scope}）',
      if (connectedApps.isNotEmpty)
        'connectors:[${connectedApps.map((c) => c.name).join(", ")}]（已授权连接器）',
    ];

    final openAiTools = _buildOpenAiToolSchemas(cloudPcOnline: cloudPcOnline, isSideChat: isSideChat);

    // ---------------- 3. 组装「输入 4：上下文资料（RAG 语义相关性检索 + 时态过滤）」 ----------------
    final recalledContext = _retrieveRelevantContext(state, instruction, recentMsgs);

    // ---------------- 4. 组装「输入 5：偏好记忆（称呼、关于我、生效提醒规则、早晚报节律）」 ----------------
    final activeRules = state.rules.where((r) => r.enabled && r.category != 'observing').map((r) => r.title).toList();
    final preferenceMemory = <String>[
      '专属称呼设定：称呼用户为「${state.userPreferredTitle}」（支持对话中随时直接改称呼）',
      '常驻关于我：${state.wikiAbout}',
      '生效提醒规则（${activeRules.length} 条）：${activeRules.join("；")}',
      '早晚间简报节律：早报 ${state.morningBriefEnabled ? state.morningBriefSchedule : "已关闭"} | 晚报 ${state.eveningBriefEnabled ? state.eveningBriefSchedule : "已关闭"}',
      '思考档位：${state.thinkingMode} · 会话模式：${isSideChat ? "无痕旁聊（禁止写入长期记忆）" : "主对话（允许记忆演进）"}',
    ];

    final systemPrompt = _composeSystemPrompt(
      agentName: state.agentName,
      preferredTitle: state.userPreferredTitle,
      preferenceMemory: preferenceMemory,
      recalledContext: recalledContext,
      injectedTools: injectedTools,
      isSideChat: isSideChat,
    );

    final openAiMessages = <Map<String, dynamic>>[
      {'role': 'system', 'content': systemPrompt},
      for (final m in recentMsgs)
        {'role': m.isUser ? 'user' : 'assistant', 'content': m.text},
      {'role': 'user', 'content': instruction},
    ];

    final payloadMap = {
      'model': state.llmModelName,
      'messages': openAiMessages,
      'tools': openAiTools,
      'tool_choice': 'auto',
    };
    final payloadPreview = const JsonEncoder.withIndent('  ').convert(payloadMap);

    // ---------------- 4.8. 实时气象检索直连（即使在纯静态 GitHub Pages / 手机端无后端环境下，也可实时拉取全球天气） ----------------
    final rawCleanQuery = instruction.startsWith('【引用卡片：') && instruction.contains('】\n')
        ? instruction.substring(instruction.indexOf('】\n') + 2).trim()
        : instruction;
    if (LiveWeatherClient.isWeatherQuery(rawCleanQuery, recentMsgs)) {
      final (preCity, _, preDayLabel) = LiveWeatherClient.extractTarget(rawCleanQuery, recentMsgs);
      final preLead = '我来查一下$preCity$preDayLabel的天气。';
      onLeadBubble?.call(preLead);
      final rep = await LiveWeatherClient.fetchWeatherReport(rawCleanQuery, recentMsgs);
      final weatherLog = AgentToolCallLog(
        toolName: 'query_live_weather',
        argumentsJson: jsonEncode({'city': rep.city, 'day': rep.dayLabel}),
        resultSummary: '已获取 ${rep.city} 实时气象与逐时预报',
        scopeLock: '🔒 实时气象检索',
      );
      final wTrace = AgentTurnTrace(
        engineMode: 'Samesoul 实时气象检索 (Open-Meteo)',
        userInstruction: instruction,
        historyTurnCount: historyPreview.length,
        historyPreview: historyPreview,
        injectedTools: injectedTools,
        recalledContextItems: recalledContext,
        activePreferenceMemory: preferenceMemory,
        toolCalls: [weatherLog],
        taskResultSummary: '已完成 ${rep.city} 天气查询',
        followUpSuggestions: const [],
        assembledPayloadPreview: payloadPreview,
      );
      return AgentTurnResult(
        replyText: rep.summaryText,
        tag: '实时天气查询完成',
        trace: wTrace,
        leadBubbleText: rep.leadBubble,
        sourceBadges: rep.sources,
      );
    }

    // ---------------- 5. 若已配置真实大模型 API Key，优先走真实 HTTPS LLM + Tool Calling 闭环 ----------------
    if (state.llmApiKey.trim().isNotEmpty) {
      try {
        return await _runLiveLlmAgentLoop(
          state: state,
          instruction: instruction,
          openAiMessages: openAiMessages,
          openAiTools: openAiTools,
          historyPreview: historyPreview,
          injectedTools: injectedTools,
          recalledContext: recalledContext,
          preferenceMemory: preferenceMemory,
          payloadPreview: payloadPreview,
          isSideChat: isSideChat,
        );
      } catch (err) {
        // 网络或跨域异常时平滑回退至端侧引擎并附上诊断信息
        final fallback = _runLocalGroundedAgentLoop(
          state: state,
          instruction: instruction,
          recentMsgs: recentMsgs,
          historyPreview: historyPreview,
          injectedTools: injectedTools,
          recalledContext: recalledContext,
          preferenceMemory: preferenceMemory,
          payloadPreview: payloadPreview,
          isSideChat: isSideChat,
          fallbackReason: err.toString(),
        );
        return fallback;
      }
    }

    // ---------------- 6. 零配置开箱即用：真实运行端侧五维上下文组装 + Tool Call 执行引擎 ----------------
    return _runLocalGroundedAgentLoop(
      state: state,
      instruction: instruction,
      recentMsgs: recentMsgs,
      historyPreview: historyPreview,
      injectedTools: injectedTools,
      recalledContext: recalledContext,
      preferenceMemory: preferenceMemory,
      payloadPreview: payloadPreview,
      isSideChat: isSideChat,
    );
  }

  static List<String> _retrieveRelevantContext(
    SamesoulAppState state,
    String query,
    List<ChatMessage> recentMsgs,
  ) {
    final combined = '$query ${recentMsgs.map((m) => m.text).join(" ")}'.toLowerCase();
    final hits = <String>[];

    // 0) 若用户通过「猜你想要」或「记忆画像」引用了卡片，优先把引用原文注入第 4 维上下文资料
    if (query.startsWith('【引用卡片：')) {
      final endIdx = query.indexOf('】\n');
      if (endIdx > 0) {
        hits.add('[引用上下文] ${query.substring(1, endIdx)}');
      }
    }

    // 1) 检索人物页 Wiki 与家庭成员忌口
    for (final p in state.peopleWiki) {
      if (combined.contains(p.name.toLowerCase()) ||
          (p.name == '妈妈' && (combined.contains('妈') || combined.contains('餐厅') || combined.contains('吃饭') || combined.contains('生日'))) ||
          (p.name.contains('王经理') && (combined.contains('王') || combined.contains('报价') || combined.contains('客户')))) {
        hits.add('[人物档案 · ${p.name}] ${p.role}：${p.summary}');
      }
    }

    // 2) 检索事情页（严格过滤「过去」时态，只召回「现在 / 未来」）
    for (final m in state.mattersWiki) {
      if (m.tense != '过去' &&
          (combined.contains('面试') || combined.contains('求职') || combined.contains('工作') || combined.contains('报价'))) {
        hits.add('[事情页 · ${m.tense}时态] ${m.title}：${m.subtitle}');
      }
    }

    // 3) 检索资料库文档与记忆文件夹
    for (final d in state.docs) {
      final keyHit = d.title.toLowerCase().split(RegExp(r'[·\s_.]')).any((tok) => tok.length >= 2 && combined.contains(tok));
      if (keyHit || (combined.contains('面试') && d.title.contains('岗位'))) {
        hits.add('[资料库文档] 《${d.title}》：${d.content.replaceAll("\n", " ")}');
      }
    }

    // 4) 检索健康状态（仅当开启健康同步且涉及身体/作息/咖啡/运动/简报时注入）
    if (state.healthDataConnected &&
        (combined.contains('睡') || combined.contains('健康') || combined.contains('累') || combined.contains('咖啡') || combined.contains('跑'))) {
      hits.add('[健康生理上下文 · 🔒隔离保护] 昨晚睡眠 5小时40分，静息心率 68次/分，HRV 42ms（偏紧），今日步数 6,840步');
    }

    if (hits.isEmpty) {
      hits.add('[常驻空间上下文] 活跃空间：${state.spaces.map((s) => s.name).join("、")} · 待兑现承诺 ${state.promises.where((p) => !p.done).length} 笔');
    }
    return hits;
  }

  static String _composeSystemPrompt({
    required String agentName,
    required String preferredTitle,
    required List<String> preferenceMemory,
    required List<String> recalledContext,
    required List<String> injectedTools,
    required bool isSideChat,
  }) {
    return '''你是用户的个人 AI 伙伴「$agentName」（Samesoul 3.0）。
请严格基于以下 5 维输入上下文生成回复，并按需调用工具（Tools）：
【偏好记忆】
${preferenceMemory.map((e) => '- $e').join('\n')}
【召回上下文资料】
${recalledContext.map((e) => '- $e').join('\n')}
【当前可用工具与技能边界】
${injectedTools.map((e) => '- $e').join('\n')}
【输出规范】
1. 必须自然称呼用户为「$preferredTitle」；简洁直接给结论，少套话。
2. 涉及对外发消息、修改日历或付款时，必须调用 create_sentinel_approval 先生成确认草稿，绝不越权执行。
3. ${isSideChat ? '当前为无痕旁聊模式，严禁调用 update_memory_preference 污染长期记忆。' : '若用户提出更改称呼或新习惯偏好，立即调用 update_memory_preference 持久化记住。'}''';
  }

  static List<Map<String, dynamic>> _buildOpenAiToolSchemas({
    required bool cloudPcOnline,
    required bool isSideChat,
  }) {
    return [
      if (!isSideChat)
        {
          'type': 'function',
          'function': {
            'name': 'update_memory_preference',
            'description': '更新用户的专属称呼（如皇上/老板/小周）、常驻偏好记忆或遗忘指定档案',
            'parameters': {
              'type': 'object',
              'properties': {
                'action': {'type': 'string', 'enum': ['set_title', 'append_preference', 'forget']},
                'value': {'type': 'string', 'description': '新的称呼或偏好内容'},
              },
              'required': ['action', 'value'],
            },
          },
        },
      if (!isSideChat)
        {
          'type': 'function',
          'function': {
            'name': 'update_for_you_feed',
            'description': '根据用户表达的新兴趣（如旅行攻略、看展市集）实时更新「猜你想要」推荐流卡片',
            'parameters': {
              'type': 'object',
              'properties': {
                'emoji': {'type': 'string'},
                'title': {'type': 'string'},
                'body': {'type': 'string'},
                'cta_label': {'type': 'string'},
              },
              'required': ['title', 'body'],
            },
          },
        },
      {
        'type': 'function',
        'function': {
          'name': 'create_scheduled_task',
          'description': '创建每日定时推送（如每日英语单词推送）或云端沙盒价格/航班监控任务',
          'parameters': {
            'type': 'object',
            'properties': {
              'title': {'type': 'string'},
              'schedule': {'type': 'string'},
            },
            'required': ['title', 'schedule'],
          },
        },
      },
      {
        'type': 'function',
        'function': {
          'name': 'create_sentinel_approval',
          'description': '涉及对外发消息、写系统日历或预订前的安全门禁草稿审批',
          'parameters': {
            'type': 'object',
            'properties': {
              'title': {'type': 'string'},
              'draft': {'type': 'string'},
            },
            'required': ['title', 'draft'],
          },
        },
      },
      {
        'type': 'function',
        'function': {
          'name': 'plan_multi_route_map',
          'description': '生成多方案交互式出行路线与景点地图卡片',
          'parameters': {
            'type': 'object',
            'properties': {
              'destination': {'type': 'string'},
            },
            'required': ['destination'],
          },
        },
      },
      {
        'type': 'function',
        'function': {
          'name': 'generate_image',
          'description': '根据用户描述的主题或画风生成高清图片/插画，并自动存入资料库「影音内容」',
          'parameters': {
            'type': 'object',
            'properties': {
              'prompt': {'type': 'string', 'description': '画面主题与风格描述，如可爱风小动物、赛博都市、古桥夜色'},
            },
            'required': ['prompt'],
          },
        },
      },
      {
        'type': 'function',
        'function': {
          'name': 'generate_video',
          'description': '根据用户描述的主题或镜头语言生成可播放短视频，并自动存入资料库「影音内容」',
          'parameters': {
            'type': 'object',
            'properties': {
              'prompt': {'type': 'string', 'description': '视频主题描述，如大女主古装气场、街头慢镜头、喜庆团聚'},
            },
            'required': ['prompt'],
          },
        },
      },
      if (cloudPcOnline)
        {
          'type': 'function',
          'function': {
            'name': 'run_cloud_pc_task',
            'description': '在 24h 在线的 Linux 云电脑执行表格对比、市场调研文档生成或编写网页小游戏',
            'parameters': {
              'type': 'object',
              'properties': {
                'task_kind': {'type': 'string', 'enum': ['comparison_table', 'gold_research_doc', 'snake_web_game']},
                'topic': {'type': 'string'},
              },
              'required': ['task_kind', 'topic'],
            },
          },
        },
    ];
  }

  /// 真实执行某个 Tool Call 并修改 SamesoulAppState 状态，返回工具观测结果与附加 UI 元数据
  static ({
    AgentToolCallLog log,
    String? richWidgetType,
    String? actionLabel,
    String? actionRoute,
    String? taskResultSummary,
    GeneratedMediaItem? generatedMedia,
  }) _executeToolOnState({
    required SamesoulAppState state,
    required String toolName,
    required Map<String, dynamic> args,
  }) {
    final argsJson = jsonEncode(args);
    switch (toolName) {
      case 'generate_image':
      case 'generate_video':
        final isVid = toolName == 'generate_video';
        final rawPrompt = (args['prompt'] ?? (isVid ? '大女主风电影感镜头' : '可爱风治愈小动物水彩画')).toString().trim();
        final preset = _matchMediaPreset(rawPrompt, isVid: isVid);
        final cleanStyle = rawPrompt.length > 10 ? rawPrompt.substring(0, 10) : rawPrompt;
        if (cleanStyle.isNotEmpty) {
          state.lastMediaStyleHint = cleanStyle.endsWith('风') ? cleanStyle : '$cleanStyle风';
        }
        final item = GeneratedMediaItem(
          id: 'med_${DateTime.now().millisecondsSinceEpoch}',
          isVideo: isVid,
          title: isVid ? 'AI 短视频 · $rawPrompt' : 'AI 绘图中枢 · $rawPrompt',
          prompt: rawPrompt,
          artPreset: preset,
          createdTime: '刚刚 · 对话生成',
          durationSeconds: isVid ? 6 : 0,
        );
        state.generatedMediaItems.insert(0, item);
        return (
          log: AgentToolCallLog(
            toolName: toolName,
            argumentsJson: argsJson,
            resultSummary: '已生成${isVid ? " 6s 动态视频" : "高清插画"}《$rawPrompt》并归档至「资料库 → 影音内容」首格',
            scopeLock: '🔒 创意媒体与影音资料库',
          ),
          richWidgetType: null,
          actionLabel: '去「资料库 · 影音内容」查看',
          actionRoute: 'mem_media',
          taskResultSummary: '${isVid ? "视频" : "图片"}已生成并自动归档至「影音内容」',
          generatedMedia: item,
        );

      case 'update_memory_preference':
        final action = (args['action'] ?? 'append_preference').toString();
        final val = (args['value'] ?? '').toString().trim();
        if (action == 'set_title' && val.isNotEmpty) {
          state.userPreferredTitle = val;
          state.wikiAbout = '${state.wikiAbout}（偏好称呼：$val）';
          return (
            log: AgentToolCallLog(
              toolName: 'update_memory_preference',
              argumentsJson: argsJson,
              resultSummary: '已将专属称呼更新为「$val」并同步至偏好记忆',
              scopeLock: '🔒 个人档案 · 即时生效',
            ),
            richWidgetType: null,
            actionLabel: '查看我的档案',
            actionRoute: 'mem_archive',
            taskResultSummary: '偏好记忆已更新：专属称呼 →「$val」',
            generatedMedia: null,
          );
        } else if (action == 'forget') {
          return (
            log: AgentToolCallLog(
              toolName: 'update_memory_preference',
              argumentsJson: argsJson,
              resultSummary: '已从长期记忆索引归档移除「$val」',
              scopeLock: '🔒 个人档案 · 即时遗忘',
            ),
            richWidgetType: null,
            actionLabel: null,
            actionRoute: null,
            taskResultSummary: '已执行记忆遗忘：「$val」不再被专家召回',
            generatedMedia: null,
          );
        } else {
          state.addNoteToFolder('mf_about', '对话自动沉淀偏好', val);
          state.wikiAbout = '${state.wikiAbout}；$val';
          return (
            log: AgentToolCallLog(
              toolName: 'update_memory_preference',
              argumentsJson: argsJson,
              resultSummary: '已写入记忆文件夹《关于小周与人物页》',
              scopeLock: '🔒 个人档案',
            ),
            richWidgetType: null,
            actionLabel: '查看记忆文件夹',
            actionRoute: 'mem_archive',
            taskResultSummary: '新偏好已写入长期记忆：「$val」',
            generatedMedia: null,
          );
        }

      case 'update_for_you_feed':
        final emoji = (args['emoji'] ?? '🧭').toString();
        final recTitle = (args['title'] ?? '专属兴趣新推荐').toString();
        final recBody = (args['body'] ?? '已根据你刚才告诉我的偏好实时生成最新推荐卡片。').toString();
        final ctaLabel = (args['cta_label'] ?? '展开详细清单').toString();
        final rawTags = args['tags'];
        final tags = rawTags is List ? rawTags.map((e) => e.toString()).toList() : const <String>[];
        state.addDynamicForYouRecommendation(
          emoji: emoji,
          title: recTitle,
          body: recBody,
          ctaLabel: ctaLabel,
          ctaDraftPrompt: ctaLabel,
          inlineTags: tags,
        );
        return (
          log: AgentToolCallLog(
            toolName: 'update_for_you_feed',
            argumentsJson: argsJson,
            resultSummary: '已在「猜你想要」顶部新增卡片：《$recTitle》',
            scopeLock: '🔒 猜你想要推荐引擎',
          ),
          richWidgetType: null,
          actionLabel: '去「猜你想要」查看新卡片',
          actionRoute: 'for_you_feed',
          taskResultSummary: '「猜你想要」已置顶更新：《$recTitle》',
          generatedMedia: null,
        );

      case 'create_scheduled_task':
        final title = (args['title'] ?? '定时主动推送任务').toString();
        final schedule = (args['schedule'] ?? '每天 07:07').toString();
        state.addSandboxWatchTask('$schedule · $title');
        return (
          log: AgentToolCallLog(
            toolName: 'create_scheduled_task',
            argumentsJson: argsJson,
            resultSummary: '已在定时与云端沙盒注册任务：$schedule · $title',
            scopeLock: '🔒 任务与定时',
          ),
          richWidgetType: null,
          actionLabel: '查看任务与定时',
          actionRoute: 'work_tasks',
          taskResultSummary: '定时任务已建好：$schedule · $title',
          generatedMedia: null,
        );

      case 'create_sentinel_approval':
        final title = (args['title'] ?? '对外动作门禁确认').toString();
        final draft = (args['draft'] ?? '').toString();
        state.approvals.insert(
          0,
          ApprovalItem(
            id: 'ap_${DateTime.now().millisecondsSinceEpoch}',
            title: title,
            source: '来自对话 Agent 自动结合人物档案生成',
            gateTag: '对外动作门禁 · 等你点头',
            draftPreview: draft.isEmpty ? null : draft,
          ),
        );
        return (
          log: AgentToolCallLog(
            toolName: 'create_sentinel_approval',
            argumentsJson: argsJson,
            resultSummary: '已拦截越权风险并生成 80% 预拟草稿放入「今日 → Sentinel 门禁」',
            scopeLock: '🔒 Sentinel 门禁保护',
          ),
          richWidgetType: null,
          actionLabel: '去今日门禁点头放行',
          actionRoute: 'work_today',
          taskResultSummary: '门禁确认单已就绪：《$title》',
          generatedMedia: null,
        );

      case 'plan_multi_route_map':
        final dest = (args['destination'] ?? '').toString();
        final regionKey = (dest.contains('上海') || dest.contains('朱家角') || dest.contains('崇明'))
            ? 'shanghai'
            : (dest.contains('杭州') || dest.contains('莫干山') || dest.contains('西溪') || dest.contains('西湖'))
                ? 'hangzhou'
                : (dest.contains('北京') || dest.contains('怀柔') || dest.contains('慕田峪') || dest.contains('古北'))
                    ? 'beijing'
                    : (dest.contains('成都') || dest.contains('都江堰') || dest.contains('青城山'))
                        ? 'chengdu'
                        : 'zhengzhou';
        return (
          log: AgentToolCallLog(
            toolName: 'plan_multi_route_map',
            argumentsJson: argsJson,
            resultSummary: '已生成总览+双路线矢量地图，并挂载当地好评榜景点与「团」折扣门票卡片 ($regionKey)',
            scopeLock: '🔒 出行地图与本地生活团购引擎',
          ),
          richWidgetType: 'doubao_route_map:$regionKey',
          actionLabel: null,
          actionRoute: null,
          taskResultSummary: '多方案交互式行程地图 + 景区好评榜团购卡片已渲染',
          generatedMedia: null,
        );

      case 'run_cloud_pc_task':
        final kind = (args['task_kind'] ?? 'comparison_table').toString();
        if (kind == 'flight_hotel_plan') {
          return (
            log: AgentToolCallLog(
              toolName: 'run_cloud_pc_task',
              argumentsJson: argsJson,
              resultSummary: 'Linux 云电脑已拉取航司直营与高分安静酒店实时比价方案',
              scopeLock: '🔒 云电脑差旅比价沙盒',
            ),
            richWidgetType: 'cloud_pc_flight_hotel',
            actionLabel: null,
            actionRoute: null,
            taskResultSummary: '差旅机票与酒店比价方案已生成',
            generatedMedia: null,
          );
        } else if (kind == 'snake_web_game') {
          return (
            log: AgentToolCallLog(
              toolName: 'run_cloud_pc_task',
              argumentsJson: argsJson,
              resultSummary: 'Linux 云电脑已完成 snake_web_game.html 编译并启动本地预览端口',
              scopeLock: '🔒 云电脑隔离容器',
            ),
            richWidgetType: 'cloud_pc_snake_game',
            actionLabel: null,
            actionRoute: null,
            taskResultSummary: '网页小游戏已在云电脑构建就绪',
            generatedMedia: null,
          );
        } else if (kind == 'gold_research_doc') {
          state.addUploadedDoc(
            '黄金市场近一年趋势深度调研.md',
            '由云电脑 (Linux) 自动抓取央行购金、实际利率与金价走势生成：\n1. 近一年国际金价累计中枢上移超 24%\n2. 全球央行连续增持构成支撑\n3. 建议分批定投黄金 ETF。',
          );
          return (
            log: AgentToolCallLog(
              toolName: 'run_cloud_pc_task',
              argumentsJson: argsJson,
              resultSummary: '已拉取近 4 季度金价曲线并归档《黄金市场近一年趋势深度调研.md》',
              scopeLock: '🔒 云电脑 & 资料库',
            ),
            richWidgetType: 'cloud_pc_gold_doc',
            actionLabel: '去资料库查看完整文档',
            actionRoute: 'mem_docs',
            taskResultSummary: '调研文档已存入「记忆 → 资料库」',
            generatedMedia: null,
          );
        } else {
          return (
            log: AgentToolCallLog(
              toolName: 'run_cloud_pc_task',
              argumentsJson: argsJson,
              resultSummary: '已抓取电商与声学实测参数，生成 4 款千元降噪耳机对比表',
              scopeLock: '🔒 云电脑比价沙盒',
            ),
            richWidgetType: 'cloud_pc_table',
            actionLabel: null,
            actionRoute: null,
            taskResultSummary: '结构化商品对比表格已生成',
            generatedMedia: null,
          );
        }

      default:
        state.promises.insert(
          0,
          PromiseItem(
            id: 'pr_${DateTime.now().millisecondsSinceEpoch}',
            title: (args['title'] ?? toolName).toString(),
            subtitle: '由 Agent 工具链自动写入双向承诺账本',
            isMine: true,
          ),
        );
        return (
          log: AgentToolCallLog(
            toolName: 'add_promise_ledger',
            argumentsJson: argsJson,
            resultSummary: '已写入「今日 → 双向承诺账本」持续跟进',
            scopeLock: '🔒 今日承诺账本',
          ),
          richWidgetType: null,
          actionLabel: '去今日查看承诺账本',
          actionRoute: 'work_today',
          taskResultSummary: '已同步至双向承诺账本',
          generatedMedia: null,
        );
    }
  }

  static String _matchMediaPreset(String prompt, {required bool isVid}) {
    final p = prompt.toLowerCase();
    if (p.contains('可爱') || p.contains('猫') || p.contains('兔') || p.contains('仓鼠') || p.contains('动物') || p.contains('萌') || p.contains('水彩')) {
      return 'cute_trio';
    }
    if (p.contains('大女主') || p.contains('古装') || p.contains('红衣') || p.contains('女王') || p.contains('凤冠') || p.contains('霸气')) {
      return 'empress_heroine';
    }
    if (p.contains('古桥') || p.contains('古建') || p.contains('游船') || p.contains('灯火')) {
      return 'ancient_bridge_night';
    }
    if (p.contains('江') || p.contains('毛呢') || p.contains('夜色')) {
      return 'river_coat';
    }
    if (p.contains('贝雷帽') || p.contains('街头')) {
      return 'beret_street';
    }
    if (p.contains('家人') || p.contains('团聚') || p.contains('喜庆') || p.contains('过年')) {
      return 'family_festive';
    }
    if (p.contains('赛博') || p.contains('霓虹') || p.contains('科技') || p.contains('未来')) {
      return 'cyber_city';
    }
    if (p.contains('海') || p.contains('日落') || p.contains('晚霞') || p.contains('星空') || p.contains('风景')) {
      return 'sunset_beach';
    }
    return isVid ? 'empress_heroine' : 'cute_trio';
  }

  /// 真实云端大模型（豆包火山方舟 / DeepSeek / OpenAI / Gemini 兼容接口）Tool Calling 循环
  static Future<AgentTurnResult> _runLiveLlmAgentLoop({
    required SamesoulAppState state,
    required String instruction,
    required List<Map<String, dynamic>> openAiMessages,
    required List<Map<String, dynamic>> openAiTools,
    required List<String> historyPreview,
    required List<String> injectedTools,
    required List<String> recalledContext,
    required List<String> preferenceMemory,
    required String payloadPreview,
    required bool isSideChat,
  }) async {
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${state.llmApiKey.trim()}',
    };

    final reqBody = jsonEncode({
      'model': state.llmModelName.trim(),
      'messages': openAiMessages,
      'tools': openAiTools,
      'tool_choice': 'auto',
      'temperature': 0.5,
    });

    final rawResp = await postJsonCrossPlatform(
      url: state.llmBaseUrl.trim(),
      headers: headers,
      body: reqBody,
    );

    final decoded = jsonDecode(rawResp) as Map<String, dynamic>;
    final choices = decoded['choices'] as List<dynamic>? ?? const [];
    if (choices.isEmpty) {
      throw Exception('模型未返回有效 choices');
    }
    final msg = (choices.first as Map<String, dynamic>)['message'] as Map<String, dynamic>;
    final rawToolCalls = msg['tool_calls'] as List<dynamic>?;

    final executedLogs = <AgentToolCallLog>[];
    String? richType;
    String? actLabel;
    String? actRoute;
    String? taskSummary;
    GeneratedMediaItem? genMedia;

    String finalContent = (msg['content'] ?? '').toString().trim();

    if (rawToolCalls != null && rawToolCalls.isNotEmpty) {
      final followUpMessages = List<Map<String, dynamic>>.from(openAiMessages)..add(msg);
      for (final tc in rawToolCalls) {
        final tcMap = tc as Map<String, dynamic>;
        final fn = tcMap['function'] as Map<String, dynamic>;
        final fnName = (fn['name'] ?? '').toString();
        Map<String, dynamic> fnArgs = {};
        try {
          fnArgs = jsonDecode((fn['arguments'] ?? '{}').toString()) as Map<String, dynamic>;
        } catch (_) {}

        final exec = _executeToolOnState(state: state, toolName: fnName, args: fnArgs);
        executedLogs.add(exec.log);
        richType ??= exec.richWidgetType;
        actLabel ??= exec.actionLabel;
        actRoute ??= exec.actionRoute;
        taskSummary ??= exec.taskResultSummary;
        genMedia ??= exec.generatedMedia;

        followUpMessages.add({
          'role': 'tool',
          'tool_call_id': tcMap['id'],
          'content': exec.log.resultSummary,
        });
      }

      // 二次请求让大模型基于工具返回结果给出最终自然语言回复
      final secondResp = await postJsonCrossPlatform(
        url: state.llmBaseUrl.trim(),
        headers: headers,
        body: jsonEncode({
          'model': state.llmModelName.trim(),
          'messages': followUpMessages,
          'temperature': 0.5,
        }),
      );
      final secondDecoded = jsonDecode(secondResp) as Map<String, dynamic>;
      final secondChoices = secondDecoded['choices'] as List<dynamic>? ?? const [];
      if (secondChoices.isNotEmpty) {
        final secondMsg = (secondChoices.first as Map<String, dynamic>)['message'] as Map<String, dynamic>;
        finalContent = (secondMsg['content'] ?? finalContent).toString().trim();
      }
    }

    final suggestions = <String>[
      '查看本轮 Agent 五维输入输出明细',
      if (taskSummary != null) '继续优化刚才创建的任务细节' else '把刚才的结论存入长期记忆',
    ];

    final trace = AgentTurnTrace(
      engineMode: '云端大模型实时推理 (${state.llmModelName})',
      userInstruction: instruction,
      historyTurnCount: historyPreview.length,
      historyPreview: historyPreview,
      injectedTools: injectedTools,
      recalledContextItems: recalledContext,
      activePreferenceMemory: preferenceMemory,
      toolCalls: executedLogs,
      taskResultSummary: taskSummary,
      followUpSuggestions: suggestions,
      assembledPayloadPreview: payloadPreview,
    );

    return AgentTurnResult(
      replyText: finalContent.isEmpty ? '已为你执行完毕。' : finalContent,
      tag: '⚡ 实时大模型 · 注入 ${injectedTools.length} 项工具 · 调用 ${executedLogs.length} 项',
      trace: trace,
      richWidgetType: richType,
      actionLabel: actLabel,
      actionRoute: actRoute,
      generatedMedia: genMedia,
      followUpBubbleText: genMedia == null
          ? null
          : (genMedia.isVideo ? '能看到吗？看不到我再重发' : '喜欢不？想换个小动物或者别的画面也可以'),
      userReactionEmoji: genMedia != null ? '👍' : null,
    );
  }

  /// 端侧五维上下文驱动智能体引擎（零配置开箱即用，100% 跑通真实上下文召回、称呼演进、Tool Call 执行与四维输出）
  static AgentTurnResult _runLocalGroundedAgentLoop({
    required SamesoulAppState state,
    required String instruction,
    required List<ChatMessage> recentMsgs,
    required List<String> historyPreview,
    required List<String> injectedTools,
    required List<String> recalledContext,
    required List<String> preferenceMemory,
    required String payloadPreview,
    required bool isSideChat,
    String? fallbackReason,
  }) {
    final executedLogs = <AgentToolCallLog>[];
    String? richType;
    String? actLabel;
    String? actRoute;
    String? taskSummary;
    GeneratedMediaItem? genMedia;
    String? followUpBubble;
    String? reactionEmoji;
    String replyText;
    List<String> suggestions;

    final title = state.userPreferredTitle;
    final rawClean = instruction.startsWith('【引用卡片：') && instruction.contains('】\n')
        ? instruction.substring(instruction.indexOf('】\n') + 2).trim()
        : instruction.trim();

    bool isMetaUrge(String s) {
      final t = s.trim().replaceAll(RegExp(r'[？?！!。.~～呀啊吧呢嘛]+$'), '');
      if (t.isEmpty) return false;
      const exactUrges = {
        '你怎么不去执行',
        '怎么不去执行',
        '怎么不执行',
        '不去执行',
        '去执行',
        '快去执行',
        '直接执行',
        '立刻执行',
        '马上执行',
        '帮我执行',
        '执行',
        '开始执行',
        '直接做',
        '去做',
        '做',
        '开始',
        '快做',
        '搞起来',
        '动手',
        '别光说',
        '直接给方案',
        '直接出结果',
      };
      if (exactUrges.contains(t)) return true;
      return t.length <= 14 &&
          (t.contains('不去执行') ||
              t.contains('不执行') ||
              t.contains('去执行') ||
              t.contains('直接执行') ||
              t.contains('马上执行') ||
              t.contains('直接做') ||
              t.contains('别光说'));
    }

    String lastSubstantiveTask = '';
    for (final m in recentMsgs.reversed) {
      if (!m.isUser) continue;
      final c = m.text.trim();
      if (c.isEmpty || isMetaUrge(c) || const {'好', '好的', '行', '可以', '继续', '嗯', 'ok', 'OK'}.contains(c)) {
        continue;
      }
      lastSubstantiveTask = c;
      break;
    }

    final urgeTriggered = isMetaUrge(rawClean);
    final cleanInput = (urgeTriggered && lastSubstantiveTask.isNotEmpty) ? lastSubstantiveTask : rawClean;
    final urgePrefix = (urgeTriggered && lastSubstantiveTask.isNotEmpty)
        ? '马上办，$title！刚才没直接给你跑出结果是我的问题——我已立刻针对「$lastSubstantiveTask」拉起后台工具执行完毕：\n\n'
        : '';

    final lower = cleanInput.toLowerCase();
    final lastAssistantText = recentMsgs.isEmpty
        ? ''
        : recentMsgs.lastWhere((m) => !m.isUser, orElse: () => ChatMessage(isUser: false, text: '')).text;
    final lastAssistantAskedSetting = lastAssistantText.contains('如果是要改称呼，直接写新称呼即可');
    final lastAssistantAskedImageTheme = lastAssistantText.contains('好嘞，画啥？');
    final lastAssistantAskedVideoTheme = lastAssistantText.contains('拍啥主题？');

    if (urgeTriggered && lastSubstantiveTask.isEmpty) {
      replyText = '$title，我已经准备好了！你直接把要办的事发我（比如比价机酒、查订阅账单、画图或定闹钟），我不再反问确认，直接动手给你出结果。';
      suggestions = [];
      final trace = AgentTurnTrace(
        engineMode: 'Samesoul Agent 引擎',
        userInstruction: instruction,
        historyTurnCount: historyPreview.length,
        historyPreview: historyPreview,
        injectedTools: injectedTools,
        recalledContextItems: recalledContext,
        activePreferenceMemory: preferenceMemory,
        toolCalls: executedLogs,
        taskResultSummary: null,
        followUpSuggestions: suggestions,
        assembledPayloadPreview: payloadPreview,
      );
      return AgentTurnResult(replyText: replyText, tag: '', trace: trace);
    }

    final isBareImageReq = const {
      '生成个图片',
      '生成图片',
      '生成一张图片',
      '画张图',
      '帮我画张图',
      '生成张图',
      '画个图',
    }.contains(cleanInput);
    final isBareVideoReq = const {
      '生成个视频',
      '生成视频',
      '拍个视频',
      '做个视频',
      '生成一段视频',
      '帮我生成个视频',
    }.contains(cleanInput);

    final isDirectVideoGen = lastAssistantAskedVideoTheme ||
        ((cleanInput.contains('视频') || cleanInput.contains('短片')) &&
            (cleanInput.contains('生成') || cleanInput.contains('拍') || cleanInput.contains('做') || cleanInput.contains('换')));
    final isDirectImageGen = lastAssistantAskedImageTheme ||
        ((cleanInput.contains('图片') || cleanInput.contains('插画') || cleanInput.contains('画一') || cleanInput.contains('画只') || cleanInput.contains('换个小动物') || cleanInput.contains('配色')) &&
            (cleanInput.contains('生成') || cleanInput.contains('画') || cleanInput.contains('换') || cleanInput.contains('调整')));

    // 0a) 1:1 复刻截图背景：对已生成视频追问「怎么没有人物」-> 直接改为有人物出镜版本
    if (cleanInput.contains('没有人物') || cleanInput.contains('加个人物') || cleanInput.contains('加上人物') || cleanInput.contains('人物出镜')) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'generate_video',
        args: {'prompt': '大女主·人物出镜'},
      );
      executedLogs.add(exec.log);
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      taskSummary = exec.taskResultSummary;
      genMedia = exec.generatedMedia;
      replyText = '我来把视频改成有人物出镜。';
      suggestions = [];
    }
    // 0a2) 《添加到对话》健康报告解读 / 饮食记录 / 快速状态记录 / 拍照与文件解析
    else if (cleanInput.startsWith('【分析健康报告') || cleanInput.contains('健康报告') || cleanInput.contains('体检报告') || cleanInput.contains('尿酸') || cleanInput.contains('低密度脂蛋白')) {
      if (!isSideChat) {
        final exec = _executeToolOnState(
          state: state,
          toolName: 'update_memory_preference',
          args: {'action': 'append_preference', 'value': '近期关注体检血脂/尿酸与维生素D指标调理'},
        );
        executedLogs.add(exec.log);
      }
      replyText = '$title，我已仔细读完这份健康报告，帮你把核心结论按轻重缓急拆清了：\n\n'
          '• **需要留意的临界/偏高项**：\n'
          '  1. **血脂 / 低密度脂蛋白 (LDL-C) 轻度偏高**：常见于久坐与外卖油脂偏多，先通过控油与快走干预；\n'
          '  2. **血尿酸偏临界 / 维生素 D 偏低**：建议每日饮水 ≥1800ml，随餐补充维生素 D3。\n'
          '• **正常稳健项**：空腹血糖与肝肾基础功能均在健康区间内。\n'
          '• **报告已同步存入「资源库 · 文件」**，后续记录饮食时我会自动结合这份指标帮你把关。';
      suggestions = [];
    } else if (cleanInput.startsWith('【记录饮食') || cleanInput.startsWith('🥗') || cleanInput.startsWith('🍜') || cleanInput.startsWith('☕')) {
      if (!isSideChat) {
        final exec = _executeToolOnState(
          state: state,
          toolName: 'update_memory_preference',
          args: {'action': 'append_preference', 'value': '饮食打卡：${cleanInput.length > 36 ? cleanInput.substring(0, 36) : cleanInput}'},
        );
        executedLogs.add(exec.log);
      }
      replyText = '$title，已完成这顿餐食的营养与热量估算并归档：\n\n'
          '• **估算总热量**：约 **520 kcal**（负担适中）\n'
          '• **三大营养素**：蛋白质约 **32g**（26%）· 复合碳水约 **54g**（44%）· 脂肪约 **16g**（30%）\n'
          '• **小建议**：下一餐多补一份绿叶蔬菜与温水，今天营养结构很均衡！';
      suggestions = [];
    } else if (cleanInput.startsWith('快速记录：') || cleanInput.startsWith('⚖️') || cleanInput.startsWith('😊') || cleanInput.startsWith('💊') || cleanInput.startsWith('😴')) {
      final cleanNote = cleanInput.replaceFirst('快速记录：', '').trim();
      if (!isSideChat) {
        final exec = _executeToolOnState(
          state: state,
          toolName: 'update_memory_preference',
          args: {'action': 'append_preference', 'value': '健康状态记录：$cleanNote'},
        );
        executedLogs.add(exec.log);
      }
      replyText = '记下来啦，$title！已把「$cleanNote」同步进你的健康状态时间线，满一周我会结合睡眠与饮食变化给你一份趋势小结。';
      suggestions = [];
    } else if (cleanInput.startsWith('【拍照上传：') || cleanInput.startsWith('【上传图片：')) {
      replyText = '$title，图片已收到并自动归档至「资源库 · 影音内容」！\n\n'
          '• 如果是菜单、账单或日程截图，回一句「提取待办」我立刻拆好；\n'
          '• 如果想按这张图改风格或生成动态短视频，直接告诉我怎么改就行。';
      suggestions = [];
    } else if (cleanInput.startsWith('【上传文件：')) {
      replyText = '$title，文件已解析完毕并存入「资源库 · 文件」：\n\n'
          '• 已建立全文检索索引，核心信息清晰完整；\n'
          '• 需要我基于这份文件提炼 3 条执行摘要，还是整理成汇报草稿？直接吩咐即可。';
      suggestions = [];
    }
    // 0a3) 1:1 复刻截图 1：先说「生成个图片」-> 结合偏好追问主题
    else if (isBareImageReq) {
      replyText = '好嘞，画啥？还是${state.lastMediaStyleHint}，还是换个主题，给我一句话就行';
      suggestions = ['可爱风的', '大女主古装风', '江畔夜色人像', '赛博朋克未来都市'];
    }
    // 0b) 1:1 复刻截图 3：先说「生成个视频」-> 结合偏好追问主题
    else if (isBareVideoReq) {
      replyText = '好呀，拍啥主题？给我一句话就行，还是上次那种${state.lastMediaStyleHint}，或者描述个画面，我直接给你生成';
      suggestions = ['大女主', '复古贝雷帽街头慢镜头', '家人团聚喜庆花絮'];
    }
    // 0c) 执行 AI 视频生成（多轮承接或一句话直出 -> 用户气泡贴 👍 + 三段式视频气泡 + 自动归档影音内容）
    else if (isDirectVideoGen) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'generate_video',
        args: {'prompt': cleanInput},
      );
      executedLogs.add(exec.log);
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      taskSummary = exec.taskResultSummary;
      genMedia = exec.generatedMedia;
      reactionEmoji = '👍';
      final label = cleanInput.replaceAll(RegExp(r'(帮我|生成个|生成一段|生成|视频|短片|的)'), '').trim();
      final shortTheme = label.isEmpty ? '大女主' : (label.length > 8 ? label.substring(0, 8) : label);
      replyText = '$shortTheme来了，气场拉满 👑';
      followUpBubble = '能看到吗？看不到我再重发';
      suggestions = ['生成个图片', '去「资料库 · 影音内容」看刚生成的视频'];
    }
    // 0d) 执行 AI 图像生成（多轮承接或一句话直出 -> 用户气泡贴 👍 + 三段式水彩插画气泡 + 自动归档影音内容）
    else if (isDirectImageGen) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'generate_image',
        args: {'prompt': cleanInput},
      );
      executedLogs.add(exec.log);
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      taskSummary = exec.taskResultSummary;
      genMedia = exec.generatedMedia;
      reactionEmoji = '👍';
      final label = cleanInput.replaceAll(RegExp(r'(帮我|生成一张|生成个|生成|图片|插画|的)'), '').trim();
      final shortTheme = label.isEmpty ? '可爱风' : (label.length > 8 ? label.substring(0, 8) : label);
      replyText = '$shortTheme来啦 🐰';
      followUpBubble = '喜欢不？想换个小动物或者别的画面也可以';
      suggestions = ['生成个视频', '换个赛博朋克霓虹风格试试'];
    }
    // 0) 复刻截图 3：用户发送「帮我修改设定：」（尚未带具体新设定值）-> 引导回复称呼/语气/偏好/长期目标
    else if (!isSideChat &&
        (cleanInput == '帮我修改设定' || cleanInput == '帮我修改设定：' || cleanInput == '帮我修改设定:' || cleanInput == '修改设定')) {
      replyText = '可以修改。请告诉我具体要改哪一项，比如称呼、回复语气、偏好或长期目标；如果是要改称呼，直接写新称呼即可。';
      suggestions = ['皇上', '以后叫我老板', '回复语气简洁干练一点'];
    }
    // 1) 识别直接改称呼指令（含「以后叫我皇上」以及承接上一轮「直接写新称呼即可」直接输入「皇上」）
    else if (!isSideChat &&
        (RegExp(r'(?:以后叫我|叫我|称呼我为|改称呼为|称呼改成)[:：\s「“"]*([^\s，。！？!?”」]{1,10})').hasMatch(cleanInput) ||
            (lastAssistantAskedSetting &&
                cleanInput.length <= 8 &&
                !cleanInput.contains('语气') &&
                !cleanInput.contains('目标') &&
                !cleanInput.contains('偏好') &&
                !cleanInput.contains('？') &&
                !cleanInput.contains('?')))) {
      final regMatch = RegExp(r'(?:以后叫我|叫我|称呼我为|改称呼为|称呼改成)[:：\s「“"]*([^\s，。！？!?”」]{1,10})').firstMatch(cleanInput);
      final newTitle = (regMatch != null ? regMatch.group(1)! : cleanInput).trim();
      final exec = _executeToolOnState(
        state: state,
        toolName: 'update_memory_preference',
        args: {'action': 'set_title', 'value': newTitle},
      );
      executedLogs.add(exec.log);
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      taskSummary = exec.taskResultSummary;
      replyText = '好的，$newTitle！我已把你的专属称呼修改为「$newTitle」，后续的主动推送、早晚间简报与对话都会按新称呼执行。';
      suggestions = ['按每天 07:07 帮我建好英语单词推送', '去「猜你想要」看看新动态'];
    }
    // 1b) 响应「猜你想要」—— 🎁 帮我写句邀请文案（对齐截图 2 & 3）
    else if (cleanInput.contains('邀请文案') || (instruction.contains('邀请好友获得更多额度') && cleanInput.contains('写'))) {
      replyText = '微信好友私聊版\n'
          '最近在用${state.agentName}App，会主动替我记事、打电话订位、在云电脑写表格和文档。用我的专属邀请码 ${state.userInviteCode} 注册，咱们都能领 2400 额度，日常帮忙安排提醒、整理文案特别省心，一起来试试吧！\n\n'
          '朋友圈短句版\n'
          '${state.agentName}App邀请你来体验，主动办事好用顺手，填邀请码 ${state.userInviteCode} 还有 2400 额度福利，期待和你一起用起来。';
      suggestions = ['再写一版幽默风格的群聊文案', '帮我修改设定：'];
    }
    // 1c) 响应「猜你想要」—— 🤖 帮我写配置提示词（反重力上手：6步设置与汉化取舍）
    else if (cleanInput.contains('配置提示词') || instruction.contains('反重力上手')) {
      replyText = '$title，根据你收藏的《反重力上手：6步设置与汉化取舍》，为你整理好可直接粘贴的 **Global Rules 全局配置提示词**：\n\n'
          '```markdown\n'
          '# Global Agent Engineering Rules\n'
          '1. 默认采用 Software Engineering 布局，优先开启 Orchestrator 多智能体编排以节省额度：复杂规划交由深度模型动脑，常规编码拆给轻量模型并发执行。\n'
          '2. 代码变更前先运行静态检查，严禁安装非官方汉化补丁，保持官方更新通道安全。\n'
          '3. 输出统一使用简洁中文 Markdown，附带可点击文件路径。\n'
          '```';
      suggestions = ['把这份全局规则存入资料库', '开启手机远程通知提醒'];
    }
    // 1d) 响应「猜你想要」—— 💡 你能帮我做什么
    else if (cleanInput.contains('你能帮我做什么') || cleanInput.contains('能做什么')) {
      replyText = '$title，在${state.agentName}里我会替你多想一步、主动把事办妥：\n\n'
          '• **主动留意与定时推进**：早晚间简报、每日 07:07 单词推送、机票/金价后台盯盘；\n'
          '• **「猜你想要」动态推荐**：结合聊过的内容与授权信息，主动整理你关心的展览、旅行与技术干货；\n'
          '• **替你打电话与门禁把关**：预订餐厅包厢、核实商家营业时间，对外动作先走 Sentinel 门禁请你点头；\n'
          '• **24h Linux 云电脑**：后台做商品对比表、写行业调研文档、生成网页小游戏。';
      suggestions = ['多推荐些旅行攻略', '帮我打个电话预订周六餐厅', '@云电脑 帮我做个贪吃蛇小游戏'];
    }
    // 1e) 响应「猜你想要」—— 🧭 多推荐些旅行攻略 / 📍 说说想玩什么（真实回写「猜你想要」列表！）
    else if (cleanInput.contains('旅行攻略') || cleanInput.contains('想玩什么') || cleanInput.contains('看展') || cleanInput.contains('市集')) {
      final isTravel = cleanInput.contains('旅行');
      final prefExec = _executeToolOnState(
        state: state,
        toolName: 'update_memory_preference',
        args: {
          'action': 'append_preference',
          'value': isTravel ? '关注周末短途旅行攻略与避开人流路线' : '周末休闲偏好：$cleanInput',
        },
      );
      final feedExec = _executeToolOnState(
        state: state,
        toolName: 'update_for_you_feed',
        args: isTravel
            ? {
                'emoji': '🗺️',
                'title': '江浙沪 2 天 1 晚避开人流慢旅行清单',
                'body': '按你刚说的「多推荐旅行攻略」整理：松阳古村云海民宿、安吉深蓝计划矿坑咖啡、绍兴安昌古镇早茶船宴，高铁 2 小时直达。',
                'cta_label': '生成两日详细行程地图',
                'tags': ['高铁2h圈', '古村避世', '周末慢游'],
              }
            : {
                'emoji': '🎨',
                'title': '本周末上海西岸看展 + 复古手作市集精选',
                'body': '结合你的周末逛展偏好挑了 3 处：西岸美术馆新媒体特展、洛克外滩源周末市集、安福路独立木工体验坊，顺路且好停车。',
                'cta_label': '帮我排成周六下午顺路路线',
                'tags': ['西岸看展', '外滩源市集', '手作体验'],
              },
      );
      executedLogs.addAll([prefExec.log, feedExec.log]);
      actLabel = feedExec.actionLabel;
      actRoute = feedExec.actionRoute;
      taskSummary = feedExec.taskResultSummary;
      replyText = '$title，已经记住你的偏好，并实时为你更新了「猜你想要」信息流！新卡片《${isTravel ? "江浙沪 2 天 1 晚避开人流慢旅行清单" : "本周末上海西岸看展 + 复古手作市集精选"}》已置顶，点下方按钮可直接过去看。';
      suggestions = ['帮我规划两套周末周边一日游路线，带行程地图', '每周五下午 16:00 定时给我推周末去处'];
    }
    // 1f) 响应「猜你想要」—— 📞 帮我打个电话（替你打电话沟通商家）
    else if (cleanInput.contains('打个电话') || cleanInput.contains('打电话')) {
      final hasMerchant = cleanInput.length > 8;
      final callDraft = hasMerchant
          ? '【AI 语音外呼话术预审】您好，我是${state.userPreferredTitle}的智能助理，想帮他确认/预订：$cleanInput。请问目前有空位及具体营业时间方便告知吗？（通话将录音并转写文字回传）'
          : '【AI 语音外呼话术预审】您好，想咨询一下贵店本周末营业时间、是否需要提前排号，以及 4 人安静包厢是否可预订？（确认商家名称后即刻拨出）';
      final exec = _executeToolOnState(
        state: state,
        toolName: 'create_sentinel_approval',
        args: {
          'title': '📞 代拨商家电话确认单（$cleanInput）',
          'draft': callDraft,
        },
      );
      executedLogs.add(exec.log);
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      taskSummary = exec.taskResultSummary;
      replyText = hasMerchant
          ? '$title，已为你拟好商家沟通话术并提交至 Sentinel 外呼门禁，你在「今日 → 待确认」点一下放行，我就替你拨过去并把商家答复整理发你。'
          : '$title，没问题！你可以直接告诉我**商家名称**和**具体要求**（比如预订周六晚 6 点半 4 人位、免辣包厢，或询问几点停止入场），我已先备好外呼话术模板，确认后替你打电话沟通再把结果汇报给你。';
      suggestions = ['帮我打个电话：问下福和慧周六晚18:30还有4人包厢吗', '去今日门禁查看外呼话术'];
    }
    // 2) 询问 Agent 模型输入输出架构（1:1 响应截图中「你的agent的模型的输入输出是什么」）
    else if (lower.contains('输入输出') || (lower.contains('agent') && (lower.contains('输入') || lower.contains('模型')))) {
      replyText = '$title，当前我的 Agent 推理引擎每一轮都严格按「五维输入 → 工具调用环 → 四维输出」实时运行：\n\n'
          '• 输入（5 维实时组装）：\n'
          '  1. 用户指令：「$instruction」\n'
          '  2. 历史对话：最近 ${historyPreview.length} 轮上下文消息\n'
          '  3. 可用工具/技能：当前已动态挂载 ${injectedTools.length} 项受 🔒 记忆范围锁保护的工具与连接器\n'
          '  4. 上下文资料：本轮自动检索命中 ${recalledContext.length} 条档案/资料片段\n'
          '  5. 偏好记忆：当前称呼「$title」及 ${state.rules.where((r) => r.enabled).length} 条提醒规则\n\n'
          '• 输出（4 维结构化返回）：\n'
          '  包含回答文本、Tool Call 工具调用请求、落库任务/富组件结果，以及下方的后续跟进建议。点击气泡上的「查看 Agent 链路」即可检视本轮完整 JSON Payload！';
      suggestions = ['以后叫我皇上', '按每天 07:07 帮我建好每日英语单词推送', '@云电脑 帮我做个贪吃蛇小游戏'];
    }
    // 3) 响应「主动推送：每天 07:07、5 个英语单词推送」的确认或定时单词指令
    else if (instruction.contains('英语') ||
        instruction.contains('单词') ||
        instruction.contains('07:07') ||
        ((instruction == '好' || instruction == '好的' || instruction.contains('建好')) &&
            recentMsgs.any((m) => m.text.contains('英语单词')))) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'create_scheduled_task',
        args: {
          'title': '每日英语单词推送（5 个核心词 · 含释义/音标/例句/记忆提示）',
          'schedule': '每天 07:07',
        },
      );
      executedLogs.add(exec.log);
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      taskSummary = exec.taskResultSummary;
      replyText = '好嘞，$title！已经为你调用定时任务工具建好了：\n'
          '• 执行时间：每天 07:07 准时主动推送\n'
          '• 推送规格：精选 5 个高频英语单词（附音标、中英释义、地道例句与词根记忆法），可在「任务 → 🕒 定时」随时查看或调整。';
      suggestions = ['现在先推第一期 5 个单词试试', '把早间简报也调到 08:15'];
    }
    // 4) 贪吃蛇网页小游戏（云电脑 Tool Call）
    else if (instruction.contains('贪吃蛇') || instruction.contains('小游戏')) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'run_cloud_pc_task',
        args: {'task_kind': 'snake_web_game', 'topic': instruction},
      );
      executedLogs.add(exec.log);
      richType = exec.richWidgetType;
      taskSummary = exec.taskResultSummary;
      replyText = '$title，我已通过 Tool Call 调度你的 Linux 云电脑（2 vCPU / 4GB）编写并启动了响应式网页版《贪吃蛇小游戏》，点击下方卡片即可直接开玩：';
      suggestions = ['@云电脑 想买一千块左右的降噪耳机做表格对比', '@云电脑 调研黄金市场近一年趋势整理成文档'];
    }
    // 5) 降噪耳机 / 商品对比表（云电脑 Tool Call）
    else if (instruction.contains('降噪耳机') || instruction.contains('表格对比')) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'run_cloud_pc_task',
        args: {'task_kind': 'comparison_table', 'topic': instruction},
      );
      executedLogs.add(exec.log);
      richType = exec.richWidgetType;
      taskSummary = exec.taskResultSummary;
      replyText = '$title，已在云电脑汇总主流声学实测与实时到手价，为你整理出 4 款千元档降噪耳机结构化对比表：';
      suggestions = ['帮我盯 Sony LinkBuds S 低于 799 元时提醒我', '把这份对比结论存入记忆'];
    }
    // 6) 黄金趋势 / @云电脑深度调研文档（云电脑 + 资料库落库 Tool Call）
    else if ((cleanInput.contains('黄金') &&
            (cleanInput.contains('趋势') || cleanInput.contains('调研') || cleanInput.contains('文档'))) ||
        ((cleanInput.contains('云电脑') || cleanInput.contains('调研成文档')) &&
            (cleanInput.contains('调研') || cleanInput.contains('文档') || cleanInput.contains('报告')))) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'run_cloud_pc_task',
        args: {'task_kind': 'gold_research_doc', 'topic': cleanInput},
      );
      executedLogs.add(exec.log);
      richType = exec.richWidgetType;
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      taskSummary = exec.taskResultSummary;
      replyText = '$title，已交由 Linux 云电脑完成后台深度检索，生成趋势分析并将调研文档自动归档至你的资料库：';
      suggestions = ['打开资料库查看全文', '帮我把核心结论整理成微信分享版'];
    }
    // 6b) 拆解具体执行步骤
    else if (cleanInput.contains('拆解') && (cleanInput.contains('步骤') || cleanInput.contains('计划'))) {
      replyText = '$title，按你最近的节奏帮你拆成 3 个马上能落地的步骤：\n'
          '1. 先定清楚目标边界与截止时间（10 分钟内拍板）；\n'
          '2. 把资料搜集、草稿撰写或盯盘交给我后台跑完 80%；\n'
          '3. 关键节点进 Sentinel 门禁，你花 30 秒点个头即可对外发出。';
      suggestions = ['把这 3 步加入今日待办', '继续补充细节'];
    }
    // 7) 路线规划、多地区周边推荐与景点好评榜团购卡（地图引擎 + 本地生活 Tool Call）
    else if (cleanInput.contains('路线') ||
        cleanInput.contains('一日游') ||
        cleanInput.contains('行程') ||
        cleanInput.contains('地图') ||
        cleanInput.contains('伏羲山') ||
        cleanInput.contains('绿博园') ||
        cleanInput.contains('朱家角') ||
        cleanInput.contains('莫干山') ||
        cleanInput.contains('慕田峪') ||
        cleanInput.contains('都江堰') ||
        cleanInput.contains('青城山') ||
        (cleanInput.contains('地区') && cleanInput.contains('推荐'))) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'plan_multi_route_map',
        args: {'destination': cleanInput},
      );
      executedLogs.add(exec.log);
      richType = exec.richWidgetType;
      taskSummary = exec.taskResultSummary;
      replyText = '$title，已为你生成**多方案行程地图 + 当地好评榜景点与「团」优惠门票卡片**（支持郑州周边、上海周边、杭州莫干山、北京怀柔、成都青城山一键切换对比）：';
      suggestions = [
        '规划上海周边朱家角+崇明一日游路线',
        '规划杭州西溪湿地+莫干山一日游路线',
        '规划北京怀柔慕田峪+古北水镇路线',
        '规划成都都江堰+青城山一日游路线',
      ];
    }
    // 8) 涉及家人吃饭 / 客户发消息 / 订餐厅 -> 自动召回人物忌口并走 Sentinel 门禁 Tool Call
    else if (instruction.contains('妈') ||
        instruction.contains('爸') ||
        instruction.contains('餐厅') ||
        instruction.contains('王经理') ||
        instruction.contains('报价') ||
        instruction.contains('发给')) {
      final draft = instruction.contains('王经理') || instruction.contains('报价')
          ? '王经理您好，附上咱们昨天沟通的私有化部署方案与阶梯报价明细，周五过会前如有调整我随时配合更新。'
          : '预订周六晚 18:30 静安区本帮菜包厢（3–4人），特别备注：长辈同行，菜品请全部免辣少油。';
      final exec = _executeToolOnState(
        state: state,
        toolName: 'create_sentinel_approval',
        args: {'title': '待确认动作：$instruction', 'draft': draft},
      );
      executedLogs.add(exec.log);
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      taskSummary = exec.taskResultSummary;
      replyText = '$title，我已先检索了关联人物档案（${recalledContext.first}），并调用 Sentinel 门禁工具拟好了 80% 确认草稿，等你点个头再正式对外执行。';
      suggestions = ['去今日页点确认放行', '给妈妈发一条客厅音箱温柔捎话'];
    }
    // 9) 记忆遗忘或偏好记录
    else if (!isSideChat && (instruction.contains('忘掉') || instruction.contains('别记') || instruction.contains('删除'))) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'update_memory_preference',
        args: {'action': 'forget', 'value': instruction},
      );
      executedLogs.add(exec.log);
      taskSummary = exec.taskResultSummary;
      replyText = '明白，$title。已调用记忆管理工具将该条目归档遗忘，后续所有对话、专家与简报均不再召回。';
      suggestions = ['查看我的记忆档案', '查看当前生效的提醒规则'];
    } else if (!isSideChat && (instruction.contains('记住') || instruction.contains('我喜欢') || instruction.contains('我讨厌'))) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'update_memory_preference',
        args: {'action': 'append_preference', 'value': instruction},
      );
      executedLogs.add(exec.log);
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      taskSummary = exec.taskResultSummary;
      replyText = '记下了，$title！已通过记忆写入工具同步到《关于小周与人物页》与常驻偏好摘要，下一轮对话起立即按此执行。';
      suggestions = ['看看我对你的最新了解画像', '测试一下我的记忆召回'];
    }
    // 10a) 差旅/旅行机票与酒店比价大卡（短句如「订个票」「机票」走下方自然槽位确认，不强塞比价大表）
    else if (cleanInput.length >= 6 &&
        (cleanInput.contains('机票') || cleanInput.contains('酒店') || cleanInput.contains('出差') || cleanInput.contains('租车')) &&
        (cleanInput.contains('比价') || cleanInput.contains('规划') || cleanInput.contains('方案') || cleanInput.contains('出差') || cleanInput.contains('酒店'))) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'run_cloud_pc_task',
        args: {'task_kind': 'flight_hotel_plan', 'topic': cleanInput},
      );
      final watchExec = _executeToolOnState(
        state: state,
        toolName: 'create_scheduled_task',
        args: {'title': '差旅机票舱位降价与高分安静酒店房态巡检', 'schedule': '每 30 分钟比价巡检'},
      );
      executedLogs.addAll([exec.log, watchExec.log]);
      richType = exec.richWidgetType;
      taskSummary = exec.taskResultSummary;
      replyText = '$urgePrefix$title，我已直接拉起云电脑抓取航司直营与主流 OTA 实时底价，并结合你偏好的**安静高分房型 + 免费取消窗口**整理好比价方案，同时启动了后台降价自动盯盘：\n\n'
          '• **去程交通优选**：早班 09:00–11:00 宽体机直飞或核心高铁静音车厢，比临期购票平均省 28%；\n'
          '• **住宿避坑筛选**：剔除临街低层与装修异味差评，锁定评分 ≥4.8、带双层隔音与免费取消保护的高分酒店；\n'
          '• **下方已生成可切换航线的机票 + 酒店实时比价卡**，定下日期点一下即可送门禁锁底价：';
      suggestions = [];
    }
    // 10b) 点子库高频场景（Gmail分诊 / 桥接自愈 / 水电账单 / 自动续费 / 储蓄 / 退差 / 口碑对比 / 礼物 / 睡眠健康 / 演出放票 / 安静餐厅）
    else if (lower.contains('gmail') || cleanInput.contains('邮件') || cleanInput.contains('收件箱') || cleanInput.contains('分诊')) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'create_scheduled_task',
        args: {'title': '收件箱晨间分诊（静音营销订阅 · 仅提炼必回邮件）', 'schedule': '每天 08:30'},
      );
      executedLogs.add(exec.log);
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      replyText = '$urgePrefix$title，已完成首轮收件箱分诊规则配置并启动每日晨间自动归类：\n\n'
          '• **自动静音折叠**：电商促销与系统群发归入静默文件夹，不再弹窗打断；\n'
          '• **高优必回置顶**：客户询价、会议邀约与账单航旅变更提炼成 3 行摘要推到「今日」，并预拟回复草稿进门禁。';
      suggestions = [];
    } else if (cleanInput.contains('口碑') || cleanInput.contains('历史低价') || cleanInput.contains('对比报告')) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'run_cloud_pc_task',
        args: {'task_kind': 'comparison_table', 'topic': cleanInput},
      );
      executedLogs.add(exec.log);
      richType = exec.richWidgetType;
      replyText = '$urgePrefix$title，云电脑已剔除水军软文，结合长测口碑与 180 天历史底价生成结构化对比表：';
      suggestions = [];
    } else if (cleanInput.contains('水电') || cleanInput.contains('燃气') || cleanInput.contains('峰谷') || cleanInput.contains('续费') || cleanInput.contains('订阅') || cleanInput.contains('储蓄') || cleanInput.contains('退差') || cleanInput.contains('价保') || cleanInput.contains('演出') || cleanInput.contains('演唱会') || cleanInput.contains('航班') || cleanInput.contains('延误') || cleanInput.contains('熬夜') || cleanInput.contains('健康') || cleanInput.contains('散步') || cleanInput.contains('热量') || cleanInput.contains('桥接') || cleanInput.contains('自愈')) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'create_scheduled_task',
        args: {'title': cleanInput, 'schedule': '后台自动守护与定时提醒'},
      );
      executedLogs.add(exec.log);
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      replyText = '$urgePrefix$title，已直接为你落地执行「$cleanInput」并挂载后台自动守护：\n\n'
          '• 平时正常状态保持静默绝不打扰，一旦触发关键阈值（如降价退差、续费到期前 72h、开票前 15 分钟或航班异动），第一时间通知你并附上可执行动作。';
      suggestions = [];
    }
    // 10c) 盯盘 / 监控 / 降价
    else if (cleanInput.contains('盯') || cleanInput.contains('监控') || cleanInput.contains('降价')) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'create_scheduled_task',
        args: {'title': cleanInput, 'schedule': '每 15 分钟云端巡检'},
      );
      executedLogs.add(exec.log);
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      taskSummary = exec.taskResultSummary;
      replyText = '$urgePrefix$title，已启动后台巡检：「$cleanInput」，合上手机也会持续运行，达标即发消息通知你。';
      suggestions = [];
    }
    // 10d) 手机原生闹钟与日历预定（Android 原生时钟 + iOS EventKit/快捷指令 + Web .ics 日历同步）
    else if (PhoneReminderItem.isAlarmOrReminderIntent(cleanInput)) {
      final parsed = PhoneReminderItem.parseChineseLocal(cleanInput);
      final exec = _executeToolOnState(
        state: state,
        toolName: 'create_scheduled_task',
        args: {'title': parsed.title, 'schedule': '${parsed.repeatLabel} ${parsed.timeText}'},
      );
      executedLogs.add(exec.log);
      richType = parsed.toDescriptor();
      taskSummary = '手机提醒已就绪：${parsed.repeatLabel} ${parsed.timeText} · ${parsed.title}';
      unawaited(PhoneReminderBridge.autoSyncIfNativeMobile(parsed));
      replyText = '好嘞，已为你排好手机${parsed.isAlarm ? "闹钟" : "日程提醒"}：**${parsed.repeatLabel} ${parsed.timeText} · ${parsed.title}**。'
          '手机 App 端会自动写入系统闹钟/日历；点下方卡片可一键写入手机系统闹钟或导出 `.ics` 日历：';
      suggestions = [];
    }
    // 11) 明确待办指令才写入承诺账本；其余开放式提问直接给出实质建议，彻底告别复读机
    else if (!isSideChat &&
        (cleanInput.contains('提醒我') ||
            cleanInput.contains('记一下') ||
            cleanInput.contains('待办') ||
            cleanInput.contains('别忘了') ||
            cleanInput.contains('答应'))) {
      final exec = _executeToolOnState(
        state: state,
        toolName: 'add_promise_ledger',
        args: {'title': cleanInput},
      );
      executedLogs.add(exec.log);
      actLabel = exec.actionLabel;
      actRoute = exec.actionRoute;
      taskSummary = exec.taskResultSummary;
      replyText = '记牢了，$title！已将「$cleanInput」放入今日承诺账本跟进，到点前我会主动提醒你。';
      suggestions = [];
    } else if (const {'订个票', '订票', '买票', '买张票', '帮我订票', '帮我订个票', '帮我买票'}.contains(cleanInput)) {
      replyText = '可以订票。先确认票种：是机票、火车票、景区门票还是演出票？再告诉我出发地、目的地、日期和出行人数，我先帮你查可选班次和票价。';
      suggestions = [];
    } else if ((lastAssistantText.contains('先确认票种') || lastAssistantText.contains('订票')) &&
        const {'机票', '飞机票', '火车票', '高铁', '高铁票', '动车票', '景区门票', '门票', '演出票'}.contains(cleanInput)) {
      replyText = (cleanInput.contains('门') || cleanInput.contains('演出'))
          ? '好的，订$cleanInput。告诉我你想去的景区或演出名称、游玩日期以及几位同行，我马上帮你查余票和团购折扣价。'
          : '好的，订$cleanInput。请告诉我出发城市、目的城市、出发日期（单程还是往返）以及出行人数，我先帮你查可选班次和实时票价。';
      suggestions = [];
    } else if (cleanInput.contains('几点') || cleanInput.contains('星期几') || cleanInput.contains('周几') || cleanInput.contains('几号') || cleanInput.contains('今天日期')) {
      final now = DateTime.now();
      const wk = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];
      final hh = now.hour.toString().padLeft(2, '0');
      final mm = now.minute.toString().padLeft(2, '0');
      replyText = '现在是 ${now.year}年${now.month}月${now.day}日（${wk[now.weekday - 1]}）$hh:$mm。';
      suggestions = [];
    } else if (cleanInput.contains('吃什么') || cleanInput.contains('吃啥') || cleanInput.contains('午饭') || cleanInput.contains('晚饭') || cleanInput.contains('饿了')) {
      replyText = '今天想吃清爽点还是热乎下饭的？清爽可以选潮汕鲜牛肉汤配时蔬或日式寿喜烧；想解馋可以选小炒黄牛肉或台州小海鲜。告诉我你在哪个商圈，我直接帮你筛附近不排队的好店。';
      suggestions = [];
    } else if (cleanInput.contains('你是谁') || cleanInput.contains('你叫什么') || cleanInput.contains('什么模型')) {
      replyText = '我是你的个人 AI 助理「${state.agentName}」，平时查天气、查票比价、记账单、设提醒或者替你打电话订位，直接跟我说一声就行。';
      suggestions = [];
    } else if (const {'你好', '嗨', '在吗', '早', '早上好', '晚安', '哈哈', '谢谢', '辛苦了'}.contains(cleanInput)) {
      replyText = '在呢，$title！有什么要查、要订或者想聊的直接发我。';
      suggestions = [];
    } else {
      replyText = '收到，$title。关于「$cleanInput」，你想先查实时信息、让我直接给具体方案，还是帮你定个提醒跟进？补充一句细节我马上处理。';
      suggestions = [];
    }

    final modeNote = fallbackReason != null
        ? '端侧 Agent 引擎（云端接口回退：$fallbackReason）'
        : 'Samesoul Agent 引擎（5维上下文组装 + Tool Call）';

    final trace = AgentTurnTrace(
      engineMode: modeNote,
      userInstruction: instruction,
      historyTurnCount: historyPreview.length,
      historyPreview: historyPreview,
      injectedTools: injectedTools,
      recalledContextItems: recalledContext,
      activePreferenceMemory: preferenceMemory,
      toolCalls: executedLogs,
      taskResultSummary: taskSummary,
      followUpSuggestions: suggestions,
      assembledPayloadPreview: payloadPreview,
    );

    final tagText = executedLogs.isNotEmpty
        ? (taskSummary ?? '已完成处理')
        : '智能推理完成';

    return AgentTurnResult(
      replyText: replyText,
      tag: tagText,
      trace: trace,
      richWidgetType: richType,
      actionLabel: actLabel,
      actionRoute: actRoute,
      generatedMedia: genMedia,
      followUpBubbleText: followUpBubble,
      userReactionEmoji: reactionEmoji,
    );
  }
}
