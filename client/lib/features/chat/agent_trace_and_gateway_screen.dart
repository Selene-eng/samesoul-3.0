import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/agent/agent_runtime.dart';
import '../../core/providers/samesoul_providers.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';

/// 弹出《本轮 Agent 输入（5维）— 处理（LangGraph Tool Call + Checkpoint）— 输出（4维）全链路透视抽屉》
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
          if (trace.checkpointId != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Text(
                '💾 LangGraph Checkpoint: ${trace.checkpointId}\n存储引擎：${trace.checkpointerBackend ?? "Persistent Checkpointer"}',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF047857), height: 1.4),
              ),
            ),
          ],
          const SizedBox(height: 16),

          // ==================== 输入 5 要素 ====================
          const _TraceSectionHeader(
            badge: 'INPUT · 五维输入组装',
            title: '1. 用户指令 + 2. 历史对话 + 3. 工具/技能 + 4. 上下文资料 + 5. 偏好记忆',
          ),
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
          const SizedBox(height: 16),

          // ==================== 输出 4 要素 ====================
          const _TraceSectionHeader(
            badge: 'OUTPUT · 四维输出与工具调用闭环',
            title: '回答文本 + 工具调用请求/回执 + 落库结果 + 后续跟进建议',
          ),
          const SizedBox(height: 8),
          if (trace.toolCalls.isEmpty)
            const _TraceBlockCard(
              title: '工具调用请求 (Tool Calls)',
              items: ['本轮纯文本推理完成，无需执行外部写操作工具'],
              accent: Color(0xFF64748B),
            )
          else
            for (final tc in trace.toolCalls)
              _TraceBlockCard(
                title: '🔧 Tool Call: ${tc.toolName} (${tc.scopeLock})',
                items: [
                  '请求参数：${tc.argumentsJson}',
                  '执行回执：${tc.resultSummary}',
                ],
                accent: const Color(0xFF0284C7),
              ),
          if (trace.taskResultSummary != null)
            _TraceBlockCard(
              title: '任务执行落库结果 (Task Result)',
              items: [trace.taskResultSummary!],
              accent: const Color(0xFF16A34A),
            ),
          _TraceBlockCard(
            title: '后续建议生成 (Follow-up Suggestions)',
            items: trace.followUpSuggestions.isEmpty ? ['无额外建议'] : trace.followUpSuggestions,
            accent: const Color(0xFFDB2777),
          ),
          const SizedBox(height: 12),
          const Text('组装发送给模型的标准 OpenAI/LangGraph Payload 预览：', style: SamesoulText.cardTitle),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(14),
            ),
            child: SelectableText(
              trace.assembledPayloadPreview,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5, color: Color(0xFFE2E8F0), height: 1.45),
            ),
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
        const SizedBox(height: 5),
        Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF1E293B))),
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
      margin: const EdgeInsets.only(bottom: 9),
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

/// 二级页：《Agent 模型与输入输出引擎设置》（基于 Riverpod `backendGatewayProvider` 订阅 SSE 流式、Checkpoint 快照与大模型网关）
class AgentModelGatewayScreen extends ConsumerStatefulWidget {
  const AgentModelGatewayScreen({super.key});

  @override
  ConsumerState<AgentModelGatewayScreen> createState() => _AgentModelGatewayScreenState();
}

class _AgentModelGatewayScreenState extends ConsumerState<AgentModelGatewayScreen> {
  static const List<(String label, String baseUrl, String defaultModel)> _presets = [
    ('Samesoul 智能路由 (沿用 djh2)', '', 'auto'),
    ('Moonshot · Kimi-K3.1-Pro', 'https://api.moonshot.cn/v1/chat/completions', 'kimi-k3.1-pro'),
    ('阿里云百炼 · 千问4-Max', 'https://cn-beijing.maas.qianwenaiapi.com/compatible-mode/v1/chat/completions', 'qwen4-max'),
    ('阿里云百炼 · DeepSeek-V4.1-Flash', 'https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions', 'deepseek-v4.1-flash'),
    ('火山方舟 · Doubao-Seed-Evolving', 'https://ark.cn-beijing.volces.com/api/v3/chat/completions', 'doubao-seed-evolving'),
  ];

