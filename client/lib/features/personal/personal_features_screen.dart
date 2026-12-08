import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/network/personal_api.dart';
import '../../core/theme/samesoul_theme.dart';
import 'pcm_recorder.dart';

String _requestId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

List<Map<String, dynamic>> _items(Map<String, dynamic> data) =>
    (data['items'] as List? ?? []).cast<Map<String, dynamic>>();

String _dateText(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

bool _validDate(String value) {
  final parsed = DateTime.tryParse(value);
  return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) &&
      parsed != null &&
      _dateText(parsed) == value;
}

class PersonalFeaturesScreen extends StatelessWidget {
  const PersonalFeaturesScreen({
    super.key,
    required this.baseUrl,
    this.initialIndex = 0,
    this.api,
  });
  final String baseUrl;
  final int initialIndex;
  final PersonalApi? api;

  @override
  Widget build(BuildContext context) {
    final gateway = api ?? PersonalApi(baseUrl);
    return DefaultTabController(
      length: 5,
      initialIndex: initialIndex,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('记忆与语音'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Samesoul记忆'),
              Tab(text: '唤醒'),
              Tab(text: '声纹识别'),
              Tab(text: '记忆相册'),
              Tab(text: '录音手记'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _MemoryPanel(api: gateway),
            _WakePanel(api: gateway),
            _SpeakerPanel(api: gateway),
            _LibraryPanel(api: gateway, kind: 'photo'),
            _LibraryPanel(api: gateway, kind: 'recording'),
          ],
        ),
      ),
    );
  }
}

abstract class _RemoteState<T extends StatefulWidget> extends State<T> {
  bool busy = true;
  String? error;
  Future<void> reload();
  Future<void> perform(
    Future<void> Function() action, {
    bool refresh = true,
  }) async {
    if (!mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
      if (refresh && mounted) await reload();
    } catch (e) {
      if (mounted) setState(() => error = PersonalApi.errorMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget layout(List<Widget> children, {Key? listKey}) => RefreshIndicator(
    onRefresh: () => perform(reload, refresh: false),
    child: ListView(
      key: listKey,
      padding: const EdgeInsets.all(16),
      children: [
        if (busy) const LinearProgressIndicator(),
        if (error != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(error!, style: const TextStyle(color: Colors.red)),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => perform(reload, refresh: false),
                    child: const Text('重试'),
                  ),
                ],
              ),
            ),
          ),
        ...children,
        const SizedBox(height: 32),
      ],
    ),
  );
}

Future<Map<String, String>?> _edit(
  BuildContext context,
  String title,
  Map<String, String> fields,
) async {
  final controllers = {
    for (final field in fields.entries)
      field.key: TextEditingController(text: field.value),
  };
  final result = await showDialog<Map<String, String>>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in controllers.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: entry.value,
                  decoration: InputDecoration(labelText: entry.key),
                  minLines: 1,
                  maxLines: entry.key == '转写文字' ? 8 : 3,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, {
            for (final field in controllers.entries)
              field.key: field.value.text.trim(),
          }),
          child: const Text('保存'),
        ),
      ],
    ),
  );
  // Wait for the dialog exit animation before disposing its text controllers.
  Future<void>.delayed(const Duration(milliseconds: 350), () {
    for (final controller in controllers.values) {
      controller.dispose();
    }
  });
  return result;
}

Future<bool> _confirm(BuildContext context, String text) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认操作'),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认'),
          ),
        ],
      ),
    ) ??
    false;

class _MemoryPanel extends StatefulWidget {
  const _MemoryPanel({required this.api});
  final PersonalApi api;
  @override
  State<_MemoryPanel> createState() => _MemoryPanelState();
}

class _MemoryPanelState extends _RemoteState<_MemoryPanel> {
  Map<String, dynamic>? prefs;
  List<Map<String, dynamic>> notes = [];
  String query = '';
  final selected = <String>{};
  @override
  void initState() {
    super.initState();
    unawaited(perform(reload, refresh: false));
  }

  @override
  Future<void> reload() async {
    final settings = await widget.api.get('/settings');
    final data = await widget.api.get(
      '/memories?q=${Uri.encodeQueryComponent(query)}&limit=100',
    );
    if (mounted) {
      setState(() {
        prefs = settings;
        notes = _items(data);
        selected.retainWhere((id) => notes.any((n) => n['id'] == id));
      });
    }
  }

