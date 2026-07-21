import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_handler/share_handler.dart';

import '../services/settings_service.dart';
import 'generate_page.dart';
import 'history_page.dart';
import 'resume_list_page.dart';
import 'settings_page.dart';
import 'template_list_page.dart';

/// 主框架：底部导航 + 接收系统分享入口。
class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  int _index = 0;
  final _generateKey = GlobalKey<GeneratePageState>();
  StreamSubscription<SharedMedia>? _shareSub;

  @override
  void initState() {
    super.initState();
    _initShareReceiver();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowOnboarding());
  }

  /// 接收系统分享的截图：冷启动（getInitialSharedMedia）+ 热分享（stream）。
  Future<void> _initShareReceiver() async {
    try {
      final initial = await ShareHandler.instance.getInitialSharedMedia();
      if (initial != null) _handleSharedMedia(initial);
      _shareSub = ShareHandler.instance.sharedMediaStream.listen(
        _handleSharedMedia,
        onError: (Object e) => debugPrint('接收分享失败：$e'),
      );
    } catch (e) {
      debugPrint('初始化分享接收失败：$e');
    }
  }

  void _handleSharedMedia(SharedMedia media) {
    final attachments = media.attachments;
    if (attachments == null) return;
    for (final attachment in attachments) {
      final path = attachment?.path;
      if (attachment != null &&
          path != null &&
          attachment.type == SharedAttachmentType.image) {
        // 跳到生成页并进入 OCR 流程
        setState(() => _index = 0);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _generateKey.currentState?.handleSharedImage(path);
        });
        return;
      }
    }
  }

  /// 首次启动引导。
  Future<void> _maybeShowOnboarding() async {
    final svc = SettingsService.instance;
    if (await svc.isOnboardingShown()) return;
    await svc.setOnboardingShown();
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('欢迎使用打招呼助手'),
        content: const Text(
          '三步开始：\n\n'
          '① 到「设置」页填入 API Key（支持 DeepSeek / Kimi / OpenAI 等）\n\n'
          '② 到「简历」页添加你的简历\n\n'
          '③ 在招聘 App 截图岗位，分享给本 App，或在生成页选择截图',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('知道了'),
          ),
          FilledButton(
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
    _shareSub?.cancel();
    super.dispose();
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
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.bolt_outlined), label: '生成'),
          NavigationDestination(
              icon: Icon(Icons.description_outlined), label: '简历'),
          NavigationDestination(
              icon: Icon(Icons.style_outlined), label: '模板'),
          NavigationDestination(icon: Icon(Icons.history), label: '历史'),
          NavigationDestination(
              icon: Icon(Icons.settings_outlined), label: '设置'),
        ],
      ),
    );
  }
}
