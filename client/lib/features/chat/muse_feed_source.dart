import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/chat_models.dart';
import '../../shared/widgets/samesoul_widgets.dart';

Uri? _sourceUri(MuseFeedPost post) {
  final uri = Uri.tryParse(post.sourceUrl?.trim() ?? '');
  if (uri == null ||
      !const {'http', 'https'}.contains(uri.scheme) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri;
}

Future<bool> _launchSource(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// 来源缺失时明确展示说明，不把搜索页当成文章原文。
Future<void> showMuseFeedSource(
  BuildContext context,
  MuseFeedPost post, {
  bool openFailed = false,
}) async {
  final source = _sourceUri(post);
  final destination =
      source ?? Uri.https('www.bing.com', '/search', {'q': post.title});
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('动态来源'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                post.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              if (post.isExample) ...[
                const Text('内置示例内容，尚未核验其中的新闻或数据。'),
                const SizedBox(height: 12),
              ],
              const Text('推荐依据', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(post.sourceInfo),
              const SizedBox(height: 14),
              if (source == null)
                const Text('这条动态尚未附带原文链接，可搜索相关资料。')
              else ...[
                if (openFailed) ...[
                  const Text('无法打开原文，请重试或复制链接后在浏览器打开。'),
                  const SizedBox(height: 8),
                ],
                SelectableText(source.toString()),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('关闭'),
        ),
        if (source != null)
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: source.toString()));
              if (dialogContext.mounted) {
                showSamesoulToast(dialogContext, '原文链接已复制');
              }
            },
            child: const Text('复制链接'),
          ),
        FilledButton(
          onPressed: () async {
            final opened = await _launchSource(destination);
            if (!dialogContext.mounted) return;
            if (opened) {
              Navigator.pop(dialogContext);
            } else {
              showSamesoulToast(dialogContext, '无法打开网页，请检查浏览器后重试');
            }
          },
          child: Text(source == null ? '搜索相关资料' : '打开原文'),
        ),
      ],
    ),
  );
}

class MuseFeedSourceText extends StatefulWidget {
  const MuseFeedSourceText({super.key, required this.post});

  final MuseFeedPost post;

  @override
  State<MuseFeedSourceText> createState() => _MuseFeedSourceTextState();
}

class _MuseFeedSourceTextState extends State<MuseFeedSourceText> {
  late final TapGestureRecognizer _linkTap = TapGestureRecognizer()
    ..onTap = _openSource;

  Future<void> _openSource() async {
    final post = widget.post;
    final source = _sourceUri(post);
    if (source == null) {
      await showMuseFeedSource(context, post);
      return;
    }
    final opened = await _launchSource(source);
    if (!mounted || opened) return;
    await showMuseFeedSource(context, post, openFailed: true);
  }

  @override
  void dispose() {
    _linkTap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    return RichText(
      key: ValueKey('feed-source-${post.id}'),
      text: TextSpan(
        style: const TextStyle(
          fontSize: 15,
          color: Color(0xFF1F2937),
          height: 1.5,
        ),
        children: [
          if (post.leadText.isNotEmpty) TextSpan(text: post.leadText),
          if (post.linkText?.isNotEmpty == true)
            TextSpan(
              text: post.linkText,
              recognizer: _linkTap,
              mouseCursor: SystemMouseCursors.click,
              style: const TextStyle(
                color: Color(0xFF1D5BD6),
                decoration: TextDecoration.underline,
                fontWeight: FontWeight.w600,
              ),
            ),
          TextSpan(text: post.tailText),
        ],
      ),
    );
  }
}
