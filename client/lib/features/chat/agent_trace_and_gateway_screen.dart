import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/agent/agent_runtime.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';

/// 弹出《本轮 Agent 输入（5维）— 处理（Tool Call）— 输出（4维）全链路透视抽屉》
void showAgentTraceInspectorSheet(BuildContext context, AgentTurnTrace trace) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (_, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4.5,
              decoration: BoxDecoration(
                color: const Color(0xFFD1D5DB),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Agent 模型输入—处理—输出链路',
                  style: TextStyle(fontSize: 18.5, fontWeight: FontWeight.w900, color: Color(0xFF111111)),
                ),
              ),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: trace.assembledPayloadPreview));
                  showSamesoulToast(context, '✓ 已复制本轮组装的完整 JSON Payload');
                },
                child: const SamesoulBadge.blue('复制 JSON'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('运行引擎：${trace.engineMode}', style: SamesoulText.rowSubtitle),
          const SizedBox(height: 16),

          // ==================== 输入 5 要素 ====================
          const _TraceSectionHeader(badge: 'INPUT · 五维输入组装', title: '1. 用户指令 + 2. 历史对话 + 3. 工具/技能 + 4. 上下文资料 + 5. 偏好记忆'),
          const SizedBox(height: 8),
          _TraceBlockCard(
            title: '① 用户指令 (User Instruction)',
            items: [trace.userInstruction],
            accent: const Color(0xFF0F6CF2),
          ),
          _TraceBlockCard(
            title: '② 历史对话上下文 (${trace.historyTurnCount} 轮)',
            items: trace.historyPreview.isEmpty ? ['首轮会话（无历史消息）'] : trace.historyPreview,
            accent: const Color(0xFF6366F1),
          ),
          _TraceBlockCard(
            title: '③ 动态注入可用工具与技能 (${trace.injectedTools.length} 项 · 受 🔒 记忆锁过滤)',
            items: trace.injectedTools,
            accent: const Color(0xFF9333EA),
          ),
          _TraceBlockCard(
            title: '④ 检索召回上下文资料 (RAG Recalled Docs & Wiki)',
            items: trace.recalledContextItems,
            accent: const Color(0xFF059669),
          ),
          _TraceBlockCard(
            title: '⑤ 生效偏好记忆 (Preference Memory)',
            items: trace.activePreferenceMemory,
            accent: const Color(0xFFD97706),
          ),

          const SizedBox(height: 12),
          // ==================== 处理 & 输出 4 要素 ====================
          const _TraceSectionHeader(badge: 'OUTPUT · 工具调用与结构化输出', title: '回答文本 + 工具调用请求 + 任务结果 + 后续建议'),
          const SizedBox(height: 8),
          if (trace.toolCalls.isEmpty)
            const _TraceBlockCard(
              title: '⚡ 工具调用请求 (Tool Calls)',
              items: ['本轮无需外部工具变更，直接基于召回上下文生成回答'],
              accent: Color(0xFF64748B),
            )
          else
            for (final tc in trace.toolCalls)
              _TraceBlockCard(
                title: '⚡ Tool Call: ${tc.toolName} (${tc.scopeLock})',
                items: [
                  '请求参数：${tc.argumentsJson}',
                  '执行结果：${tc.resultSummary}',
                ],
                accent: const Color(0xFF0284C7),
              ),
          if (trace.taskResultSummary != null)
            _TraceBlockCard(
              title: '✓ 任务落库结果 (Task Result)',
              items: [trace.taskResultSummary!],
              accent: const Color(0xFF16A34A),
            ),
          _TraceBlockCard(
            title: '💡 后续跟进建议 (Follow-up Suggestions)',
            items: trace.followUpSuggestions,
            accent: const Color(0xFFEA580C),
          ),
        ],
      ),
    ),
  );
}

class _TraceSectionHeader extends StatelessWidget {
  const _TraceSectionHeader({required this.badge, required this.title});
  final String badge;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SamesoulBadge.blue(badge),
        const SizedBox(height: 4),
        Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF1F2937))),
      ],
    );
  }
}

class _TraceBlockCard extends StatelessWidget {
  const _TraceBlockCard({
    required this.title,
    required this.items,
    required this.accent,
  });

  final String title;
  final List<String> items;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: accent, width: 3.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: accent)),
          const SizedBox(height: 5),
          for (final it in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text('• $it', style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155), height: 1.4)),
            ),
        ],
      ),
    );
  }
}

/// 二级页：《Agent 模型与输入输出引擎设置》（支持接入真实豆包火山方舟 / DeepSeek / OpenAI / Gemini API Key 跑实时 Tool Calling）
class AgentModelGatewayScreen extends StatefulWidget {
  const AgentModelGatewayScreen({super.key});

  @override
  State<AgentModelGatewayScreen> createState() => _AgentModelGatewayScreenState();
}

class _AgentModelGatewayScreenState extends State<AgentModelGatewayScreen> {
  static const List<(String label, String baseUrl, String defaultModel)> _presets = [
    ('豆包 · 火山方舟 (OpenAI兼容)', 'https://ark.cn-beijing.volces.com/api/v3/chat/completions', 'doubao-1-5-pro-32k-250115'),
    ('DeepSeek 官方 API', 'https://api.deepseek.com/chat/completions', 'deepseek-chat'),
    ('OpenAI 官方 / 代理网关', 'https://api.openai.com/v1/chat/completions', 'gpt-4o-mini'),
    ('Google Gemini (OpenAI兼容)', 'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions', 'gemini-2.5-flash'),
  ];

