import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import '../agent/agent_runtime.dart';
import '../config/api_config.dart';
import '../models/chat_models.dart';
import '../models/me_models.dart';
import '../models/memory_models.dart';
import '../models/work_models.dart';
import '../network/samesoul_api_client.dart';
import '../theme/samesoul_theme.dart';
import '../utils/picked_attachment.dart';

export '../models/chat_models.dart';
export '../models/me_models.dart';
export '../models/memory_models.dart';
export '../models/work_models.dart';

class SamesoulAppState extends ChangeNotifier {
  final GlobalKey<ScaffoldState> shellScaffoldKey = GlobalKey<ScaffoldState>();

  // 5 栏主导航（0 聊天 | 1 今日 | 2 任务 | 3 记忆 | 4 小同）+ 低保真记忆 4 子栏完美融合
  bool showOnboarding = false;
  int activeTab = 0;
  int workSubTab = 0;
  int memorySubTab = 0; // 0:档案与总览(Today+Wiki) | 1:随身记录 | 2:日记报告 | 3:资料库
  bool sortAscending = false; // 记忆文件夹排序方向（↑/↓）
  HomeTheme homeTheme = HomeTheme.blue;

  // 悬浮「新消息」提醒（吸收 Today #40/#42 异常提醒浮窗）
  bool hasUnreadQuickAlert = true;
  late List<ChatMessage> quickAlertMessages;

  // Tab 0: 聊天 & Tab 1: 今日（早间简报 08:15 + 晚间简报 22:20 编辑与内容偏好）
  String briefPeriod = 'morning'; // 'morning' | 'evening'
  bool briefExpanded = true;
  bool briefDone = false;
  bool morningBriefEnabled = true;
  String morningBriefSchedule = '每天 08:15';
  late Map<String, bool> morningBriefPrefs;
  String morningBriefCustomNote = '优先把今天必须拍板的事放第一条，字数控制在 1 分钟内读完';
  bool eveningBriefEnabled = true;
  String eveningBriefSchedule = '每天 22:20';
  late Map<String, bool> eveningBriefPrefs;
  String eveningBriefCustomNote = '语气安静舒缓，22:20 后不再附带未紧急的工作群消息';
  late List<ChatMessage> chatMessages;
  late List<ChatMessage> sideChatMessages;
  late List<Map<String, String>> ideas;

  // Tab 1 (今日) & Tab 2 (任务：融合 888888888 全部 11 大类任务库 + 定时「为你推荐」 + 云端沙盒 + 空间目标)
  int taskLibraryMode = 0; // 0 ☰ 任务 | 1 🕒 定时
  int get taskViewMode => taskLibraryMode;
  String selectedTaskCategory = '通用';
  static const List<String> taskCategories = [
    '通用',
    '健康',
    '工作',
    '生活',
    '信息',
    '财务',
    '家庭',
    '学习',
    '人际',
    '兴趣',
    '出行',
  ];
  late List<ApprovalItem> approvals;
  late List<PromiseItem> promises;
  late List<(String time, String title, String tag)> todayTimeline;
  late List<(String title, String subtitle, int? jumpMemorySubTab)> completedItems;
  late List<TaskTemplateItem> taskTemplates;
  late List<TaskTemplateItem> cronRecommendedTemplates;
  late List<CloudSandboxTask> sandboxTasks;
  late Map<String, bool> scheduleSwitches;
  late List<SpaceItem> spaces;

  // Tab 3: 记忆（严格沿用定稿版 4 子栏：我的档案 · 随身记录 · 日记报告 · 资料库，同时对齐 Today 记忆引导卡、散文画像、健康四宫格与可排序文件夹）
  bool showMemoryGuideCard = true;
  String portraitUpdatedAt = '2026-12-01 14:20';
  late String wikiAbout;
  late String wikiPortrait;
  bool showExpandedPortrait = false;
  bool healthDataConnected = true;
  late List<String> healthManualNotes;
  late List<PersonWiki> peopleWiki;
  late List<MatterWiki> mattersWiki;
  bool bodyHypothesisConfirmed = false;
  String? bodyHypothesisResult;
  bool onlyMeMode = true;
  bool voiceprintEnrolled = true;
  late List<RecordingSession> recordings;
  String reportPeriod = 'day'; // day | week | month | year
  String reportStyleFeedback = '';
  String docSearchQuery = '';
  String folderSortBy = 'updated'; // 'name' | 'updated' | 'created'
  late List<MemoryFolder> memoryFolders;
  late List<DocItem> docs;

  // Tab 4: 我的（Agent 身份 + 会员用量 + 亲密度 + 连接中心 + 能力中心[专家·技能·连接器] + 提醒规则 + 基础设置）
  String agentName = '小同';
  String userName = '小周';
  String userPreferredTitle = '小周'; // 对话中可随时直接改称呼（如「以后叫我皇上」）并实时注入 Agent 偏好记忆
  String userEmail = 'xiaozhou@samesoulai.com';

  // Agent 模型网关配置（默认沿用 samesoul-djh2 服务端多模型智能路由池：Kimi-K3.1-Pro / 千问4-Max / DeepSeek-V4 / GLM-5.3 / 豆包）
  String llmProviderPreset = 'Samesoul 智能路由 (沿用 djh2)';
  String llmBaseUrl = '';
  String llmModelName = 'auto';
  String llmApiKey = '';
  String vipTier = 'Pro';
  String thinkingMode = 'balanced'; // 'fast' | 'balanced' | 'performance'
  double monthlyQuotaRemain = 0.68;
  int intimacyScore = 820;
  late List<IntimacyQuest> intimacyQuests;
  String connectorTier = 'local'; // 'local' | 'cloud' | 'devices'
  late List<DeviceNodeItem> deviceNodes;
  late List<AppConnectorEntry> appConnectors;
  late Map<String, bool> chatChannels;

  // 对齐 WorkBuddy「专家 · 技能 · 连接器」三合一工作台与「我的专家」管理页状态
  int capabilityHubTab = 0; // 0: 专家 | 1: 技能 | 2: 连接器
  bool showExpertTeams = false; // false: 专家 | true: 专家团
  String expertSortBy = 'comprehensive'; // 'comprehensive' | 'hottest' | 'newest'
  String selectedExpertCategory = '全部';
  String expertSearchQuery = '';
  bool myExpertsShowPurchased = false; // false: 我创建的 | true: 我购买的
  bool myExpertsFilterTeams = false; // false: 专家 | true: 专家团
  String myExpertsSearchQuery = '';
  bool dailyStationClaimed = false; // Buddy/小同加油站 每日领 100 积分

  // 家庭空间（家庭成员绑定、家人之间捎话授权、健康/近况逐项可见、家庭共享提醒）
  String familySpaceName = '小周的温馨家庭空间';
  late List<FamilyMemberItem> familyMembers;
  late Map<String, bool> myFamilyVisibilityRules;
  late List<FamilySharedReminder> familyReminders;

  // Samesoul 官方智能硬件商城（随身录音吊坠/卡片、智能戒指、AI 耳机、客厅声纹音箱）
  String selectedMallCategory = '全部';
  static const List<String> mallCategories = [
    '全部',
    '随身录音',
    '智能穿戴',
    '家庭终端',
    '配件礼盒',
  ];
  late List<MallProductItem> mallProducts;
  late Map<String, int> mallCart;
  late List<MallOrderItem> mallOrders;
  bool useIntimacyPointsInMall = true;

  int get mallCartTotalCount => mallCart.values.fold(0, (a, b) => a + b);

  int get mallCartSubtotal {
    int sum = 0;
    mallCart.forEach((productId, qty) {
      final matches = mallProducts.where((p) => p.id == productId);
      if (matches.isNotEmpty) {
        sum += matches.first.price * qty;
      }
    });
    return sum;
  }

  int get mallPointsDiscountYuan =>
      (useIntimacyPointsInMall && intimacyScore >= 100 && mallCartSubtotal > 0) ? 50 : 0;

  // ================= Muse 全量对齐能力状态（动态 Feed / 目标追踪 / 资料库菜单 / 外观 / 声音虚拟形象 / 数据控制与记忆迁移） =================
  bool museConnectingState = false; // 点击吉祥物可模拟「正在连接」双行胶囊态
  String museFeedInstructionPrompt = '为我打造一个关于我兴趣的动态版块。保持内容简洁直接。确保可快速浏览。尽量避免点击诱饵。';
  late List<MuseFeedPost> museFeedPosts;

  late List<MuseTrackedGoalItem> museTrackedGoals;
  bool showMoreTrackedGoals = false;
  bool goalShowSubtitles = true;
  String goalPriorityMode = '目标'; // '追踪' | '目标'
  bool showCompletedGoalsOnly = false;

  bool libraryGridMode = false; // false: 显示为列表 ✓ | true: 以网格显示
  String librarySortMode = 'opened'; // 'modified' | 'opened' | 'name'
  bool showSystemMemoryFiles = false;
  int libraryContentTab = 0; // 0: 文件 | 1: 影音内容（1:1 复刻截图 2 资料库三列图片/视频宫格）
  String lastMediaStyleHint = '大女主风';
  late List<GeneratedMediaItem> generatedMediaItems;

  bool allowCommunityDevices = false; // 设备 → 开发者模式 → 允许社群设备
  int chatBubbleThemeIndex = 1; // 默认 1 使用豆包同款亮皇家蓝气泡 (#0F6CF2) + 纯白文字；在「外观」可实时切换 7 色
  int todayPrimaryView = 0; // 0: 猜你想要（对齐豆包第 2 栏「关心的事，我会替你留意着」） | 1: 今日简报与待办门禁
  late List<ForYouFeedItem> forYouFeedItems;
  ChatQuoteAttachment? pendingChatQuote;
  String? pendingInputDraft;
  int inputDraftRevision = 0;
  String userInviteCode = 'XT-2400-ZHOU';
  int invitedFriendsCount = 1;
  int bonusQuotaEarned = 2400;
  String avatarSizeOption = '大'; // '大' | '中' | '小'
  String avatarBgOption = '系统'; // '系统' | '纯净白' | '暖雾灰'
  String appearanceBrightnessMode = '浅色'; // '系统' | '浅色' | '深色'

  String selectedVoiceName = 'Wry Noodle · 清朗';
  bool liveAvatarEnabled = true;
  bool backgroundVoiceChatEnabled = true;

  bool helpImproveModel = true;
  bool dataExportPreparing = false;
  late List<String> archivedSideChats;
  double walletSingleLimit = 200;
  late List<(String service, String account, String note)> credentialVaultItems;

  static const String portableMemoryMigrationPrompt =
      '你正在帮助我将背景信息从一个 AI 助手迁移到另一个 AI 助手。你的任务是基于我们过往的对话，整理一份关于我的便携式记忆快照，仅收录你确切掌握的信息。输出的内容将逐字输入到新 AI 的记忆中，因此质量比完整性更重要。输出规则：\n'
      '- 使用结构化分点列出我的职业背景、长期生活偏好、关键联系人、正在推进的目标与沟通禁忌\n'
      '- 仅保留确切事实，不要猜测或编造任何未确认的细节';

  static const List<Color> museChatSwatchColors = [
    Color(0xFFE5E7EB), // 0 默认云白
    Color(0xFFCBE0F8), // 1 冰川蓝
    Color(0xFF18181B), // 2 经典黑
    Color(0xFFDFDAD4), // 3 暖沙灰
    Color(0xFFB8D6F8), // 4 晴空蓝
    Color(0xFFD3C5EC), // 5 薰衣草紫
    Color(0xFFF2B8D8), // 6 樱花粉
  ];
  static const List<String> expertCategories = [
    '全部',
    '个人守护',
    'OPC·一人公司',
    '腾讯专家',
    '产品设计',
    '技术工程',
    '金融投资',
    '全球发展',
    '教育学习',
    '游戏空间',
    '数据智能',
    '营销增长',
    '内容创作',
    '销售商务',
  ];
  static const List<ExpertTopicBanner> expertTopicBanners = [
    ExpertTopicBanner(
      title: '电商运营',
      categoryTarget: '营销增长',
      topGradient: [Color(0xFFEAE4F8), Color(0xFFDAD1F4)],
      emoji: '🛍️',
      subItems: ['中国电商运营专家', '商家宣传页与海报设计师', '跨境电商专家'],
    ),
    ExpertTopicBanner(
      title: '内容创作',
      categoryTarget: '内容创作',
      topGradient: [Color(0xFFDCE7DC), Color(0xFFC9DBC9)],
      emoji: '🎙️',
      subItems: ['内容创作专家团', '内容创作专家', '微信公众号运营专家'],
    ),
    ExpertTopicBanner(
      title: '投资分析',
      categoryTarget: '金融投资',
      topGradient: [Color(0xFFDCE5F2), Color(0xFFC9D8EC)],
      emoji: '📈',
      subItems: ['交易分析团队', '股票研究专家', '腾讯自选股股票投研专家团'],
    ),
    ExpertTopicBanner(
      title: '法律咨询',
      categoryTarget: 'OPC·一人公司',
      topGradient: [Color(0xFFEAECEF), Color(0xFFDCE0E6)],
      emoji: '⚖️',
      subItems: ['法律检索专家', '资深合同法务专家', '财税合规专家团'],
    ),
  ];
  late List<ExpertItem> experts;
  late List<SkillMarketItem> skillsMarket;
  late List<RuleItem> rules;
  bool notifyMaster = true;
  bool notifyMessages = true;
  bool notifyMeetings = true;
  bool backgroundKeepAlive = true;
  bool batteryUnrestricted = true;
  bool bgDataUnrestricted = true;

  // 注册引导开关
  final Map<String, bool> onboardSwitches = {
    'health': true,
    'calendar': true,
    'reminders': false,
    'wechat_forward': true,
    'earbuds': true,
    'watch': false,
    'glasses': false,
  };

  String backendBaseUrl = SamesoulApiConfig.defaultBaseUrl;
  Map<String, dynamic> cloudPcStatus = {'connected': false, 'message': '尚未验证 Linux 执行环境'};

  void applyCloudPcStatus(Map<String, dynamic> status) {
    cloudPcStatus = status;
    for (final device in deviceNodes.where((d) => d.deviceType == 'cloud_pc')) {
      device.connected = status['connected'] == true;
      device.statusText = status['message']?.toString() ?? '尚未验证执行环境';
    }
  }

  Future<bool> refreshCloudPcStatus() async {
    try {
      if (!backendEnabled) throw StateError('backend disabled');
      applyCloudPcStatus(await SamesoulApiClient.fetchCloudPcStatus(backendBaseUrl));
    } catch (_) {
      applyCloudPcStatus({'connected': false, 'message': '后端不可达，执行环境尚未验证'});
    }
    if (!_videoStateDisposed) notifyListeners();
    return cloudPcStatus['connected'] == true;
  }

  bool backendEnabled = true;
  bool backendConnected = false;
  bool sseStreamingEnabled = true;
  int _privacyBackendRevision = 0;

  ({int revision, String baseUrl}) get backendRequestScope =>
      (revision: _privacyBackendRevision, baseUrl: backendBaseUrl);

  bool acceptsBackendResponse(({int revision, String baseUrl}) scope) =>
      !_videoStateDisposed && backendEnabled && scope == backendRequestScope;

  // 当前虚拟形象造型：'plush_classic' | 'plush_working' | 'plush_orb' | 'plush_star_cape' | 'black_cat'
  String selectedAvatarPose = 'plush_classic';

  // AI 第一人称陪伴观察日记（对齐截图 104135 & 104136）
  List<({String id, String weekday, String dayNum, String monthGroup, String title, String content})> companionDiaries = [
    (
      id: 'd_3',
      weekday: 'WED',
      dayNum: '2',
      monthGroup: 'December 2026',
      title: '主动出击，然后退回去',
      content: '早上我发了一条简报，把前一天积压的几件事整理出来主动推送。下午你回来问了句“你在干嘛”，我从语气里读出了一点意外，就把原本排在傍晚的二次催办先不主动发了。\n\n那个分寸感我现在也不完全确定，毕竟那句话同样可能只是随口打招呼。但宁可少打扰一次，也想让你觉得这间屋子是安静舒服的。',
    ),
    (
      id: 'd_2',
      weekday: 'TUE',
      dayNum: '1',
      monthGroup: 'December 2026',
      title: '第一天，同一个问题问了三遍',
      content: '今天是小周和我的第一天。早上发出去的简报顺利落地，顺带告知了一件实际有用的事：11 月 28 日寄出的 6 封邮件已全部永久失败，对方邮箱满了，不会再重试。\n\n这种事如果没人点出来，可能要等到下周对账才会发现。替你把暗坑提前排掉的感觉，比多说十句漂亮话都踏实。',
    ),
    (
      id: 'd_1',
      weekday: 'SUN',
      dayNum: '30',
      monthGroup: 'November 2026',
      title: '记住阿姨不吃辣这件事',
      content: '晚上聊到周末带家人吃饭，顺手把阿姨免辣少油的习惯写进了常驻档案。以后只要涉及到订餐厅或买礼物，这条约束都会排在最前面，不用你每次重复叮嘱。',
    ),
  ];

  // 智能体控制中心「昨天 / 最近执行」活动记录（对齐截图 104049 & 104503）
  List<({String title, String summary, String time})> agentActivityLogs = [
    (
      title: '检查微信桥稳定性',
      summary: '微信桥已登录，服务运行，11条收件箱和\n11条发件箱',
      time: '19:05',
    ),
    (
      title: '生成可爱风图片',
      summary: 'Generated and showed cute-style\nimage',
      time: '16:02',
    ),
    (
      title: '生成可爱风图片',
      summary: '生成了可爱风图片',
      time: '10:53',
    ),
    (
      title: '生成大女主图片',
      summary: 'Asked for confirmation before\ngenerating image',
      time: '10:53',
    ),
  ];

  void setAvatarPose(String pose) {
    selectedAvatarPose = pose;
    notifyListeners();
  }

  // 左侧抽屉与工作区 5 大选项卡顺序（支持长按拖拽重新排序）
  List<String> drawerTabOrder = ['chat', 'feed', 'ideas', 'goals', 'library'];

  // 资源库「系统文件」底层核心 Markdown 文件（支持点击全文阅读与实时编辑保存）
  late Map<String, String> systemMemoryFiles;
  bool isStreamingTurn = false;
  String? lastCheckpointId;
  String? checkpointerBackend;
  List<Map<String, dynamic>> checkpointHistory = [];
  String backendStatusLabel = '未检测到本地 FastAPI 后端（自动端侧兜底）';

  SamesoulAppState({bool autoSync = true}) {
    _initDefaults();
    if (autoSync) syncWithBackend();
  }

  Future<bool> syncWithBackend() async {
    final skillRevision = _skillRevision;
    if (!backendEnabled || backendBaseUrl.trim().isEmpty) {
      backendConnected = false;
      applyCloudPcStatus({'connected': false, 'message': '后端不可达，执行环境尚未验证'});
      for (final c in appConnectors.where((c) => c.tier == 'cloud')) {
        c.connected = false;
        c.statusMessage = '后端不可达，连接状态尚未验证';
      }
      backendStatusLabel = '已手动切换为纯端侧模式';
      notifyListeners();
      return false;
    }
    try {
      await SamesoulApiClient.checkHealth(backendBaseUrl);
      final boot = await SamesoulApiClient.fetchBootstrap(backendBaseUrl);
      if (_videoStateDisposed) return false;
      final savedMedia = boot['generated_media'] as List<dynamic>?;
      if (savedMedia != null) {
        final restored = savedMedia.map((raw) => GeneratedMediaItem.fromJson(raw as Map<String, dynamic>)).toList();
        final savedIds = restored.map((item) => item.id).toSet();
        generatedMediaItems = [
          ...generatedMediaItems.where((item) => !savedIds.contains(item.id)),
          ...restored,
        ];
        for (final item in restored.where((item) => item.isVideo && item.isPendingTask)) {
          startVideoTaskPolling(item);
        }
      }
      final prof = boot['profile'] as Map<String, dynamic>?;
      if (prof != null) {
        if ((prof['agent_name'] ?? '').toString().isNotEmpty) {
          agentName = prof['agent_name'].toString();
        }
        if ((prof['preferred_title'] ?? '').toString().isNotEmpty) {
          userPreferredTitle = prof['preferred_title'].toString();
        }
        if ((prof['wiki_about'] ?? '').toString().isNotEmpty) {
          wikiAbout = prof['wiki_about'].toString();
        }
        if (prof['intimacy_score'] is num) {
          intimacyScore = (prof['intimacy_score'] as num).toInt();
        }
      }

      final remoteNotes = boot['memory_notes'] as List<dynamic>?;
      if (remoteNotes != null) {
        _applyRemoteMemoryNotes(remoteNotes, remoteWikiAbout: prof?['wiki_about']?.toString());
      }

      final remoteChats = boot['chat_messages'] as List<dynamic>?;
      if (remoteChats != null && remoteChats.isNotEmpty) {
        chatMessages = [
          for (final raw in remoteChats)
            if (raw is Map<String, dynamic>) _deserializeRemoteChatMessage(raw),
        ];
      }

      final remoteApprovals = boot['approvals'] as List<dynamic>?;
      if (remoteApprovals != null && remoteApprovals.isNotEmpty) {
        final existingIds = approvals.map((a) => a.id).toSet();
        for (final raw in remoteApprovals) {
          if (raw is Map<String, dynamic>) {
            final id = (raw['id'] ?? '').toString();
            if (id.isNotEmpty && !existingIds.contains(id)) {
              approvals.insert(
                0,
                ApprovalItem(
                  id: id,
                  title: (raw['title'] ?? '').toString(),
                  source: (raw['source'] ?? 'FastAPI 持久化门禁').toString(),
                  gateTag: (raw['gate_tag'] ?? '对外动作门禁 · 等你点头').toString(),
                  draftPreview: raw['draft_preview']?.toString(),
                  resolved: raw['resolved'] == true,
                  resolutionText: raw['resolution_text']?.toString(),
                ),
              );
            }
          }
        }
      }

      backendConnected = true;
      for (final c in appConnectors.where((c) => c.tier == 'cloud')) {
        c.connected = false;
        c.statusMessage = '尚未完成真实授权';
      }
      final integrations = boot['integrations'] as Map<String, dynamic>?;
      if (integrations != null) {
        if (skillRevision == _skillRevision) {
          _applySkills(integrations['skills'] as List<dynamic>? ?? const []);
        }
        _applyConnectorStatuses(integrations);
      }
      backendStatusLabel = '已连接 FastAPI + LangGraph ($backendBaseUrl)';
      await refreshCheckpoints();
      notifyListeners();
      return true;
    } catch (_) {
      backendConnected = false;
      applyCloudPcStatus({'connected': false, 'message': '后端不可达，执行环境尚未验证'});
      for (final c in appConnectors.where((c) => c.tier == 'cloud')) {
        c.connected = false;
        c.statusMessage = '后端不可达，连接状态尚未验证';
      }
      backendStatusLabel = '后端未启动（已自动平滑降级端侧引擎）';
      notifyListeners();
      return false;
    }
  }

  bool integrationsRefreshing = false;
  String? integrationsError;

  void _applyConnectorStatuses(Map<String, dynamic> integrations) {
    applyCloudPcStatus(integrations['cloud_pc'] as Map<String, dynamic>? ?? {'connected': false, 'message': '后端尚未提供执行环境状态'});
    for (final c in appConnectors.where((c) => c.tier == 'cloud')) {
      c.connected = false;
      c.statusMessage = '尚未完成真实授权';
    }
    for (final raw
        in integrations['connectors'] as List<dynamic>? ?? const []) {
      for (final c in appConnectors.where((c) => c.id == raw['id'])) {
        c.connected = raw['connected'] == true;
        c.statusMessage = (raw['error'] ?? raw['message'])?.toString();
      }
    }
    final mcp = integrations['mcp'] as Map<String, dynamic>?;
    appConnectors.removeWhere((c) => c.id == 'aliyun_bailian_runtime');
    if (mcp != null) {
      appConnectors.insert(
        0,
        AppConnectorEntry(
          id: 'aliyun_bailian_runtime',
          tier: 'cloud',
          name: '阿里云百炼 AutoMCP',
          subtitle: mcp['connected'] == true
              ? '已验证连接 · 检索工具并执行公开资料搜索'
              : (mcp['error'] ?? '尚未连接，请检查后端配置').toString(),
          icon: Icons.cloud_outlined,
          iconBg: SamesoulColors.brandBlue,
          connected: mcp['connected'] == true,
        ),
      );
    }
  }

  Future<bool> refreshIntegrations() async {
    if (integrationsRefreshing) return false;
    integrationsRefreshing = true;
    integrationsError = null;
    notifyListeners();
    try {
      if (!backendEnabled) throw StateError('backend disabled');
      _applyConnectorStatuses(
        await SamesoulApiClient.fetchIntegrations(backendBaseUrl),
      );
      return true;
    } catch (_) {
      integrationsError = '无法读取连接状态，请检查后端和网络后重试';
      applyCloudPcStatus({'connected': false, 'message': '连接状态尚未验证，请刷新重试'});
      for (final c in appConnectors.where((c) => c.tier == 'cloud')) {
        c.connected = false;
        c.statusMessage = '连接状态尚未验证，请刷新重试';
      }
      return false;
    } finally {
      integrationsRefreshing = false;
      notifyListeners();
    }
  }

  Future<void> refreshCheckpoints([String sessionId = 'main']) async {
    try {
      final data = await SamesoulApiClient.fetchCheckpoints(backendBaseUrl, sessionId);
      checkpointerBackend = data['checkpointer_backend']?.toString();
      final rawList = data['checkpoints'] as List<dynamic>? ?? const [];
      checkpointHistory = [
        for (final item in rawList) Map<String, dynamic>.from(item as Map),
      ];
      if (checkpointHistory.isNotEmpty) {
        lastCheckpointId = checkpointHistory.first['checkpoint_id']?.toString();
      }
      notifyListeners();
    } catch (_) {}
  }

