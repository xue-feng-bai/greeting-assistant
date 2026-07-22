import 'package:flutter/services.dart';

/// iOS 原生能力桥：Vision OCR。
class IosBridge {
  IosBridge._();

  static final IosBridge instance = IosBridge._();
  static const _channel = MethodChannel('dev.feng.greeting/ios_bridge');

  Future<String> recognizeText(String imagePath) async {
    final text = await _channel.invokeMethod<String>('recognizeText', {
      'path': imagePath,
    });
    return (text ?? '').trim();
  }
}
