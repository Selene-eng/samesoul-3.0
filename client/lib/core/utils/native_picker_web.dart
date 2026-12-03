import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'picked_attachment.dart';

@JS('samesoulPickFile')
external JSPromise<JSString?> _samesoulPickFile(JSString accept, JSBoolean capture);

Future<PickedChatAttachment?> pickPlatformAttachment({
  required String accept,
  bool captureCamera = false,
}) async {
  try {
    final jsRes = await _samesoulPickFile(accept.toJS, captureCamera.toJS).toDart;
    if (jsRes == null) return null;
    final rawJson = jsRes.toDart;
    if (rawJson.isEmpty) return null;

    final map = jsonDecode(rawJson) as Map<String, dynamic>;
    final name = (map['name'] ?? 'attachment').toString();
    final sizeBytes = (map['size'] as num?)?.toInt() ?? 0;
    final mime = (map['type'] ?? '').toString().toLowerCase();
    final dataUrl = map['dataUrl']?.toString();
    final textContent = map['textContent']?.toString();

    final ext = name.contains('.') ? name.split('.').last.toUpperCase() : 'FILE';
    final isImg = mime.startsWith('image/') ||
        const {'JPG', 'JPEG', 'PNG', 'WEBP', 'GIF', 'HEIC', 'BMP'}.contains(ext);
    final isVid = mime.startsWith('video/') ||
        const {'MP4', 'MOV', 'WEBM', 'M4V', 'AVI'}.contains(ext);

    Uint8List? decodedBytes;
    if (isImg && dataUrl != null && dataUrl.contains(',')) {
      try {
        decodedBytes = base64Decode(dataUrl.split(',').last);
      } catch (_) {}
    }

    return PickedChatAttachment(
      name: name,
      sizeBytes: sizeBytes,
      extension: ext,
      bytes: decodedBytes,
      textContent: textContent,
      dataUrl: dataUrl,
      isImage: isImg,
      isVideo: isVid,
    );
  } catch (_) {
    return null;
  }
}