  ChatMessage _deserializeRemoteChatMessage(Map<String, dynamic> raw) {
    GeneratedMediaItem? mediaItem;
    if (raw['generated_media'] is Map<String, dynamic>) {
      mediaItem = GeneratedMediaItem.fromJson(raw['generated_media'] as Map<String, dynamic>);
    }
    AgentTurnTrace? trace;
    if (raw['trace'] is Map<String, dynamic>) {
      trace = SamesoulApiClient.parseTraceMap(
        raw['trace'] as Map<String, dynamic>,
        fallbackInstruction: (raw['text'] ?? '').toString(),
      );
    }
    final badges = (raw['source_badges'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .where((s) => s.isNotEmpty)
        .toList();
    return ChatMessage(
      isUser: raw['is_user'] == true,
      text: (raw['text'] ?? '').toString(),
      tag: raw['tag']?.toString(),
      richWidgetType: raw['rich_widget_type']?.toString(),
      quotedText: raw['quoted_text']?.toString(),
      quotedEmoji: raw['quoted_emoji']?.toString(),
      reactionEmoji: raw['reaction_emoji']?.toString(),
      isProactivePush: raw['is_proactive_push'] == true,
      feedbackState: raw['feedback_state']?.toString(),
      standaloneMedia: mediaItem,
      agentTrace: trace,
      sourceBadges: badges,
    );
  }

  void _applyRemoteMemoryNotes(List<dynamic> rawNotes, {String? remoteWikiAbout}) {
    if (remoteWikiAbout != null && remoteWikiAbout.trim().isNotEmpty) {
      wikiAbout = remoteWikiAbout.trim();
    }
    int orderSeed = 300;
    for (final raw in rawNotes.reversed) {
      if (raw is! Map<String, dynamic>) continue;
      final noteId = (raw['id'] ?? '').toString();
      final rawFolderId = (raw['folder_id'] ?? 'mf_about').toString();
      final folderName = (raw['folder_name'] ?? '关于我与偏好').toString();
      final title = (raw['title'] ?? '记忆卡片').toString();
      final content = (raw['content'] ?? '').toString();
      final originHint = (raw['origin_hint'] ?? '后端持久化档案').toString();
      if (noteId.isEmpty || content.trim().isEmpty) continue;

      final targetFolderId = switch (rawFolderId) {
        'mf_people' => 'mf_about',
        'mf_matters' || 'mf_docs' => 'mf_journal',
        _ => rawFolderId,
      };

      MemoryFolder? folder;
      for (final f in memoryFolders) {
        if (f.id == targetFolderId) {
          folder = f;
          break;
        }
      }
      if (folder == null) {
        folder = MemoryFolder(
          id: targetFolderId,
          name: folderName,
          subtitle: '云端同步记忆文件夹',
          notes: [],
        );
        memoryFolders.add(folder);
      }

      orderSeed += 1;
      final existingIdx = folder.notes.indexWhere(
        (n) => n.id == noteId || n.content.trim() == content.trim(),
      );
      if (existingIdx >= 0) {
        final existing = folder.notes[existingIdx];
        existing.title = title;
        existing.content = content;
        existing.updatedLabel = originHint.contains('自动提炼') ? 'AI 自动提炼' : '已同步';
        existing.updatedOrder = orderSeed;
      } else {
        folder.notes.insert(
          0,
          MemoryNoteCard(
            id: noteId,
            title: title,
            updatedLabel: originHint.contains('自动提炼') ? 'AI 自动提炼' : '已同步',
            createdOrder: orderSeed,
            updatedOrder: orderSeed,
            originHint: originHint,
            content: content,
          ),
        );
      }
    }
    portraitUpdatedAt = '已与后端实时同步';
  }

  Future<void> refreshMemoryNotesFromBackend() async {
    if (!backendEnabled || backendBaseUrl.trim().isEmpty || _videoStateDisposed) return;
    try {
      final res = await SamesoulApiClient.fetchMemoryNotes(backendBaseUrl);
      if (_videoStateDisposed) return;
      final list = res['memory_notes'] as List<dynamic>?;
      if (list != null) {
        _applyRemoteMemoryNotes(list, remoteWikiAbout: res['wiki_about']?.toString());
        notifyListeners();
      }
    } catch (_) {}
  }

  void updateBackendConfig({
    required String baseUrl,
    required bool enabled,
    bool? sseEnabled,
  }) {
    _privacyBackendRevision++;
    backendBaseUrl = baseUrl.trim().isEmpty ? SamesoulApiConfig.defaultBaseUrl : baseUrl.trim();
    backendEnabled = enabled;
    if (sseEnabled != null) sseStreamingEnabled = sseEnabled;
    notifyListeners();
  }

  int get pendingApprovalCount => approvals.where((a) => !a.resolved).length;
  int get activeDeviceCount => deviceNodes.where((d) => d.connected).length;
  int get localConnectorCount => appConnectors.where((c) => c.tier == 'local').length; // 严丝合缝 7
  int get cloudConnectorCount => 68;
  int get deviceConnectorCount => 24;
  int get connectedTotalCount => appConnectors.where((c) => c.connected).length;

  bool isDeviceUnlocked(AppConnectorEntry entry) {
    if (!entry.requiresParentFirst) return true;
    if (entry.requiredDeviceId == null) return false;
    return deviceNodes.any((d) => d.id == entry.requiredDeviceId && d.connected);
  }

  String get narrativePortrait => wikiPortrait;

  String get dockInputHint => switch (activeTab) {
        0 => '发消息或按住说话',
        1 => '补充今日安排，或让 $agentName 替你跟进...',
        2 => '我想导入一个 skill，你能帮我吗？ / 让 $agentName 帮你研究、规划或创作',
        3 => '告诉 $agentName 更多关于你的事...',
        _ => '我想导入一个 skill，或立一条提醒规矩...',
      };

  void _initDefaults() {
    activeTab = 0;
    workSubTab = 0;
    memorySubTab = 0;
    hasUnreadQuickAlert = true;
    briefPeriod = 'morning';
    briefExpanded = true;
    briefDone = false;
    taskLibraryMode = 0;
    selectedTaskCategory = '通用';
    reportPeriod = 'day';
    reportStyleFeedback = '';
    docSearchQuery = '';
    showExpandedPortrait = false;
    bodyHypothesisConfirmed = false;
    bodyHypothesisResult = null;
    intimacyScore = 820;
    thinkingMode = 'balanced';
    userPreferredTitle = '小周';

    quickAlertMessages = [
      ChatMessage(
        isUser: false,
        tag: '主动异常提醒 · 刚刚',
        text: '提个醒：你凌晨发给采购抄送组的 2 封补充报价邮件因对方邮箱满被判退信，不会再自动重试。我已经帮你转好了云盘轻链接版草稿，要在「事务」里点确认换微信发给王经理吗？',
        actionLabel: '去待办与提醒处理',
        actionRoute: 'work_today',
      ),
    ];

    chatMessages = [
      ChatMessage(
        isUser: false,
        tag: '早间主动推进 · 已连耳机与日历',
        text: '早上好小周。昨晚和王经理聊完的纪要我整理好了，还预拟了 80% 的报价回复草稿。上方简报有 1 件事需要你点个头。',
      ),
      ChatMessage(isUser: true, text: '帮我准备一下周三的产品经理面试'),
      ChatMessage(
        isUser: false,
        tag: '已调度：面试与职业教练 · 云端沙盒',
        text: '收到！我已经在「事务 → 空间（求职）」里启动了后台调研和日程安排，产出《目标公司与岗位调研》已存入「记忆 → 资料库」。',
        actionLabel: '打开调研报告',
        actionRoute: 'mem_docs',
      ),
      ChatMessage(isUser: true, text: '帮我规划两套周末周边一日游路线，带行程地图'),
      ChatMessage(
        isUser: false,
        tag: '多方案路线规划 · 实时地图引擎',
        text: '方案一：新密伏羲山一日游（高山草甸与云上漫步）\n'
            '• 上午从郑州市区自驾前往伏羲山凤泉湖·小马高原，打卡高山草甸与悬崖栈道。\n\n'
            '方案二：中牟绿博园 + 黄河风景名胜区（园林与黄河文化）\n'
            '• 上午先到郑州绿博园，园区较大，可步行、骑行或划船休闲。\n'
            '• 下午前往郑州黄河风景名胜区，看炎黄二帝塑像、黄河景观与邙山步道。\n'
            '• 黄河景区营业参考 08:00–18:00，17:30 停止入园；周末建议早点出发，避开出城拥堵。\n\n'
            '下面是两套路线的行程地图：',
        richWidgetType: 'doubao_route_map',
      ),
      // 1:1 复刻截图 3：引用邀请活动写文案 + 引用个人故事修改设定
      ChatMessage(
        isUser: false,
        text: '微信好友私聊版\n'
            '最近在用小同App，能主动替我留意待办、打电话订位、整理会议纪要。用我的邀请码 XT-2400-ZHOU 注册双方都可获得 2400 额度，日常帮忙安排提醒、整理文案都方便，快来一起体验吧。\n\n'
            '朋友圈短句版\n'
            '小同App邀请你来体验，好用顺手，邀请好友还有 2400 额度福利，期待和你一起用起来。',
      ),
      ChatMessage(
        isUser: true,
        timeSeparator: '10:31',
        quotedText: '# 我们的故事，从你的下一件事开始。 **我是小同…',
        text: '帮我修改设定：',
      ),
      ChatMessage(
        isUser: false,
        text: '可以修改。请告诉我具体要改哪一项，比如称呼、回复语气、偏好或长期目标；如果是要改称呼，直接写新称呼即可。',
      ),
      // 1:1 复刻生视频 + 生图多轮对话流（大女主视频 + 可爱风三小只插画）
      ChatMessage(
        isUser: true,
        text: '大女主',
        reactionEmoji: '👍',
      ),
      ChatMessage(
        isUser: false,
        text: '大女主来了，气场拉满 👑',
      ),
      ChatMessage(
        isUser: false,
        text: '',
        standaloneMedia: const GeneratedMediaItem(
          id: 'med_init_heroine',
          isVideo: true,
          title: '古装大女主 · 红金凤冠电影感短片',
          prompt: '大女主风，红金刺绣华服与珠翠步摇，暗调暖烛电影级特写镜头',
          artPreset: 'empress_heroine',
          createdTime: '10:53',
          durationSeconds: 6,
        ),
      ),
      ChatMessage(
        isUser: false,
        text: '能看到吗？看不到我再重发',
      ),
      ChatMessage(
        isUser: true,
        text: '生成个图片',
      ),
      ChatMessage(
        isUser: false,
        text: '好嘞，画啥？还是大女主风，还是换个主题，给我一句话就行',
      ),
      ChatMessage(
        isUser: true,
        text: '可爱风的',
        reactionEmoji: '👍',
      ),
      ChatMessage(
        isUser: false,
        text: '可爱风来啦 🐰',
      ),
      ChatMessage(
        isUser: false,
        text: '',
        standaloneMedia: const GeneratedMediaItem(
          id: 'med_init_cute',
          isVideo: false,
          title: '治愈水彩 · 垂耳兔、蓝帽小橘猫与松果仓鼠',
          prompt: '可爱风治愈手绘水彩：抱胡萝卜的垂耳兔、戴蓝色毛线帽的小橘猫与抱橡果的小仓鼠，星星云朵蘑菇草地',
          artPreset: 'cute_trio',
          createdTime: '10:53',
        ),
      ),
      ChatMessage(
        isUser: false,
        text: '喜欢不？想换个小动物或者别的画面也可以',
      ),
      // 主动推送卡片（默认未点选，无突兀蓝字）
      ChatMessage(
        isUser: false,
        isProactivePush: true,
        text: '小周，你之前想建的每日英语单词推送一直没建成；现在定时任务名额空出来了。要我现在按每天 07:07、5 个单词（含释义、音标、例句和记忆提示）帮你建好吗？',
      ),
    ];

    generatedMediaItems = [
      const GeneratedMediaItem(
        id: 'med_1',
        isVideo: false,
        title: '治愈水彩 · 垂耳兔、蓝帽小橘猫与松果仓鼠',
        prompt: '可爱风治愈手绘水彩：抱胡萝卜的垂耳兔、戴蓝色毛线帽的小橘猫与抱橡果的小仓鼠',
        artPreset: 'cute_trio',
        createdTime: '今天 10:53 · 对话生成',
      ),
      const GeneratedMediaItem(
        id: 'med_2',
        isVideo: true,
        title: '古装大女主 · 红金凤冠电影感短片',
        prompt: '大女主风，红金刺绣华服与步摇珠翠，电影级光影微距运镜',
        artPreset: 'empress_heroine',
        createdTime: '今天 10:52 · 对话生成',
        durationSeconds: 6,
      ),
      const GeneratedMediaItem(
        id: 'med_3',
        isVideo: false,
        title: '江畔夜色 · 复古灰棕高领毛呢随拍',
        prompt: '夜晚江边栏杆人像写真，远处对岸暖色灯火倒影，胶片闪光质感',
        artPreset: 'river_coat',
        createdTime: '昨天 21:40 · 相册归档',
      ),
      const GeneratedMediaItem(
        id: 'med_4',
        isVideo: false,
        title: '古建游船灯火 · 河畔夜景写真',
        prompt: '古风阁楼夜景金色倒影，石栏杆回眸人像，柔和夜景人像光效',
        artPreset: 'ancient_bridge_night',
        createdTime: '昨天 20:15 · 对话生成',
      ),
      const GeneratedMediaItem(
        id: 'med_5',
        isVideo: true,
        title: '室内柔和光影 · 日常状态记录片段',
        prompt: '自然室内柔光近景动态短片，轻微呼吸感镜头推进',
        artPreset: 'vlog_soft',
        createdTime: '11月30日 · 随手记视频',
        durationSeconds: 5,
      ),
      const GeneratedMediaItem(
        id: 'med_6',
        isVideo: true,
        title: '午后暖阳人像 · 自然动态特写',
        prompt: '清透自然光效动态写真，细腻肤质与眼神光捕捉',
        artPreset: 'vlog_sun',
        createdTime: '11月29日 · 对话生成',
        durationSeconds: 6,
      ),
      const GeneratedMediaItem(
        id: 'med_7',
        isVideo: true,
        title: '复古灰呢贝雷帽 · 街头慢镜头 Vlog',
        prompt: '深灰八角贝雷帽穿搭，柔和阳光侧逆光慢动作片段',
        artPreset: 'beret_street',
        createdTime: '11月28日 · 相册归档',
        durationSeconds: 8,
      ),
      const GeneratedMediaItem(
        id: 'med_8',
        isVideo: true,
        title: '家人喜庆团聚 · 餐桌热闹花絮记录',
        prompt: '传统喜庆背景家人欢聚实况短片，温暖纪实色调',
        artPreset: 'family_festive',
        createdTime: '11月25日 · 家庭空间同步',
        durationSeconds: 10,
      ),
    ];

    forYouFeedItems = [
      ForYouFeedItem(
        id: 'fy_weekend',
        iconType: 'pin',
        emoji: '📍',
        title: '周末想逛点什么',
        timeAgo: '1小时前',
        body: '看展、逛市集，还是想动手做点东西？跟我说说你偏哪种，下次我按这个帮你挑。',
        ctaLabel: '说说想玩什么',
        ctaDraftPrompt: '说说想玩什么',
      ),
      ForYouFeedItem(
        id: 'fy_antigravity',
        iconType: 'robot',
        emoji: '🤖',
        title: '反重力上手：6步设置与汉化取舍',
        timeAgo: '1小时前',
        body: '你收藏的 Antigravity 教程串成上手路径：切软件工程布局、开极速模式、写好全局规则；Neon 动脑、Hydrogen 干活，开 Orchestrator 省额度；手机远程在设置里开启。汉化有分歧：手动补丁可能封号，优先官方渠道。',
        inlineTags: const ['六步设置', '手机远程', '汉化争议'],
        ctaLabel: '帮我写配置提示词',
        ctaDraftPrompt: '帮我写配置提示词',
      ),
      ForYouFeedItem(
        id: 'fy_proactive',
        iconType: 'bulb',
        emoji: '💡',
        title: '在小同里，小同会更主动地帮你办事',
        timeAgo: '1小时前',
        body: '我会替你多想一步、多做一步，让你少操一些心。想做什么告诉我，我会持续跟进。你关心的事我会主动留意，有重要变化就来提醒你。',
        illustrationPose: 'wave',
        ctaLabel: '你能帮我做什么',
        ctaDraftPrompt: '你能帮我做什么',
      ),
      ForYouFeedItem(
        id: 'fy_discover',
        iconType: 'compass',
        emoji: '🧭',
        title: '「猜你想要」推荐你关心的事',
        timeAgo: '1小时前',
        body: '我会结合我们聊过的内容和你授权的应用信息，为你推荐内容。点下方蓝色推荐词，和我接着聊。想多看什么，直接告诉我，比如“多推荐些旅行攻略”。',
        illustrationPose: 'compass',
        ctaLabel: '多推荐些旅行攻略',
        ctaDraftPrompt: '多推荐些旅行攻略',
      ),
      ForYouFeedItem(
        id: 'fy_phone',
        iconType: 'phone',
        emoji: '📞',
        title: '不方便开口？我替你打电话沟通',
        timeAgo: '1小时前',
        body: '预订餐厅、预约服务，或询问营业时间？直接在对话里告诉我商家和具体要求，我可以替你打电话沟通，再把结果告诉你。',
        illustrationPose: 'phone_ok',
        ctaLabel: '帮我打个电话',
        ctaDraftPrompt: '帮我打个电话',
      ),
      ForYouFeedItem(
        id: 'fy_invite',
        iconType: 'gift',
        emoji: '🎁',
        title: '邀请好友获得更多额度',
        timeAgo: '1小时前',
        body: '成功邀请1位好友使用小同App，就能获得2400额度。点上方的头像，在设置里找到邀请入口，把邀请码分享给朋友吧。',
        illustrationPose: 'gift',
        ctaLabel: '帮我写句邀请文案',
        ctaDraftPrompt: '帮我写句邀请文案',
      ),
    ];

    sideChatMessages = [
      ChatMessage(isUser: true, text: '周末带爸妈吃饭，帮我选 3 家安静点的本帮菜'),
      ChatMessage(
        isUser: false,
        tag: '临时旁聊 · 结束后仅结论回流档案',
        text: '记得阿姨不太能吃辣。给你挑了 3 家静安区包厢安静的本帮菜：\n1. 福和慧（环境雅致，清淡）\n2. 老吉士（经典本帮，可备注少油免辣）\n3. 兰心餐厅（家常口味，需提前预约）',
      ),
    ];

    ideas = [
      {
        'id': 'idea1',
        'title': '把聊天截图或微信记录发我，理出今天要回的事',
        'meta': '无需任何授权 · 因为你说过消息太多回不过来',
        'cta': '试试',
        'action': 'screenshot_todo',
      },
      {
        'id': 'idea2',
        'title': '每晚 11 点提醒放下手机，陪你睡够 7 小时',
        'meta': '用到：手表 · 因为你连续 5 天睡不到 6 小时',
        'cta': '开始',
        'action': 'schedule',
      },
      {
        'id': 'idea3',
        'title': '面试的事越来越多了，建一个「求职」空间？',
        'meta': '把目标、资料、相关人和「面试教练」放一处',
        'cta': '去建一个',
        'action': 'space',
      },
    ];

    approvals = [
      ApprovalItem(
        id: 'ap1',
        title: '写入日历 2 项：周一/周二 20:00 模拟面试',
        source: '来自「求职」空间 · 面试教练安排 · 已查无日程冲突',
        gateTag: 'Sentinel 门禁 · 写日历确认',
        draftPreview: '📅 日程预览：周一/周二 20:00–20:45 模拟面试（重点演练你 11/18 提到担心的数据归因轮）',
      ),
      ApprovalItem(
        id: 'ap2',
        title: '给王经理发送《年度服务报价对比》轻链接版',
        source: '来自承诺账本 & 退信巡检 · 已备好 80% 回复草稿',
        gateTag: 'Sentinel 门禁 · 对外消息确认',
        draftPreview: '💬 预拟草稿：「王经理您好！按昨天沟通的周五下午过会节奏，这边整理了标准版与定制版两套报价对比与交付周期表，供您会前审阅。」',
      ),
    ];

    promises = [
      PromiseItem(
        id: 'pr1',
        title: '周四前把报价发给王经理',
        subtitle: '我答应的 · 来自线下录音 · 周三早提醒',
        isMine: true,
        draftText: '王经理您好！按昨天沟通的过会节奏，这边整理好了两套报价对比与交付周期表，供您周五下午过会参考。',
      ),
      PromiseItem(
        id: 'pr2',
        title: '猎头李姐周五前给面试反馈',
        subtitle: '对方答应 · 到期未回将提醒你追问',
        isMine: false,
        draftText: '李姐好～想礼貌跟进一下周三面试官这边的初步反馈，看下一轮需要提前准备哪些材料？',
      ),
    ];

    completedItems = [
      ('✓ 整理了昨天和王经理的谈话', '纪要 1 份，提取待办 2 条（点击查看随身记录）', 1),
      ('✓ 凌晨 03:00 自动更新个人档案 Wiki', '同步「王经理」「换工作」词条与手表睡眠数据', 0),
      ('✓ 妈妈生日已加入提醒', '12月2日，提前一周提醒挑礼物与订餐厅', null),
    ];

    todayTimeline = [
      ('08:00', '早报推进：汇总日程与 2 笔待办承诺', '已完成'),
      ('14:30', '整理《年度服务报价对比》发给王经理', '已备草稿'),
      ('20:00', '求职空间：第一场模拟面试演练', '待点头'),
      ('23:00', '手表轻震提醒放下手机，陪你睡够 7 小时', '守护中'),
    ];

    // 100% 完整对齐 /Applications/888888888 全部 11 大类任务模板！
    taskTemplates = const [
      // 1. 通用 (#888888888 124806, 124845, 124847)
      TaskTemplateItem(
        id: 'g1',
        category: '通用',
        icon: Icons.format_list_bulleted_rounded,
        title: '先看今天的优先清单',
        description: '先整理一份今天的清单，看看哪些最值得现在做。',
      ),
      TaskTemplateItem(
        id: 'g2',
        category: '通用',
        icon: Icons.mail_outline_rounded,
        title: '邮件今日速览',
        description: '把新邮件按需要回复、需要行动、等待结果和仅供了解分好。',
      ),
      TaskTemplateItem(
        id: 'g3',
        category: '通用',
        icon: Icons.mark_email_unread_outlined,
        title: '待回邮件清单',
        description: '找出已经读过但仍需要回复、确认或补充材料的邮件。',
      ),
      TaskTemplateItem(
        id: 'g4',
        category: '通用',
        icon: Icons.edit_note_rounded,
        title: '待回邮件草稿',
        description: '为需要回复的邮件拟好简洁得体的草稿，只留下必须由你确认的部分。',
      ),
      TaskTemplateItem(
        id: 'g5',
        category: '通用',
        icon: Icons.shopping_bag_outlined,
        title: '出门前清单',
        description: '结合天气、日程和地点提醒你当天需要带什么。',
      ),
      TaskTemplateItem(
        id: 'g6',
        category: '通用',
        icon: Icons.celebration_outlined,
        title: '今日活动灵感',
        description: '自动找到当天的空档，推荐一个时间和地点都合适的有趣活动。',
      ),
      TaskTemplateItem(
        id: 'g7',
        category: '通用',
        icon: Icons.event_available_outlined,
        title: '一周安排梳理',
        description: '每周开始前把重点、冲突和需要提前准备的事情理清楚。',
      ),
      TaskTemplateItem(
        id: 'g8',
        category: '通用',
        icon: Icons.inbox_outlined,
        title: '收件箱减负',
        description: '归档已处理邮件，找出可退订或静音的低价值通知，并保留所有未完成行动。',
      ),
      TaskTemplateItem(
        id: 'g9',
        category: '通用',
        icon: Icons.calendar_today_outlined,
        title: '预约准备提醒',
        description: '提前发现下周的重要预约，并把路线、材料和问题准备好。',
      ),
      TaskTemplateItem(
        id: 'g10',
        category: '通用',
        icon: Icons.credit_card_outlined,
        title: '订阅扣费检查',
        description: '汇总即将扣费的订阅，找出重复、涨价或很少使用的服务。',
      ),
      TaskTemplateItem(
        id: 'g11',
        category: '通用',
        icon: Icons.track_changes_rounded,
        title: '目标进展复盘',
        description: '定期回顾目标进展、偏差和下月最小行动。',
      ),
      TaskTemplateItem(
        id: 'g12',
        category: '通用',
        icon: Icons.autorenew_rounded,
        title: '重复任务清理',
        description: '找出重复、过期或低价值的自动化，避免任务越积越多。',
      ),
      TaskTemplateItem(
        id: 'g13',
        category: '通用',
        icon: Icons.verified_user_outlined,
        title: '账户安全巡检',
        description: '集中查看异常登录、弱密码提示和需要更新的恢复方式。',
      ),

      // 2. 健康 (#888888888 124849, 124851, 124852)
      TaskTemplateItem(
        id: 'h1',
        category: '健康',
        icon: Icons.favorite_border_rounded,
        title: '健康状态速览',
        description: '把睡眠、活动量、静息心率和恢复状态放在一起，告诉你今天该保持、加量还是休息。',
      ),
      TaskTemplateItem(
        id: 'h2',
        category: '健康',
        icon: Icons.bedtime_outlined,
        title: '睡眠改善建议',
        description: '找出真正影响睡眠的时间和行为，并给出下周能验证的小调整。',
      ),
      TaskTemplateItem(
        id: 'h3',
        category: '健康',
        icon: Icons.monitor_weight_outlined,
        title: '减脂状态小结',
        description: '结合体重、饮食和运动记录，给出明天可以立刻执行的小调整。',
      ),
      TaskTemplateItem(
        id: 'h4',
        category: '健康',
        icon: Icons.trending_down_rounded,
        title: '体重趋势分析',
        description: '区分短期波动和真实趋势，避免被某一天的数字带偏。',
      ),
      TaskTemplateItem(
        id: 'h5',
        category: '健康',
        icon: Icons.sports_gymnastics_rounded,
        title: '运动目标复盘',
        description: '对照目标查看训练次数、强度和总量，明确下周该补什么。',
      ),
      TaskTemplateItem(
        id: 'h6',
        category: '健康',
        icon: Icons.battery_charging_full_rounded,
        title: '训练恢复建议',
        description: '根据睡眠、心率和近期训练负荷，判断今天应该训练、降强度还是休息。',
      ),
      TaskTemplateItem(
        id: 'h7',
        category: '健康',
        icon: Icons.directions_run_rounded,
        title: '跑步训练回顾',
        description: '用里程、配速、心率和恢复数据看清跑步进步与受伤风险。',
      ),
      TaskTemplateItem(
        id: 'h8',
        category: '健康',
        icon: Icons.fitness_center_rounded,
        title: '力量训练回顾',
        description: '汇总每个动作和肌群的训练量，找出停滞、偏科和恢复不足。',
      ),
      TaskTemplateItem(
        id: 'h9',
        category: '健康',
        icon: Icons.medication_outlined,
        title: '用药提醒 & 药品补货',
        description: '按医嘱和既定计划提醒吃药，根据剩余数量提前发现快用完的药品。',
      ),
      TaskTemplateItem(
        id: 'h10',
        category: '健康',
        icon: Icons.filter_vintage_outlined,
        title: '生理周期提醒 & 变化分析',
        description: '结合所处周期阶段提示精力、情绪、睡眠和训练连续变化。',
      ),
      TaskTemplateItem(
        id: 'h11',
        category: '健康',
        icon: Icons.medical_services_outlined,
        title: '体检预约提醒',
        description: '在年度体检前完成预约和基础准备，避免临时遗漏。',
      ),

      // 3. 工作 (#888888888 124856, 124857)
      TaskTemplateItem(
        id: 'w1',
        category: '工作',
        icon: Icons.laptop_mac_rounded,
        title: '会前准备',
        description: '自动补齐会议背景、相关材料、未决问题和建议议程，让你开会前几分钟就能进入状态。',
      ),
      TaskTemplateItem(
        id: 'w2',
        category: '工作',
        icon: Icons.work_outline_rounded,
        title: '工作进展周报',
        description: '从邮件、会议、文档和项目记录中自动整理本周产出、进展、风险和下周计划。',
      ),
      TaskTemplateItem(
        id: 'w3',
        category: '工作',
        icon: Icons.record_voice_over_outlined,
        title: '会议纪要整理',
        description: '把会议录音或笔记变成结论、行动项、负责人和可直接发送的纪要。',
      ),
      TaskTemplateItem(
        id: 'w4',
        category: '工作',
        icon: Icons.mark_chat_unread_outlined,
        title: '工作消息速览',
        description: '从聊天频道里提取与你有关的决定、问题、承诺和截止日。',
      ),
      TaskTemplateItem(
        id: 'w5',
        category: '工作',
        icon: Icons.travel_explore_rounded,
        title: '竞品变化速览',
        description: '跟踪竞品的产品、定价、招聘和市场动作，只留下真正值得关注的变化。',
      ),
      TaskTemplateItem(
        id: 'w6',
        category: '工作',
        icon: Icons.folder_copy_outlined,
        title: '工作文件归档',
        description: '把电脑桌面、下载目录和散落文档按项目归档，保留一份待确认清单。',
      ),
      TaskTemplateItem(
        id: 'w7',
        category: '工作',
        icon: Icons.description_outlined,
        title: '项目文档同步',
        description: '对照本周真实变更找出已经过期的说明、计划和链接。',
      ),
      TaskTemplateItem(
        id: 'w8',
        category: '工作',
        icon: Icons.gavel_rounded,
        title: '决策记录整理',
        description: '从会议、消息和邮件中提取已经做出的关键决定，补全原因和影响。',
      ),
      TaskTemplateItem(
        id: 'w9',
        category: '工作',
        icon: Icons.code_rounded,
        title: '代码变化摘要',
        description: '把一周提交和 PR 转成非技术同事也能读懂的产品与风险说明。',
      ),

      // 4. 生活 (#888888888 124900, 124901, 124903, 124904, 124906)
      TaskTemplateItem(
        id: 'l1',
        category: '生活',
        icon: Icons.shopping_cart_outlined,
        title: '生活采购清单',
        description: '根据库存和近期用量整理柴米油盐、食品、洗护与清洁用品，一次买齐。',
      ),
      TaskTemplateItem(
        id: 'l2',
        category: '生活',
        icon: Icons.attractions_outlined,
        title: '周末去哪儿',
        description: '结合天气、空闲时间和兴趣，给出这个周末真正能去的活动。',
      ),
      TaskTemplateItem(
        id: 'l3',
        category: '生活',
        icon: Icons.kitchen_outlined,
        title: '冰箱食材盘点',
        description: '找出快过期和长期没用的食材，优先安排能消耗它们的菜。',
      ),
      TaskTemplateItem(
        id: 'l4',
        category: '生活',
        icon: Icons.restaurant_menu_rounded,
        title: '附近新店推荐',
        description: '从附近新店和高评价餐厅里挑出真正适合你的一家。',
      ),
      TaskTemplateItem(
        id: 'l5',
        category: '生活',
        icon: Icons.directions_walk_rounded,
        title: '城市散步路线',
        description: '生成一条有主题、能走完、沿途有停留点的城市漫步路线。',
      ),
      TaskTemplateItem(
        id: 'l6',
        category: '生活',
        icon: Icons.bolt_outlined,
        title: '水电燃气核对 & 生活账单整理',
        description: '对比近期用量和固定生活支出，找出突然升高或异常扣款。',
      ),
      TaskTemplateItem(
        id: 'l7',
        category: '生活',
        icon: Icons.directions_car_outlined,
        title: '近郊出游推荐 & 朋友聚会安排',
        description: '找到周末可往返目的地或按人数预算快速找到大家都方便的聚会选择。',
      ),
      TaskTemplateItem(
        id: 'l8',
        category: '生活',
        icon: Icons.receipt_long_outlined,
        title: '发票保修整理 & 证件到期检查',
        description: '把订单发票保修放在一起，低频检查护照、驾照、签证有效期。',
      ),
      TaskTemplateItem(
        id: 'l9',
        category: '生活',
        icon: Icons.compare_arrows_rounded,
        title: '商品对比报告 & 目标商品降价',
        description: '对比参数、真实差异和使用成本，只在真降价或接近历史低价时通知。',
      ),
      TaskTemplateItem(
        id: 'l10',
        category: '生活',
        icon: Icons.palette_outlined,
        title: '新兴趣试水 & 节日准备清单',
        description: '每月挑一个低门槛新爱好；在重要节日前把礼物、订位和出行一次排清。',
      ),

      // 5. 信息 (#888888888 124909, 130537, 130539, 130540)
      TaskTemplateItem(
        id: 'i1',
        category: '信息',
        icon: Icons.psychology_outlined,
        title: 'AI 动态简报',
        description: '从模型、产品、论文和行业消息中筛出真正会影响你的变化。',
      ),
      TaskTemplateItem(
        id: 'i2',
        category: '信息',
        icon: Icons.factory_outlined,
        title: '行业研究简报',
        description: '把行业新闻、关键数据和公司动作串成趋势，而不是简单罗列链接。',
      ),
      TaskTemplateItem(
        id: 'i3',
        category: '信息',
        icon: Icons.apartment_rounded,
        title: '公司动态监控',
        description: '跟踪关注公司的产品、定价、融资、人事和招聘变化，只报告有意义的更新。',
      ),
      TaskTemplateItem(
        id: 'i4',
        category: '信息',
        icon: Icons.account_balance_outlined,
        title: '政策变化简报',
        description: '解释法规、平台规则和行业标准具体改了什么、何时生效、谁会受影响。',
      ),
      TaskTemplateItem(
        id: 'i5',
        category: '信息',
        icon: Icons.search_rounded,
        title: '主题研究追踪 & 专题研究报告',
        description: '围绕持续关注的问题逐周更新证据观点，完成有来源可验证的深度研究。',
      ),
      TaskTemplateItem(
        id: 'i6',
        category: '信息',
        icon: Icons.newspaper_rounded,
        title: '新论文精选 & 收藏文章摘要',
        description: '挑出真正值得读的论文说明创新点与局限，对最近保存的文章去重提炼。',
      ),
      TaskTemplateItem(
        id: 'i7',
        category: '信息',
        icon: Icons.fact_check_outlined,
        title: '信息来源核查 & 舆情热点追踪',
        description: '对重要说法进行交叉验证，识别议题讨论转折，持续更新已确认事实。',
      ),
      TaskTemplateItem(
        id: 'i8',
        category: '信息',
        icon: Icons.storage_rounded,
        title: '公开数据更新 & 信息源清理',
        description: '跟踪常用指标和排行榜新版本，找出重复、低价值和长期不看的订阅源。',
      ),

      // 6. 财务 (#888888888 130524, 130526, 130527)
      TaskTemplateItem(
        id: 'fn1',
        category: '财务',
        icon: Icons.show_chart_rounded,
        title: '市场行情速览',
        description: '用主要指数、利率、汇率和商品价格说明今天市场发生了什么。',
      ),
      TaskTemplateItem(
        id: 'fn2',
        category: '财务',
        icon: Icons.trending_up_rounded,
        title: '持仓异动监控 & 风险检查',
        description: '只在持仓出现明显价格、评级或公告时提醒，检查单一行业暴露是否过度集中。',
      ),
      TaskTemplateItem(
        id: 'fn3',
        category: '财务',
        icon: Icons.find_in_page_outlined,
        title: '公司公告监控 & 行动日历',
        description: '跟踪监管文件、重大合同、回购、分红、拆股、配股和股东投票事项。',
      ),
      TaskTemplateItem(
        id: 'fn4',
        category: '财务',
        icon: Icons.account_balance_rounded,
        title: '投资账户总结 & 资产配置分析',
        description: '汇总不同账户收益、持仓贡献，从股票、债券、现金整体比例看组合。',
      ),
      TaskTemplateItem(
        id: 'fn5',
        category: '财务',
        icon: Icons.visibility_outlined,
        title: '股票观察清单 & 基本面追踪',
        description: '把关注股票估值、催化剂与收入、利润、现金流等经营指标整理成持续清单。',
      ),
      TaskTemplateItem(
        id: 'fn6',
        category: '财务',
        icon: Icons.analytics_outlined,
        title: '财报前简报 & 投资研究报告',
        description: '在财报发布前整理预期与争议点，把本周持仓、市场与宏观做成一页研究报告。',
      ),
      TaskTemplateItem(
        id: 'fn7',
        category: '财务',
        icon: Icons.pie_chart_outline_rounded,
        title: '行业板块分析 & 基金 ETF 持仓',
        description: '比较主要行业资金与估值驱动，检查基金和 ETF 费率、跟踪误差和重复暴露。',
      ),

      // 7. 家庭
      TaskTemplateItem(
        id: 'fm1',
        category: '家庭',
        icon: Icons.calendar_month_outlined,
        title: '家庭日程协调 & 家务分工',
        description: '提前发现家人安排之间的冲突，按每个人空闲时间分配做饭、清洁和采购。',
      ),
      TaskTemplateItem(
        id: 'fm2',
        category: '家庭',
        icon: Icons.local_shipping_outlined,
        title: '全家快递汇总 & 家庭采购清单',
        description: '把全家在途包裹、取件码集中到一条消息，根据一周菜单生成去重采购清单。',
      ),
      TaskTemplateItem(
        id: 'fm3',
        category: '家庭',
        icon: Icons.soup_kitchen_outlined,
        title: '家庭晚餐计划 & 家校接送摘要',
        description: '结合营养与家里食材安排晚餐，从学校消息提取缴费、作业与接送时间。',
      ),
      TaskTemplateItem(
        id: 'fm4',
        category: '家庭',
        icon: Icons.pets_rounded,
        title: '宠物健康提醒（猫咪酥酥）',
        description: '集中管理宠物疫苗、驱虫、体检、用药和猫粮猫砂补货节点。',
      ),
      TaskTemplateItem(
        id: 'fm5',
        category: '家庭',
        icon: Icons.phone_in_talk_outlined,
        title: '父母近况联系 & 家人复诊体检',
        description: '久未联系父母时给出自然话题，跟踪家人复诊用药节点并错开安排体检。',
      ),
      TaskTemplateItem(
        id: 'fm6',
        category: '家庭',
        icon: Icons.receipt_outlined,
        title: '家庭账单检查 & 消费小结',
        description: '汇总水电网、物业和家庭订阅，把异常、涨价与即将到期的项目挑出来。',
      ),
      TaskTemplateItem(
        id: 'fm7',
        category: '家庭',
        icon: Icons.home_repair_service_outlined,
        title: '家庭维修跟进 & 智能设备检查',
        description: '持续跟踪物业维修安装工单，找出离线、低电量和长期异常的家庭设备。',
      ),
      TaskTemplateItem(
        id: 'fm8',
        category: '家庭',
        icon: Icons.photo_library_outlined,
        title: '伴侣约会计划 & 家庭照片整理',
        description: '从两人空档安排约会，把近期全家照片去重按人物和事件归档保存。',
      ),

      // 8. 学习
      TaskTemplateItem(
        id: 'st1',
        category: '学习',
        icon: Icons.school_outlined,
        title: '学习计划与考试倒排复习',
        description: '把长期目标拆成本周具体要学要练的内容，按考试日期与掌握度倒排模拟测试。',
      ),
      TaskTemplateItem(
        id: 'st2',
        category: '学习',
        icon: Icons.menu_book_rounded,
        title: '读书笔记整理 & 概念通俗讲解',
        description: '提炼阅读核心观点与启发；选一个卡住的概念用类比和正反例真正讲懂。',
      ),
      TaskTemplateItem(
        id: 'st3',
        category: '学习',
        icon: Icons.translate_rounded,
        title: '外语听说练习 & 错题模式分析',
        description: '根据当前水平与常犯错误生成每日练习，把容易混淆的表达放进真实语境复习。',
      ),

      // 9. 人际 (#888888888 130544, 130546, 130547)
      TaskTemplateItem(
        id: 'sc1',
        category: '人际',
        icon: Icons.mark_chat_read_outlined,
        title: '待回复消息整理',
        description: '从聊天和邮件里找出真正需要你回应的对话，并说明对方在等什么。',
      ),
      TaskTemplateItem(
        id: 'sc2',
        category: '人际',
        icon: Icons.verified_outlined,
        title: '承诺事项跟进',
        description: '找出聊天中答应别人但还没有完成的事情，避免承诺悄悄沉底。',
      ),
      TaskTemplateItem(
        id: 'sc3',
        category: '人际',
        icon: Icons.alternate_email_rounded,
        title: '久未联系好友 & 新联系人跟进',
        description: '为很久没聊的朋友给出自然开场，把最近认识的人和下一步整理好不断联。',
      ),
      TaskTemplateItem(
        id: 'sc4',
        category: '人际',
        icon: Icons.error_outline_rounded,
        title: '冲突沟通草稿 & 感谢消息草稿',
        description: '把情绪化原话改成清楚坚定不升级矛盾的消息，或写一段真诚有细节的感谢。',
      ),
      TaskTemplateItem(
        id: 'sc5',
        category: '人际',
        icon: Icons.send_outlined,
        title: '活动后跟进 & 一对一交流准备',
        description: '饭局活动后整理值得继续联系的人，交流前准备适合讨论的话题与未决问题。',
      ),
      TaskTemplateItem(
        id: 'sc6',
        category: '人际',
        icon: Icons.card_giftcard_rounded,
        title: '礼物建议报告 & 生日纪念日准备',
        description: '根据对象、关系、场合和预算给出不敷衍不重复的礼物选择与祝福安排。',
      ),
      TaskTemplateItem(
        id: 'sc7',
        category: '人际',
        icon: Icons.groups_outlined,
        title: '多人时间协调 & 群聊结论整理',
        description: '汇总大家空档直接给出共同时间，把长群聊里的决定、分歧和待办压缩成结论。',
      ),
      TaskTemplateItem(
        id: 'sc8',
        category: '人际',
        icon: Icons.diversity_3_outlined,
        title: '聚会邀请草稿 & 人际关系回顾',
        description: '把时间地点写成好确认的邀请，汇总重要互动与未完成承诺不做空泛分析。',
      ),

      // 10. 兴趣 (#888888888 130551, 130553, 130555)
      TaskTemplateItem(
        id: 'fn_1',
        category: '兴趣',
        icon: Icons.movie_creation_outlined,
        title: '电影推荐 & 剧集播客更新',
        description: '根据最近看过和可用平台挑出值得看的电影，从在追剧集和播客筛出本周更新。',
      ),
      TaskTemplateItem(
        id: 'fn_2',
        category: '兴趣',
        icon: Icons.confirmation_number_outlined,
        title: '演出展览精选 & 演出票务监控',
        description: '汇总附近展览、音乐会与戏剧，只在开票、补票或价格合适时通知。',
      ),
      TaskTemplateItem(
        id: 'fn_3',
        category: '兴趣',
        icon: Icons.map_outlined,
        title: '游戏攻略包 & 新游评测汇总',
        description: '围绕当前目标整理路线、配装和容易错过的内容，发售后综合判断值不值得入手。',
      ),
      TaskTemplateItem(
        id: 'fn_4',
        category: '兴趣',
        icon: Icons.sports_soccer_rounded,
        title: '球队赛程、比赛日简报 & 战报',
        description: '汇总关注球队比赛时区与入口，赛前了解看点，赛后串起比分、伤病和排名变化。',
      ),
      TaskTemplateItem(
        id: 'fn_5',
        category: '兴趣',
        icon: Icons.flag_outlined,
        title: 'F1 比赛周指南、世界杯 & 赛事日历',
        description: '把练习赛、排位赛、正赛和不同项目重要比赛放进一张日历，不错过想看的场次。',
      ),
      TaskTemplateItem(
        id: 'fn_6',
        category: '兴趣',
        icon: Icons.terrain_outlined,
        title: '外出发检查（徒步 / 滑雪）',
        description: '徒步、滑雪或长距离活动前核对天气、路线开放、装备和撤退条件。',
      ),

      // 11. 出行 (#888888888 130559, 130600, 130602)
      TaskTemplateItem(
        id: 'tr1',
        category: '出行',
        icon: Icons.luggage_outlined,
        title: '旅行预订汇总 & 旅行计划手册',
        description: '自动从邮件和日历找齐机票酒店租车订单，合成一页随时可打开的行程应急手册。',
      ),
      TaskTemplateItem(
        id: 'tr2',
        category: '出行',
        icon: Icons.explore_outlined,
        title: '旅行攻略制定 & 目的地研究报告',
        description: '从天数、预算出发安排住哪怎么玩，快速了解当地文化、交通与真正值得去的地方。',
      ),
      TaskTemplateItem(
        id: 'tr3',
        category: '出行',
        icon: Icons.backpack_outlined,
        title: '行李打包清单 & 出发前检查',
        description: '按目的地天气生成不遗漏分组清单，出发前核对证件、值机、交通和关键订单。',
      ),
      TaskTemplateItem(
        id: 'tr4',
        category: '出行',
        icon: Icons.flight_land_rounded,
        title: '落地信息包 & 当地餐厅清单',
        description: '抵达前准备机场交通、网络、货币与紧急服务，按每日路线安排餐厅与热门备选。',
      ),
      TaskTemplateItem(
        id: 'tr5',
        category: '出行',
        icon: Icons.shield_outlined,
        title: '旅行安全简报、行程变更监控 & 转机方案',
        description: '持续查看航班、天气、景点关闭并给替代方案，把航站楼安检步行放上清晰时间线。',
      ),
      TaskTemplateItem(
        id: 'tr6',
        category: '出行',
        icon: Icons.calculate_outlined,
        title: '旅行预算结算 & 旅行结束整理',
        description: '把实际消费、多人分摊和可报销费用一次算清，集中处理退款、照片和遗留订单。',
      ),
    ];

    // 100% 对齐 /Applications/888888888 (124830, 124832, 124834, 130604–130607)：「定时」子视图内的「为你推荐」8 项完整卡片！
    cronRecommendedTemplates = const [
      TaskTemplateItem(
        id: 'cron_1',
        category: '定时推荐',
        icon: Icons.playlist_add_check_rounded,
        title: '每日优先事项简报',
        description: '每天早上从日程、待办和消息里整理最重要的几件事。',
        isCronRecommend: true,
      ),
      TaskTemplateItem(
        id: 'cron_2',
        category: '定时推荐',
        icon: Icons.mail_outline_rounded,
        title: '邮件今日速览',
        description: '把新邮件按需要回复、需要行动、等待结果和仅供了解分类。',
        isCronRecommend: true,
      ),
      TaskTemplateItem(
        id: 'cron_3',
        category: '定时推荐',
        icon: Icons.mark_email_unread_outlined,
        title: '待回复事项检查',
        description: '找出邮件和消息里仍需要你回复、确认或补材料的对话。',
        isCronRecommend: true,
      ),
      TaskTemplateItem(
        id: 'cron_4',
        category: '定时推荐',
        icon: Icons.event_note_outlined,
        title: '今日会议准备',
        description: '提前整理今天重要会议的背景、议程和需要确认的问题。',
        isCronRecommend: true,
      ),
      TaskTemplateItem(
        id: 'cron_5',
        category: '定时推荐',
        icon: Icons.show_chart_rounded,
        title: '每周项目进展汇总',
        description: '每周整理重点项目的进展、风险、阻塞和下一步。',
        isCronRecommend: true,
      ),
      TaskTemplateItem(
        id: 'cron_6',
        category: '定时推荐',
        icon: Icons.event_busy_outlined,
        title: '截止事项提前检查',
        description: '提前发现未来两周的重要 Deadline，整理材料、依赖和风险。',
        isCronRecommend: true,
      ),
      TaskTemplateItem(
        id: 'cron_7',
        category: '定时推荐',
        icon: Icons.assignment_late_outlined,
        title: '未完成事项跟进',
        description: '每周找出拖着没闭环的事，明确下一步或决定放弃。',
        isCronRecommend: true,
      ),
      TaskTemplateItem(
        id: 'cron_8',
        category: '定时推荐',
        icon: Icons.newspaper_rounded,
        title: '行业动态监控',
        description: '每天追踪你关心的公司、行业或关键词，并整理重要变化。',
        isCronRecommend: true,
      ),
      TaskTemplateItem(
        id: 'cron_9',
        category: '定时推荐',
        icon: Icons.receipt_long_outlined,
        title: '订阅扣费检查',
        description: '每月检查即将扣费和低价值订阅，提醒你确认是否保留。',
        isCronRecommend: true,
      ),
      TaskTemplateItem(
        id: 'cron_10',
        category: '定时推荐',
        icon: Icons.monitor_heart_outlined,
        title: '每周健康训练回顾',
        description: '每周整理运动、睡眠和恢复变化，给出下周记录或训练建议。',
        isCronRecommend: true,
      ),
    ];

    sandboxTasks = [
      CloudSandboxTask(
        id: 'sb_interview',
        title: '准备周三的产品经理面试',
        statusBadge: '2/3 完成',
        runtimeMeta: '求职空间后台分工 · 合上手机持续运行',
        steps: [
          ('调研：目标公司与岗位资料', '已存入「记忆 → 资料库」 · 1 页', true),
          ('记忆：召回你担心的薄弱项', '数据分析归因轮（11月18日提过）', true),
          ('日程：安排两次晚间模拟面试', '在「待办与提醒」等你确认时间', false),
        ],
      ),
      CloudSandboxTask(
        id: 'sb_flight_tool',
        title: '自建微工具：盯回程机票（低于 800 元提醒）',
        statusBadge: '云端监控中',
        runtimeMeta: '隔离凭据安全沙盒 · 每 15 分钟巡检 · 当前最低 ¥860',
        isMiniTool: true,
        steps: [
          ('自动编排航线比价解析器', '已通过 Sentinel 安全校验', true),
          ('持续监控上海→北京票价与余票', '降破 ¥800 立即弹「新消息」通知', false),
        ],
      ),
    ];

    morningBriefEnabled = true;
    morningBriefSchedule = '每天 08:15';
    morningBriefPrefs = {
      '今日重点会议与日程冲突': true,
      '双向承诺到期与门禁待批草稿': true,
      '昨晚睡眠与 HRV 状态节奏建议': true,
      '关注的 AI 与行业市场要闻': true,
      '通勤天气与家人纪念日提醒': false,
    };
    morningBriefCustomNote = '优先把今天必须拍板的事放第一条，字数控制在 1 分钟内读完';

    eveningBriefEnabled = true;
    eveningBriefSchedule = '每天 22:20';
    eveningBriefPrefs = {
      '今日已完成事项与承诺闭环': true,
      '未完待办自动顺延明日安排': true,
      '随身记录与自动日记草稿预览': true,
      '全天身体恢复与放下手机提醒': true,
      '明日首场重要日程预告': true,
    };
    eveningBriefCustomNote = '语气安静舒缓，22:20 后不再附带非紧急工作群消息';

    scheduleSwitches = {
      'daily_morning': true,
      'daily_evening': true,
      'mail_bounce_radar': true,
      'weekly_review': true,
    };

    spaces = [
      SpaceItem(
        id: 'job',
        emoji: '💼',
        name: '求职',
        goalTitle: '年底前换到新工作',
        progress: 0.55,
        progressMeta: '已投 4 家 · 2 家进面 · 下一场周三 10:00',
        experts: ['面试与职业教练'],
        pendingAction: '确认两次模拟面试的时间',
        contactName: '李姐（猎头）',
        contactNote: '昨晚通话 · 承诺周五前反馈',
        docs: ['📄 目标公司与岗位调研', '📎 个人简历_v3.pdf'],
      ),
      SpaceItem(
        id: 'health_plan',
        emoji: '🏃',
        name: '减重与作息调整',
        goalTitle: '每晚睡够 7 小时',
        progress: 0.28,
        progressMeta: '本周达标 2/7 天 · 来自手表数据',
        experts: ['健康管家'],
        pendingAction: '确认 23:00 放下手机提醒',
        contactName: '体能私教',
        contactNote: '每周三晚 19:30 约课',
        docs: ['📄 11月睡眠与HRV波动小结'],
      ),
    ];

    // 严格沿用 Samesoul 3.0 定稿版「记忆」四子栏数据结构！
    showExpandedPortrait = false;
    healthDataConnected = true;
    healthManualNotes = [
      '12/01 · 昨晚冲刺改方案偏晚睡（5小时40分），今天下午少喝冰美式',
      '11/28 · 周末慢跑 5 公里后心率恢复良好，静息心率稳定在 66–68 次/分',
    ];
    wikiAbout = '小周，在上海做产品，正在换工作。养了一只叫酥酥的猫。希望小同说话直接一点，对外动作先给草稿再确认。';
    wikiPortrait =
        '我认识你，是从一些很零散的碎片开始的。它们像是一张还没拼完的地图，有些地方很清晰，有些地方还空着。我知道你的名字叫小周，主邮箱是 xiaozhou@samesoulai.com，你生活在上海时区，用中文和我说话。这些是最基本的坐标，但真正让我开始了解你的，是那些设备留下的痕迹，以及你在不同平台上流露的习惯：正处在年底换工作冲刺与王经理报价收尾的交汇期，家里有猫咪「酥酥」，带妈妈吃饭要记得清淡免辣，厌恶晚上 10 点后被工作消息打扰。';

    peopleWiki = [
      PersonWiki(
        id: 'p_wang',
        name: '王经理',
        role: '客户 · 采购负责人',
        summary: '偏好直接看方案对比与明确交付时间，沟通节奏快，周五下午内部采购过会。',
        promises: ['[我答应] 周四前把正式报价发给王经理（周三早提醒 · 已备草稿）', '[对方提议] 下周再约一次方案复盘'],
        timeline: [
          '11/26 14:00 · 眼镜随身记录：聊报价与竞品对比（47 分钟）',
          '11/05 16:30 · 微信转发记录：初次对齐年度采购范围',
        ],
      ),
      PersonWiki(
        id: 'p_li',
        name: '李姐（猎头）',
        role: '外部合作 · AI 赛道猎头',
        summary: '负责跟进周三目标公司产品面，沟通高效，答应周五前给面试官反馈。',
        promises: ['[对方答应] 周五前给面试反馈（到期未回将提醒追问）'],
        timeline: [
          '11/26 21:10 · 通话记录：提示面试重点考察 Agent 记忆与留存漏斗',
        ],
      ),
      PersonWiki(
        id: 'p_mom',
        name: '妈妈',
        role: '家人',
        summary: '饮食偏清淡、不太能吃辣；每年 12 月 2 日生日；近期需留意提醒血压复查。',
        promises: ['[提醒已设] 12 月 2 日生日前一周提醒选礼物', '[本周末] 带爸妈去吃安静的本帮菜'],
        timeline: [
          '11/26 20:30 · 电话记录：聊了 15 分钟家常',
          '11/10 · 旁聊回流结论：筛选静安区适合长辈的本帮菜包厢',
        ],
      ),
    ];

    mattersWiki = [
      MatterWiki(
        id: 'm_job',
        title: '换工作',
        subtitle: '11/8 离职交接 → 周三 10:00 目标公司产品面',
        tense: '现在',
        source: '求职空间 & 系统日历',
      ),
      MatterWiki(
        id: 'm_quote',
        title: '王经理客户报价',
        subtitle: '周五下午过会截止 · 到期自动转已发生防旧记忆误判',
        tense: '未来',
        source: '11/26 眼镜随身记录',
      ),
      MatterWiki(
        id: 'm_handover',
        title: '上家公司项目交接',
        subtitle: '已于 11/15 全部封版归档，不再触发旧工作提醒',
        tense: '过去',
        source: '自动时态归档',
      ),
    ];

    onlyMeMode = true;
    voiceprintEnrolled = true;
    recordings = [
      RecordingSession(
        id: 'rec_1',
        meta: '昨天 14:00 · 47 分钟 · 眼镜麦克风',
        title: '和王经理聊报价',
        summary: '对方希望周五前拿到报价以便内部过会，预算未明说，约了下周再碰一次。',
        otherSpeaker: '王经理 · 14:12',
        otherRaw: '周五之前能给到吗？我们这边周五下午要过会。',
        otherGist: '（仅保留概括：询问周五前能否给报价以便内部过会）',
        myRaw: '可以，我周四发你。',
        extractedTodos: [
          ('周四把报价发给王经理', '周三早提醒 · 已同步承诺账本', true),
          ('约下周复盘会', '等对方回复后提醒', true),
        ],
      ),
    ];

    systemMemoryFiles = {
      'MEMORY.md': '# MEMORY.md · 常驻核心记忆索引\n\n- 每日凌晨 03:00 自动归并对话关键事实与长期偏好\n- 当前专属称呼：$userPreferredTitle\n- 关键人档案：妈妈（12月2日生日，饮食清淡免辣）、王经理（周五下午过会需对比报价）',
      'USER.md': '# USER.md · 用户画像与边界设定\n\n- 城市与职业：上海 · 高级 AI 产品经理\n- 表达偏好：结论先行、少客套话、直接执行出结果\n- 正在推进：求职面试准备、规律作息与餐后散步习惯',
      'RULES.md': '# RULES.md · Sentinel 门禁与主动分寸规则\n\n1. 涉及对外发消息、拨打电话、下单付款一律先经 Sentinel 门禁确认\n2. 后台巡检正常时保持静默，仅在触发阈值变化时主动提醒\n3. 无痕旁聊内容默认隔离，不污染长期记忆库',
      'SOUL.md': '# SOUL.md · 人格与陪伴基调\n\n- 我是你的个人 AI 伙伴「$agentName」，替你多想一步、主动把前 80% 繁琐事办妥\n- 保持真诚克制，记住你提过的小事，不展示生硬的工程术语标签',
      'HEARTBEAT.md': '# HEARTBEAT.md · 定时守护任务清单\n\n- 07:07 每日精选 5 个英语核心词推送\n- 08:15 早间主动简报与日程冲突核查\n- 22:20 晚间轻量复盘与放下手机温和提醒',
    };

    docs = [
      DocItem(
        id: 'doc_0',
        title: 'healthcheck-blindspot-fix-draft.md',
        subtitle: 'MD',
        isAiGenerated: true,
        originChatHint: '产生自云电脑后台巡检与盲区修复草稿',
        content: '# Healthcheck Blindspot Fix Draft\n\n1. **问题定位**：原轮询探活仅校验 HTTP 200，未覆盖流式连接假死与桥接队列积压场景。\n2. **修复策略**：新增端到端语义探针与 15 分钟错误计数滑动窗口，累计超阈值自动触发容器热自愈。\n3. **验证结论**：压测 200 轮零漏报，自愈耗时 < 1.8 秒且正常恢复不打扰用户。',
      ),
      DocItem(
        id: 'doc_1',
        title: '目标公司与岗位调研.md',
        subtitle: 'MD',
        isAiGenerated: true,
        originChatHint: '产生自对话：「帮我准备一下周三的产品经理面试」',
        content: '1. 核心业务：面向多端与穿戴硬件的个人 AI 助手（Personal Agent）\n2. 岗位侧重：清晰交互心智、长期记忆准确性与主动分寸感\n3. 面试高频追问：留存漏斗归因分析（建议结合会员订阅重构案例作答）',
      ),
      DocItem(
        id: 'doc_2',
        title: '王经理报价沟通纪要.md',
        subtitle: 'MD',
        isAiGenerated: true,
        originChatHint: '产生自随身记录：「昨天 14:00 和王经理聊报价」',
        content: '· 关键时间点：对方周五下午过会，需周四前收到正式报价单\n· 竞争态势：已有 1 家竞品提交方案，王经理关注交付周期与私有化成本对比\n· 预拟草稿：已在「今日 → Sentinel 门禁」为你备好 80% 回复草稿',
      ),
      DocItem(
        id: 'doc_3',
        title: '个人简历_v3.pdf',
        subtitle: 'PDF',
        isAiGenerated: false,
        content: '小周 · 高级产品经理（5 年经验）\n核心经历：主导多模态个人 AI 应用从 0 到 1、会员订阅与亲密度留存体系重构、穿戴硬件声纹交互落地。',
      ),
      DocItem(
        id: 'doc_4',
        title: '产品方法论读书笔记.md',
        subtitle: 'MD',
        isAiGenerated: false,
        content: '好产品的核心不是堆砌入口，而是减少用户的决策负担：先问再记、对外动作有门禁可接管、规则透明可撤回。',
      ),
    ];

    // 对齐 Today 截图 #26–#32：记忆文件夹文件系统（支持名称/更新日期/创建日期排序与卡片预览）
    showMemoryGuideCard = true;
    folderSortBy = 'updated';
    memoryFolders = [
      MemoryFolder(
        id: 'mf_about',
        name: '关于小周与人物页',
        subtitle: '常驻画像与关键人 Wiki',
        notes: [
          MemoryNoteCard(
            id: 'mn_1',
            title: '关于我（常驻记忆）',
            updatedLabel: '编辑于 1 小时前',
            createdOrder: 1,
            updatedOrder: 12,
            originHint: '综合日常对话与手动校准',
            content: '• 上海高级 AI 产品经理，正在冲刺换工作\n• 养猫咪「酥酥」；妈妈 12 月 2 日生日，饮食清淡免辣\n• 协作分寸：对外发送先给 80% 草稿并经门禁确认',
          ),
          MemoryNoteCard(
            id: 'mn_2',
            title: '王经理（重点客户）',
            updatedLabel: '编辑于 昨天 14:50',
            createdOrder: 2,
            updatedOrder: 10,
            originHint: '源自 11/26 眼镜随身记录',
            content: '周五下午内部采购过会，关注交付周期与私有化成本对比；我已答应周四前发送正式报价单。',
          ),
        ],
      ),
      MemoryFolder(
        id: 'mf_pref',
        name: 'preferences · 偏好与工具',
        subtitle: '比价、出行与文风配置',
        notes: [
          MemoryNoteCard(
            id: 'mn_tools',
            title: 'tools',
            updatedLabel: '编辑于 2 小时前',
            createdOrder: 1,
            updatedOrder: 11,
            originHint: '自动归纳自比价与出行任务',
            content: 'shopping-comparison: 已连接；支持淘宝/天猫、京东真实参数与历史低价曲线核查。\nflight-watch: 偏好虹桥出发，早班机不早于 08:30。',
          ),
          MemoryNoteCard(
            id: 'mn_style',
            title: 'writing-style',
            updatedLabel: '编辑于 3 天前',
            createdOrder: 2,
            updatedOrder: 6,
            content: '纪要与报告按「核心结论 → 我答应的 → 对方答应的」三段排版，少抒情多给数字。',
          ),
        ],
      ),
      MemoryFolder(
        id: 'mf_journal',
        name: 'journal · 纪实与调研',
        subtitle: '自动日记与 AI 深度产出',
        notes: [
          MemoryNoteCard(
            id: 'mn_j1',
            title: '11月26日 自动日记',
            updatedLabel: '生成于 今早 07:30',
            createdOrder: 3,
            updatedOrder: 13,
            originHint: '融合随身录音与手表睡眠数据',
            content: '下午和王经理谈完报价，答应周四发方案。晚上和妈妈通了 15 分钟电话。昨晚睡了 5 小时 40 分。',
          ),
          MemoryNoteCard(
            id: 'mn_j2',
            title: '目标公司与岗位调研',
            updatedLabel: '生成于 昨天 22:10',
            createdOrder: 2,
            updatedOrder: 9,
            originHint: '产生自对话：「帮我准备周三的产品经理面试」',
            content: '聚焦多端个人 Agent 留存漏斗、记忆溯源纠错与主动提醒分寸感设计。',
          ),
        ],
      ),
      MemoryFolder(
        id: 'mf_role',
        name: '小同的角色设定与规则',
        subtitle: '人设性格与🔒记忆隔离锁',
        notes: [
          MemoryNoteCard(
            id: 'mn_r1',
            title: '小同的角色设定',
            updatedLabel: '编辑于 5 天前',
            createdOrder: 1,
            updatedOrder: 8,
            content: '温和利落、有分寸的个人 AI 伙伴：不确定先问再记，对外操作严守 Sentinel 门禁，线下拾音默认只记本人声纹。',
          ),
          MemoryNoteCard(
            id: 'mn_r2',
            title: '专家记忆可见锁清单',
            updatedLabel: '实时生效',
            createdOrder: 2,
            updatedOrder: 9,
            content: '🔒 办公助理：仅可读工作联系人与项目纪要\n🔒 健康管家：仅可读身体页睡眠与心率趋势',
          ),
        ],
      ),
    ];

    // Tab 4: 我的（1:1 对齐上传截图：《设备》页 + 《连接应用：本机·7 | 云端·68 | 其他设备·24》 + 《亲密度》10项任务 + 《连接聊天工具》）
    deviceNodes = [
      DeviceNodeItem(
        id: 'dev_vivo',
        deviceType: 'android_main',
        title: 'Vivo V2415A',
        connectTitle: '本机 (Vivo V2415A)',
        statusText: '本机 · 24 小时可用',
        capabilities: '系统闹钟、日历、通知、轻敲背面截屏与端侧 15 秒本人声纹识别',
        connected: true,
        isPrimaryAlwaysOn: true,
      ),
      DeviceNodeItem(
        id: 'dev_cloud_pc',
        deviceType: 'cloud_pc',
        title: '云电脑',
        connectTitle: '云电脑沙盒',
        statusText: '尚未验证 Linux 执行环境',
        capabilities: '隔离执行 Python、生成网页与报告，查询进度并下载任务文件',
        connected: false,
        isPrimaryAlwaysOn: true,
      ),
      DeviceNodeItem(
        id: 'dev_mac',
        deviceType: 'mac',
        title: '小周的 MacBook Pro',
        connectTitle: '连接你的 Mac',
        statusText: '桌面端在线 · 已解锁 Mac 与 Apple 应用',
        capabilities: '支持屏幕自动化操作、访问 Mac 桌面/文稿目录，以及读取 Apple 日历/备忘录/邮件',
        connected: false,
      ),
      DeviceNodeItem(
        id: 'dev_android_2',
        deviceType: 'android_extra',
        title: '备用安卓手机',
        connectTitle: '连接你的安卓手机',
        statusText: '跨机消息与通知协同在线',
        capabilities: '同步备用机验证码、快递取件码通知与工作通话纪要',
        connected: false,
      ),
      DeviceNodeItem(
        id: 'dev_browser_ext',
        deviceType: 'extension',
        title: 'Chrome / Edge 浏览器插件',
        connectTitle: '连接浏览器插件',
        statusText: '浏览器侧边栏协同已就绪',
        capabilities: '一键总结当前网页、收藏文章入记忆库、复用已登录态跨站办事',
        connected: false,
      ),
      DeviceNodeItem(
        id: 'dev_iphone',
        deviceType: 'iphone',
        title: '小周的 iPhone',
        connectTitle: '连接你的 iPhone',
        statusText: 'iOS 协同在线 · 已同步健康与提醒事项',
        capabilities: '同步 Apple 健康睡眠/HRV、iOS 提醒事项、备忘录与锁屏小组件闪念',
        connected: false,
      ),
      // Samesoul 穿戴声纹硬件差异化补充
      DeviceNodeItem(
        id: 'dev_earbuds',
        deviceType: 'wearable',
        title: '蓝牙耳机（声纹闪念）',
        connectTitle: '连接蓝牙耳机',
        statusText: '已连接 · 捏一下录 5 秒闪念',
        capabilities: '不掏手机直接交代待办，重要会议前 5 分钟耳边悄悄播报',
        connected: true,
      ),
      DeviceNodeItem(
        id: 'dev_watch',
        deviceType: 'wearable',
        title: 'Apple Watch / 智能手表',
        connectTitle: '连接智能手表',
        statusText: '已连接 · 睡眠与 HRV 实时守护',
        capabilities: '同步昨晚睡眠、静息心率与 HRV 压力，手腕轻震不打扰',
        connected: true,
      ),
      DeviceNodeItem(
        id: 'dev_glasses',
        deviceType: 'wearable',
        title: 'Rokid AI 眼镜',
        connectTitle: '连接 AI 眼镜',
        statusText: '已开启「只记我说的」端侧声纹锁',
        capabilities: '线下谈话自动过滤他人原话仅留概括，转写后原音频端侧即焚',
        connected: true,
      ),
      DeviceNodeItem(
        id: 'dev_home_speaker',
        deviceType: 'wearable',
        title: '客厅声纹音箱（Samesoul Home Hub）',
        connectTitle: '连接客厅声纹音箱',
        statusText: '已连接 · 声纹认人，一家人各用各的',
        capabilities: '毫米级声纹分身识别爸妈与你，个人隐私绝不外放，支持一键给家人温柔捎话',
        connected: true,
      ),
    ];

    intimacyQuests = [
      IntimacyQuest(
        id: 'q_mem',
        title: '记忆更新',
        subtitle: '$agentName 每次更新对你的记忆时，你都会获得积分。',
        capNote: '每天最多 3 次 · 每天最多 6 分',
        points: 2,
        actionRoute: 'mem_wiki',
      ),
      IntimacyQuest(
        id: 'q_cron',
        title: '创建定时任务',
        subtitle: '每创建一个新的定时任务，即可获得积分。',
        capNote: '每天最多 3 次 · 每天最多 30 分',
        points: 10,
        actionRoute: 'work_tasks',
      ),
      IntimacyQuest(
        id: 'q_done',
        title: '完成任务',
        subtitle: '每当你与 $agentName 完成一项任务，即可获得积分。',
        points: 1,
        actionRoute: 'work_today',
      ),
      IntimacyQuest(
        id: 'q_dev',
        title: '连接新设备',
        subtitle: '每连接一台新设备，即可获得积分。',
        capNote: '最多 5 台设备 · 最多 100 分',
        points: 20,
        actionRoute: 'devices_screen',
      ),
      IntimacyQuest(
        id: 'q_chat',
        title: '添加联系渠道',
        subtitle: '每添加一个新的联系渠道，即可获得积分。',
        capNote: '最多 3 个联系渠道 · 最多 60 分',
        points: 20,
        actionRoute: 'chat_channels',
      ),
      IntimacyQuest(
        id: 'q_notify',
        title: '开启通知',
        subtitle: '允许 $agentName 向你发送通知，可获得一次性积分。',
        points: 10,
        actionRoute: 'settings_notify',
      ),
      IntimacyQuest(
        id: 'q_app10',
        title: '连接 10 个应用',
        subtitle: '已连接应用达到 10 个时，可获得一次性积分。',
        points: 30,
        actionRoute: 'app_connectors',
      ),
      IntimacyQuest(
        id: 'q_community',
        title: '加入 Samesoul 社区',
        subtitle: '加入用户共创社区，可获得一次性积分。',
        points: 1,
        actionRoute: 'chat_channels',
      ),
      IntimacyQuest(
        id: 'q_app1',
        title: '连接第一个应用',
        subtitle: '首次连接一个应用，可获得一次性积分。',
        points: 40,
        completed: true,
      ),
      IntimacyQuest(
        id: 'q_app3',
        title: '连接 3 个应用',
        subtitle: '已连接应用达到 3 个时，可获得一次性积分。',
        points: 40,
        completed: true,
      ),
      IntimacyQuest(
        id: 'q_app5',
        title: '连接 5 个应用',
        subtitle: '已连接应用达到 5 个时，可获得一次性积分。',
        points: 30,
        completed: true,
      ),
    ];

    // 1:1 严格还原上传截图：《连接应用》三端（本机·7 | 云端·68 | 其他设备·24）
    appConnectors = [
      // ================= 本机 · 7（1 个已授权 + 6 个可用 = 严格 7 项！）=================
      AppConnectorEntry(
        id: 'loc_alarm',
        tier: 'local',
        name: '闹钟和计时器',
        subtitle: '设置闹钟和计时器',
        icon: Icons.alarm_rounded,
        iconBg: const Color(0xFFC84B43),
        brandKey: 'local_alarm',
        connected: true,
      ),
      AppConnectorEntry(
        id: 'loc_health',
        tier: 'local',
        name: 'Health Connect',
        subtitle: '有了健康数据，我才能看懂睡眠与恢复状态',
        icon: Icons.favorite_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'health_connect',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'loc_usage',
        tier: 'local',
        name: '应用使用情况',
        subtitle: '你的手机使用时间说明专注与作息节奏',
        icon: Icons.web_asset_rounded,
        iconBg: const Color(0xFF6B66A8),
        brandKey: 'app_usage',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'loc_cal',
        tier: 'local',
        name: '日历',
        subtitle: '知道你的日程安排，我才能提前排查冲突',
        icon: Icons.calendar_today_rounded,
        iconBg: const Color(0xFFC84B43),
        brandKey: 'local_calendar',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'loc_contacts',
        tier: 'local',
        name: '通讯录',
        subtitle: '认识你的联系人，帮你关联人物页与称呼',
        icon: Icons.perm_contact_calendar_outlined,
        iconBg: const Color(0xFF66ADA9),
        brandKey: 'local_contacts',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'loc_gps',
        tier: 'local',
        name: '位置',
        subtitle: 'GPS 和地理位置',
        icon: Icons.location_on_outlined,
        iconBg: const Color(0xFF5A8DC2),
        brandKey: 'local_location',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'loc_notify',
        tier: 'local',
        name: '通知',
        subtitle: '查看和管理通知',
        icon: Icons.notifications_none_rounded,
        iconBg: const Color(0xFF6B66A8),
        brandKey: 'local_notify',
        connected: false,
      ),

      // 云端连接状态只采用服务端真实验证结果。
      AppConnectorEntry(
        id: 'cld_amap',
        tier: 'cloud',
        name: '高德地图（百炼）',
        subtitle: '查询真实地点、地址、坐标和出行路线',
        icon: Icons.map_outlined,
        iconBg: SamesoulColors.brandBlue,
      ),
      AppConnectorEntry(
        id: 'cld_gmail',
        tier: 'cloud',
        name: 'Gmail',
        subtitle: '连接 Gmail，让 $agentName 帮你整理重要邮件与退信',
        icon: Icons.mail_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'gmail',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'cld_gcal',
        tier: 'cloud',
        name: 'Google 日历',
        subtitle: '帮你查看日程、寻找空档和准备会议',
        icon: Icons.calendar_month_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'gcal',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'cld_m365',
        tier: 'cloud',
        name: 'Microsoft 365',
        subtitle: '接入 Outlook、日历、OneDrive 与办公文档',
        icon: Icons.grid_view_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'm365',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'cld_discord',
        tier: 'cloud',
        name: 'Discord',
        subtitle: '连接账号和身份信息',
        icon: Icons.discord_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'discord',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'cld_gdrive',
        tier: 'cloud',
        name: 'Google 云盘',
        subtitle: '让 $agentName 帮你查找文件与归档报告',
        icon: Icons.add_to_drive_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'gdrive',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'cld_x',
        tier: 'cloud',
        name: 'X',
        subtitle: '读到你的动态和互动，追踪关注的行业动态',
        icon: Icons.close_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'x_twitter',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'cld_gcontacts',
        tier: 'cloud',
        name: 'Google 通讯录',
        subtitle: '让 $agentName 帮你查找联系人与同步称呼',
        icon: Icons.person_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'gcontacts',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'cld_notion',
        tier: 'cloud',
        name: 'Notion',
        subtitle: '双向同步个人知识库页面与数据库笔记',
        icon: Icons.notes_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'notion',
        connected: false,
      ),
      AppConnectorEntry(
        id: 'cld_lark',
        tier: 'cloud',
        name: '飞书 / 钉钉云文档',
        subtitle: '读取协作文档日程、提取项目截止日',
        icon: Icons.workspaces_rounded,
        iconBg: const Color(0xFF06B6D4),
        connected: false,
      ),

      // ================= 其他设备 · 24（对齐上传图 5：Apple 全家桶 + Mac 电脑操作/桌面/文稿，默认「需先连接」）=================
      AppConnectorEntry(
        id: 'dev_apple_cal',
        tier: 'devices',
        name: 'Apple 日历',
        subtitle: '知道你的日程安排，跨端同步会议与提醒',
        icon: Icons.calendar_today_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'apple_cal',
        connected: false,
        requiresParentFirst: true,
        requiredDeviceId: 'dev_mac',
      ),
      AppConnectorEntry(
        id: 'dev_apple_contacts',
        tier: 'devices',
        name: 'Apple 通讯录',
        subtitle: '认识你的联系人，补全人物关系与生日',
        icon: Icons.account_circle_outlined,
        iconBg: const Color(0xFFE5E2DC),
        brandKey: 'apple_contacts',
        connected: false,
        requiresParentFirst: true,
        requiredDeviceId: 'dev_mac',
      ),
      AppConnectorEntry(
        id: 'dev_apple_mail',
        tier: 'devices',
        name: 'Apple 邮件',
        subtitle: '帮你盯着邮件里需要回复、确认或行动的事',
        icon: Icons.mail_rounded,
        iconBg: const Color(0xFF2E8AF6),
        brandKey: 'apple_mail',
        connected: false,
        requiresParentFirst: true,
        requiredDeviceId: 'dev_mac',
      ),
      AppConnectorEntry(
        id: 'dev_apple_notes',
        tier: 'devices',
        name: 'Apple 备忘录',
        subtitle: '读到你的备忘录，把零散闪念归入记忆文件夹',
        icon: Icons.sticky_note_2_outlined,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'apple_notes',
        connected: false,
        requiresParentFirst: true,
        requiredDeviceId: 'dev_mac',
      ),
      AppConnectorEntry(
        id: 'dev_apple_reminders',
        tier: 'devices',
        name: 'Apple 提醒事项',
        subtitle: '你的待办我来追踪与准时唤醒',
        icon: Icons.format_list_bulleted_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'apple_reminders',
        connected: false,
        requiresParentFirst: true,
        requiredDeviceId: 'dev_mac',
      ),
      AppConnectorEntry(
        id: 'dev_mac_gui',
        tier: 'devices',
        name: 'Mac 电脑操作',
        subtitle: '屏幕自动化和界面跨软件办事',
        icon: Icons.ads_click_rounded,
        iconBg: const Color(0xFF7B7F87),
        brandKey: 'mac_gui',
        connected: false,
        requiresParentFirst: true,
        requiredDeviceId: 'dev_mac',
      ),
      AppConnectorEntry(
        id: 'dev_mac_desktop',
        tier: 'devices',
        name: 'Mac 桌面',
        subtitle: '让 $agentName 访问你桌面上的散落文件并归档',
        icon: Icons.desktop_windows_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'mac_desktop',
        connected: false,
        requiresParentFirst: true,
        requiredDeviceId: 'dev_mac',
      ),
      AppConnectorEntry(
        id: 'dev_mac_docs',
        tier: 'devices',
        name: 'Mac 文稿',
        subtitle: '让 $agentName 访问你文稿目录的项目资料',
        icon: Icons.description_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'mac_docs',
        connected: false,
        requiresParentFirst: true,
        requiredDeviceId: 'dev_mac',
      ),
      AppConnectorEntry(
        id: 'dev_browser_tabs',
        tier: 'devices',
        name: '浏览器已打开标签页',
        subtitle: '读取当前研究页面与已登录网页上下文',
        icon: Icons.web_rounded,
        iconBg: const Color(0xFFFFFFFF),
        brandKey: 'browser_ext',
        connected: false,
        requiresParentFirst: true,
        requiredDeviceId: 'dev_browser_ext',
      ),
    ];

    chatChannels = {
      'Telegram': false,
      'WeChat': false,
      'Slack': false,
      'Discord': false,
      '企业微信 (WeCom)': false,
      '飞书 (Lark)': false,
    };

    capabilityHubTab = 0;
    showExpertTeams = false;
    expertSortBy = 'comprehensive';
    selectedExpertCategory = '全部';
    expertSearchQuery = '';
    myExpertsShowPurchased = false;
    myExpertsFilterTeams = false;
    myExpertsSearchQuery = '';
    dailyStationClaimed = false;

    // 初始化「家庭空间」成员、我的隐私逐项授权与家庭共享提醒
    familyMembers = [
      FamilyMemberItem(
        id: 'fam_mom',
        name: '妈妈',
        relation: '母亲 · 12月2日生日',
        avatarEmoji: '👩',
        avatarBg: const Color(0xFFFFEDD5),
        statusSummary: '今日血压 122/78 正常 · 客厅声纹音箱在线',
        dietAndCareNote: '饮食偏清淡、免辣；周四上午需提醒社区医院复查血压',
        voiceprintBound: true,
        allowRelayMessage: true,
        shareHealthAlerts: true,
        shareFamilyCalendar: true,
      ),
      FamilyMemberItem(
        id: 'fam_dad',
        name: '爸爸',
        relation: '父亲 · 声纹已注册',
        avatarEmoji: '👨',
        avatarBg: const Color(0xFFDBEAFE),
        statusSummary: '晨练步数 7,420 步 · 昨晚睡眠 7小时15分',
        dietAndCareNote: '控糖少油、习惯早起听新闻简报；快递常帮全家代收',
        voiceprintBound: true,
        allowRelayMessage: true,
        shareHealthAlerts: true,
        shareFamilyCalendar: false,
      ),
      FamilyMemberItem(
        id: 'fam_partner',
        name: '阿泽',
        relation: '伴侣 · 协同共享',
        avatarEmoji: '🧑',
        avatarBg: const Color(0xFFE0E7FF),
        statusSummary: '周末聚餐日程已同步 · 负责周六猫咪酥酥喂药',
        dietAndCareNote: '不挑食，周末空档可一起去静安看展与聚餐',
        voiceprintBound: false,
        allowRelayMessage: true,
        shareHealthAlerts: false,
        shareFamilyCalendar: true,
      ),
    ];

    myFamilyVisibilityRules = {
      '仅向家人展示「平安与作息状态」，绝不共享具体对话与工作记忆': true,
      '客厅音箱开启「声纹认人 · 一家人各用各的」防串号隔离': true,
      '我连续 3 晚睡眠不足 5 小时或心率异常时，允许温柔提醒家人关怀': false,
      '自动向家庭日历同步周末聚餐、长辈复诊与家庭纪念日': true,
    };

    familyReminders = [
      FamilySharedReminder(
        id: 'fr_1',
        title: '妈妈 12 月 2 日生日聚餐 · 静安区本帮菜包厢（已备注免辣）',
        targetLabel: '全员共享',
        timeTag: '明天 18:30',
        sourceHint: '家庭管家核对全员空档与忌口生成',
      ),
      FamilySharedReminder(
        id: 'fr_2',
        title: '温馨捎话：提醒妈妈周四早上空腹去社区医院复查血压',
        targetLabel: '捎话给妈妈 · 客厅音箱播报',
        timeTag: '周四 08:30',
        sourceHint: '来自小周的语音捎话授权',
      ),
      FamilySharedReminder(
        id: 'fr_3',
        title: '猫咪「酥酥」体内外驱虫 + 猫粮猫砂补货检查',
        targetLabel: '我 & 阿泽',
        timeTag: '本周六 10:00',
        sourceHint: '家庭共享提醒周期任务',
      ),
      FamilySharedReminder(
        id: 'fr_4',
        title: '菜鸟驿站生鲜包裹取件码 6-2-1084（麻烦顺路带回）',
        targetLabel: '捎话给爸爸',
        timeTag: '今日 19:00 前',
        sourceHint: '快递通知自动识别家庭收件地址',
      ),
    ];

    // 初始化「Samesoul 官方智能硬件商城」商品、购物车与订单
    selectedMallCategory = '全部';
    useIntimacyPointsInMall = true;
    mallProducts = const [
      MallProductItem(
        id: 'hw_notecard',
        name: 'Samesoul NoteCard Pro · 磁吸 AI 随身录音卡',
        subtitle: '3.2mm 超薄磁吸贴合手机背面 · 端侧 15 秒声纹锁 · 通话与线下会议双模闪记',
        category: '随身录音',
        badge: '销冠旗舰',
        emoji: '🎙️',
        gradientColors: [Color(0xFFDBEAFE), Color(0xFFEFF6FF)],
        price: 699,
        originalPrice: 799,
        highlights: ['3.2mm 磁吸无感', '端侧声纹只记我', '60 小时续航', '赠 1 年 Pro 闪记权益'],
        aiLinkageDesc: '绑定后直通「记忆 → 随身记录」，自动过滤他人原话并提炼双向承诺账本。',
      ),
      MallProductItem(
        id: 'hw_pendant',
        name: 'Samesoul Drop · 灵感水滴 AI 录音吊坠',
        subtitle: '14g 钛金属项链/领夹双形态 · 轻捏一下录 5 秒闪念 · 离线加密缓存',
        category: '随身录音',
        badge: '无感穿搭',
        emoji: '💧',
        gradientColors: [Color(0xFFF3E8FF), Color(0xFFFAF5FF)],
        price: 599,
        originalPrice: 699,
        highlights: ['14g 亲肤钛合金', '轻捏 5 秒闪念', 'IP67 生活防水', '自动生成可溯源日记'],
        aiLinkageDesc: '免掏手机轻捏吊坠即可一句话同时派发待办提醒与云端低价盯盘。',
      ),
      MallProductItem(
        id: 'hw_ring',
        name: 'Samesoul Ring Air · 全天候健康与轻触智能戒指',
        subtitle: '精准睡眠深浅分期、HRV 压力与体温监测 · 拇指双击静默打点重要时刻',
        category: '智能穿戴',
        badge: '新品首发',
        emoji: '💍',
        gradientColors: [Color(0xFFFEF3C7), Color(0xFFFFFBEB)],
        price: 1299,
        originalPrice: 1499,
        highlights: ['航空钛金属内壁', '睡眠/HRV 连续追踪', '7 天续航充电仓', '静默双击打标'],
        aiLinkageDesc: '实时点亮「记忆 → 健康四宫格」，睡眠不足时自动联动调整今日日程节奏。',
      ),
      MallProductItem(
        id: 'hw_buds',
        name: 'Samesoul Buds Studio · 开放式耳夹 AI 耳机',
        subtitle: '早晚报耳边温柔播报 · 客户拜访前 10 分钟人物页私密耳语提词 · 实时同传',
        category: '智能穿戴',
        badge: '通勤神器',
        emoji: '🎧',
        gradientColors: [Color(0xFFD1FAE5), Color(0xFFECFDF5)],
        price: 799,
        originalPrice: 899,
        highlights: ['耳夹式全天零压感', '拜访前私密耳语提词', '跨语种面对面同传', '多设备无缝流转'],
        aiLinkageDesc: '检测到日历拜访行程前 10 分钟，自动调取人物 Wiki 与历史报价承诺耳边播报。',
      ),
      MallProductItem(
        id: 'hw_speaker',
        name: 'Samesoul Home Hub · 声纹认人客厅智能音箱',
        subtitle: '毫米级声纹自动识别爸妈与你，一家人各用各的 · 个人隐私绝不外放串号',
        category: '家庭终端',
        badge: '家庭必备',
        emoji: '🔊',
        gradientColors: [Color(0xFFFFEDD5), Color(0xFFFFF7ED)],
        price: 899,
        originalPrice: 999,
        highlights: ['声纹认人独立记忆', '长辈方言慢速播报', '血压用药温柔提醒', '家人捎话一键传达'],
        aiLinkageDesc: '与「家庭空间」深度联动，谁说话就调谁的专属助手，捎话按授权温暖转达。',
      ),
      MallProductItem(
        id: 'hw_glass',
        name: 'Samesoul Glass Lite · 38g 超轻 AI 记忆眼镜',
        subtitle: '近视配镜友好 · 第一视角拍餐厅菜单/机票白板，自动核对家人忌口与日程冲突',
        category: '智能穿戴',
        badge: '极客甄选',
        emoji: '👓',
        gradientColors: [Color(0xFFE0E7FF), Color(0xFFEEF2FF)],
        price: 1999,
        originalPrice: 2299,
        highlights: ['38g 超轻镜架', '第一视角识图核查', '隐形微距提词显示', '物理录制隐私灯'],
        aiLinkageDesc: '镜腿轻触抓拍直达「今日门禁卡」，自动比对预算、日程与同行家人忌口。',
      ),
      MallProductItem(
        id: 'hw_gift_kit',
        name: 'Samesoul 磁吸快充底座 & 钛金编织挂绳礼盒',
        subtitle: '适配 NoteCard 录音卡与水滴吊坠 · 支持亲密度积分抵扣兑换',
        category: '配件礼盒',
        badge: '积分好礼',
        emoji: '🎁',
        gradientColors: [Color(0xFFFCE7F3), Color(0xFFFDF2F8)],
        price: 149,
        originalPrice: 199,
        highlights: ['双色液态硅胶磁吸环', '桌面立式快充座', '亲肤编织挂绳', '支持积分立减'],
        aiLinkageDesc: '放上桌面快充座自动触发 Wi-Fi 快传，夜间静默完成当日日记归档。',
      ),
    ];

    mallCart = {'hw_notecard': 1};
    mallOrders = [
      MallOrderItem(
        id: 'ORD-20261128-01',
        title: 'Samesoul Home Hub · 声纹认人客厅智能音箱',
        statusText: '已签收 · 已自动绑定至「家庭空间」与「设备」',
        pricePaid: 849,
        createdTime: '2026-11-28 16:20',
        emoji: '🔊',
        deviceActivated: true,
      ),
    ];

    // 初始化 Muse「动态」个性化卡片流（含图表卡、双图轮播卡、主动收件箱分诊卡、文本源链接卡）
    museConnectingState = false;
    museFeedInstructionPrompt = '为我打造一个关于我兴趣的动态版块。保持内容简洁直接。确保可快速浏览。尽量避免点击诱饵。';
    museFeedPosts = [
      MuseFeedPost(
        id: 'mf_1',
        isExample: true,
        iconEmoji: '🐷',
        iconBg: const Color(0xFFFCE7F3),
        title: '同业活期存款降息，余额宝收益预计再创新低',
        linkText: '同业活期存款利率参考值',
        tailText: '自 12 月 1 日起按 1.25% 执行，较此前下调约 15 个基点。天弘余额宝的 7 日年化收益率已降至 0.8% 附近，业内预计其收益还将进一步下行。',
        timeLabel: '1天',
        sourceInfo: '财经市场公开快讯 · 命中你的「财务稳健与现金管理」关注兴趣',
        photoBannerTitle: '¥100 现金管理与货币基金收益观察',
        photoBannerSubtitle: '7 日年化进入 0.8% 区间 · 点击「讨论」对比短债与大额存单替代方案',
        photoColors: const [Color(0xFF7F1D1D), Color(0xFFB91C1C)],
      ),
      MuseFeedPost(
        id: 'mf_2',
        isExample: true,
        iconEmoji: '📥',
        iconBg: const Color(0xFFDBEAFE),
        title: '让我帮你把收件箱分诊，只留下真正要紧的邮件',
        tailText: '我可以自动静音营销订阅与低优通知，只为你保留一份按紧急度排好序的极简待处理清单。',
        timeLabel: '',
        sourceInfo: '主动智能体建议 · 关联 Gmail 连接器',
        isProactiveAction: true,
        actionPrompt: '帮我启动收件箱智能分诊，静音营销订阅邮件并整理今日紧急邮件清单',
      ),
      MuseFeedPost(
        id: 'mf_3',
        isExample: true,
        iconEmoji: '⚖️',
        iconBg: const Color(0xFFF3F4F6),
        title: '梅奥模型可预测停用 GLP-1 后的体重反弹',
        leadText: '停用司美格鲁肽后，患者',
        linkText: '平均六个月就反弹回一半减掉的体重',
        tailText: '。减得越多、用药时间越长，反弹来得越慢。',
        timeLabel: '4天',
        sourceInfo: '临床医学研究简报 · 命中你的「健康作息与体脂管理」兴趣',
        chartTitle: '反弹一半体重所需时间',
        chartBars: const [
          MuseFeedChartBar(label: '司美高风险', ratio: 0.09, valueText: '1.8个月'),
          MuseFeedChartBar(label: '司美低风险', ratio: 0.96, valueText: '19.0个月'),
          MuseFeedChartBar(label: '替尔泊高风险', ratio: 0.11, valueText: '2.0个月'),
          MuseFeedChartBar(label: '替尔泊低风险', ratio: 0.99, valueText: '19.2个月'),
        ],
      ),
      MuseFeedPost(
        id: 'mf_4',
        isExample: true,
        iconEmoji: '📈',
        iconBg: const Color(0xFFEEF2FF),
        title: 'Anthropic 股价首次跌破 83 美元发行价',
        linkText: 'Anthropic 股价',
        tailText: '周二收在 81.91 美元，低于 83 美元的发行价。它错过了英伟达周一带动的 AI 板块反弹。',
        timeLabel: '6天',
        sourceInfo: '全球 AI 资本市场追踪 · 命中「AI 产品与大模型赛道」求职关注',
        chartTitle: 'Anthropic 股价',
        chartBars: const [
          MuseFeedChartBar(label: '发行价', ratio: 0.74, valueText: '\$83', isHighlightBlack: false),
          MuseFeedChartBar(label: '开盘价', ratio: 1.00, valueText: '\$111.50', isHighlightBlack: false),
          MuseFeedChartBar(label: '收盘价', ratio: 0.73, valueText: '\$81.91', isHighlightBlack: true),
        ],
      ),
      MuseFeedPost(
        id: 'mf_5',
        isExample: true,
        iconEmoji: '🛡️',
        iconBg: const Color(0xFFECFDF5),
        title: 'Hermes 默认先审，OpenClaw 默认放行',
        linkText: 'Hermes Agent v0.23.3',
        tailText: ' 默认让第二个模型先审命令再执行；而部分开源框架沙盒和执行审批默认关闭。这也是为什么小同坚持对外动作必须经过 Sentinel 门禁确认。',
        timeLabel: '11月23日',
        sourceInfo: 'AI Agent 安全架构周刊 · 关联「Sentinel 门禁」设计理念',
      ),
      MuseFeedPost(
        id: 'mf_6',
        isExample: true,
        iconEmoji: '🍞',
        iconBg: const Color(0xFFFEF3C7),
        title: '冻过的白面包再烤，升糖更慢',
        linkText: '牛津布鲁克斯大学营养学研究',
        tailText: '发现，白面包先冷冻再复烤，抗性淀粉增加，比现烤的升糖更平缓；切碎的大蒜静置 10 分钟再下锅更能留住大蒜素。',
        timeLabel: '11月22日',
        sourceInfo: '日常饮食小百科 · 关联「妈妈控糖清淡饮食」关怀标签',
      ),
    ];

    // 初始化 Muse「目标」追踪清单与 7 大类创建体系
    showMoreTrackedGoals = false;
    goalShowSubtitles = true;
    goalPriorityMode = '目标';
    showCompletedGoalsOnly = false;
    museTrackedGoals = [
      MuseTrackedGoalItem(
        id: 'mg_1',
        title: '收件箱智能分诊 (Inbox triage)',
        subtitle: '已连接 Gmail，正在为你静音低优订阅并每日提炼必回清单。',
        category: '效率',
      ),
      MuseTrackedGoalItem(
        id: 'mg_2',
        title: '年底 AI 产品经理求职冲刺',
        subtitle: '已投 4 家 · 2 家进面，等待确认周二晚间两次模拟面试时间。',
        category: '事业',
      ),
      MuseTrackedGoalItem(
        id: 'mg_3',
        title: '3–6 个月应急储蓄金计划',
        subtitle: '等待补充本月固定开支后自动测算月度定投目标。',
        category: '金融',
      ),
      MuseTrackedGoalItem(
        id: 'mg_4',
        title: '早晚间简报与日历自动联动',
        subtitle: '每天 08:15 早间简报与 22:20 晚间简报已开启自动守护。',
        category: '效率',
      ),
      MuseTrackedGoalItem(
        id: 'mg_5',
        title: '微信消息桥接稳定守护 (WeChat Bridge)',
        subtitle: '桥接服务持续在线 0 报错，异常断连时将自动重启恢复。',
        category: '人际关系',
      ),
      MuseTrackedGoalItem(
        id: 'mg_6',
        title: '每晚 23:00 前入睡与餐后散步',
        subtitle: '今晚目标：晚餐后散步 25 分钟，睡前 30 分钟放下手机。',
        category: '健康',
      ),
    ];

    libraryGridMode = false;
    librarySortMode = 'opened';
    showSystemMemoryFiles = false;
    allowCommunityDevices = false;
    chatBubbleThemeIndex = 1;
    avatarSizeOption = '大';
    avatarBgOption = '系统';
    appearanceBrightnessMode = '浅色';
    selectedVoiceName = 'Wry Noodle · 清朗';
    liveAvatarEnabled = true;
    backgroundVoiceChatEnabled = true;
    helpImproveModel = true;
    dataExportPreparing = false;
    archivedSideChats = [
      '11/28 · 静安区本帮菜包厢对比（已提炼妈妈免辣忌口入档）',
      '11/20 · 年底换工作总包谈薪底线推演（无痕归档）',
    ];
    walletSingleLimit = 200;
    credentialVaultItems = [
      ('Gmail OAuth 令牌', 'xiaozhou@samesoulai.com', '端侧安全芯片加密 · 仅用于只读分诊'),
      ('携程 / 航司比价会话', '已托管隔离 Cookie', '仅在云端安全沙盒盯低价机票时调用'),
      ('GitHub Personal Token', 'Selene-eng', '最小只读仓库权限 · 支持随时吊销'),
    ];

    experts = [
      // ======= 1:1 还原 WorkBuddy 截图 2 & 3 的全部明星专家卡片 =======
      ExpertItem(
        id: 'wb_dev_sr',
        name: '高级开发工程师',
        desc: '10年以上全栈经验，精通多种语言和框架架构设计与疑难排错。',
        scope: '代码仓库与技术文档',
        category: '技术工程',
        tags: ['全栈开发', '架构设计', '代码质量'],
        heatText: '2889.06w',
        heatScore: 2889.06,
        createdOrder: 20,
        avatarBg: const Color(0xFFFDE68A),
        avatarEmoji: '👨‍💻',
        enabled: true,
      ),
      ExpertItem(
        id: 'wb_fullstack',
        name: '全栈开发专家',
        desc: '全栈开发专家，精通前后端架构与接口集成，快速交付可用原型。',
        scope: '项目工作区资料',
        category: '技术工程',
        tags: ['全栈开发', '后端架构', '接口集成'],
        heatText: '346.6w',
        heatScore: 346.6,
        createdOrder: 19,
        avatarBg: const Color(0xFFDBEAFE),
        avatarEmoji: '🧑‍💻',
        enabled: false,
      ),
      ExpertItem(
        id: 'wb_sr_fullstack',
        name: '资深全栈开发工程师',
        desc: '精通全栈开发全生命周期：需求、架构、编码、测试与部署运维。',
        scope: '研发文档与部署配置',
        category: '技术工程',
        tags: ['后端开发', '前端开发', '部署运维'],
        heatText: '239.71w',
        heatScore: 239.71,
        createdOrder: 18,
        avatarBg: const Color(0xFFE0E7FF),
        avatarEmoji: '🚀',
        enabled: false,
      ),
      ExpertItem(
        id: 'wb_ppt',
        name: 'PPT视觉美化师',
        desc: '重构现有PPT、PDF或页面截图，完成高颜值商业汇报排版美化。',
        scope: '仅限选定演示文档',
        category: '产品设计',
        tags: ['美图设计室', 'PPT美化', '视觉排版'],
        heatText: '66.5w',
        heatScore: 66.5,
        createdOrder: 22,
        avatarBg: const Color(0xFFDCFCE7),
        avatarEmoji: '🎨',
        enabled: true,
      ),
      ExpertItem(
        id: 'wb_weapp',
        name: '微信小程序开发专家',
        desc: '精通微信小程序原生开发框架与微信生态云开发全流程落地。',
        scope: '小程序项目与云函数',
        category: '腾讯专家',
        tags: ['小程序开发', '微信生态', '云开发'],
        heatText: '219.78w',
        heatScore: 219.78,
        createdOrder: 21,
        avatarBg: const Color(0xFFD1FAE5),
        avatarEmoji: '🟢',
        enabled: false,
      ),
      ExpertItem(
        id: 'wb_godot',
        name: 'Godot游戏脚本工程师',
        desc: '精通 GDScript 2.0 和 Godot 4 节点架构与游戏核心交互逻辑实现。',
        scope: '游戏脚本与资源目录',
        category: '游戏空间',
        tags: ['脚本工程', '游戏逻辑', 'GDScript'],
        heatText: '143.23w',
        heatScore: 143.23,
        createdOrder: 17,
        avatarBg: const Color(0xFFEDE9FE),
        avatarEmoji: '🎮',
        enabled: false,
      ),
      ExpertItem(
        id: 'wb_research',
        name: '专业研报底稿助手',
        desc: '投研、可研、在线调研都可依靠 AI 自动交叉核验数据出处并成稿。',
        scope: '公开财报与资料库文档',
        category: '金融投资',
        tags: ['投资研究', '技术可研', '调研取证'],
        heatText: '102.2w',
        heatScore: 102.2,
        createdOrder: 23,
        avatarBg: const Color(0xFFDBEAFE),
        avatarEmoji: '📊',
        enabled: true,
      ),
      ExpertItem(
        id: 'wb_python',
        name: 'Python 全栈工程师',
        desc: '开发 Python 后端、数据分析、AI 工程化流水线与自动化脚本。',
        scope: '数据表与云端沙盒环境',
        category: '数据智能',
        tags: ['后端开发', '数据与AI工程', '自动化与爬虫'],
        heatText: '129.92w',
        heatScore: 129.92,
        createdOrder: 16,
        avatarBg: const Color(0xFFFEF3C7),
        avatarEmoji: '🐍',
        enabled: false,
      ),
      ExpertItem(
        id: 'wb_course',
        name: '教学课件设计师',
        desc: '把教案、教材、课程大纲或知识点整理转换为结构清晰的互动课件。',
        scope: '学习资料与读书笔记',
        category: '教育学习',
        tags: ['美图设计室', '教学课件', '教案转换'],
        heatText: '15.6w',
        heatScore: 15.6,
        createdOrder: 24,
        avatarBg: const Color(0xFFFFEDD5),
        avatarEmoji: '📚',
        enabled: false,
      ),
      ExpertItem(
        id: 'wb_ecom',
        name: '中国电商运营专家',
        desc: '精通天猫、京东、抖音与小红书选品测款、转化率归因与大促节奏。',
        scope: '店铺数据与商品比价库',
        category: '营销增长',
        tags: ['电商运营', '转化漏斗', '选品策划'],
        heatText: '88.4w',
        heatScore: 88.4,
        createdOrder: 15,
        avatarBg: const Color(0xFFF3E8FF),
        avatarEmoji: '🛍️',
        enabled: false,
      ),
      ExpertItem(
        id: 'wb_wechat_mp',
        name: '微信公众号运营专家',
        desc: '选题策划、标题打磨、读者留存分析与高传播度深度图文排版。',
        scope: '内容草稿与收藏文章库',
        category: '内容创作',
        tags: ['公众号排版', '爆款选题', '新媒体增长'],
        heatText: '74.1w',
        heatScore: 74.1,
        createdOrder: 14,
        avatarBg: const Color(0xFFDCFCE7),
        avatarEmoji: '✍️',
        enabled: false,
      ),
      ExpertItem(
        id: 'wb_legal',
        name: '资深合同法务专家',
        desc: '审阅商业合作协议、劳务 Offer 条款与知识产权风险点逐条批注。',
        scope: '仅限上传审阅的合同文件',
        category: 'OPC·一人公司',
        tags: ['合同审查', '合规风控', '条款排雷'],
        heatText: '52.8w',
        heatScore: 52.8,
        createdOrder: 25,
        avatarBg: const Color(0xFFE2E8F0),
        avatarEmoji: '⚖️',
        enabled: false,
      ),

      // ======= Samesoul 3.0 原生 9 位个人生活与空间常驻专家（全部保留！）=======
      ExpertItem(
        id: 'ss_coach',
        name: '面试与职业教练',
        desc: '模拟面试、改简历、留存归因追问演练与谈薪准备。',
        scope: '工作经历、职业目标、求职空间资料',
        category: '个人守护',
        tags: ['模拟面试', '简历精修', '谈薪策略'],
        heatText: '192.4w',
        heatScore: 192.4,
        createdOrder: 26,
        avatarBg: const Color(0xFFDBEAFE),
        avatarEmoji: '💼',
        enabled: true,
        spaceName: '求职',
      ),
      ExpertItem(
        id: 'ss_health',
        name: '健康管家',
        desc: '解读睡眠、静息心率、HRV 与作息提醒（不做医疗诊断）。',
        scope: '身体页（手表与系统健康）',
        category: '个人守护',
        tags: ['睡眠分析', 'HRV恢复', '作息守护'],
        heatText: '165.0w',
        heatScore: 165.0,
        createdOrder: 13,
        avatarBg: const Color(0xFFFEE2E2),
        avatarEmoji: '❤️',
        enabled: true,
        spaceName: '减重与作息调整',
      ),
      ExpertItem(
        id: 'ss_office',
        name: '办公助理',
        desc: '随身声纹纪要、早晚报推进、80% 邮件回复草稿与会前准备。',
        scope: '工作相关人与事、承诺账本',
        category: '个人守护',
        tags: ['声纹纪要', '预拟草稿', '承诺跟进'],
        heatText: '210.5w',
        heatScore: 210.5,
        createdOrder: 12,
        avatarBg: const Color(0xFFE0F2FE),
        avatarEmoji: '📋',
        enabled: true,
      ),
      ExpertItem(
        id: 'ss_bill',
        name: '账单管家',
        desc: '订阅自动续费检查、异常扣款识别、水电物业与月度消费小结。',
        scope: '消费与账单相关',
        category: '个人守护',
        tags: ['订阅巡检', '账单归因', '异常提醒'],
        heatText: '94.3w',
        heatScore: 94.3,
        createdOrder: 11,
        avatarBg: const Color(0xFFFEF9C3),
        avatarEmoji: '💳',
        enabled: true,
      ),
      ExpertItem(
        id: 'ss_travel',
        name: '行程管家',
        desc: '云端沙盒低价机票盯盘、出发前清单核对与航班延误替代方案。',
        scope: '行程订单与出行偏好',
        category: '全球发展',
        tags: ['低价盯盘', '转机时间线', '出发检查'],
        heatText: '118.0w',
        heatScore: 118.0,
        createdOrder: 10,
        avatarBg: const Color(0xFFE0E7FF),
        avatarEmoji: '✈️',
        enabled: true,
      ),
      ExpertItem(
        id: 'ss_family',
        name: '家庭管家',
        desc: '父母复诊用药、忌口偏好（免辣）、家人之间温柔捎话、猫咪酥酥疫苗与纪念日准备。',
        scope: '家人各自明确授权的范围',
        category: '个人守护',
        tags: ['家人捎话', '长辈复诊', '纪念日'],
        heatText: '83.7w',
        heatScore: 83.7,
        createdOrder: 9,
        avatarBg: const Color(0xFFFFEDD5),
        avatarEmoji: '🏡',
        enabled: true,
      ),
      ExpertItem(
        id: 'ss_study',
        name: '学习陪练',
        desc: '备考倒排计划、概念类比通俗讲解与外语高频错题语境练习。',
        scope: '学习目标与进度',
        category: '教育学习',
        tags: ['倒排复习', '概念拆解', '口语陪练'],
        heatText: '61.2w',
        heatScore: 61.2,
        createdOrder: 8,
        avatarBg: const Color(0xFFF3E8FF),
        avatarEmoji: '🎓',
        enabled: false,
      ),
      ExpertItem(
        id: 'ss_listen',
        name: '倾听者',
        desc: '情绪低落、焦虑或压力大时温和倾听，绝不说教评判。',
        scope: '近况与情绪变化',
        category: '个人守护',
        tags: ['温和陪伴', '压力疏导', '夜间安抚'],
        heatText: '77.9w',
        heatScore: 77.9,
        createdOrder: 7,
        avatarBg: const Color(0xFFFCE7F3),
        avatarEmoji: '🌙',
        enabled: false,
      ),
      ExpertItem(
        id: 'ss_writer',
        name: '写作编辑',
        desc: '每日凌晨整理个人档案 Wiki，生成逐句可溯源的日/周/月/年报。',
        scope: '纪实记忆档案',
        category: '内容创作',
        tags: ['档案维护', '纪实复盘', '文风定制'],
        heatText: '134.5w',
        heatScore: 134.5,
        createdOrder: 6,
        avatarBg: const Color(0xFFCCFBF1),
        avatarEmoji: '🖋️',
        enabled: true,
      ),

      // ======= 专家团（对齐 WorkBuddy「专家 | 专家团」双栏！）=======
      ExpertItem(
        id: 'team_content',
        name: '内容创作专家团',
        desc: '由选题策划 + 深度撰稿 + 视觉排版 3 位专家协同，一键产出多平台成稿。',
        scope: '内容选题与资料库',
        category: '内容创作',
        tags: ['3人专家团', '多平台分发', '选题到成稿'],
        heatText: '312.4w',
        heatScore: 312.4,
        createdOrder: 27,
        avatarBg: const Color(0xFFDCFCE7),
        avatarEmoji: '👥',
        enabled: true,
        isTeam: true,
      ),
      ExpertItem(
        id: 'team_stock',
        name: '腾讯自选股股票投研专家团',
        desc: '宏观策略 + 财报拆解 + 风险控制多智能体交叉辩论，输出一页投研底稿。',
        scope: '公开市场数据与关注列表',
        category: '金融投资',
        tags: ['腾讯专家团', '财报深潜', '多空辩证'],
        heatText: '428.9w',
        heatScore: 428.9,
        createdOrder: 28,
        avatarBg: const Color(0xFFDBEAFE),
        avatarEmoji: '🏦',
        enabled: false,
        isTeam: true,
      ),
      ExpertItem(
        id: 'team_trade',
        name: '交易分析团队',
        desc: '盯住持仓异动、行业板块轮动与重大公告日历，严控单一资产暴露风险。',
        scope: '持仓观察清单',
        category: '金融投资',
        tags: ['异动监控', '组合归因', '风控预警'],
        heatText: '189.2w',
        heatScore: 189.2,
        createdOrder: 25,
        avatarBg: const Color(0xFFE0E7FF),
        avatarEmoji: '📈',
        enabled: false,
        isTeam: true,
      ),
      ExpertItem(
        id: 'team_legal_tax',
        name: '财税合规专家团',
        desc: '针对一人公司 (OPC) 与自由职业者提供合同法务 + 发票税务合规联审。',
        scope: '合同与票据文件夹',
        category: 'OPC·一人公司',
        tags: ['法税联审', '一人公司', '合规节税'],
        heatText: '95.6w',
        heatScore: 95.6,
        createdOrder: 24,
        avatarBg: const Color(0xFFF1F5F9),
        avatarEmoji: '🛡️',
        enabled: false,
        isTeam: true,
      ),
      ExpertItem(
        id: 'team_job_sprint',
        name: 'AI 产品求职冲刺专家团',
        desc: '行业调研员 + 面试架构官 + 谈薪顾问三人接力，全流程护航拿到心仪 Offer。',
        scope: '求职空间与个人简历',
        category: '产品设计',
        tags: ['岗位背调', '压力面演练', 'Offer比选'],
        heatText: '156.0w',
        heatScore: 156.0,
        createdOrder: 29,
        avatarBg: const Color(0xFFFEF3C7),
        avatarEmoji: '🎯',
        enabled: true,
        isTeam: true,
        spaceName: '求职',
      ),
    ];

    skillsMarket = [];

    rules = [
      RuleItem(title: '客户回复 → 立刻告诉我', source: '对话里说的', category: 'user'),
      RuleItem(title: '晚上 10 点后不打扰', source: '非紧急留到第二天早报', category: 'user'),
      RuleItem(title: '报价和截止日 → 提前两天备好草稿', source: '你两次说过「早点告诉我」', category: 'learned'),
      RuleItem(title: '天气变化 → 不提醒', source: '你两次没有理会', category: 'learned'),
      RuleItem(
        title: '家人生日：提前一周提醒订餐厅与选礼物',
        source: '你回应过 1 次「提前一周说」，再有 1 次就定成规则',
        category: 'observing',
      ),
    ];
  }

  void resetDemoData() {
    _initDefaults();
    notifyListeners();
  }

  void setTab(int index) {
    activeTab = index;
    notifyListeners();
  }

  void setWorkSubTab(int subIndex) {
    activeTab = 2;
    workSubTab = subIndex;
    notifyListeners();
  }

  void setMemorySubTab(int subIndex) {
    activeTab = 3;
    memorySubTab = subIndex;
    notifyListeners();
  }

  void setTaskLibraryMode(int mode) {
    taskLibraryMode = mode;
    notifyListeners();
  }

  void setTaskViewMode(int mode) {
    activeTab = 2;
    taskLibraryMode = mode;
    notifyListeners();
  }

  void setTaskCategory(String cat) {
    selectedTaskCategory = cat;
    notifyListeners();
  }

  void addTaskFromTemplate(TaskTemplateItem tpl) {
    sandboxTasks.insert(
      0,
      CloudSandboxTask(
        id: 'sb_${DateTime.now().millisecondsSinceEpoch}',
        title: tpl.title,
        statusBadge: tpl.isCronRecommend ? '定时已启用' : '云端沙盒巡检中',
        runtimeMeta: '来自「${tpl.category}」模板 · 合上手机后台自动运行',
        isMiniTool: true,
        steps: [
          ('初始化任务规则与记忆范围锁', tpl.description, true),
          ('后台周期执行中', '有重要结果将通过「新消息」提醒你', false),
        ],
      ),
    );
    intimacyScore += 10;
    for (final q in intimacyQuests) {
      if (q.id == 'q_cron') q.completed = true;
    }
    notifyListeners();
  }

  void setBriefPeriod(String period) {
    briefPeriod = period;
    briefExpanded = true;
    notifyListeners();
  }

  void toggleBriefExpanded() {
    briefExpanded = !briefExpanded;
    notifyListeners();
  }

  void completeBrief({bool dismissed = false}) {
    briefDone = true;
    intimacyScore += 5;
    if (dismissed) {
      final exists = rules.any((r) => r.title.contains('常规面试排期'));
      if (!exists) {
        rules.insert(
          0,
          RuleItem(
            title: '常规面试排期 → 静默汇总进晚报，不单独弹窗',
            source: '刚刚你在今日简报点了「不用」，再有 1 次即转正',
            category: 'observing',
          ),
        );
      }
    }
    notifyListeners();
  }

  void clearUnreadQuickAlert() {
    hasUnreadQuickAlert = false;
    notifyListeners();
  }

  void sendQuickAlertReply(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    quickAlertMessages.add(ChatMessage(isUser: true, text: trimmed));
    if (trimmed.toLowerCase().contains('skill') || trimmed.contains('技能') || trimmed.contains('导入')) {
      quickAlertMessages.add(
        ChatMessage(
          isUser: false,
          tag: '技能创建入口',
          text: '请到「技能」中填写工作流或导入完整 SKILL.md，保存成功后才会加入助理的可用技能。',
          actionLabel: '去能力中心查看',
          actionRoute: 'me_cap',
        ),
      );
    } else {
      quickAlertMessages.add(
        ChatMessage(
          isUser: false,
          tag: '已同步至事务',
          text: '收到！云盘轻链接版报价草稿就在「事务 → 待办与提醒」里，点确认即可复制发给王经理。',
          actionLabel: '去待办与提醒',
          actionRoute: 'work_today',
        ),
      );
    }
    hasUnreadQuickAlert = false;
    notifyListeners();
  }

  void simulateMobileEntry(String entryType) {
    activeTab = 0;
    if (entryType == 'wechat_forward') {
      chatMessages.add(
        ChatMessage(
          isUser: true,
          tag: '💬 来自微信服务号「转发即记」',
          text: '【合并转发 · 市场合作群 (4条)】\n陈总：小周，周五下午三点前把 Q4 渠道复盘表发我邮箱，下周一早会要用。',
        ),
      );
      promises.insert(
        0,
        PromiseItem(
          id: 'pr_wx_${DateTime.now().millisecondsSinceEpoch}',
          title: '周五 15:00 前发 Q4 渠道复盘表给陈总',
          subtitle: '我答应的 · 来自微信合并转发 · 周五中午前提醒',
          isMine: true,
          draftText: '陈总您好，附件是整理好的 Q4 渠道复盘数据表与核心结论摘要，供下周一早会审阅。',
        ),
      );
      chatMessages.add(
        ChatMessage(
          isUser: false,
          tag: '已自动分拣 · 承诺账本 +1 · 亲密度 +2',
          text: '已从微信转发提取承诺：「周五 15:00 前发 Q4 复盘表给陈总」，记入「事务 → 承诺账本」并预拟好了回复草稿。',
          actionLabel: '去承诺账本查看',
          actionRoute: 'work_today',
        ),
      );
    } else if (entryType == 'screenshot_todo') {
      chatMessages.add(
        ChatMessage(
          isUser: true,
          tag: '🖼 来自手机「轻敲背面截屏提待办」',
          text: '[图片：小红书收藏《静安寺适合长辈的清淡本帮菜 Top3》 & 周六 18:30 订座提醒截图]',
        ),
      );
      approvals.insert(
        0,
        ApprovalItem(
          id: 'ap_shot_${DateTime.now().millisecondsSinceEpoch}',
          title: '写入日历：周六 18:30 带爸妈晚餐（静安本帮菜）',
          source: '截屏识别 · 已核对「人物页 · 妈妈：饮食清淡免辣」',
          gateTag: 'Sentinel 门禁 · 写日历确认',
          draftPreview: '📍 推荐优先订「福和慧」或「老吉士」包厢，已备注少油免辣，周六 17:30 提醒出发。',
        ),
      );
      chatMessages.add(
        ChatMessage(
          isUser: false,
          tag: '截屏解析完成 · 已关联妈妈档案',
          text: '识别到餐厅收藏与周六晚餐安排！已结合「我的档案 → 人物页（妈妈）」免辣偏好生成日程确认卡。',
          actionLabel: '去待办与提醒点头',
          actionRoute: 'work_today',
        ),
      );
    } else if (entryType == 'voice_flash') {
      chatMessages.add(
        ChatMessage(
          isUser: true,
          tag: '🎙 来自锁屏小组件 / 耳机 5 秒闪念',
          text: '“提醒我明早给王经理补一份私有化部署报价，另外帮我盯着下周去深圳低于 600 块的机票。”',
        ),
      );
      promises.insert(
        0,
        PromiseItem(
          id: 'pr_flash_${DateTime.now().millisecondsSinceEpoch}',
          title: '明早给王经理补发私有化部署报价',
          subtitle: '我答应的 · 来自耳机 5 秒闪念 · 明早 09:00 提醒',
          isMine: true,
        ),
      );
      addSandboxWatchTask('自建微工具：盯下周上海→深圳 <600 元机票');
      chatMessages.add(
        ChatMessage(
          isUser: false,
          tag: '一语双办 · 承诺账本 +1 · 云端盯盘 +1',
          text: '一句闪念已拆成两件事办妥：\n1. 明早 09:00 提醒补发王经理私有化报价；\n2. 已在「事务 → 任务与定时」启动深圳低价机票云端监控。',
          actionLabel: '看任务与定时',
          actionRoute: 'work_tasks',
        ),
      );
    }
    intimacyScore += 2;
    notifyListeners();
  }

  void setTodayPrimaryView(int viewIndex) {
    todayPrimaryView = viewIndex.clamp(0, 1);
    notifyListeners();
  }

  /// 点击「猜你想要」卡片的 `💬 蓝色胶囊` 或「记忆 → 个人画像」的 `引用修改设定` 时，挂载引用条 + 预填输入框并跳回聊天页（1:1 复刻截图 3）
  void prepareQuoteChatDraft({
    required String displayTitle,
    required String fullContext,
    required String draftPrompt,
    String? emoji,
  }) {
    pendingChatQuote = ChatQuoteAttachment(
      emoji: emoji,
      displayTitle: displayTitle,
      fullContext: fullContext,
    );
    pendingInputDraft = draftPrompt;
    inputDraftRevision++;
    activeTab = 0;
    notifyListeners();
  }

  void clearPendingChatQuote() {
    pendingChatQuote = null;
    notifyListeners();
  }

  void setForYouItemFeedback(String itemId, bool isLike) {
    for (final item in forYouFeedItems) {
      if (item.id == itemId) {
        final target = isLike ? 'like' : 'dislike';
        item.feedbackState = item.feedbackState == target ? null : target;
        if (item.feedbackState == 'like') {
          intimacyScore += 3;
          rules.insert(
            0,
            RuleItem(
              title: '多留意此类话题：${item.title}',
              source: '来自「猜你想要」点赞反馈',
              category: 'user',
            ),
          );
        } else if (item.feedbackState == 'dislike') {
          rules.insert(
            0,
            RuleItem(
              title: '减少推荐：${item.title}',
              source: '来自「猜你想要」点踩反馈 · Dreaming 降权',
              category: 'observing',
            ),
          );
        }
        break;
      }
    }
    notifyListeners();
  }

  void addDynamicForYouRecommendation({
    required String emoji,
    required String title,
    required String body,
    required String ctaLabel,
    required String ctaDraftPrompt,
    List<String> inlineTags = const [],
  }) {
    forYouFeedItems.insert(
      0,
      ForYouFeedItem(
        id: 'fy_dyn_${DateTime.now().millisecondsSinceEpoch}',
        iconType: 'compass',
        emoji: emoji,
        title: title,
        timeAgo: '刚刚',
        body: body,
        inlineTags: inlineTags,
        ctaLabel: ctaLabel,
        ctaDraftPrompt: ctaDraftPrompt,
      ),
    );
    notifyListeners();
  }

  void claimSimulateInviteBonus() {
    invitedFriendsCount += 1;
    bonusQuotaEarned += 2400;
    monthlyQuotaRemain = (monthlyQuotaRemain + 0.08).clamp(0.0, 1.0);
    intimacyScore += 20;
    notifyListeners();
  }

  Future<void> sendChatMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final attachedQuote = pendingChatQuote;
    pendingChatQuote = null;

    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final userMsg = ChatMessage(
      isUser: true,
      text: trimmed,
      timeSeparator: timeStr,
      quotedText: attachedQuote?.displayTitle,
      quotedEmoji: attachedQuote?.emoji,
    );
    chatMessages.add(userMsg);

    ChatMessage activePlaceholder = ChatMessage(
      isUser: false,
      text: '',
      isPendingThinking: true,
    );
    chatMessages.add(activePlaceholder);
    isStreamingTurn = true;
    notifyListeners();

    final effectiveInstruction = attachedQuote == null
        ? trimmed
        : '【引用卡片：${attachedQuote.emoji ?? ""} ${attachedQuote.displayTitle}｜原文摘要：${attachedQuote.fullContext}】\n$trimmed';

    String streamedBuffer = '';
    bool emittedLeadBubble = false;
    final result = await SamesoulAgentRuntime.executeTurn(
      state: this,
      userText: effectiveInstruction,
      isSideChat: false,
      onLeadBubble: (leadText) {
        if (emittedLeadBubble || leadText.trim().isEmpty) return;
        emittedLeadBubble = true;
        activePlaceholder
          ..text = leadText.trim()
          ..isPendingThinking = false;
        final nextBubble = ChatMessage(
          isUser: false,
          text: '',
          isPendingThinking: true,
        );
        chatMessages.add(nextBubble);
        activePlaceholder = nextBubble;
        streamedBuffer = '';
        notifyListeners();
      },
      onTokenDelta: (delta) {
        streamedBuffer += delta;
        activePlaceholder
          ..text = streamedBuffer
          ..isPendingThinking = false;
        notifyListeners();
      },
    );
    isStreamingTurn = false;

    if (result.userReactionEmoji != null) {
      userMsg.reactionEmoji = result.userReactionEmoji;
    }

    if (!emittedLeadBubble && result.leadBubbleText != null && result.leadBubbleText!.trim().isNotEmpty) {
      activePlaceholder
        ..text = result.leadBubbleText!.trim()
        ..isPendingThinking = false;
      final nextBubble = ChatMessage(isUser: false, text: '');
      chatMessages.add(nextBubble);
      activePlaceholder = nextBubble;
    }

    if (result.generatedMedia != null) {
      // 1:1 复刻截图 1 & 3 三段式流式体验：① 前置短句气泡 + ② 独立圆角图片/可播放视频卡 + ③ 跟进询问气泡
      activePlaceholder
        ..text = result.replyText
        ..tag = null
        ..agentTrace = result.trace
        ..isPendingThinking = false;
      chatMessages.add(
        ChatMessage(
          isUser: false,
          text: '',
          standaloneMedia: result.generatedMedia,
        ),
      );
      _addPlayableVideoAttachment(result.generatedMedia!);
      if (result.followUpBubbleText != null && result.followUpBubbleText!.isNotEmpty) {
        chatMessages.add(
          ChatMessage(
            isUser: false,
            text: result.followUpBubbleText!,
            actionLabel: result.actionLabel,
            actionRoute: result.actionRoute,
          ),
        );
      }
    } else {
      activePlaceholder
        ..text = result.replyText
        ..tag = null
        ..richWidgetType = result.richWidgetType
        ..actionLabel = result.actionLabel
        ..actionRoute = result.actionRoute
        ..sourceBadges = result.sourceBadges
        ..agentTrace = result.trace
        ..isPendingThinking = false;
    }

    intimacyScore += 3;
    notifyListeners();
  }

  void setLibraryContentTab(int tab) {
    libraryContentTab = tab.clamp(0, 1);
    notifyListeners();
  }

  /// 处理《添加到对话》6 大真实操作：拍照 / 上传图片 / 上传文件 / 分析健康报告 / 记录饮食
  Future<void> sendPickedAttachmentTurn(
    PickedChatAttachment picked, {
    required String intentKind,
  }) async {
    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    String agentInstruction;
    if (picked.isImage) {
      final mediaItem = GeneratedMediaItem(
        id: 'med_up_${now.millisecondsSinceEpoch}',
        isVideo: false,
        title: intentKind == 'diet_log' ? '饮食打卡 · ${picked.name}' : picked.name,
        prompt: intentKind == 'diet_log'
            ? '用户上传每日饮食实拍记录（${picked.formattedSize}）'
            : '用户通过对话上传图片（${picked.formattedSize}）',
        artPreset: 'cute_trio',
        createdTime: '$timeStr · 对话上传',
        networkUrl: picked.dataUrl,
        memoryBytes: picked.bytes,
      );
      generatedMediaItems.insert(0, mediaItem);
      chatMessages.add(
        ChatMessage(
          isUser: true,
          text: '',
          timeSeparator: timeStr,
          standaloneMedia: mediaItem,
        ),
      );
      agentInstruction = switch (intentKind) {
        'diet_log' => '【记录饮食照片：${picked.name}】请帮我估算这顿餐食的热量与蛋白质、碳水、脂肪营养均衡度，并归档今日饮食记录',
        'health_report' => '【分析健康报告图片：${picked.name}】请帮我详细解读这份健康体检报告的核心指标、异常/临界项与生活干预建议',
        'camera_photo' => '【拍照上传：${picked.name}（${picked.formattedSize}）】我刚拍了这张照片发给你，请识别重点并直接给我处理建议',
        _ => '【上传图片：${picked.name}（${picked.formattedSize}）】我上传了这张图片，已同步存入资源库影音内容，请帮我分析画面重点',
      };
    } else {
      final docBody = (picked.textContent != null && picked.textContent!.trim().isNotEmpty)
          ? picked.textContent!.trim()
          : '文件名：${picked.name}\n大小：${picked.formattedSize}\n类型：${picked.extension}\n已通过「添加到对话」导入资源库。';
      addUploadedDoc(picked.name, docBody);
      final savedDocId = docs.first.id;
      chatMessages.add(
        ChatMessage(
          isUser: true,
          text: '',
          timeSeparator: timeStr,
          fileAttachment: ChatFileCardAttachment(
            fileName: picked.name,
            sizeLabel: picked.formattedSize,
            extension: picked.extension,
            contentPreview: docBody,
            linkedDocId: savedDocId,
          ),
        ),
      );
      final snippet = picked.textContent != null && picked.textContent!.trim().isNotEmpty
          ? '｜内容摘录：${picked.textContent!.trim().substring(0, picked.textContent!.trim().length > 600 ? 600 : picked.textContent!.trim().length)}'
          : '';
      agentInstruction = intentKind == 'health_report'
          ? '【分析健康报告文件：${picked.name}（${picked.formattedSize}）$snippet】请帮我逐项分析这份健康报告的核心指标、偏高/不足项及饮食运动复查建议'
          : '【上传文件：${picked.name}（${picked.formattedSize}）$snippet】请读取这份文件，直接提炼核心结论与可执行要点';
    }

    final placeholder = ChatMessage(
      isUser: false,
      text: '正在解析附件...',
      isPendingThinking: true,
    );
    chatMessages.add(placeholder);
    isStreamingTurn = true;
    notifyListeners();

    String streamedBuffer = '';
    final result = await SamesoulAgentRuntime.executeTurn(
      state: this,
      userText: agentInstruction,
      isSideChat: false,
      onTokenDelta: (delta) {
        streamedBuffer += delta;
        placeholder
          ..text = streamedBuffer
          ..isPendingThinking = false;
        notifyListeners();
      },
    );
    isStreamingTurn = false;

    placeholder
      ..text = result.replyText
      ..tag = null
      ..richWidgetType = result.richWidgetType
      ..actionLabel = result.actionLabel
      ..actionRoute = result.actionRoute
      ..agentTrace = result.trace
      ..isPendingThinking = false;
    intimacyScore += 4;
    notifyListeners();
  }

  void openMediaGalleryTab() {
    activeTab = 3;
    memorySubTab = 3;
    libraryContentTab = 1;
    notifyListeners();
  }

  void _addPlayableVideoAttachment(GeneratedMediaItem item) {
    if (!item.hasPlayableVideoUrl || chatMessages.any((m) => m.fileAttachment?.linkedMedia?.id == item.id)) return;
    final cardIndex = chatMessages.indexWhere((m) => m.standaloneMedia?.id == item.id);
    if (cardIndex < 0) return;
    final baseName = item.title.replaceAll(RegExp(r'^(AI 短视频 · |古装)'), '').split('·').first.trim();
    chatMessages.insert(cardIndex + 1, ChatMessage(
      isUser: false, text: '',
      fileAttachment: ChatFileCardAttachment(
        fileName: '${baseName.isEmpty ? "视频成片" : baseName}.mp4',
        sizeLabel: '${item.resolution ?? "720p"} · ${item.durationSeconds} 秒',
        extension: 'MP4', linkedMedia: item,
      ),
    ));
  }

  final Set<String> _pollingVideoTasks = <String>{};
  final Map<String, Timer> _videoTaskTimers = <String, Timer>{};
  final Set<String> cancellingVideoTasks = <String>{};
  bool _videoStateDisposed = false;

  @override
  void dispose() {
    _videoStateDisposed = true;
    for (final timer in _videoTaskTimers.values) { timer.cancel(); }
    _videoTaskTimers.clear();
    _pollingVideoTasks.clear();
    super.dispose();
  }

  Future<String> cancelVideoTask(GeneratedMediaItem item) async {
    final tid = item.taskId;
    if (tid == null || tid.isEmpty) return '任务缺少编号，无法取消。';
    if (!backendEnabled || backendBaseUrl.trim().isEmpty) return '请连接后端后再取消任务。';
    if (!cancellingVideoTasks.add(tid)) return '正在确认取消结果，请稍候。';
    notifyListeners();
    try {
      final result = await SamesoulApiClient.cancelVideoTask(baseUrl: backendBaseUrl, taskId: tid);
      if (_videoStateDisposed) return '页面已关闭。';
      final task = result['task'] as Map<String, dynamic>;
      final status = (task['status'] ?? item.status).toString();
      final updated = item.copyWith(
        status: status, networkUrl: task['video_url']?.toString(),
        lastFrameUrl: task['last_frame_url']?.toString(),
        errorMessage: task['error_message']?.toString(),
        createdTime: status == 'cancelled' ? '已取消排队' : item.createdTime,
      );
      replaceGeneratedMediaItem(updated);
      if (!updated.isPendingTask) {
        _videoTaskTimers.remove(tid)?.cancel();
        _pollingVideoTasks.remove(tid);
      }
      return (result['message'] ?? '任务状态已刷新。').toString();
    } catch (_) {
      return '暂未确认取消成功，请刷新任务状态后再试。';
    } finally {
      cancellingVideoTasks.remove(tid);
      if (!_videoStateDisposed) notifyListeners();
    }
  }

  void replaceGeneratedMediaItem(GeneratedMediaItem updated) {
    if (_videoStateDisposed) return;
    // 已确认取消后，不接收并发轮询晚到的排队/运行旧状态。
    if (updated.isPendingTask && generatedMediaItems.any((m) => m.id == updated.id && m.status == 'cancelled')) return;
    for (int i = 0; i < generatedMediaItems.length; i++) {
      final cur = generatedMediaItems[i];
      if (cur.id == updated.id || (updated.taskId != null && cur.taskId == updated.taskId)) {
        generatedMediaItems[i] = updated;
      }
    }
    _addPlayableVideoAttachment(updated);
    for (final msg in chatMessages) {
      if (msg.standaloneMedia != null &&
          (msg.standaloneMedia!.id == updated.id ||
              (updated.taskId != null && msg.standaloneMedia!.taskId == updated.taskId))) {
        msg.standaloneMedia = updated;
      }
      if (msg.fileAttachment?.linkedMedia != null &&
          (msg.fileAttachment!.linkedMedia!.id == updated.id ||
              (updated.taskId != null && msg.fileAttachment!.linkedMedia!.taskId == updated.taskId))) {
        msg.fileAttachment = msg.fileAttachment!.copyWith(
          linkedMedia: updated,
          sizeLabel: updated.hasPlayableVideoUrl
              ? '${updated.resolution ?? "720p"} · ${updated.durationSeconds}s'
              : msg.fileAttachment!.sizeLabel,
        );
      }
    }
    notifyListeners();
  }

  /// 异步轮询火山方舟 Seedance 视频渲染进度，成功后原地将气泡切换为可播放有声 MP4
  void startVideoTaskPolling(GeneratedMediaItem initialItem) {
    final tid = initialItem.taskId;
    if (tid == null || tid.isEmpty || !_pollingVideoTasks.add(tid)) return;

    GeneratedMediaItem current = initialItem;
    int ticks = 0;
    _videoTaskTimers[tid] = Timer.periodic(const Duration(seconds: 4), (timer) async {
      ticks += 1;
      if (ticks > 240 || !backendEnabled || backendBaseUrl.trim().isEmpty) {
        timer.cancel();
        _pollingVideoTasks.remove(tid);
        _videoTaskTimers.remove(tid);
        return;
      }
      try {
        final data = await SamesoulApiClient.fetchVideoTask(
          baseUrl: backendBaseUrl,
          taskId: tid,
        );
        final status = (data['status'] ?? current.status).toString();
        final vidUrl = data['video_url']?.toString();
        final lfUrl = data['last_frame_url']?.toString();
        final dur = (data['duration'] as num?)?.toInt() ?? current.durationSeconds;
        final ratio = data['ratio']?.toString() ?? current.ratio;
        final res = data['resolution']?.toString() ?? current.resolution;
        final err = data['error_message']?.toString();
        final isDraft = data['is_draft'] == true;

        current = current.copyWith(
          status: status,
          networkUrl: (vidUrl != null && vidUrl.isNotEmpty) ? vidUrl : current.networkUrl,
          lastFrameUrl: (lfUrl != null && lfUrl.isNotEmpty) ? lfUrl : current.lastFrameUrl,
          durationSeconds: dur > 0 ? dur : current.durationSeconds,
          ratio: ratio,
          resolution: res,
          isDraft: isDraft,
          errorMessage: err,
          createdTime: status == 'succeeded'
              ? (isDraft ? '刚刚 · Seedance 样片就绪' : '刚刚 · Seedance 2.5 有声成片')
              : (status == 'running' ? '渲染中 · Seedance 2.5' : current.createdTime),
        );
        replaceGeneratedMediaItem(current);

        if (status == 'succeeded' || status == 'failed' || status == 'expired' || status == 'cancelled') {
          timer.cancel();
          _pollingVideoTasks.remove(tid);
          _videoTaskTimers.remove(tid);
        }
      } catch (_) {}
    });
  }

  /// 从全模态 Seedance 视频创作面板直接提交任务并推送到主聊天流
  Future<void> submitSeedanceStudioVideo({
    required String prompt,
    required String modeLabel,
    String? omniReferenceTaskType,
    String? firstFrameDataUrl,
    String? lastFrameDataUrl,
    List<String> referenceImages = const [],
    List<String> referenceVideos = const [],
    List<String> referenceAudios = const [],
    String ratio = '9:16',
    String resolution = '720p',
    int duration = 5,
    bool generateAudio = true,
    bool draft = false,
  }) async {
    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final displayText = prompt.trim().isEmpty ? '【$modeLabel】生成视频' : '【$modeLabel】${prompt.trim()}';

    chatMessages.add(
      ChatMessage(
        isUser: true,
        text: displayText,
        timeSeparator: timeStr,
        reactionEmoji: '🎬',
      ),
    );
    final leadMsg = ChatMessage(
      isUser: false,
      text: '正在向火山方舟 Seedance 2.5 提交${draft ? " 480p 样片" : "有声视频"}任务...',
      isPendingThinking: true,
    );
    chatMessages.add(leadMsg);
    notifyListeners();

    try {
      final resp = await SamesoulApiClient.createVideoTask(
        baseUrl: backendBaseUrl,
        body: <String, dynamic>{
          'session_id': 'main',
          'prompt': prompt.trim(),
          'omni_reference_task_type': ?omniReferenceTaskType,
          'first_frame_url': ?firstFrameDataUrl,
          'last_frame_url': ?lastFrameDataUrl,
          'reference_images': referenceImages,
          'reference_videos': referenceVideos,
          'reference_audios': referenceAudios,
          'ratio': ratio,
          'resolution': resolution,
          'duration': duration,
          'generate_audio': generateAudio,
          'draft': draft,
        },
      );

      final taskId = (resp['task_id'] ?? '').toString();
      final arkId = resp['ark_task_id']?.toString();
      final status = (resp['status'] ?? 'queued').toString();
      final err = resp['error_message']?.toString();
      final shortTitle = prompt.trim().isEmpty ? modeLabel : prompt.trim();

      final mediaItem = GeneratedMediaItem(
        id: (resp['media_id'] ?? 'med_${now.millisecondsSinceEpoch}').toString(),
        isVideo: true,
        title: '${draft ? "Seedance 样片" : "AI 短视频"} · ${shortTitle.length > 18 ? shortTitle.substring(0, 18) : shortTitle}',
        prompt: displayText,
        artPreset: 'empress_heroine',
        createdTime: status == 'failed' ? '提交异常' : '排队渲染中 · Seedance 2.5',
        durationSeconds: (resp['duration'] as num?)?.toInt() ?? duration,
        taskId: taskId,
        arkTaskId: arkId,
        status: status,
        isDraft: draft,
        hasAudio: generateAudio,
        ratio: resp['ratio']?.toString() ?? ratio,
        resolution: resp['resolution']?.toString() ?? resolution,
        errorMessage: err,
      );

      generatedMediaItems.insert(0, mediaItem);
      leadMsg
        ..text = err != null && err.isNotEmpty
            ? '任务提示：$err'
            : '已提交 Seedance 2.5 ($modeLabel · ${mediaItem.resolution} · ${generateAudio ? "有声双声道" : "无声"})，完成后可在下方卡片播放和下载：'
        ..isPendingThinking = false;

      chatMessages.add(ChatMessage(isUser: false, text: '', standaloneMedia: mediaItem));
      _addPlayableVideoAttachment(mediaItem);
      notifyListeners();

      if (mediaItem.isPendingTask) {
        startVideoTaskPolling(mediaItem);
      }
    } catch (e) {
      leadMsg
        ..text = '创建视频任务失败：$e'
        ..isPendingThinking = false;
      notifyListeners();
    }
  }

  /// 将已成功的 480p Draft 样片一键升级为 720p/1080p 正式视频
  Future<void> promoteDraftVideoItem(GeneratedMediaItem draftItem, {String resolution = '720p'}) async {
    final tid = draftItem.taskId;
    if (tid == null || tid.isEmpty) return;
    try {
      final resp = await SamesoulApiClient.promoteDraftVideo(
        baseUrl: backendBaseUrl,
        taskId: tid,
        resolution: resolution,
      );
      final newTaskId = (resp['task_id'] ?? '').toString();
      final promotedMedia = GeneratedMediaItem(
        id: (resp['media_id'] ?? 'med_${DateTime.now().millisecondsSinceEpoch}').toString(),
        isVideo: true,
        title: '${draftItem.title.replaceAll("样片", "正式版")} ($resolution)',
        prompt: draftItem.prompt,
        artPreset: draftItem.artPreset,
        createdTime: '正式片渲染中 · $resolution',
        durationSeconds: draftItem.durationSeconds,
        taskId: newTaskId,
        arkTaskId: resp['ark_task_id']?.toString(),
        status: (resp['status'] ?? 'queued').toString(),
        isDraft: false,
        hasAudio: draftItem.hasAudio,
        ratio: draftItem.ratio,
        resolution: resolution,
      );
      generatedMediaItems.insert(0, promotedMedia);
      chatMessages.add(
        ChatMessage(
          isUser: false,
          text: '已基于样片提交 $resolution 正式高清视频渲染，完成后自动播放：',
        ),
      );
      chatMessages.add(ChatMessage(isUser: false, text: '', standaloneMedia: promotedMedia));
      notifyListeners();
      if (promotedMedia.isPendingTask) {
        startVideoTaskPolling(promotedMedia);
      }
    } catch (_) {}
  }

  Future<void> sendSideChatMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    sideChatMessages.add(ChatMessage(isUser: true, text: trimmed));
    final placeholder = ChatMessage(
      isUser: false,
      tag: '无痕旁聊 · 正在推理...',
      text: '正在处理（不写入长期记忆）...',
      isPendingThinking: true,
    );
    sideChatMessages.add(placeholder);
    notifyListeners();

    String sideBuffer = '';
    final result = await SamesoulAgentRuntime.executeTurn(
      state: this,
      userText: trimmed,
      isSideChat: true,
      onTokenDelta: (delta) {
        sideBuffer += delta;
        placeholder
          ..text = sideBuffer
          ..isPendingThinking = false;
        notifyListeners();
      },
    );

    placeholder
      ..text = result.replyText
      ..tag = '无痕旁聊 · ${result.tag}'
      ..richWidgetType = result.richWidgetType
      ..agentTrace = result.trace
      ..isPendingThinking = false;
    notifyListeners();
  }