  @override
  Widget build(BuildContext context) => layout([
    if (prefs != null) ...[
      SwitchListTile(
        title: const Text('启用记忆'),
        subtitle: const Text('关闭后停止对话记忆读写，已有内容仍可管理'),
        value: prefs!['memory_enabled'] == true,
        onChanged: busy
            ? null
            : (value) => perform(() async {
                await widget.api.post('/settings', {'memory_enabled': value});
              }),
      ),
      SwitchListTile(
        title: const Text('参考聊天历史'),
        value: prefs!['history_enabled'] == true,
        onChanged: busy || prefs!['memory_enabled'] != true
            ? null
            : (value) => perform(() async {
                await widget.api.post('/settings', {'history_enabled': value});
              }),
      ),
    ],
    TextField(
      decoration: const InputDecoration(
        labelText: '搜索保存的记忆',
        suffixIcon: Icon(Icons.search),
      ),
      onSubmitted: busy
          ? null
          : (value) {
              query = value.trim();
              unawaited(perform(reload, refresh: false));
            },
    ),
    if (selected.isNotEmpty)
      TextButton.icon(
        icon: const Icon(Icons.delete_outline),
        label: Text('删除所选 ${selected.length} 条'),
        onPressed: busy
            ? null
            : () async {
                if (!await _confirm(context, '删除所选记忆后，后续对话将不再召回这些条目。')) return;
                await perform(() async {
                  await widget.api.post('/memories/archive', {
                    'ids': selected.toList(),
                  });
                });
              },
      ),
    if (!busy && error == null && notes.isEmpty)
      const Padding(padding: EdgeInsets.all(24), child: Text('暂无匹配的记忆')),
    for (final note in notes)
      Card(
        child: ListTile(
          leading: Checkbox(
            value: selected.contains(note['id']),
            onChanged: busy
                ? null
                : (value) => setState(() {
                    if (value == true) {
                      selected.add(note['id'] as String);
                    } else {
                      selected.remove(note['id']);
                    }
                  }),
          ),
          title: Text(note['title'] as String),
          subtitle: Text(note['content'] as String),
          trailing: IconButton(
            tooltip: note['pinned'] == true ? '取消置顶' : '置顶',
            icon: Icon(
              note['pinned'] == true ? Icons.push_pin : Icons.push_pin_outlined,
            ),
            onPressed: busy
                ? null
                : () => perform(() async {
                    await widget.api.post('/memories/${note['id']}/pin', {
                      'pinned': note['pinned'] != true,
                    });
                  }),
          ),
        ),
      ),
  ]);
}

class _WakePanel extends StatefulWidget {
  const _WakePanel({required this.api});
  final PersonalApi api;
  @override
  State<_WakePanel> createState() => _WakePanelState();
}

class _WakePanelState extends _RemoteState<_WakePanel> {
  Map<String, dynamic>? prefs;
  final word = TextEditingController();
  final transcript = TextEditingController();
  String? result;
  @override
  void initState() {
    super.initState();
    unawaited(perform(reload, refresh: false));
  }

  @override
  void dispose() {
    word.dispose();
    transcript.dispose();
    super.dispose();
  }

  @override
  Future<void> reload() async {
    final data = await widget.api.get('/settings');
    if (mounted) {
      setState(() {
        prefs = data;
        word.text = data['wake_word'] as String;
      });
    }
  }

