import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'diagnostic_logger.dart';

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
  Future<String> recognize(
    String imagePath, {
    String? traceId,
    int? index,
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      final input = InputImage.fromFilePath(imagePath);
      final result = await _recognizer.processImage(input);
      final text = result.text.trim();
      DiagnosticLogger.instance.info('ocr.frame.success', {
        'trace_id': traceId,
        'frame_index': index,
        'elapsed_ms': stopwatch.elapsedMilliseconds,
        'recognized_chars': text.length,
        'recognized_lines': text.isEmpty
            ? 0
            : text.split(RegExp(r'\r?\n')).length,
      });
      return text;
    } catch (error, stack) {
      DiagnosticLogger.instance.error(
        'ocr.frame.failure',
        fields: {
          'trace_id': traceId,
          'frame_index': index,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
        },
        error: error,
        stackTrace: stack,
      );
      rethrow;
    }
  }

  Future<String> recognizeMany(
    List<String> imagePaths, {
    String? traceId,
  }) async {
    final stopwatch = Stopwatch()..start();
    DiagnosticLogger.instance.info('ocr.batch.start', {
      'trace_id': traceId,
      'frame_count': imagePaths.length,
    });
    final texts = <String>[];
    for (var index = 0; index < imagePaths.length; index++) {
      texts.add(
        await recognize(imagePaths[index], traceId: traceId, index: index),
      );
    }
    final merged = mergeOcrTexts(texts);
    DiagnosticLogger.instance.info('ocr.batch.success', {
      'trace_id': traceId,
      'frame_count': imagePaths.length,
      'elapsed_ms': stopwatch.elapsedMilliseconds,
      'frame_char_counts': texts.map((text) => text.length).toList(),
      'merged_chars': merged.length,
      'deduplicated_chars':
          texts.fold<int>(0, (sum, text) => sum + text.length) - merged.length,
    });
    return merged;
  }

  void dispose() => _recognizer.close();
}