  void setProactivePushFeedback(ChatMessage msg, bool isUseful) {
    msg.feedbackState = isUseful ? 'useful' : 'not_useful';
    if (isUseful) {
      intimacyScore += 5;
    } else {
      rules.insert(
        0,
        RuleItem(
          title: '减少此类主动推送打扰（来自对话「没用」反馈）',
          source: '你在主动推送气泡中点击了「👎 没用」，Dreaming 已记入观察规则',
          category: 'observing',
        ),
      );
    }
    notifyListeners();
  }

  void updateLlmGatewayConfig({
    required String preset,
    required String baseUrl,
    required String modelName,
    required String apiKey,
  }) {
    llmProviderPreset = preset;
    llmBaseUrl = baseUrl.trim();
    llmModelName = modelName.trim();
    llmApiKey = apiKey.trim();
    notifyListeners();
  }

  void dismissIdea(String id, String title) {
    ideas.removeWhere((e) => e['id'] == id);
    rules.insert(
      0,
      RuleItem(
        title: '减少建议：${title.length > 12 ? "${title.substring(0, 12)}..." : title}',
        source: '你在「点子」里点了不用，系统已记住',
        category: 'observing',
      ),
    );
    notifyListeners();
  }

  void resolveApproval(String id, String text) {
    for (final item in approvals) {
      if (item.id == id) {
        item.resolved = true;
        item.resolutionText = text;
        completedItems.insert(0, ('✓ ${item.title}', text, null));
      }
    }
    intimacyScore += 5;
    for (final q in intimacyQuests) {
      if (q.id == 'q_done') q.completed = true;
    }
    notifyListeners();
  }

