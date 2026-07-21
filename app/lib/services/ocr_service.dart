import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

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

  void dispose() => _recognizer.close();
}
