import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/agent/http_post_stub.dart'
    if (dart.library.io) '../../core/agent/http_post_io.dart'
    if (dart.library.js_interop) '../../core/agent/http_post_web.dart';
import '../../core/network/http_get_stub.dart'
    if (dart.library.io) '../../core/network/http_get_io.dart'
    if (dart.library.js_interop) '../../core/network/http_get_web.dart';
import '../../core/state/app_state.dart';

typedef _BackendScope = ({int revision, String baseUrl});

class _PrivacyApi {
  _PrivacyApi(String baseUrl) : _base = Uri.parse(baseUrl.trim()) {
    if (!const {'http', 'https'}.contains(_base.scheme) ||
        !const {'127.0.0.1', '::1', 'localhost'}.contains(_base.host) ||
        _base.userInfo.isNotEmpty ||
        _base.hasQuery ||
        _base.hasFragment) {
      throw const FormatException('请连接本机私人小同后端。');
    }
  }

  final Uri _base;

  String _url(String path) =>
      _base.replace(path: '/v1/privacy/$path').toString();

  Future<Map<String, dynamic>> read(String path) async =>
      jsonDecode(await getJsonCrossPlatform(url: _url(path)))
          as Map<String, dynamic>;

  Future<Map<String, dynamic>> send(
    String path,
    Map<String, dynamic> body,
  ) async =>
      jsonDecode(
            await postJsonCrossPlatform(
              url: _url(path),
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode(body),
            ),
          )
          as Map<String, dynamic>;
}

String _failure(Object error) {
  final message = error.toString();
  final detail = RegExp(
    r'HTTP \d+: (\{.*\})',
    dotAll: true,
  ).firstMatch(message);
  if (detail != null) {
    try {
      final parsed = jsonDecode(detail.group(1)!);
      if (parsed is Map && parsed['detail'] is String) {
        return parsed['detail'] as String;
      }
    } on FormatException {
      return '隔离服务暂不可用，请稍后重试。';
    }
  }
  return '请确认本机后端和隔离聊天模型已配置，然后重试。';
}

class SharePersonalAgentScreen extends StatelessWidget {
  const SharePersonalAgentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final root = SamesoulScope.of(context);
    final scope = root.backendRequestScope;
    return _InviteManager(key: ValueKey(scope), root: root, scope: scope);
  }
}

class _InviteManager extends StatefulWidget {
  const _InviteManager({super.key, required this.root, required this.scope});

  final SamesoulAppState root;
  final _BackendScope scope;

  @override
  State<_InviteManager> createState() => _InviteManagerState();
}

class _InviteManagerState extends State<_InviteManager> {
  List<Map<String, dynamic>> _invites = [];
  int _hours = 24;
  bool _busy = false;
  String? _error;
  String? _link;
  String? _newInvite;

  bool get _current =>
      mounted && widget.root.acceptsBackendResponse(widget.scope);

  @override
  void initState() {
    super.initState();
    _run((api) async => _reload(api));
  }

  Future<void> _reload(_PrivacyApi api) async {
    final response = await api.read('invites');
    if (!_current) return;
    setState(
      () => _invites = List<Map<String, dynamic>>.from(
        response['invites'] as List,
      ),
    );
  }