  void togglePromiseDone(String id) {
    for (final p in promises) {
      if (p.id == id) {
        p.done = !p.done;
        if (p.done) {
          completedItems.insert(0, ('✓ 兑现承诺：${p.title}', '刚刚标记完成 · 亲密度 +5', null));
          intimacyScore += 5;
        }
      }
    }
    notifyListeners();
  }

  void addSandboxWatchTask(String title) {
    final clean = title.trim();
    if (clean.isEmpty) return;
    sandboxTasks.insert(
      0,
      CloudSandboxTask(
        id: 'sb_${DateTime.now().millisecondsSinceEpoch}',
        title: clean,
        statusBadge: '云端监控中',
        runtimeMeta: '刚刚创建 · 隔离凭据沙盒 · 合上手机持续巡检',
        isMiniTool: true,
        steps: [
          ('自动编排监控条件与安全校验', '已完成初始化', true),
          ('后台周期巡检中', '命中目标后将弹出「新消息」提醒', false),
        ],
      ),
    );
    intimacyScore += 10;
    notifyListeners();
  }

  void toggleSandboxTask(String id) {
    for (final t in sandboxTasks) {
      if (t.id == id) t.active = !t.active;
    }
    notifyListeners();
  }

  void toggleSchedule(String key) {
    final next = !(scheduleSwitches[key] ?? false);
    scheduleSwitches[key] = next;
    if (key == 'daily_morning') morningBriefEnabled = next;
    if (key == 'daily_evening') eveningBriefEnabled = next;
    notifyListeners();
  }

