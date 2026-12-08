import 'dart:async';
import 'dart:typed_data';
import 'package:record/record.dart';

Uint8List pcmToWav(Uint8List pcm, {int sampleRate = 16000}) {
  final alignedSize = pcm.length - pcm.length % 2;
  final result = Uint8List(44 + alignedSize);
  final header = ByteData.sublistView(result);
  void ascii(int offset, String text) {
    result.setRange(offset, offset + text.length, text.codeUnits);
  }

  ascii(0, 'RIFF');
  header.setUint32(4, 36 + alignedSize, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, 1, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, sampleRate * 2, Endian.little);
  header.setUint16(32, 2, Endian.little);
  header.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  header.setUint32(40, alignedSize, Endian.little);
  result.setRange(44, result.length, pcm);
  return result;
}

class PersonalRecorder {
  final _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _subscription;
  BytesBuilder _buffer = BytesBuilder(copy: false);
  bool _limitReported = false;

  Future<void> start({
    required void Function() onLimit,
    required void Function() onError,
  }) async {
    if (!await _recorder.hasPermission()) {
      throw StateError('请在系统设置中允许麦克风访问后再试');
    }
    _buffer = BytesBuilder(copy: false);
    _limitReported = false;
    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ),
    );
    _subscription = stream.listen((chunk) {
      if (_buffer.length + chunk.length > 19 * 1024 * 1024) {
        if (!_limitReported) {
          _limitReported = true;
          onLimit();
        }
      } else {
        _buffer.add(chunk);
      }
    }, onError: (Object error) => onError());
  }

  Future<Uint8List> stop() async {
    await _recorder.stop();
    await _subscription?.cancel();
    _subscription = null;
    return pcmToWav(_buffer.takeBytes());
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _recorder.dispose();
  }
}