  late String _selectedPreset;
  late TextEditingController _urlCtrl;
  late TextEditingController _modelCtrl;
  late TextEditingController _keyCtrl;
  late TextEditingController _titleCtrl;
  late TextEditingController _backendCtrl;
  bool _backendEnabled = true;
  bool _inited = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_inited) {
      final state = SamesoulScope.of(context);
      _selectedPreset = state.llmProviderPreset;
      _urlCtrl = TextEditingController(text: state.llmBaseUrl);
      _modelCtrl = TextEditingController(text: state.llmModelName);
      _keyCtrl = TextEditingController(text: state.llmApiKey);
      _titleCtrl = TextEditingController(text: state.userPreferredTitle);
      _backendCtrl = TextEditingController(text: state.backendBaseUrl);
      _backendEnabled = state.backendEnabled;
      _inited = true;
    }
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _modelCtrl.dispose();
    _keyCtrl.dispose();
    _titleCtrl.dispose();
    _backendCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final isLiveKey = _keyCtrl.text.trim().isNotEmpty;

    return SamesoulGradientScaffold(
      maxWidth: 640,
      appBar: AppBar(
        title: const Text('Agent 模型与输入输出引擎', style: SamesoulText.sectionHeader),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 36),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white),
              boxShadow: SamesoulShadow.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SamesoulBadge(
                      state.backendConnected
                          ? '🟢 已直连 FastAPI + LangGraph 后端'
                          : (isLiveKey ? '⚡ 已启用云端实时大模型' : '🧠 端侧五维智能体引擎运行中'),
                      bg: (state.backendConnected || isLiveKey) ? SamesoulColors.okBg : SamesoulColors.brandBlueBg,
                      fg: (state.backendConnected || isLiveKey) ? SamesoulColors.memoryGreen : SamesoulColors.brandBlue,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '后端状态：${state.backendStatusLabel}\n每轮对话优先走 Python FastAPI + LangGraph 状态图（五维输入 → Tool Calling / Sentinel 门禁 → 四维输出），离线时自动降级端侧引擎。',
                  style: SamesoulText.rowSubtitle,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          const SamesoulSectionLabel('FastAPI + LangGraph 生产后端服务地址'),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('优先连接 Python FastAPI + LangGraph 后端', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                  value: _backendEnabled,
                  onChanged: (v) => setState(() => _backendEnabled = v),
                ),
                TextField(
                  controller: _backendCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Backend Base URL（默认 http://127.0.0.1:8000）',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SamesoulButton(
                    label: '测试连接并同步 FastAPI 后端数据',
                    onTap: () async {
                      state.updateBackendConfig(baseUrl: _backendCtrl.text, enabled: _backendEnabled);
                      final ok = await state.syncWithBackend();
                      if (!context.mounted) return;
                      showSamesoulToast(
                        context,
                        ok ? '✓ 已成功连接 FastAPI + LangGraph 后端并完成数据同步' : '⚠ 未检测到运行中的后端服务，将继续使用端侧引擎',
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          const SamesoulSectionLabel('偏好记忆：小同对你的称呼（也可在聊天中直接说“以后叫我xxx”）'),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: '当前专属称呼（例：小周 / 皇上 / 老板）',
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 18),

          const SamesoulSectionLabel('真实大模型 API 接入（选填 API Key 后走云端实时 Tool Calling）'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in _presets)
                ChoiceChip(
                  label: Text(p.$1, style: const TextStyle(fontSize: 12)),
                  selected: _selectedPreset == p.$1,
                  onSelected: (_) {
                    setState(() {
                      _selectedPreset = p.$1;
                      _urlCtrl.text = p.$2;
                      _modelCtrl.text = p.$3;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(
              children: [
                TextField(
                  controller: _urlCtrl,
                  decoration: const InputDecoration(labelText: 'Chat Completions 接口地址', isDense: true),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _modelCtrl,
                  decoration: const InputDecoration(labelText: '模型名称 / Endpoint ID（如 doubao-seed / ep-xxx）', isDense: true),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _keyCtrl,
                  obscureText: true,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'API Key（仅保存在当前会话内存，留空则使用端侧五维 Agent 引擎）',
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SamesoulButton(
            label: '保存 Agent 引擎配置',
            primary: true,
            onTap: () {
              if (_titleCtrl.text.trim().isNotEmpty) {
                state.userPreferredTitle = _titleCtrl.text.trim();
              }
              state.updateBackendConfig(baseUrl: _backendCtrl.text, enabled: _backendEnabled);
              state.syncWithBackend();
              state.updateLlmGatewayConfig(
                preset: _selectedPreset,
                baseUrl: _urlCtrl.text,
                modelName: _modelCtrl.text,
                apiKey: _keyCtrl.text,
              );
              Navigator.pop(context);
              showSamesoulToast(
                context,
                state.llmApiKey.isNotEmpty
                    ? '⚡ 已开启云端大模型实时 Tool Calling（称呼：${state.userPreferredTitle}）'
                    : '✓ 已更新端侧五维 Agent 引擎配置（称呼：${state.userPreferredTitle}）',
              );
            },
          ),
        ],
      ),
    );
  }
}