  Future<void> _run(Future<void> Function(_PrivacyApi api) action) async {
    if (_busy || !mounted) return;
    if (!_current) {
      setState(() => _error = '请连接本机私人小同后端。');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(_PrivacyApi(widget.scope.baseUrl));
    } catch (error) {
      if (_current) setState(() => _error = _failure(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _expiry(int seconds) {
    final time = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
    return '${time.month}月${time.day}日 ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}到期';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('分享小同'),
      actions: [
        IconButton(
          tooltip: '刷新邀请',
          onPressed: _busy ? null : () => _run(_reload),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('邀请朋友和小同聊天', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text('分享的是聊天入口，不是你的记忆、聊天、相册或日历。拿到链接的人均可使用；不同访客的对话彼此独立。'),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            for (final choice in const {
              1: '1 小时',
              24: '24 小时',
              168: '7 天',
            }.entries)
              ChoiceChip(
                label: Text(choice.value),
                selected: _hours == choice.key,
                onSelected: _busy
                    ? null
                    : (_) => setState(() => _hours = choice.key),
              ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _busy
              ? null
              : () => _run((api) async {
                  final invite = await api.send('invites', {'hours': _hours});
                  if (!_current) return;
                  setState(() {
                    _link = invite['share_url'] as String;
                    _newInvite = invite['id'] as String;
                  });
                  await _reload(api);
                }),
          child: const Text('生成访客邀请'),
        ),
        if (_link case final link?) ...[
          const SizedBox(height: 12),
          SelectableText(link),
          OutlinedButton(
            onPressed: !_current
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: link));
                    if (_current && context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('访客链接已复制')));
                    }
                  },
            child: const Text('复制邀请链接'),
          ),
        ],
        if (_error case final error?)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (_busy) const LinearProgressIndicator(),
        const SizedBox(height: 24),
        Text('有效邀请', style: Theme.of(context).textTheme.titleMedium),
        const Text('撤回后旧链接和现有访客会话失效。已送达或截图的内容无法收回。'),
        if (_invites.isEmpty && !_busy)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('暂无有效邀请'),
          ),
        for (final invite in _invites)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_expiry(invite['expires_at'] as int)),
            subtitle: Text('已开启 ${invite['sessions_created']} 次访客会话'),
            trailing: TextButton(
              onPressed: _busy
                  ? null
                  : () => _run((api) async {
                      final id = invite['id'] as String;
                      await api.send('invites/revoke', {'id': id});
                      if (!_current) return;
                      setState(() {
                        _invites.removeWhere((item) => item['id'] == id);
                        if (_newInvite == id) {
                          _newInvite = null;
                          _link = null;
                        }
                      });
                    }),
              child: const Text('撤回'),
            ),
          ),
      ],
    ),
  );
}

class TemporaryPersonalAgentScreen extends StatelessWidget {
  const TemporaryPersonalAgentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final root = SamesoulScope.of(context);
    final scope = root.backendRequestScope;
    return _TemporaryChat(key: ValueKey(scope), root: root, scope: scope);
  }
}

class _TemporaryChat extends StatefulWidget {
  const _TemporaryChat({super.key, required this.root, required this.scope});

  final SamesoulAppState root;
  final _BackendScope scope;

  @override
  State<_TemporaryChat> createState() => _TemporaryChatState();
}

class _TemporaryChatState extends State<_TemporaryChat> {
  final _input = TextEditingController();
  final _history = <Map<String, String>>[];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    if (!widget.root.acceptsBackendResponse(widget.scope)) {
      setState(() => _error = '请连接本机私人小同后端。');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _PrivacyApi(widget.scope.baseUrl)
          .send('temporary/turn', {
            'text': text,
            'history': _history.reversed.take(10).toList().reversed.toList(),
          });
      if (!mounted || !widget.root.acceptsBackendResponse(widget.scope)) return;
      setState(() {
        _history.addAll([
          {'role': 'user', 'content': text},
          {'role': 'assistant', 'content': result['reply_text'] as String},
        ]);
        _input.clear();
      });
    } catch (error) {
      if (mounted && widget.root.acceptsBackendResponse(widget.scope)) {
        setState(() => _error = _failure(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('临时聊天')),
    body: SafeArea(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('不读取私人历史或记忆，不使用个人工具。离开后不保留本次会话；隔离模型仍会处理你发送的内容。'),
          ),
          Expanded(
            child: ListView(
              reverse: true,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final entry in _history.reversed)
                  ListTile(
                    title: Text(entry['role'] == 'user' ? '你' : '小同'),
                    subtitle: SelectableText(entry['content']!),
                  ),
              ],
            ),
          ),
          if (_error case final error?)
            Padding(padding: const EdgeInsets.all(8), child: Text(error)),
          if (_busy) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    enabled: !_busy,
                    maxLength: 1500,
                    maxLines: 3,
                    minLines: 1,
                    decoration: const InputDecoration(
                      hintText: '仅用于本次对话',
                      counterText: '',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '发送临时消息',
                  onPressed: _busy ? null : _send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