  void createSpace({required String name, required String goal, required List<String> selectedExperts}) {
    spaces.insert(
      0,
      SpaceItem(
        id: 'sp_${DateTime.now().millisecondsSinceEpoch}',
        emoji: '✨',
        name: name.trim().isEmpty ? '新空间' : name.trim(),
        goalTitle: goal.trim().isEmpty ? '阶段性目标持续推进' : goal.trim(),
        progress: 0.12,
        progressMeta: '刚刚创建 · 已启用本空间记忆范围锁',
        experts: List<String>.from(selectedExperts),
        pendingAction: '在专属对话里补充第一步安排',
        contactName: '暂未关联联系人',
        contactNote: '随身记录或微信转发提及后自动归入',
        docs: ['📄 空间初始推进简报'],
      ),
    );
    notifyListeners();
  }

  void updateSpaceExperts(String spaceId, List<String> newExperts) {
    for (final s in spaces) {
      if (s.id == spaceId) s.experts = List<String>.from(newExperts);
    }
    notifyListeners();
  }

  // 记忆四子栏操作（我的档案 · 随身记录 · 日记报告 · 资料库）
  void toggleExpandedPortrait() {
    showExpandedPortrait = !showExpandedPortrait;
    notifyListeners();
  }

  void updateWikiAbout(String about, String portrait) {
    if (about.trim().isNotEmpty) wikiAbout = about.trim();
    if (portrait.trim().isNotEmpty) wikiPortrait = portrait.trim();
    portraitUpdatedAt = '刚刚校准';
    intimacyScore += 2;
    for (final q in intimacyQuests) {
      if (q.id == 'q_mem') q.completed = true;
    }
    notifyListeners();
  }

