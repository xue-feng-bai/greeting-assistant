import 'ios_bridge.dart';

String _normalizedOcrLine(String line) =>
    line.replaceAll(RegExp(r'\s+'), '').trim();

/// 合并多张连续截图的 OCR 文本，移除相邻图片之间的重叠行。
String mergeOcrTexts(List<String> texts) {
  final merged = <String>[];
  for (final text in texts) {
    final incoming = text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (incoming.isEmpty) continue;

    var overlap = 0;
    final maxOverlap = merged.length < incoming.length
        ? merged.length
        : incoming.length;
    final cappedOverlap = maxOverlap > 30 ? 30 : maxOverlap;
    for (var size = cappedOverlap; size > 0; size--) {
      var matches = true;
      for (var i = 0; i < size; i++) {
        if (_normalizedOcrLine(merged[merged.length - size + i]) !=
            _normalizedOcrLine(incoming[i])) {
          matches = false;
          break;
        }
      }
      if (matches) {
        overlap = size;
        break;
      }
    }
    for (final line in incoming.skip(overlap)) {
      if (merged.isEmpty ||
          _normalizedOcrLine(merged.last) != _normalizedOcrLine(line)) {
        merged.add(line);
      }
    }
  }
  return merged.join('\n').trim();
}

/// iOS 端侧 OCR：调用 Apple Vision，中文/英文均离线识别。
class OcrService {
  OcrService._();
  static final OcrService instance = OcrService._();

  Future<String> recognize(String imagePath) =>
      IosBridge.instance.recognizeText(imagePath);

  Future<String> recognizeMany(List<String> imagePaths) async {
    final texts = <String>[];
    for (final path in imagePaths) {
      texts.add(await recognize(path));
    }
    return mergeOcrTexts(texts);
  }
}
