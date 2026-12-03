import 'picked_attachment.dart';
import 'native_picker_stub.dart' if (dart.library.js_interop) 'native_picker_web.dart' as impl;

export 'picked_attachment.dart';

Future<PickedChatAttachment?> pickNativeAttachment({
  required String accept,
  bool captureCamera = false,
}) =>
    impl.pickPlatformAttachment(accept: accept, captureCamera: captureCamera);