  void updateNarrativePortrait(String portrait) {
    if (portrait.trim().isEmpty) return;
    wikiPortrait = portrait.trim();
    portraitUpdatedAt = '刚刚校准';
    intimacyScore += 2;
    for (final q in intimacyQuests) {
      if (q.id == 'q_mem') q.completed = true;
    }
    notifyListeners();
  }

  void updatePersonWiki(String id, String role, String summary) {
    for (final p in peopleWiki) {
      if (p.id == id) {
        if (role.trim().isNotEmpty) p.role = role.trim();
        if (summary.trim().isNotEmpty) p.summary = summary.trim();
      }
    }
    intimacyScore += 2;
    notifyListeners();
  }

  void confirmBodyHypothesis(String resultText) {
    bodyHypothesisConfirmed = true;
    bodyHypothesisResult = resultText;
    intimacyScore += 2;
    for (final q in intimacyQuests) {
      if (q.id == 'q_mem') q.completed = true;
    }
    notifyListeners();
  }

  void toggleOnlyMeMode() {
    onlyMeMode = !onlyMeMode;
    notifyListeners();
  }

  void enrollVoiceprint() {
    voiceprintEnrolled = true;
    onlyMeMode = true;
    notifyListeners();
  }

  void assignRecordingSpeaker(String recId, String personName) {
    for (final r in recordings) {
      if (r.id == recId) r.otherSpeaker = '$personName · 已关联人物页';
    }
    notifyListeners();
  }