  @override
  Widget build(BuildContext context) => layout([
    const Text('可设置唤醒词并测试转写文本。当前页面不会持续监听麦克风，眼镜语音唤醒需连接支持的设备。'),
    if (prefs != null)
      SwitchListTile(
        title: const Text('启用唤醒词匹配'),
        value: prefs!['wake_enabled'] == true,
        onChanged: busy
            ? null
            : (value) => perform(() async {
                await widget.api.post('/settings', {'wake_enabled': value});
              }),
      ),
    TextField(
      controller: word,
      decoration: const InputDecoration(labelText: '唤醒词'),
    ),
    TextButton(
      onPressed: busy || prefs == null
          ? null
          : () => perform(() async {
              await widget.api.post('/settings', {'wake_word': word.text});
            }),
      child: const Text('保存唤醒词'),
    ),
    TextField(
      controller: transcript,
      decoration: const InputDecoration(labelText: '输入带唤醒词的转写文本'),
      maxLines: 3,
    ),
    FilledButton(
      onPressed: busy || prefs == null
          ? null
          : () => perform(() async {
              final data = await widget.api.post('/wake/check', {
                'transcript': transcript.text,
              });
              if (mounted) {
                setState(
                  () => result = data['matched'] == true
                      ? '已匹配，后续问题：${data['question']}'
                      : '未匹配或匹配开关已关闭',
                );
              }
            }, refresh: false),
      child: const Text('测试文本匹配'),
    ),
    if (result != null)
      Padding(padding: const EdgeInsets.all(16), child: Text(result!)),
  ]);
}

class _LibraryPanel extends StatefulWidget {
  const _LibraryPanel({required this.api, required this.kind});
  final PersonalApi api;
  final String kind;
  @override
  State<_LibraryPanel> createState() => _LibraryPanelState();
}

