import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/network/samesoul_api_client.dart';
import '../../core/state/app_state.dart';
import '../../shared/widgets/samesoul_widgets.dart';

class CloudPcTaskCard extends StatefulWidget {
  const CloudPcTaskCard({
    super.key,
    required this.taskId,
    required this.baseUrl,
  });
  final String taskId;
  final String baseUrl;
  @override
  State<CloudPcTaskCard> createState() => _CloudPcTaskCardState();
}

class _CloudPcTaskCardState extends State<CloudPcTaskCard> {
  Map<String, dynamic>? _task;
  Timer? _timer;
  String? _error;
  bool _busy = false;
  int _polls = 0;
  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
  }

  @override
  void didUpdateWidget(covariant CloudPcTaskCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.taskId != widget.taskId ||
        oldWidget.baseUrl != widget.baseUrl) {
      _timer?.cancel();
      _task = null;
      _busy = false;
      _polls = 0;
      _refresh();
      _timer = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
    }
  }

  Future<void> _refresh() async {
    if (_busy) return;
    _busy = true;
    final taskId = widget.taskId;
    final base = widget.baseUrl;
    try {
      final data = await SamesoulApiClient.fetchCloudPcTask(base, taskId);
      if (!mounted || taskId != widget.taskId || base != widget.baseUrl) return;
      setState(() {
        _task = data;
        _error = null;
      });
      if (const {'queued', 'running'}.contains(data['status']) &&
          !(_timer?.isActive ?? false)) {
        _timer = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
      }
      if (const {'succeeded', 'failed', 'cancelled'}.contains(data['status'])) {
        _timer?.cancel();
      }
    } catch (_) {
      if (mounted) setState(() => _error = '无法读取任务状态，请刷新重试');
      _timer?.cancel();
    } finally {
      _busy = false;
      if (++_polls > 300) _timer?.cancel();
    }
  }

  Future<void> _cancel() async {
    try {
      final data = await SamesoulApiClient.cancelCloudPcTask(
        widget.baseUrl,
        widget.taskId,
      );
      if (mounted) {
        setState(() {
          _task = data;
          _error = null;
        });
      }
      _timer?.cancel();
    } catch (_) {
      if (mounted) setState(() => _error = '取消未确认，请刷新查看实际状态');
    }
  }

  Future<void> _open(String name, {bool preview = false}) async {
    final base = widget.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse(
      '$base/v1/cloud-pc/tasks/${Uri.encodeComponent(widget.taskId)}/${preview ? 'preview' : 'artifacts'}/${Uri.encodeComponent(name)}',
    );
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      /* 在卡片上保留文件并允许重试 */
    }
    if (mounted) showSamesoulToast(context, '文件暂时打不开，请检查服务连接');
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = _task?['status']?.toString();
    final label = switch (status) {
      'queued' => '排队中',
      'running' => '正在执行',
      'succeeded' => '执行完成',
      'failed' => '执行失败',
      'cancelled' => '已取消',
      _ => '读取状态中',
    };
    final active = const {'queued', 'running'}.contains(status);
    final artifacts = (_task?['artifacts'] as List<dynamic>?) ?? const [];
    return Card(
      margin: const EdgeInsets.only(top: 10, bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.computer, color: Color(0xFF1D6FE8)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Linux 任务 · $label',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: '刷新任务',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (_task != null) ...[
              Text(
                _task!['topic']?.toString() ?? '',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Text(
                _task!['execution_mode'] == 'remote_linux'
                    ? '远端 Linux 执行环境'
                    : '本机 Linux 隔离执行环境',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
            if (_error != null || _task?['error_message'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error ?? _task!['error_message'].toString(),
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            if (active) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(),
              TextButton(onPressed: _cancel, child: const Text('取消任务')),
            ],
            if ((_task?['stdout'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: SelectableText(
                  _task!['stdout'].toString(),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            for (final file in artifacts)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: () => _open(file['name'].toString()),
                    icon: const Icon(Icons.download, size: 18),
                    label: Text(file['name'].toString()),
                  ),
                  if (file['name'].toString().endsWith('.html'))
                    TextButton(
                      onPressed: () =>
                          _open(file['name'].toString(), preview: true),
                      child: const Text('打开网页'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class CloudPcEnvironmentScreen extends StatefulWidget {
  const CloudPcEnvironmentScreen({super.key});
  @override
  State<CloudPcEnvironmentScreen> createState() =>
      _CloudPcEnvironmentScreenState();
}

class _CloudPcEnvironmentScreenState extends State<CloudPcEnvironmentScreen> {
  List<dynamic> _tasks = [];
  bool _loading = true;
  String? _error;
  SamesoulAppState? _state;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_state == null) {
      _state = SamesoulScope.of(context);
      scheduleMicrotask(_load);
    }
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final state = _state!;
      final connected = await state.refreshCloudPcStatus();
      final data = await SamesoulApiClient.listCloudPcTasks(
        state.backendBaseUrl,
      );
      if (mounted) {
        setState(() {
          _tasks = data['tasks'] as List<dynamic>? ?? [];
          _error = connected
              ? null
              : state.cloudPcStatus['message']?.toString();
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = '无法读取云电脑状态，请检查后端连接');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _send(String prompt) {
    final state = _state!;
    Navigator.of(context).popUntil((route) => route.isFirst);
    state.setTab(0);
    state.sendChatMessage('@云电脑 $prompt');
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final status = state.cloudPcStatus;
    final specs = status['specs'] as Map<String, dynamic>? ?? {};
    return Scaffold(
      appBar: AppBar(
        title: const Text('云电脑'),
        actions: [
          IconButton(
            tooltip: '刷新连接',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      backgroundColor: const Color(0xFFF6F7FA),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text(
                status['message']?.toString() ?? '尚未验证执行环境',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                status['execution_mode'] == 'remote_linux'
                    ? '任务在远端 Linux 环境运行'
                    : '任务在本机 Linux 隔离环境运行',
              ),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: LinearProgressIndicator(),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              for (final entry in specs.entries)
                ListTile(
                  dense: true,
                  title: Text(switch (entry.key) {
                    'system' => '系统',
                    'cpus' => '处理器',
                    'memory' => '内存',
                    'storage' => '工作区',
                    _ => entry.key,
                  }),
                  trailing: Text(entry.value.toString()),
                ),
              const SizedBox(height: 16),
              const Text(
                '你可以这样问',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              for (final prompt in [
                '生成一个贪吃蛇网页文件',
                '调研降噪耳机，整理报告和对比表格',
                '调研黄金市场近一年趋势，整理成文档',
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(prompt),
                  trailing: const Icon(Icons.arrow_forward),
                  onTap: status['connected'] == true
                      ? () => _send(prompt)
                      : null,
                ),
              const SizedBox(height: 18),
              const Text(
                '最近任务',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              if (!_loading && _tasks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text('暂无已提交任务'),
                ),
              for (final task in _tasks)
                CloudPcTaskCard(
                  key: ValueKey(task['task_id']),
                  taskId: task['task_id'].toString(),
                  baseUrl: state.backendBaseUrl,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