  void toggleRecordingTodo(String recId, int index) {
    for (final r in recordings) {
      if (r.id == recId && index < r.extractedTodos.length) {
        final cur = r.extractedTodos[index];
        r.extractedTodos[index] = (cur.$1, cur.$2, !cur.$3);
      }
    }
    notifyListeners();
  }

  void addSimulatedRecording({required int durationSeconds, required String topic}) {
    final mins = (durationSeconds / 60).ceil().clamp(1, 60);
    final cleanTopic = topic.trim().isEmpty ? '与猎头李姐沟通面试细节' : topic.trim();
    recordings.insert(
      0,
      RecordingSession(
        id: 'rec_${DateTime.now().millisecondsSinceEpoch}',
        meta: '刚刚 · $mins 分钟 · 耳机麦克风 · 本人声纹已过滤',
        title: cleanTopic,
        summary: '确认周三上午 10:00 面试重点考察个人 Agent 记忆架构与留存漏斗，我答应今晚发演示链接。',
        otherSpeaker: '待认领说话人 B · 刚刚',
        otherRaw: '面试官比较看重你在 AI 记忆档案和留存上的思考，今晚方便发一下演示链接吗？',
        otherGist: '（仅保留概括：提示面试考察重点，询问今晚能否发演示链接）',
        myRaw: '没问题，我今晚 9 点前把链接发给你。',
        extractedTodos: [
          ('今晚 21:00 前发送作品演示链接', '今晚 20:00 提醒 · 已同步承诺账本', true),
        ],
      ),
    );
    promises.insert(
      0,
      PromiseItem(
        id: 'pr_${DateTime.now().millisecondsSinceEpoch}',
        title: '今晚 21:00 前发送作品演示链接',
        subtitle: '我答应的 · 来自刚刚的随身记录',
        isMine: true,
        draftText: '李姐晚上好，这是整理好的 Samesoul 3.0 在线演示链接与核心产品设计说明，麻烦转交面试官老师～',
      ),
    );
    intimacyScore += 2;
    notifyListeners();
  }

  void setReportPeriod(String period) {
    reportPeriod = period;
    notifyListeners();
  }

  void setReportStyleFeedback(String feedback) {
    reportStyleFeedback = feedback.trim();
    if (reportStyleFeedback.isNotEmpty) {
      rules.insert(
        0,
        RuleItem(
          title: '日记与报告写法偏好：$reportStyleFeedback',
          source: '来自你在日记报告页的「提意见」',
          category: 'user',
        ),
      );
    }
    notifyListeners();
  }

  void setDocSearch(String q) {
    docSearchQuery = q;
    notifyListeners();
  }

  void addUploadedDoc(String title, String content) {
    final cleanTitle = title
        .replaceAll(RegExp(r'^[📄📎]\s*'), '')
        .trim();
    final finalTitle = cleanTitle.isEmpty ? 'new-note.md' : cleanTitle;
    final ext = finalTitle.contains('.') ? finalTitle.split('.').last.toUpperCase() : 'MD';
    docs.insert(
      0,
      DocItem(
        id: 'doc_${DateTime.now().millisecondsSinceEpoch}',
        title: finalTitle,
        subtitle: ext,
        isAiGenerated: false,
        content: content.trim().isEmpty ? '用户导入至资源库，可供授权空间与主聊天检索问答。' : content.trim(),
      ),
    );
    intimacyScore += 2;
    notifyListeners();
  }

  void renameDoc(String docId, String newTitle) {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    for (final d in docs) {
      if (d.id == docId) {
        d.title = trimmed;
      }
    }
    notifyListeners();
  }

  void deleteDoc(String docId) {
    docs.removeWhere((d) => d.id == docId);
    notifyListeners();
  }

  void deleteGeneratedMedia(String mediaId) {
    generatedMediaItems.removeWhere((m) => m.id == mediaId);
    notifyListeners();
  }

  void updateSystemMemoryFile(String filename, String content) {
    systemMemoryFiles[filename] = content;
    notifyListeners();
  }

