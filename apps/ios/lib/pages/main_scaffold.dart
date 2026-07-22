import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import '../ui/ios.dart';
import 'generate_page.dart';
import 'history_page.dart';
import 'resume_list_page.dart';
import 'settings_page.dart';
import 'template_list_page.dart';

/// 主框架：底部导航。
class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowOnboarding());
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
              '② 在招聘 App 截图岗位，并在生成页从相册一次选择一张或多张截图\n\n'
              '如需使用自己的接口，可到「设置」页修改。'
        : '三步开始：\n\n'
              '① 到「设置」页填入 API Key（支持 DeepSeek / Kimi / OpenAI 等）\n\n'
              '② 到「简历」页添加你的简历\n\n'
              '③ 在招聘 App 截图岗位，并在生成页从相册一次选择一张或多张截图';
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
  Widget build(BuildContext context) {
    final pages = [
      const GeneratePage(),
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
        onTap: (i) => setState(() => _index = i),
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
            icon: Icon(CupertinoIcons.square_stack_3d_up),
            label: '模板',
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