class _LibraryPanelState extends _RemoteState<_LibraryPanel>
    with WidgetsBindingObserver {
  List<Map<String, dynamic>> albums = [], assets = [];
  String? albumId;
  String query = '';
  String? category;
  List<Map<String, dynamic>> categories = [];
  final selectedIds = <String>{};
  DateTimeRange? dateRange;
  bool timeline = true;
  bool hasMore = false;
  int total = 0;
  int nextOffset = 0;
  Map<String, dynamic>? pendingUpload;
  final recorder = PersonalRecorder();
  AudioPlayer? player;
  StreamSubscription<void>? playerCompletion;
  String? playingId;
  bool recording = false;
  bool startingRecording = false;
  bool stoppingRecording = false;
  TabController? _tabController;
  void _onTabChanged() {
    if (!photo && recording && _tabController?.index != 4) {
      unawaited(stopRecording());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = DefaultTabController.maybeOf(context);
    if (controller != _tabController) {
      _tabController?.removeListener(_onTabChanged);
      _tabController = controller;
      _tabController?.addListener(_onTabChanged);
    }
  }

  bool get photo => widget.kind == 'photo';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(perform(reload, refresh: false));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController?.removeListener(_onTabChanged);
    unawaited(recorder.dispose());
    unawaited(playerCompletion?.cancel());
    unawaited(player?.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && recording) {
      unawaited(stopRecording());
    }
  }

  String assetPath(int offset) {
    final params = <String, String>{
      'kind': widget.kind,
      'q': query,
      'limit': '20',
      'offset': '$offset',
      'sort': photo && timeline ? 'timeline' : 'recent',
      'album_id': ?albumId,
      if (photo && category != null) 'category': category!,
      if (photo && dateRange != null) ...{
        'date_from': _dateText(dateRange!.start),
        'date_to': _dateText(dateRange!.end),
      },
    };
    return '/assets?${Uri(queryParameters: params).query}';
  }

  void applyPage(Map<String, dynamic> data, {bool append = false}) {
    final page = _items(data);
    setState(() {
      if (append) {
        final existing = assets.map((item) => item['id']).toSet();
        assets = [
          ...assets,
          ...page.where((item) => !existing.contains(item['id'])),
        ];
      } else {
        assets = page;
        selectedIds.clear();
      }
      total = data['total'] as int? ?? assets.length;
      hasMore = data['has_more'] == true;
      nextOffset = data['next_offset'] as int? ?? assets.length;
      categories = (data['categories'] as List? ?? [])
          .cast<Map<String, dynamic>>();
    });
  }

  @override
  Future<void> reload() async {
    final groups = photo
        ? _items(await widget.api.get('/albums'))
        : <Map<String, dynamic>>[];
    if (photo && albumId != null && !groups.any((a) => a['id'] == albumId)) {
      albumId = null;
    }
    final data = await widget.api.get(assetPath(0));
    if (mounted) {
      albums = groups;
      applyPage(data);
    }
  }

  Future<void> loadMore() => perform(() async {
    final data = await widget.api.get(assetPath(nextOffset));
    if (mounted) applyPage(data, append: true);
  }, refresh: false);

  Future<void> filterDates() async {
    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: dateRange,
      helpText: '选择照片日期范围',
    );
    if (result == null || !mounted) return;
    dateRange = result;
    await perform(reload, refresh: false);
  }

  Future<void> categorizeSelected() async {
    final fields = await _edit(context, '为已选照片设置分类', {'分类': category ?? ''});
    if (fields == null || !mounted) return;
    await perform(() async {
      await widget.api.post('/assets/organize', {
        'ids': selectedIds.toList(),
        'category': fields['分类'],
      });
    });
  }

  Future<void> moveSelected() async {
    final target = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('移动至相册'),
        children: [
          for (final album in albums)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, album['id'] as String),
              child: Text(album['title'] as String),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
        ],
      ),
    );
    if (target == null || !mounted) return;
    await perform(() async {
      await widget.api.post('/assets/organize', {
        'ids': selectedIds.toList(),
        'album_id': target,
      });
    });
  }

  Future<void> uploadPending() => perform(() async {
    if (pendingUpload == null) return;
    await widget.api.post('/assets', pendingUpload!);
    if (mounted) setState(() => pendingUpload = null);
  });
  Future<void> pick() async {
    if (photo && albumId == null) {
      setState(() => error = '请先创建并选择一个相册');
      return;
    }
    try {
      final selected = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: photo ? ['jpg', 'jpeg', 'png', 'webp'] : ['wav'],
        withData: true,
      );
      if (!mounted || selected == null) return;
      final file = selected.files.single;
      if (file.size > 20 * 1024 * 1024 || file.bytes == null) {
        setState(() => error = '请选择可读取且不超过 20 MB 的文件');
        return;
      }
      setState(
        () => pendingUpload = {
          'request_id': _requestId(),
          'kind': widget.kind,
          'album_id': photo ? albumId : null,
          'title': file.name,
          'file_name': file.name,
          'content_base64': base64Encode(file.bytes!),
        },
      );
      await uploadPending();
    } catch (_) {
      if (mounted) setState(() => error = '文件选择失败，请重新选择');
    }
  }

  Future<void> startRecording() async {
    setState(() {
      startingRecording = true;
      error = null;
    });
    try {
      await recorder.start(
        onLimit: () => unawaited(stopRecording()),
        onError: () {
          if (mounted) {
            setState(() => error = '录音中断，将保留已采集的音频');
            unawaited(stopRecording());
          }
        },
      );
      if (mounted) {
        setState(() => recording = true);
        if (_tabController != null && _tabController!.index != 4) {
          unawaited(stopRecording());
        }
      }
    } catch (_) {
      if (mounted) setState(() => error = '无法开始录音，请检查麦克风权限或使用 WAV 文件导入');
    } finally {
      if (mounted) setState(() => startingRecording = false);
    }
  }

  Future<void> stopRecording() async {
    if (!recording || stoppingRecording) return;
    stoppingRecording = true;
    try {
      final bytes = await recorder.stop();
      if (!mounted) return;
      setState(() => recording = false);
      if (bytes.length <= 44) {
        setState(() => error = '未采集到音频，请重新录制');
        return;
      }
      final title =
          '录音 ${DateTime.now().toLocal().toString().substring(0, 19)}';
      setState(
        () => pendingUpload = {
          'request_id': _requestId(),
          'kind': 'recording',
          'title': title,
          'file_name': 'recording.wav',
          'content_base64': base64Encode(bytes),
        },
      );
      await uploadPending();
    } catch (_) {
      if (mounted) {
        setState(() {
          recording = false;
          error = '录音保存未完成，请重新尝试';
        });
      }
    } finally {
      stoppingRecording = false;
    }
  }

  Future<void> editAsset(Map<String, dynamic> item) async {
    final data = await _edit(context, photo ? '编辑照片' : '编辑录音手记', {
      '标题': item['title'] as String,
      '说明': item['note'] as String,
      if (!photo) '转写文字': item['transcript'] as String,
      if (photo) '分类': item['category'] as String? ?? '未分类',
      if (photo)
        '照片日期（YYYY-MM-DD，留空用上传日期）': item['occurred_on'] as String? ?? '',
    });
    if (data == null) return;
    await perform(() async {
      final date = data['照片日期（YYYY-MM-DD，留空用上传日期）'] ?? '';
      if (photo && date.isNotEmpty && !_validDate(date)) {
        throw const PersonalInputException('请填写有效的照片日期，例如 2026-12-08');
      }
      await widget.api.post('/assets/${item['id']}/update', {
        'title': data['标题'],
        'note': data['说明'],
        if (!photo) 'transcript': data['转写文字'],
        if (photo) 'category': data['分类'],
        if (photo) 'occurred_on': date.isEmpty ? null : date,
      });
    });
  }

  Future<void> play(Map<String, dynamic> item) async {
    try {
      if (playingId == item['id']) {
        await player?.stop();
        if (mounted) setState(() => playingId = null);
        return;
      }
      if (player == null) {
        player = AudioPlayer();
        playerCompletion = player!.onPlayerComplete.listen((_) {
          if (mounted) setState(() => playingId = null);
        });
      }
      await player!.play(UrlSource(widget.api.url(item['file_url'] as String)));
      if (mounted) setState(() => playingId = item['id'] as String);
    } catch (_) {
      if (mounted) {
        setState(() {
          playingId = null;
          error = '录音暂时无法播放，请检查原文件和连接';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !recording && !startingRecording && pendingUpload == null,
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop) return;
      if (!await _confirm(context, '当前有未保存的录音或上传，确认放弃并返回？')) return;
      if (!context.mounted) return;
      setState(() {
        pendingUpload = null;
        recording = false;
        startingRecording = false;
      });
      Navigator.of(context).pop();
    },
    child: layout([
      Text(
        photo
            ? '按照片日期浏览时间线；未填写日期时使用上传日期。分类由你手动整理。'
            : '录音可保存、回听并手动校对转写。自动转写需要语音服务可用。',
        style: SamesoulText.body,
      ),
      if (photo) ...[
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('全部照片'),
              selected: albumId == null,
              onSelected: busy
                  ? null
                  : (_) {
                      albumId = null;
                      unawaited(perform(reload, refresh: false));
                    },
            ),
            for (final album in albums)
              ChoiceChip(
                label: Text('${album['title']} (${album['photo_count']})'),
                selected: albumId == album['id'],
                onSelected: busy
                    ? null
                    : (_) {
                        albumId = album['id'] as String;
                        unawaited(perform(reload, refresh: false));
                      },
              ),
          ],
        ),
        Wrap(
          children: [
            TextButton.icon(
              icon: const Icon(Icons.create_new_folder_outlined),
              label: const Text('新建相册'),
              onPressed: busy
                  ? null
                  : () async {
                      final fields = await _edit(context, '新建相册', {
                        '标题': '',
                        '说明': '',
                      });
                      if (fields == null) return;
                      await perform(() async {
                        final album = await widget.api.post('/albums', {
                          'title': fields['标题'],
                          'note': fields['说明'],
                        });
                        albumId = album['id'] as String;
                      });
                    },
            ),
            if (albumId != null)
              TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        final current = albums.firstWhere(
                          (a) => a['id'] == albumId,
                        );
                        final fields = await _edit(context, '编辑相册', {
                          '标题': current['title'] as String,
                          '说明': current['note'] as String,
                        });
                        if (fields != null) {
                          await perform(() async {
                            await widget.api.post('/albums/$albumId/update', {
                              'title': fields['标题'],
                              'note': fields['说明'],
                            });
                          });
                        }
                      },
                child: const Text('编辑相册'),
              ),
            if (albumId != null)
              TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (!await _confirm(context, '删除当前相册及其中所有照片原件？')) {
                          return;
                        }
                        await perform(() async {
                          await widget.api.post('/albums/$albumId/delete');
                          albumId = null;
                        });
                      },
                child: const Text('删除相册'),
              ),
          ],
        ),
      ],
      if (photo) ...[
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('时间线'),
              selected: timeline,
              onSelected: busy
                  ? null
                  : (_) {
                      timeline = true;
                      unawaited(perform(reload, refresh: false));
                    },
            ),
            ChoiceChip(
              label: const Text('置顶优先'),
              selected: !timeline,
              onSelected: busy
                  ? null
                  : (_) {
                      timeline = false;
                      unawaited(perform(reload, refresh: false));
                    },
            ),
            TextButton.icon(
              icon: const Icon(Icons.date_range),
              label: Text(
                dateRange == null
                    ? '筛选日期'
                    : '${_dateText(dateRange!.start)} 至 ${_dateText(dateRange!.end)}',
              ),
              onPressed: busy ? null : filterDates,
            ),
            if (dateRange != null)
              TextButton(
                onPressed: busy
                    ? null
                    : () {
                        dateRange = null;
                        unawaited(perform(reload, refresh: false));
                      },
                child: const Text('清除日期'),
              ),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('全部分类'),
              selected: category == null,
              onSelected: busy
                  ? null
                  : (_) {
                      category = null;
                      unawaited(perform(reload, refresh: false));
                    },
            ),
            for (final entry in categories)
              ChoiceChip(
                label: Text('${entry['name']} (${entry['count']})'),
                selected: category == entry['name'],
                onSelected: busy
                    ? null
                    : (_) {
                        category = entry['name'] as String;
                        unawaited(perform(reload, refresh: false));
                      },
              ),
            if (category != null &&
                !categories.any((entry) => entry['name'] == category))
              Text('当前分类：$category'),
          ],
        ),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('已选 ${selectedIds.length} 张'),
            TextButton(
              onPressed: busy || assets.isEmpty
                  ? null
                  : () => setState(() {
                      selectedIds
                        ..clear()
                        ..addAll(
                          assets.take(100).map((item) => item['id'] as String),
                        );
                    }),
              child: const Text('选择已加载照片（最多100张）'),
            ),
            TextButton(
              onPressed: busy || selectedIds.isEmpty
                  ? null
                  : () => setState(selectedIds.clear),
              child: const Text('取消选择'),
            ),
            TextButton(
              onPressed: busy || selectedIds.isEmpty
                  ? null
                  : categorizeSelected,
              child: const Text('批量分类'),
            ),
            TextButton(
              onPressed: busy || selectedIds.isEmpty ? null : moveSelected,
              child: const Text('移动到相册'),
            ),
          ],
        ),
      ],
      Wrap(
        spacing: 8,
        children: [
          FilledButton.icon(
            icon: const Icon(Icons.upload_file),
            label: Text(photo ? '上传照片' : '导入 WAV 录音'),
            onPressed:
                busy || recording || startingRecording || pendingUpload != null
                ? null
                : pick,
          ),
          if (!photo)
            FilledButton.icon(
              icon: Icon(recording ? Icons.stop : Icons.mic),
              label: Text(recording ? '停止并保存' : '开始录音'),
              onPressed: busy || startingRecording || pendingUpload != null
                  ? null
                  : () {
                      unawaited(recording ? stopRecording() : startRecording());
                    },
            ),
        ],
      ),
      if (recording)
        const Padding(
          padding: EdgeInsets.all(12),
          child: Text('正在录音，点击“停止并保存”结束；离开前台时自动停止。'),
        ),
      if (pendingUpload != null)
        Card(
          child: Column(
            children: [
              const Text('音频或照片尚未保存成功，内容暂保留在当前页面。'),
              TextButton(
                onPressed: busy ? null : uploadPending,
                child: const Text('重试保存'),
              ),
            ],
          ),
        ),
      TextField(
        decoration: const InputDecoration(labelText: '搜索标题、说明或转写文字'),
        onSubmitted: busy
            ? null
            : (value) {
                query = value.trim();
                unawaited(perform(reload, refresh: false));
              },
      ),
      if (!busy && error == null && assets.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text('暂无内容，可以先上传或录制一条。'),
        ),
      if (!busy || assets.isNotEmpty) Text('已加载 ${assets.length} / $total 条'),
      for (var index = 0; index < assets.length; index++) ...[
        if (photo &&
            timeline &&
            (index == 0 ||
                assets[index]['timeline_date'] !=
                    assets[index - 1]['timeline_date']))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              assets[index]['timeline_date'] as String? ?? '日期未知',
              style: SamesoulText.cardTitle,
            ),
          ),
        buildAssetCard(assets[index]),
      ],
      if (hasMore)
        TextButton(
          onPressed: busy ? null : loadMore,
          child: const Text('加载更多'),
        ),
    ], listKey: ValueKey('personal-library-${widget.kind}')),
  );

  Widget buildAssetCard(Map<String, dynamic> item) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (photo)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item['title'] as String),
              subtitle: Text(
                '${item['category'] ?? '未分类'} · ${item['timeline_date'] ?? ''}${item['date_source'] == 'manual' ? '（手动日期）' : '（上传日期）'}${item['pinned'] == true ? ' · 已置顶' : ''}',
              ),
              value: selectedIds.contains(item['id']),
              onChanged: busy
                  ? null
                  : (checked) => setState(() {
                      if (checked == true) {
                        if (selectedIds.length >= 100) {
                          error = '一次最多选择100张照片';
                        } else {
                          selectedIds.add(item['id'] as String);
                        }
                      } else {
                        selectedIds.remove(item['id']);
                      }
                    }),
            ),
          if (photo)
            Image.network(
              widget.api.url(item['file_url'] as String),
              height: 180,
              width: double.infinity,
              fit: BoxFit.contain,
              errorBuilder: (_, error, stack) => const SizedBox(
                height: 80,
                child: Center(child: Text('照片暂时无法加载')),
              ),
            ),
          if (!photo)
            Text(item['title'] as String, style: SamesoulText.cardTitle),
          if ((item['note'] as String).isNotEmpty) Text(item['note'] as String),
          if (!photo && (item['transcript'] as String).isNotEmpty)
            SelectableText(item['transcript'] as String),
          if (!photo)
            Text(
              item['transcript_source'] == 'manual'
                  ? '人工校对文字'
                  : item['transcript_source'] == 'legacy_asr'
                  ? '语音转写文字，请核对'
                  : '原录音已保存，尚无转写',
            ),
          Wrap(
            spacing: 4,
            children: [
              if (!photo)
                TextButton(
                  onPressed: busy ? null : () => play(item),
                  child: Text(playingId == item['id'] ? '停止播放' : '播放原录音'),
                ),
              TextButton(
                onPressed: busy ? null : () => editAsset(item),
                child: const Text('编辑'),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => perform(() async {
                        await widget.api.post('/assets/${item['id']}/update', {
                          'pinned': item['pinned'] != true,
                        });
                      }),
                child: Text(item['pinned'] == true ? '取消置顶' : '置顶'),
              ),
              if ((photo
                      ? item['note'] as String
                      : item['transcript'] as String)
                  .isNotEmpty)
                TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final fields =
                              await _edit(context, '核对并保存到 Samesoul记忆', {
                                '记忆内容':
                                    (photo ? item['note'] : item['transcript'])
                                        as String,
                              });
                          if (fields == null) return;
                          await perform(() async {
                            await widget.api.post(
                              '/assets/${item['id']}/remember',
                              {'confirmed': true, 'content': fields['记忆内容']},
                            );
                          });
                        },
                  child: Text(
                    item['memory_note_id'] == null ? '核对并存入记忆' : '更新关联记忆',
                  ),
                ),
              if (!photo)
                TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (!await _confirm(
                            context,
                            '将该录音发送至已配置的语音服务进行转写？现有转写文字将被新结果替换。',
                          )) {
                            return;
                          }
                          await perform(() async {
                            await widget.api.post(
                              '/assets/${item['id']}/transcribe',
                            );
                          });
                        },
                  child: const Text('自动转写'),
                ),
              TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (!await _confirm(context, '确认删除这条内容及原文件？')) {
                          return;
                        }
                        await perform(() async {
                          if (playingId == item['id']) {
                            await player?.stop();
                            playingId = null;
                          }
                          await widget.api.post('/assets/${item['id']}/delete');
                        });
                      },
                child: const Text('删除'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _SpeakerPanel extends StatefulWidget {
  const _SpeakerPanel({required this.api});
  final PersonalApi api;
  @override
  State<_SpeakerPanel> createState() => _SpeakerPanelState();
}

class _SpeakerPanelState extends _RemoteState<_SpeakerPanel> {
  Map<String, dynamic>? status;
  List<Map<String, dynamic>> profiles = [];
  String? result;
  @override
  void initState() {
    super.initState();
    unawaited(perform(reload, refresh: false));
  }

  @override
  Future<void> reload() async {
    final data = await widget.api.get('/speaker/status');
    if (mounted) setState(() => status = data);
    final items = data['ready'] == true
        ? _items(await widget.api.get('/speaker/profiles'))
        : <Map<String, dynamic>>[];
    if (mounted) setState(() => profiles = items);
  }

  Future<Uint8List?> sample() async {
    final selected = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['wav'],
      withData: true,
    );
    if (selected == null) return null;
    final file = selected.files.single;
    if (file.bytes == null || file.size > 2 * 1024 * 1024) {
      throw const PersonalInputException('样本须为 2 MB 以内的 WAV 文件');
    }
    return file.bytes;
  }

  @override
  Widget build(BuildContext context) => layout([
    const Text('登记后可用单人录音识别讲述者。识别结果仅供参考，不能作为登录或家庭共享授权依据。'),
    if (status != null)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(status!['message'] as String),
      ),
    if (status?['ready'] == true) ...[
      FilledButton(
        onPressed: busy
            ? null
            : () async {
                final fields = await _edit(context, '登记声纹', {
                  '姓名': '',
                  '关系': '',
                });
                if (!context.mounted || fields == null) return;
                if (!await _confirm(
                  context,
                  '我确认已取得该讲述者本人的声纹登记授权，同意将所选样本发送给语音服务。',
                )) {
                  return;
                }
                await perform(() async {
                  final bytes = await sample();
                  if (bytes == null) return;
                  await widget.api.post('/speaker/profiles', {
                    'content_base64': base64Encode(bytes),
                    'name': fields['姓名'],
                    'relationship': fields['关系'],
                    'consent': true,
                    'request_id': _requestId(),
                  });
                });
              },
        child: const Text('选择样本并登记'),
      ),
      TextButton(
        onPressed: busy || profiles.isEmpty
            ? null
            : () => perform(() async {
                final bytes = await sample();
                if (bytes == null) return;
                final response = await widget.api.post('/speaker/identify', {
                  'content_base64': base64Encode(bytes),
                });
                final decision = response['decision'];
                final profile = response['matchedProfile'] as Map?;
                final label = switch (decision) {
                  'MATCH' => '可能是：${profile?['name'] ?? '已登记讲述者'}，请人工确认',
                  'NO_MATCH' => '未匹配到已登记讲述者',
                  'UNCALIBRATED' => '判断标准尚未校准，暂不能确认讲述者',
                  _ => '暂时无法确认讲述者，请重新录制或手动选择',
                };
                if (mounted) setState(() => result = label);
              }, refresh: false),
        child: const Text('选择录音进行识别'),
      ),
      if (result != null) Text(result!),
      for (final profile in profiles)
        ListTile(
          title: Text(profile['name'] as String),
          subtitle: Text(profile['relationship'] as String),
          trailing: PopupMenuButton<String>(
            enabled: !busy,
            onSelected: (action) async {
              final id = Uri.encodeComponent(profile['id'] as String);
              if (action == 'rename') {
                final fields = await _edit(context, '修改声纹姓名', {
                  '姓名': profile['name'] as String,
                });
                if (fields != null) {
                  await perform(() async {
                    await widget.api.post('/speaker/profiles/$id/rename', {
                      'name': fields['姓名'],
                    });
                  });
                }
              } else if (action == 'sample') {
                if (!await _confirm(context, '确认已取得本人授权，使用新的单人录音替换此声纹样本？')) {
                  return;
                }
                await perform(() async {
                  final bytes = await sample();
                  if (bytes != null) {
                    await widget.api.post('/speaker/profiles/$id/sample', {
                      'consent': true,
                      'content_base64': base64Encode(bytes),
                    });
                  }
                });
              } else if (action == 'delete') {
                if (!await _confirm(context, '删除 ${profile['name']} 的声纹档案？')) {
                  return;
                }
                await perform(() async {
                  await widget.api.post('/speaker/profiles/$id/delete');
                });
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('修改姓名')),
              PopupMenuItem(value: 'sample', child: Text('重新录入样本')),
              PopupMenuItem(value: 'delete', child: Text('删除声纹档案')),
            ],
          ),
        ),
    ],
  ]);
}

class PersonalRecordingsPanel extends StatelessWidget {
  const PersonalRecordingsPanel({super.key, required this.baseUrl});
  final String baseUrl;
  @override
  Widget build(BuildContext context) =>
      _LibraryPanel(api: PersonalApi(baseUrl), kind: 'recording');
}
