import 'package:flutter/services.dart';

import 'diagnostic_logger.dart';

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
    DiagnosticLogger.instance.info('floating_ball.channel.handler_registered');
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onScreenshots' && call.arguments is List) {
        final paths = (call.arguments as List).whereType<String>().toList();
        DiagnosticLogger.instance.info('floating_ball.screenshots.received', {
          'frame_count': paths.length,
          'protocol': 'multi',
        });
        handler(paths);
      } else if (call.method == 'onScreenshot' && call.arguments is String) {
        // 兼容 1.x 原生回调。
        DiagnosticLogger.instance.info('floating_ball.screenshots.received', {
          'frame_count': 1,
          'protocol': 'legacy_single',
        });
        handler([call.arguments as String]);
      } else {
        DiagnosticLogger.instance
            .warning('floating_ball.channel.unknown_call', {
              'method': call.method,
              'argument_type': call.arguments.runtimeType.toString(),
            });
      }
    });
  }

  Future<bool> checkOverlayPermission() async {
    final granted =
        await _channel.invokeMethod<bool>('checkOverlayPermission') ?? false;
    DiagnosticLogger.instance.info('floating_ball.overlay_permission.checked', {
      'granted': granted,
    });
    return granted;
  }

  /// 跳转系统悬浮窗授权页。
  Future<void> requestOverlayPermission() {
    DiagnosticLogger.instance.info(
      'floating_ball.overlay_permission.requested',
    );
    return _channel.invokeMethod<void>('requestOverlayPermission');
  }

  /// 开启悬浮球。
  /// 返回 true=成功开启；false=用户取消了系统截屏授权；
  /// 未授予悬浮窗权限时抛 [PlatformException]（code=NO_OVERLAY_PERMISSION）。
  Future<bool> start() async {
    final stopwatch = Stopwatch()..start();
    DiagnosticLogger.instance.info('floating_ball.start.requested');
    try {
      final started =
          await _channel.invokeMethod<bool>('startFloatingBall') ?? false;
      DiagnosticLogger.instance.info('floating_ball.start.completed', {
        'started': started,
        'elapsed_ms': stopwatch.elapsedMilliseconds,
      });
      return started;
    } catch (error, stack) {
      DiagnosticLogger.instance.error(
        'floating_ball.start.failure',
        fields: {'elapsed_ms': stopwatch.elapsedMilliseconds},
        error: error,
        stackTrace: stack,
      );
      rethrow;
    }
  }

  Future<void> stop() async {
    DiagnosticLogger.instance.info('floating_ball.stop.requested');
    await _channel.invokeMethod<void>('stopFloatingBall');
    DiagnosticLogger.instance.info('floating_ball.stop.completed');
  }

  Future<bool> isRunning() async {
    final running =
        await _channel.invokeMethod<bool>('isFloatingBallRunning') ?? false;
    DiagnosticLogger.instance.debug('floating_ball.running.checked', {
      'running': running,
    });
    return running;
  }

  /// 取走冷启动时暂存的截图路径（一次性）。
  Future<List<String>> consumePendingScreenshots() async {
    final paths = await _channel.invokeMethod<List<dynamic>>(
      'consumePendingScreenshots',
    );
    final result = paths?.whereType<String>().toList() ?? const [];
    DiagnosticLogger.instance.info('floating_ball.pending.consumed', {
      'frame_count': result.length,
    });
    return result;
  }
}
