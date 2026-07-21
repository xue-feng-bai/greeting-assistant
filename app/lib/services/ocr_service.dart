import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

String _normalizedOcrLine(String line) =>
    line.replaceAll(RegExp(r'\s+'), '').trim();

/// 合并长截图的多屏 OCR 文本，移除相邻屏之间的重叠行。
String mergeOcrTexts(List<String> texts) {
  final merged = <String>[];
  for (final text in texts) {
    final incoming = text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty && line != '完成' && line != '截')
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

/// 端侧 OCR 服务：ML Kit 中文文本识别（离线）。
class OcrService {
  OcrService._();
  static final OcrService instance = OcrService._();

  final _recognizer = TextRecognizer(script: TextRecognitionScript.chinese);

  /// 识别图片全文文字。失败时抛出异常。
  Future<String> recognize(String imagePath) async {
    final input = InputImage.fromFilePath(imagePath);
    final result = await _recognizer.processImage(input);
    return result.text.trim();
  }

  Future<String> recognizeMany(List<String> imagePaths) async {
    final texts = <String>[];
    for (final path in imagePaths) {
      texts.add(await recognize(path));
    }
    return mergeOcrTexts(texts);
  }

  void dispose() => _recognizer.close();
}
