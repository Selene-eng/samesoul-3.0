import 'dart:typed_data';

class PickedChatAttachment {
  const PickedChatAttachment({
    required this.name,
    required this.sizeBytes,
    required this.extension,
    this.bytes,
    this.textContent,
    this.dataUrl,
    this.isImage = false,
    this.isVideo = false,
  });

  final String name;
  final int sizeBytes;
  final String extension;
  final Uint8List? bytes;
  final String? textContent;
  final String? dataUrl;
  final bool isImage;
  final bool isVideo;

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      final kb = (sizeBytes / 1024).round();
      return '${kb < 1 ? 1 : kb} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