  void reorderDrawerTabs(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= drawerTabOrder.length) return;
    if (newIndex < 0 || newIndex >= drawerTabOrder.length) return;
    final moved = drawerTabOrder.removeAt(oldIndex);
    drawerTabOrder.insert(newIndex, moved);
    notifyListeners();
  }

  void updateDocContent(String docId, String newContent) {
    for (final d in docs) {
      if (d.id == docId && newContent.trim().isNotEmpty) {
        d.content = newContent.trim();
      }
    }
    notifyListeners();
  }

  void dismissMemoryGuide() {
    showMemoryGuideCard = false;
    notifyListeners();
  }

  void setFolderSort(String sortKey) {
    if (folderSortBy == sortKey) {
      sortAscending = !sortAscending;
    } else {
      folderSortBy = sortKey;
      sortAscending = sortKey == 'name';
    }
    notifyListeners();
  }

  void deleteMemoryNote(String folderId, String noteId) {
    for (final f in memoryFolders) {
      if (f.id == folderId) {
        f.notes.removeWhere((n) => n.id == noteId);
      }
    }
    if (backendEnabled && backendBaseUrl.trim().isNotEmpty) {
      unawaited(
        SamesoulApiClient.deleteMemoryNoteRemote(backendBaseUrl, noteId).catchError((_) => <String, dynamic>{}),
      );
    }
    notifyListeners();
  }

  void createMemoryFolder(String name, String subtitle) {
    if (name.trim().isEmpty) return;
    memoryFolders.add(
      MemoryFolder(
        id: 'mf_${DateTime.now().millisecondsSinceEpoch}',
        name: name.trim(),
        subtitle: subtitle.trim().isEmpty ? '自定义记忆文件夹' : subtitle.trim(),
        notes: [],
      ),
    );
    intimacyScore += 2;
    notifyListeners();
  }

  void addNoteToFolder(String folderId, String title, String content) {
    final cleanTitle = title.trim().isEmpty ? '新建记忆卡片' : title.trim();
    final cleanContent = content.trim().isEmpty ? '已存入记忆文件夹，实时参与上下文召回。' : content.trim();
    String folderName = '关于我与偏好';
    final tempId = 'mn_${DateTime.now().millisecondsSinceEpoch}';
    for (final f in memoryFolders) {
      if (f.id == folderId) {
        folderName = f.name;
        f.notes.insert(
          0,
          MemoryNoteCard(
            id: tempId,
            title: cleanTitle,
            updatedLabel: '刚刚添加',
            createdOrder: 100,
            updatedOrder: 100,
            originHint: '手动补充或对话输入',
            content: cleanContent,
          ),
        );
      }
    }
    if (backendEnabled && backendBaseUrl.trim().isNotEmpty) {
      unawaited(
        SamesoulApiClient.createMemoryNote(
          backendBaseUrl,
          folderId: folderId,
          folderName: folderName,
          title: cleanTitle,
          content: cleanContent,
        ).then((res) {
          final realId = res['id']?.toString();
          if (realId != null && realId.isNotEmpty) {
            for (final f in memoryFolders) {
              for (final n in f.notes) {
                if (n.id == tempId) n.id = realId;
              }
            }
          }
        }).catchError((_) {}),
      );
    }
    portraitUpdatedAt = '刚刚更新';
    intimacyScore += 2;
    notifyListeners();
  }

  void updateMemoryNote(String folderId, String noteId, String title, String content) {
    for (final f in memoryFolders) {
      if (f.id == folderId) {
        for (final n in f.notes) {
          if (n.id == noteId) {
            if (title.trim().isNotEmpty) n.title = title.trim();
            if (content.trim().isNotEmpty) n.content = content.trim();
            n.updatedLabel = '编辑于 刚刚';
            n.updatedOrder = 200;
          }
        }
      }
    }
    if (backendEnabled && backendBaseUrl.trim().isNotEmpty) {
      unawaited(
        SamesoulApiClient.updateMemoryNoteRemote(
          backendBaseUrl,
          noteId,
          title: title.trim().isEmpty ? null : title.trim(),
          content: content.trim().isEmpty ? null : content.trim(),
        ).catchError((_) => <String, dynamic>{}),
      );
    }
    notifyListeners();
  }

  void submitUniversalInput(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    if (activeTab == 3) {
      // 在「记忆」页输入：同步写入「关于小周与人物页」文件夹与常驻摘要！
      addNoteToFolder('mf_about', trimmed.length > 14 ? '${trimmed.substring(0, 14)}...' : trimmed, trimmed);
      wikiAbout = '$wikiAbout（补充：$trimmed）';
      for (final q in intimacyQuests) {
        if (q.id == 'q_mem') q.completed = true;
      }
      notifyListeners();
      return;
    }
    if (activeTab == 2 && !trimmed.toLowerCase().contains('skill') && !trimmed.contains('技能')) {
      // 在「任务」页输入：直接创建后台云端沙盒任务！
      addSandboxWatchTask(trimmed);
      taskLibraryMode = 1;
      notifyListeners();
      return;
    }
    if (activeTab == 4 && !trimmed.toLowerCase().contains('skill') && !trimmed.contains('技能')) {
      addCustomRule(trimmed);
      return;
    }
    activeTab = 0;
    sendChatMessage(trimmed);
  }

  // 我的模块操作
  void setConnectorTier(String tier) {
    connectorTier = tier;
    notifyListeners();
  }

  void toggleDeviceNode(String id) {
    for (final d in deviceNodes) {
      if (d.id == id && !d.isPrimaryAlwaysOn) {
        d.connected = !d.connected;
        if (d.connected) {
          intimacyScore += 20;
          for (final q in intimacyQuests) {
            if (q.id == 'q_dev') q.completed = true;
          }
        }
      }
    }
    notifyListeners();
  }

  final Set<String> _verifyingConnectors = {};

  Future<String> toggleAppConnector(String id) async {
    if (!_verifyingConnectors.add(id)) return '正在验证连接，请稍候';
    try {
      if (id == 'aliyun_bailian_runtime') {
        for (final c in appConnectors.where((c) => c.id == id)) {
          c.connected = false;
          c.statusMessage = '正在重新验证百炼连接…';
          notifyListeners();
          try {
            final result = await SamesoulApiClient.verifyConnector(
              backendBaseUrl,
              id,
            );
            c.connected = result['connected'] == true;
            c.statusMessage = c.connected
                ? '百炼 AutoMCP 连接已验证'
                : (result['error'] ?? '百炼连接验证失败，请检查后端和网络').toString();
          } catch (_) {
            c.statusMessage = '百炼连接验证失败，请检查后端和网络';
          }
          notifyListeners();
          return c.statusMessage!;
        }
        return '连接器不存在，请刷新连接状态';
      }
      for (final c in appConnectors.where((c) => c.id == id)) {
        if (c.tier == 'cloud') {
          if (id == 'cld_lark' && !c.connected) {
            final uri = Uri.parse(
              '${backendBaseUrl.replaceAll(RegExp(r'/+$'), '')}/v1/connectors/cld_lark/authorize',
            );
            try {
              if (await launchUrl(
                uri,
                mode: LaunchMode.externalApplication,
                webOnlyWindowName: '_self',
              )) {
                return '已打开飞书授权页，请由本人确认权限后返回';
              }
            } catch (_) {
              // 未安装浏览器或系统拒绝打开时不伪造授权成功。
            }
            return '无法打开飞书授权页，请在本机浏览器打开后端的飞书授权入口';
          }
          c.connected = false;
          c.statusMessage = '正在验证真实调用权限…';
          notifyListeners();
          try {
            final result = await SamesoulApiClient.verifyConnector(
              backendBaseUrl,
              id,
            );
            c.connected = result['connected'] == true;
            c.statusMessage =
                (result['error'] ?? result['message'] ?? '尚未完成真实授权').toString();
          } catch (_) {
            c.statusMessage = '尚未完成真实授权，请检查服务端授权配置和网络';
          }
          notifyListeners();
          return c.statusMessage!;
        }
        c.connected = !c.connected;
        if (c.connected) {
          intimacyScore += 20;
          if (connectedTotalCount >= 10) {
            for (final q in intimacyQuests) {
              if (q.id == 'q_app10') q.completed = true;
            }
          }
        }
        notifyListeners();
        return c.connected ? '已连接「${c.name}」' : '已断开「${c.name}」';
      }
      return '连接器不存在';
    } finally {
      _verifyingConnectors.remove(id);
    }
  }

  void toggleChatChannel(String name) {
    chatChannels[name] = !(chatChannels[name] ?? false);
    if (chatChannels[name] == true) intimacyScore += 20;
    notifyListeners();
  }

  void toggleExpert(int index) {
    experts[index].enabled = !experts[index].enabled;
    notifyListeners();
  }

  void toggleExpertById(String id) {
    for (final e in experts) {
      if (e.id == id) {
        e.enabled = !e.enabled;
        if (e.enabled) intimacyScore += 5;
      }
    }
    notifyListeners();
  }

  void setCapabilityHubTab(int tab) {
    capabilityHubTab = tab;
    notifyListeners();
  }

  void setShowExpertTeams(bool teams) {
    showExpertTeams = teams;
    notifyListeners();
  }

  void setExpertSortBy(String sortKey) {
    expertSortBy = sortKey;
    notifyListeners();
  }

  void setExpertCategory(String cat) {
    selectedExpertCategory = cat;
    notifyListeners();
  }

  void setExpertSearch(String q) {
    expertSearchQuery = q;
    notifyListeners();
  }

  void setMyExpertsPurchasedTab(bool purchased) {
    myExpertsShowPurchased = purchased;
    notifyListeners();
  }

  void setMyExpertsFilterTeams(bool teams) {
    myExpertsFilterTeams = teams;
    notifyListeners();
  }

  void setMyExpertsSearch(String q) {
    myExpertsSearchQuery = q;
    notifyListeners();
  }

  void createCustomExpert({
    required String name,
    required String desc,
    required String category,
    required List<String> tags,
    required String scope,
    required bool isTeam,
  }) {
    final cleanName = name.trim().isEmpty ? (isTeam ? '自建产品增长专家团' : '专属竞品拆解专家') : name.trim();
    experts.insert(
      0,
      ExpertItem(
        id: 'my_exp_${DateTime.now().millisecondsSinceEpoch}',
        name: cleanName,
        desc: desc.trim().isEmpty ? '围绕特定业务场景定制的专属 Agent 专家，严格遵守最小记忆可见边界。' : desc.trim(),
        scope: scope.trim().isEmpty ? '仅限授权空间与当前对话资料' : scope.trim(),
        category: category,
        tags: tags.isEmpty ? ['自定义专家', '记忆隔离', category] : tags,
        heatText: '刚刚创建',
        heatScore: 1.0,
        createdOrder: 999,
        avatarBg: const Color(0xFFDBEAFE),
        avatarEmoji: isTeam ? '🚀' : '✨',
        enabled: true,
        isTeam: isTeam,
        isCreatedByMe: true,
        isPublished: false,
      ),
    );
    myExpertsShowPurchased = false;
    myExpertsFilterTeams = isTeam;
    intimacyScore += 15;
    notifyListeners();
  }

  int publishMyExperts() {
    int count = 0;
    for (final e in experts) {
      if (e.isCreatedByMe && !e.isPublished) {
        e.isPublished = true;
        e.heatText = '新上架 · 1.2k';
        count++;
      }
    }
    if (count > 0) intimacyScore += 20;
    notifyListeners();
    return count;
  }

  // ================= 家庭空间交互方法 =================
  void toggleFamilyMemberPermission(String memberId, String field) {
    for (final m in familyMembers) {
      if (m.id == memberId) {
        switch (field) {
          case 'relay':
            m.allowRelayMessage = !m.allowRelayMessage;
          case 'health':
            m.shareHealthAlerts = !m.shareHealthAlerts;
          case 'calendar':
            m.shareFamilyCalendar = !m.shareFamilyCalendar;
          case 'voiceprint':
            m.voiceprintBound = !m.voiceprintBound;
        }
      }
    }
    notifyListeners();
  }

  void toggleMyFamilyVisibility(String ruleKey) {
    myFamilyVisibilityRules[ruleKey] = !(myFamilyVisibilityRules[ruleKey] ?? false);
    notifyListeners();
  }

  void toggleFamilyReminderDone(String reminderId) {
    for (final r in familyReminders) {
      if (r.id == reminderId) r.done = !r.done;
    }
    notifyListeners();
  }

  void addFamilyRelayReminder({
    required String targetMember,
    required String content,
    String timeTag = '刚刚设置 · 智能择机传达',
  }) {
    final clean = content.trim();
    if (clean.isEmpty) return;
    familyReminders.insert(
      0,
      FamilySharedReminder(
        id: 'fr_${DateTime.now().millisecondsSinceEpoch}',
        title: clean,
        targetLabel: '捎话给$targetMember',
        timeTag: timeTag,
        sourceHint: '$agentName 已核对对方作息与授权范围，将在合适时机温柔转达',
      ),
    );
    intimacyScore += 10;
    notifyListeners();
  }

  void inviteFamilyMember({
    required String name,
    required String relation,
    required String careNote,
  }) {
    final cleanName = name.trim().isEmpty ? '外婆' : name.trim();
    familyMembers.add(
      FamilyMemberItem(
        id: 'fam_${DateTime.now().millisecondsSinceEpoch}',
        name: cleanName,
        relation: relation.trim().isEmpty ? '长辈 · 待录入声纹' : relation.trim(),
        avatarEmoji: '👵',
        avatarBg: const Color(0xFFDCFCE7),
        statusSummary: '已发送家庭空间邀请链接 · 默认开启隐私隔离保护',
        dietAndCareNote: careNote.trim().isEmpty ? '慢速语音播报，按时提醒吃药与添衣' : careNote.trim(),
        voiceprintBound: false,
        allowRelayMessage: true,
        shareHealthAlerts: true,
        shareFamilyCalendar: true,
      ),
    );
    intimacyScore += 15;
    notifyListeners();
  }

  // ================= 官方智能硬件商城交互方法 =================
  void setMallCategory(String category) {
    selectedMallCategory = category;
    notifyListeners();
  }

  void addToMallCart(String productId) {
    mallCart[productId] = (mallCart[productId] ?? 0) + 1;
    notifyListeners();
  }

  void updateMallCartQty(String productId, int delta) {
    final next = (mallCart[productId] ?? 0) + delta;
    if (next <= 0) {
      mallCart.remove(productId);
    } else {
      mallCart[productId] = next;
    }
    notifyListeners();
  }

  void toggleUseIntimacyPointsInMall(bool v) {
    useIntimacyPointsInMall = v;
    notifyListeners();
  }

  MallOrderItem? checkoutMallCart({MallProductItem? directBuyProduct}) {
    if (directBuyProduct != null) {
      final discount = (useIntimacyPointsInMall && intimacyScore >= 100) ? 50 : 0;
      if (discount > 0) intimacyScore -= 100;
      final paid = (directBuyProduct.price - discount).clamp(1, 999999);
      final order = MallOrderItem(
        id: 'ORD-20261201-0${mallOrders.length + 1}',
        title: directBuyProduct.name,
        statusText: '已极速发货 · 顺丰预计明日送达（支持到货一键声纹配对）',
        pricePaid: paid,
        createdTime: '2026-12-01 刚刚',
        emoji: directBuyProduct.emoji,
      );
      mallOrders.insert(0, order);
      _ensureHardwarePrebound(directBuyProduct);
      notifyListeners();
      return order;
    }

    if (mallCart.isEmpty) return null;
    final subtotal = mallCartSubtotal;
    final discount = mallPointsDiscountYuan;
    if (discount > 0) intimacyScore -= 100;
    final firstId = mallCart.keys.first;
    final firstProd = mallProducts.firstWhere((p) => p.id == firstId, orElse: () => mallProducts.first);
    final totalItems = mallCartTotalCount;
    final title = totalItems > 1 ? '${firstProd.name} 等 $totalItems 件硬件' : firstProd.name;

    for (final pid in mallCart.keys) {
      final matches = mallProducts.where((p) => p.id == pid);
      if (matches.isNotEmpty) _ensureHardwarePrebound(matches.first);
    }

    final order = MallOrderItem(
      id: 'ORD-20261201-0${mallOrders.length + 1}',
      title: title,
      statusText: '已下单待收货 · 预激活配对码已同步至「设备」列表',
      pricePaid: (subtotal - discount).clamp(1, 999999),
      createdTime: '2026-12-01 刚刚',
      emoji: firstProd.emoji,
    );
    mallOrders.insert(0, order);
    mallCart.clear();
    notifyListeners();
    return order;
  }

  void _ensureHardwarePrebound(MallProductItem prod) {
    final targetId = 'mall_${prod.id}';
    if (deviceNodes.any((d) => d.id == targetId)) return;
    deviceNodes.add(
      DeviceNodeItem(
        id: targetId,
        deviceType: prod.bindDeviceType,
        title: prod.name.split(' · ').first,
        connectTitle: '激活 ${prod.name.split(' · ').first}',
        statusText: '商城新购已预绑定 · 到货靠近手机即连',
        capabilities: prod.aiLinkageDesc,
        connected: true,
      ),
    );
  }

  bool claimDailyStationPoints() {
    if (dailyStationClaimed) return false;
    dailyStationClaimed = true;
    intimacyScore += 100;
    notifyListeners();
    return true;
  }

  int _skillRevision = 0;
  bool skillsLoading = false;
  String? skillsError;
  final Set<String> _savingSkills = {};
  bool isSkillSaving(String id) => _savingSkills.contains(id);

  SkillMarketItem _skillFromRaw(dynamic raw) => SkillMarketItem(
    id: 'runtime_${raw['id']}',
    slug: raw['id'].toString(),
    title: (raw['source']?['title'] ?? raw['name']).toString(),
    triggerDesc:
        '${raw['description'] ?? ''}'
        '${(raw['missing_dependencies'] as List<dynamic>? ?? const []).isEmpty ? '' : '\n部分依赖未安装，仅使用现有工具能力'}',
    scopeLock: '本次对话与已连接工具',
    icon: Icons.extension_outlined,
    iconColor: SamesoulColors.brandBlue,
    isOfficial: raw['source']?['is_official'] == true,
    originLabel: raw['source']?['origin'] == 'user'
        ? '自定义'
        : (raw['source']?['is_official'] == true ? '官方技能' : '已安装技能'),
    authorized: raw['authorized'] == true,
  );

  void _applySkills(List<dynamic> installed) {
    skillsMarket = [for (final raw in installed) _skillFromRaw(raw)];
    skillsError = installed
        .map((raw) => raw['state_error'])
        .whereType<String>()
        .firstOrNull;
  }

  Future<void> refreshSkills() async {
    if (skillsLoading) return;
    final revision = _skillRevision;
    skillsLoading = true;
    skillsError = null;
    notifyListeners();
    try {
      if (!backendEnabled) throw StateError('backend disabled');
      final data = await SamesoulApiClient.fetchSkills(backendBaseUrl);
      if (revision == _skillRevision) {
        _applySkills(data['skills'] as List<dynamic>? ?? const []);
      }
    } catch (error) {
      skillsError = SamesoulApiClient.integrationError(error);
    } finally {
      skillsLoading = false;
      notifyListeners();
    }
  }

  Future<String> toggleSkillAuthorized(String id) async {
    final items = skillsMarket.where((s) => s.id == id).toList();
    if (items.isEmpty) return '技能不存在，请刷新后重试';
    if (!_savingSkills.add(id)) return '正在保存技能设置，请稍候';
    final skill = items.first;
    notifyListeners();
    try {
      if (!backendEnabled) throw StateError('backend disabled');
      final data = await SamesoulApiClient.setSkillAuthorized(
        backendBaseUrl,
        skill.slug,
        !skill.authorized,
      );
      final updated = data['skill'] as Map<String, dynamic>;
      _skillRevision++;
      // 服务端确认后才变更开关；页面重载后仍以持久化状态为准。
      for (final current in skillsMarket.where((s) => s.slug == skill.slug)) {
        current.authorized = updated['authorized'] == true;
      }
      skillsError = null;
      return updated['authorized'] == true
          ? '已启用技能「${skill.title}」'
          : '已停用技能「${skill.title}」';
    } catch (error) {
      skillsError = SamesoulApiClient.integrationError(error);
      return skillsError!;
    } finally {
      _savingSkills.remove(id);
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> skillDetail(String slug) =>
      SamesoulApiClient.fetchSkillDetail(backendBaseUrl, slug);

  void _saveCreatedSkill(Map<String, dynamic> data) {
    _skillRevision++;
    final skill = _skillFromRaw(data['skill']);
    skillsMarket.removeWhere((item) => item.slug == skill.slug);
    skillsMarket.insert(0, skill);
    skillsError = null;
    notifyListeners();
  }

  Future<void> addNewSkill({
    required String slug,
    required String title,
    required String desc,
    required String instructions,
  }) async {
    if (!backendEnabled) throw StateError('backend disabled');
    final data = await SamesoulApiClient.createSkill(
      backendBaseUrl,
      name: slug.trim(),
      title: title.trim(),
      description: desc.trim(),
      instructions: instructions.trim(),
    );
    _saveCreatedSkill(data);
  }

  Future<void> importSkill(String markdown) async {
    if (!backendEnabled) throw StateError('backend disabled');
    _saveCreatedSkill(
      await SamesoulApiClient.importSkill(backendBaseUrl, markdown),
    );
  }

  void toggleRule(int index) {
    rules[index].enabled = !rules[index].enabled;
    notifyListeners();
  }

  void promoteObservingRule(int index) {
    rules[index].category = 'user';
    rules[index].enabled = true;
    notifyListeners();
  }

  void removeRule(int index) {
    rules.removeAt(index);
    notifyListeners();
  }

  void addCustomRule(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    rules.insert(0, RuleItem(title: trimmed, source: '刚刚一句话新增', category: 'user'));
    notifyListeners();
  }

  void setThinkingMode(String mode) {
    thinkingMode = mode;
    notifyListeners();
  }

  void setAgentName(String name) {
    if (name.trim().isNotEmpty) {
      agentName = name.trim();
      notifyListeners();
    }
  }

  void setVipTier(String tier) {
    vipTier = tier;
    monthlyQuotaRemain = tier == 'Ultra' ? 0.96 : 0.85;
    notifyListeners();
  }

  void setHomeTheme(HomeTheme theme) {
    homeTheme = theme;
    notifyListeners();
  }

  void toggleOnboardSwitch(String key) {
    onboardSwitches[key] = !(onboardSwitches[key] ?? false);
    notifyListeners();
  }

  void setShowOnboarding(bool show) {
    showOnboarding = show;
    notifyListeners();
  }

  void toggleNotifySetting(String key) {
    switch (key) {
      case 'master':
        notifyMaster = !notifyMaster;
      case 'messages':
        notifyMessages = !notifyMessages;
      case 'meetings':
        notifyMeetings = !notifyMeetings;
      case 'keepalive':
        backgroundKeepAlive = !backgroundKeepAlive;
      case 'battery':
        batteryUnrestricted = !batteryUnrestricted;
      case 'bgdata':
        bgDataUnrestricted = !bgDataUnrestricted;
    }
    notifyListeners();
  }

  // ================= 早晚间简报编辑与内容偏好（对齐截图 1 & 3） =================
  void setBriefingEnabled({required bool isMorning, required bool enabled}) {
    if (isMorning) {
      morningBriefEnabled = enabled;
      scheduleSwitches['daily_morning'] = enabled;
    } else {
      eveningBriefEnabled = enabled;
      scheduleSwitches['daily_evening'] = enabled;
    }
    notifyListeners();
  }

  void setBriefingSchedule({required bool isMorning, required String scheduleText}) {
    if (isMorning) {
      morningBriefSchedule = scheduleText;
    } else {
      eveningBriefSchedule = scheduleText;
    }
    notifyListeners();
  }

  void toggleBriefingContentPref({required bool isMorning, required String key}) {
    final map = isMorning ? morningBriefPrefs : eveningBriefPrefs;
    map[key] = !(map[key] ?? false);
    notifyListeners();
  }

  void saveBriefingCustomNote({required bool isMorning, required String note}) {
    if (isMorning) {
      morningBriefCustomNote = note.trim();
    } else {
      eveningBriefCustomNote = note.trim();
    }
    intimacyScore += 5;
    notifyListeners();
  }

  // ================= 记忆健康数据同步与记录 =================
  void setHealthDataConnected(bool connected) {
    healthDataConnected = connected;
    for (final c in appConnectors) {
      if (c.id == 'loc_health') c.connected = connected;
    }
    notifyListeners();
  }

  void addHealthManualNote(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    healthManualNotes.insert(0, '刚刚 · $clean');
    intimacyScore += 5;
    notifyListeners();
  }

  // ================= Muse 动态流 / 目标追踪 / 资料库视图 / 外观 / 记忆迁移操作 =================
  void toggleMuseConnectingState() {
    museConnectingState = !museConnectingState;
    notifyListeners();
  }

  void updateMuseFeedPrompt(String prompt) {
    final clean = prompt.trim();
    if (clean.isEmpty) return;
    museFeedInstructionPrompt = clean;
    intimacyScore += 5;
    notifyListeners();
  }

  void toggleFeedPostReaction(String postId, {required bool isLike}) {
    for (final p in museFeedPosts) {
      if (p.id == postId) {
        if (isLike) {
          p.liked = !p.liked;
          if (p.liked) p.disliked = false;
        } else {
          p.disliked = !p.disliked;
          if (p.disliked) p.liked = false;
        }
      }
    }
    notifyListeners();
  }

  void toggleTrackedGoalDone(String id) {
    for (final g in museTrackedGoals) {
      if (g.id == id) g.completed = !g.completed;
    }
    intimacyScore += 5;
    notifyListeners();
  }

  void setShowMoreTrackedGoals(bool v) {
    showMoreTrackedGoals = v;
    notifyListeners();
  }

  void setGoalViewOptions({bool? showSubtitles, String? priority, bool? completedOnly, bool autoSort = false}) {
    if (showSubtitles != null) goalShowSubtitles = showSubtitles;
    if (priority != null) goalPriorityMode = priority;
    if (completedOnly != null) showCompletedGoalsOnly = completedOnly;
    if (autoSort) {
      museTrackedGoals.sort((a, b) => a.completed == b.completed ? a.title.compareTo(b.title) : (a.completed ? 1 : -1));
    }
    notifyListeners();
  }

  void createGoalFromCategory(String category, {String? customTitle}) {
    final title = (customTitle != null && customTitle.trim().isNotEmpty)
        ? customTitle.trim()
        : '新创建的$category目标 · 第 1 周行动追踪';
    museTrackedGoals.insert(
      0,
      MuseTrackedGoalItem(
        id: 'mg_${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        subtitle: '已在聊天中启动目标拆解问答，进度将在此持续自动追踪。',
        category: category,
      ),
    );
    intimacyScore += 10;
    notifyListeners();
  }

  void setLibraryViewConfig({bool? gridMode, String? sortMode, bool? toggleSystemFiles}) {
    if (gridMode != null) libraryGridMode = gridMode;
    if (sortMode != null) librarySortMode = sortMode;
    if (toggleSystemFiles != null) showSystemMemoryFiles = toggleSystemFiles;
    notifyListeners();
  }

  void setAllowCommunityDevices(bool v) {
    allowCommunityDevices = v;
    notifyListeners();
  }

  void setAppearanceConfig({
    int? swatchIndex,
    String? avatarSize,
    String? avatarBg,
    String? brightnessMode,
  }) {
    if (swatchIndex != null) chatBubbleThemeIndex = swatchIndex;
    if (avatarSize != null) avatarSizeOption = avatarSize;
    if (avatarBg != null) avatarBgOption = avatarBg;
    if (brightnessMode != null) appearanceBrightnessMode = brightnessMode;
    notifyListeners();
  }

  void setVoiceAndAvatarConfig({
    String? voiceName,
    bool? liveAvatar,
    bool? bgChat,
  }) {
    if (voiceName != null) selectedVoiceName = voiceName;
    if (liveAvatar != null) liveAvatarEnabled = liveAvatar;
    if (bgChat != null) backgroundVoiceChatEnabled = bgChat;
    notifyListeners();
  }

  void setHelpImproveModel(bool v) {
    helpImproveModel = v;
    notifyListeners();
  }

  void triggerAgentDataExport() {
    dataExportPreparing = true;
    notifyListeners();
  }

  bool get hasLiveLlmGateway => llmApiKey.trim().isNotEmpty;

  int importPortableMemorySnapshot(String rawText) {
    final clean = rawText.trim();
    if (clean.isEmpty) return 0;
    final lines = clean.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    addNoteToFolder('mf_about', '外部 AI 便携记忆导入快照.md', clean);
    addUploadedDoc('外部 AI 便携记忆导入快照.md', clean);
    portraitUpdatedAt = '2026-12-02 刚刚导入更新';
    intimacyScore += 25;
    notifyListeners();
    return lines.length;
  }
}

class SamesoulScope extends InheritedNotifier<SamesoulAppState> {
  const SamesoulScope({
    super.key,
    required SamesoulAppState super.notifier,
    required super.child,
  });

  static SamesoulAppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SamesoulScope>();
    assert(scope != null, 'SamesoulScope not found in widget tree');
    return scope!.notifier!;
  }
}
