class SseFrame {
  const SseFrame({required this.event, required this.data});
  final String event;
  final String data;
}

/// 增量解析标准 SSE 文本块，返回完整解析出的帧与剩余未完结缓冲
(List<SseFrame>, String) parseSseBuffer(String buffer) {
  final normalized = buffer.replaceAll('\r\n', '\n');
  final frames = <SseFrame>[];
  int start = 0;
  while (true) {
    final sepIdx = normalized.indexOf('\n\n', start);
    if (sepIdx < 0) break;
    final rawBlock = normalized.substring(start, sepIdx).trim();
    start = sepIdx + 2;
    if (rawBlock.isEmpty) continue;

    String evName = 'message';
    final dataLines = <String>[];
    for (final line in rawBlock.split('\n')) {
      if (line.startsWith('event:')) {
        evName = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trimLeft());
      }
    }
    if (dataLines.isNotEmpty) {
      frames.add(SseFrame(event: evName, data: dataLines.join('\n')));
    }
  }
  return (frames, normalized.substring(start));
}
