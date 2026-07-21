import 'package:flutter/services.dart';

/// 悬浮球（原生侧 FloatingBallService）的 MethodChannel 封装。
///
/// native -> Flutter：
/// - `onScreenshots(paths)`：悬浮球截屏完成，携带一张或多张 PNG
class FloatingBallChannel {
  FloatingBallChannel._();
  static final FloatingBallChannel instance = FloatingBallChannel._();

  static const _channel = MethodChannel('dev.feng.greeting/floating_ball');

  /// 设置截屏回调（由主框架调用，路由到生成页图片入口）。
  void setScreenshotHandler(void Function(List<String> paths) handler) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onScreenshots' && call.arguments is List) {
        handler((call.arguments as List).whereType<String>().toList());
      } else if (call.method == 'onScreenshot' && call.arguments is String) {
        // 兼容 1.x 原生回调。
        handler([call.arguments as String]);
      }
    });
  }

  Future<bool> checkOverlayPermission() async =>
      await _channel.invokeMethod<bool>('checkOverlayPermission') ?? false;

  /// 跳转系统悬浮窗授权页。
  Future<void> requestOverlayPermission() =>
      _channel.invokeMethod<void>('requestOverlayPermission');

  /// 开启悬浮球。
  /// 返回 true=成功开启；false=用户取消了系统截屏授权；
  /// 未授予悬浮窗权限时抛 [PlatformException]（code=NO_OVERLAY_PERMISSION）。
  Future<bool> start() async =>
      await _channel.invokeMethod<bool>('startFloatingBall') ?? false;

  Future<void> stop() => _channel.invokeMethod<void>('stopFloatingBall');

  Future<bool> isRunning() async =>
      await _channel.invokeMethod<bool>('isFloatingBallRunning') ?? false;

  /// 取走冷启动时暂存的截图路径（一次性）。
  Future<List<String>> consumePendingScreenshots() async {
    final paths = await _channel.invokeMethod<List<dynamic>>(
      'consumePendingScreenshots',
    );
    return paths?.whereType<String>().toList() ?? const [];
  }
}