  late String _selectedPreset;
  late TextEditingController _urlCtrl;
  late TextEditingController _modelCtrl;
  late TextEditingController _keyCtrl;
  late TextEditingController _titleCtrl;
  late TextEditingController _backendCtrl;
  bool _backendEnabled = true;
  bool _sseEnabled = true;
  bool _inited = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_inited) {
      final gw = ref.read(backendGatewayProvider);
      final mem = ref.read(memoryAndMediaProvider);
      _selectedPreset = gw.llmProviderPreset;
      _urlCtrl = TextEditingController(text: gw.llmBaseUrl);
      _modelCtrl = TextEditingController(text: gw.llmModelName);
      _keyCtrl = TextEditingController(text: gw.llmApiKey);
      _titleCtrl = TextEditingController(text: mem.userPreferredTitle);
      _backendCtrl = TextEditingController(text: gw.backendBaseUrl);
      _backendEnabled = gw.backendEnabled;
      _sseEnabled = gw.sseStreamingEnabled;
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
    final gw = ref.watch(backendGatewayProvider);
    final state = ref.watch(samesoulRootStateProvider);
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
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    SamesoulBadge(
                      gw.backendConnected
                          ? '🟢 已直连 FastAPI + LangGraph'
                          : (isLiveKey ? '⚡ 已启用云端实时大模型' : '🧠 端侧五维引擎运行中'),
                      bg: (gw.backendConnected || isLiveKey) ? SamesoulColors.okBg : SamesoulColors.brandBlueBg,
                      fg: (gw.backendConnected || isLiveKey) ? SamesoulColors.memoryGreen : SamesoulColors.brandBlue,
                    ),
                    if (_sseEnabled) const SamesoulBadge.blue('SSE 逐字流式'),
                    const SamesoulBadge('Riverpod 模块化状态'),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '后端状态：${gw.backendStatusLabel}\nCheckpointer：${gw.checkpointerBackend ?? "PostgresSaver / SqliteSaver"}${gw.lastCheckpointId != null ? "\n最新断点 ID：${gw.lastCheckpointId}" : ""}',
                  style: SamesoulText.rowSubtitle,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          const SamesoulSectionLabel('FastAPI + LangGraph 生产后端 & SSE 流式配置'),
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
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('启用 SSE 逐字流式输出 (/v1/chat/stream)', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                  subtitle: const Text('实时推送节点阶段、工具调用与逐字吐字流', style: TextStyle(fontSize: 11.5)),
                  value: _sseEnabled,
                  onChanged: (v) => setState(() => _sseEnabled = v),
                ),
                const SizedBox(height: 4),
                TextField(
                  controller: _backendCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Backend Base URL（默认 http://127.0.0.1:8000）',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SamesoulButton(
                        label: '测试连接并同步后端数据',
                        onTap: () async {
                          ref.read(backendGatewayProvider.notifier).updateBackendConfig(
                                baseUrl: _backendCtrl.text,
                                enabled: _backendEnabled,
                                sseEnabled: _sseEnabled,
                              );
                          final ok = await ref.read(backendGatewayProvider.notifier).syncWithBackend();
                          if (!context.mounted) return;
                          showSamesoulToast(
                            context,
                            ok ? '✓ 已连接 FastAPI + LangGraph 并拉取最新 Checkpoint' : '⚠ 未检测到运行中的后端服务，自动降级端侧引擎',
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    SamesoulButton(
                      label: '刷新断点',
                      onTap: () async {
                        await ref.read(backendGatewayProvider.notifier).refreshCheckpoints();
                        if (!context.mounted) return;
                        showSamesoulToast(context, '已刷新会话 thread_id=main 的 Checkpoint 历史');
                      },
                    ),
                    const SizedBox(width: 8),
                    SamesoulButton(
                      label: '最近链路',
                      onTap: () {
                        final traced = state.chatMessages.reversed.where((m) => m.agentTrace != null);
                        if (traced.isEmpty) {
                          showSamesoulToast(context, '先在聊天页发一条消息即可生成链路快照');
                          return;
                        }
                        showAgentTraceInspectorSheet(context, traced.first.agentTrace!);
                      },
                    ),
                  ],
                ),
                if (gw.checkpointHistory.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '最近持久化的 LangGraph Checkpoints (${gw.checkpointHistory.length} 条)',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                        ),
                        const SizedBox(height: 6),
                        for (final ck in gw.checkpointHistory.take(3))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '• step ${ck["step"]} · ${ck["checkpoint_id"].toString().substring(0, 18)}… (${ck["ts"]})',
                              style: const TextStyle(fontSize: 11.5, fontFamily: 'monospace', color: Color(0xFF475569)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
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
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                TextField(
                  controller: _urlCtrl,
                  decoration: const InputDecoration(labelText: 'Chat Completions 接口地址 (Base URL)', isDense: true),
                ),
                const Divider(height: 16),
                TextField(
                  controller: _modelCtrl,
                  decoration: const InputDecoration(labelText: '模型名称 / Endpoint ID (例：ep-xxx 或 deepseek-chat)', isDense: true),
                ),
                const Divider(height: 16),
                TextField(
                  controller: _keyCtrl,
                  obscureText: true,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'API Key（仅保存在当前会话内存，留空则使用后端配置或端侧引擎）',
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
              ref.read(backendGatewayProvider.notifier).updateBackendConfig(
                    baseUrl: _backendCtrl.text,
                    enabled: _backendEnabled,
                    sseEnabled: _sseEnabled,
                  );
              ref.read(backendGatewayProvider.notifier).syncWithBackend();
              state.updateLlmGatewayConfig(
                preset: _selectedPreset,
                baseUrl: _urlCtrl.text,
                modelName: _modelCtrl.text,
                apiKey: _keyCtrl.text,
              );
              Navigator.pop(context);
              showSamesoulToast(
                context,
                '✓ 已保存配置（${_sseEnabled ? "SSE 逐字流式已开启" : "REST 同步模式"} · 称呼：${state.userPreferredTitle}）',
              );
            },
          ),
        ],
      ),
    );
  }
}
