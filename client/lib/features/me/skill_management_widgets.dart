import 'package:flutter/material.dart';

import '../../core/network/samesoul_api_client.dart';
import '../../core/state/app_state.dart';
import '../../shared/widgets/samesoul_widgets.dart';

class ConnectorRefreshButton extends StatelessWidget {
  const ConnectorRefreshButton({super.key, required this.state});
  final SamesoulAppState state;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: '刷新连接状态',
    onPressed: state.integrationsRefreshing
        ? null
        : () async {
            final ok = await state.refreshIntegrations();
            if (context.mounted) {
              showSamesoulToast(
                context,
                ok ? '已刷新服务端连接状态' : state.integrationsError!,
              );
            }
          },
    icon: state.integrationsRefreshing
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.refresh_rounded),
  );
}

/// 创建和导入都等待服务端保存成功；失败时保留用户输入。
class SkillEditorDialog extends StatefulWidget {
  const SkillEditorDialog({
    super.key,
    required this.state,
    required this.isImport,
  });
  final SamesoulAppState state;
  final bool isImport;

  @override
  State<SkillEditorDialog> createState() => _SkillEditorDialogState();
}

class _SkillEditorDialogState extends State<SkillEditorDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _instructions = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in [_name, _title, _description, _instructions]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.isImport) {
        await widget.state.importSkill(_instructions.text);
      } else {
        await widget.state.addNewSkill(
          slug: _name.text,
          title: _title.text,
          desc: _description.text,
          instructions: _instructions.text,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = SamesoulApiClient.integrationError(error);
        });
      }
    }
  }

  String? _required(String? text) =>
      text == null || text.trim().isEmpty ? '请填写此项' : null;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(widget.isImport ? '导入 SKILL.md' : '创建你的技能'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.isImport
                      ? '粘贴完整的 SKILL.md，包含 name、description 和工作流正文。只导入指令，不安装脚本或额外工具。'
                      : '写清楚何时使用、如何处理、输出什么。保存后，助理可在对话中按需读取。',
                ),
                const SizedBox(height: 16),
                if (!widget.isImport) ...[
                  TextFormField(
                    controller: _name,
                    enabled: !_saving,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: '技能标识',
                      hintText: '例如 weekly-review',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) =>
                        RegExp(
                          r'^[a-z0-9][a-z0-9-]{0,79}$',
                        ).hasMatch(value?.trim() ?? '')
                        ? null
                        : '使用小写字母、数字和连字符',
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _title,
                    enabled: !_saving,
                    maxLength: 120,
                    validator: _required,
                    decoration: const InputDecoration(
                      labelText: '技能名称',
                      hintText: '例如 每周复盘助手',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _description,
                    enabled: !_saving,
                    maxLength: 2000,
                    minLines: 2,
                    maxLines: 4,
                    validator: _required,
                    decoration: const InputDecoration(
                      labelText: '什么时候使用',
                      hintText: '例如 用户要求复盘本周工作、整理收获和下周计划时使用。',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                TextFormField(
                  controller: _instructions,
                  enabled: !_saving,
                  minLines: widget.isImport ? 10 : 6,
                  maxLines: 14,
                  maxLength: widget.isImport ? 60000 : 55000,
                  validator: _required,
                  decoration: InputDecoration(
                    labelText: widget.isImport ? 'SKILL.md 完整内容' : '工作流正文',
                    hintText: widget.isImport
                        ? '---\nname: weekly-review\ndescription: 当用户需要每周复盘时使用\n---\n先询问本周完成的事，再整理收获、问题和下周计划。'
                        : '1. 根据用户提供的内容整理已完成事项。\n2. 将收获、问题和下周计划分开列出。\n3. 信息不足时先询问，不编造结果。',
                    border: const OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.isImport ? '导入并启用' : '保存并启用'),
        ),
      ],
    ),
  );
}

class SkillDetailDialog extends StatefulWidget {
  const SkillDetailDialog({
    super.key,
    required this.state,
    required this.skill,
  });
  final SamesoulAppState state;
  final SkillMarketItem skill;

  @override
  State<SkillDetailDialog> createState() => _SkillDetailDialogState();
}

class _SkillDetailDialogState extends State<SkillDetailDialog> {
  late Future<Map<String, dynamic>> _detail;

  @override
  void initState() {
    super.initState();
    _detail = widget.state.skillDetail(widget.skill.slug);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.skill.title),
    content: SizedBox(
      width: 560,
      height: MediaQuery.sizeOf(context).height * 0.55,
      child: FutureBuilder<Map<String, dynamic>>(
        future: _detail,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(SamesoulApiClient.integrationError(snapshot.error!)),
                TextButton(
                  onPressed: () => setState(() {
                    _detail = widget.state.skillDetail(widget.skill.slug);
                  }),
                  child: const Text('重试'),
                ),
              ],
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!;
          final skill = data['skill'] as Map<String, dynamic>;
          final missing =
              skill['missing_dependencies'] as List<dynamic>? ?? const [];
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${widget.skill.slug} · ${skill['authorized'] == true ? '已启用' : '已停用'}',
                ),
                const SizedBox(height: 12),
                Text(skill['description'].toString()),
                if (missing.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text('未安装的依赖：${missing.join('、')}'),
                  ),
                const Divider(height: 28),
                SelectableText(data['workflow'].toString()),
              ],
            ),
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('关闭'),
      ),
    ],
  );
}
