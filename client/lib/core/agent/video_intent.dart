/// 与服务端一致：视频参数不能代替画面主题。
bool isVideoNonAction(String text) => RegExp(
  r'先不|不要(?:了|生成|做|拍)|不想(?:要|做|拍|生成)|不(?:生成|拍|制作|做)|不用|取消|算了|暂停|停止|别(?:再)?[生成拍做]|怎么|如何|为什么|多少钱|收费|价格|支持|什么模型|天气|几点|提醒|订票|你好|谢谢|翻译|图片|画张图',
).hasMatch(text);

bool isBareVideoRequest(String text) {
  if (!RegExp(r'视频|短片|样片').hasMatch(text) ||
      !RegExp(r'生成|拍|制作|做|出个|来[个段]|想要|我要').hasMatch(text)) {
    return false;
  }
  final theme = text
      .replaceAll(
        RegExp(
          r'\d+\s*秒|\d+\s*[:：]\s*\d+|(?:480|720|1080)p|4k|横屏|竖屏|有声|无声|静音|不要声音|高清|预览版',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(
        RegExp(
          r'我想要?|我要|我需要|想要|请|帮我|给我|替我|麻烦|能否|可以|一下|一个|一段|一条|生成|制作|做|拍|来|出个|个|段|条|视频|短片|样片',
        ),
        '',
      )
      .replaceAll(RegExp(r'[\s的吧呀啊呢吗嘛，。！？?!~～：:、]'), '');
  return theme.isEmpty;
}
