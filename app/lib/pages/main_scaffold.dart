import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:share_handler/share_handler.dart';

import '../services/floating_ball_channel.dart';
import '../services/diagnostic_logger.dart';
import '../services/settings_service.dart';
import '../ui/ios.dart';
import 'generate_page.dart';
import 'history_page.dart';
import 'resume_list_page.dart';
import 'settings_page.dart';
import 'template_list_page.dart';

/// 主框架：底部导航 + 接收系统分享入口 + 悬浮球截屏入口。
class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold>
    with WidgetsBindingObserver {
  int _index = 0;
  final _generateKey = GlobalKey<GeneratePageState>();
  StreamSubscription<SharedMedia>? _shareSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DiagnosticLogger.instance.info('app.main_scaffold.initialized');
    _initShareReceiver();
    _initFloatingBall();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowOnboarding());
  }

  /// 悬浮球入口：接收原生侧截图（热启动回调 + 冷启动暂存），
  /// 并在开关已开启时恢复悬浮球（MediaProjection 需重新授权一次，系统限制）。
  Future<void> _initFloatingBall() async {
    final channel = FloatingBallChannel.instance;
    channel.setScreenshotHandler(_routeImageToGenerate);
    try {
      final pending = await channel.consumePendingScreenshots();
      if (pending.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _routeImageToGenerate(pending);
        });
      }
      // 开关开启但服务未存活（如 App 重启后）：自动恢复，
      // 系统会再弹一次截屏授权——这是 MediaProjection 的系统限制。
      final enabled = await SettingsService.instance.isFloatingBallEnabled();
      final running = await channel.isRunning();
      DiagnosticLogger.instance.info('floating_ball.restore.checked', {
        'preference_enabled': enabled,
        'service_running': running,
        'pending_frame_count': pending.length,
      });
      if (enabled && !running) {
        await channel.start();
      }
    } catch (e, stack) {
      DiagnosticLogger.instance.error(
        'floating_ball.restore.failure',
        error: e,
        stackTrace: stack,
      );
    }
  }

  /// 把图片路径送进生成页 OCR 流程（分享与悬浮球共用）。
  void _routeImageToGenerate(List<String> paths) {
    if (!mounted) return;
    DiagnosticLogger.instance.info('navigation.route_capture_to_generate', {
      'frame_count': paths.length,
    });
    setState(() => _index = 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _generateKey.currentState?.handleSharedImages(paths);
    });
  }

  /// 接收系统分享的截图：冷启动（getInitialSharedMedia）+ 热分享（stream）。
  Future<void> _initShareReceiver() async {
    try {
      final initial = await ShareHandler.instance.getInitialSharedMedia();
      DiagnosticLogger.instance.info('share_receiver.initialized', {
        'has_initial_media': initial != null,
      });
      if (initial != null) _handleSharedMedia(initial);
      _shareSub = ShareHandler.instance.sharedMediaStream.listen(
        _handleSharedMedia,
        onError: (Object e, StackTrace stack) =>
            DiagnosticLogger.instance.error(
              'share_receiver.stream_failure',
              error: e,
              stackTrace: stack,
            ),
      );
    } catch (e, stack) {
      DiagnosticLogger.instance.error(
        'share_receiver.init_failure',
        error: e,
        stackTrace: stack,
      );
    }
  }

  void _handleSharedMedia(SharedMedia media) {
    final attachments = media.attachments;
    if (attachments == null) {
      DiagnosticLogger.instance.warning('share_receiver.empty_media');
      return;
    }
    DiagnosticLogger.instance.info('share_receiver.media_received', {
      'attachment_count': attachments.length,
    });
    for (final attachment in attachments) {
      final path = attachment?.path;
      if (attachment != null &&
          path != null &&
          attachment.type == SharedAttachmentType.image) {
        _routeImageToGenerate([path]);
        return;
      }
    }
    DiagnosticLogger.instance.warning('share_receiver.no_supported_image', {
      'attachment_count': attachments.length,
    });
  }

  /// 首次启动引导。
  Future<void> _maybeShowOnboarding() async {
    final svc = SettingsService.instance;
    if (await svc.isOnboardingShown()) return;
    await svc.setOnboardingShown();
    if (!mounted) return;
    final onboardingText = svc.hasBuiltinApiKey
        ? '默认 LLM 已配置，可以直接开始：\n\n'
              '① 到「简历」页添加你的简历\n\n'
              '② 在招聘 App 截图岗位，分享给本 App，或在生成页选择截图\n\n'
              '如需使用自己的接口，可到「设置」页修改。'
        : '三步开始：\n\n'
              '① 到「设置」页填入 API Key（支持 DeepSeek / Kimi / OpenAI 等）\n\n'
              '② 到「简历」页添加你的简历\n\n'
              '③ 在招聘 App 截图岗位，分享给本 App，或在生成页选择截图';
    showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('欢迎使用打招呼助手'),
        content: Text(onboardingText),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('知道了'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              Navigator.of(context).pop();
              setState(() => _index = 4);
            },
            child: const Text('去设置'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shareSub?.cancel();
    DiagnosticLogger.instance.info('app.main_scaffold.disposed');
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    DiagnosticLogger.instance.info('app.lifecycle.changed', {
      'state': state.name,
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      GeneratePage(key: _generateKey),
      const ResumeListPage(),
      const TemplateListPage(),
      const HistoryPage(),
      const SettingsPage(),
    ];
    return Scaffold(
      backgroundColor: Ios.bg(context),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: CupertinoTabBar(
        currentIndex: _index,
        onTap: (i) {
          DiagnosticLogger.instance.info('navigation.tab.changed', {
            'from_index': _index,
            'to_index': i,
          });
          setState(() => _index = i);
        },
        activeColor: Ios.accent(context),
        inactiveColor: Ios.label3(context),
        backgroundColor: Ios.card(context),
        border: Border(
          top: BorderSide(color: Ios.separator(context), width: 0.5),
        ),
        iconSize: 24,
        height: 50,
        items: const [
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.bolt), label: '生成'),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.doc_text),
            label: '简历',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.text_quote),
            label: '提示词',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.clock),
            label: '历史',
          ),
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.gear), label: '设置'),
        ],
      ),
    );
  }
}
