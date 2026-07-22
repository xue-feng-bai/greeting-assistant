import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../services/settings_service.dart';
import '../ui/ios.dart';

/// 设置页：OpenAI 兼容接口配置 + iOS 截图导入说明。
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _baseUrlController = TextEditingController();
  final _apiKeyController = TextEditingController();
  final _modelController = TextEditingController();
  bool _obscureKey = true;
  bool _initialized = false;

  /// Key 来自编译期内置（用户未手动保存）时：不回显明文，hint 显示已内置状态。
  bool _keyIsBuiltin = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _initializeForm(context.read<SettingsProvider>());
  }

  /// SettingsProvider 是异步加载的；必须等它完成后再填表单，
  /// 否则首帧的 DeepSeek 兜底值会覆盖稍后读到的编译期配置。
  void _initializeForm(SettingsProvider settings) {
    if (_initialized || !settings.loaded) return;
    _initialized = true;
    _baseUrlController.text = settings.baseUrl;
    _modelController.text = settings.model;
    final svc = SettingsService.instance;
    svc.hasUserApiKey().then((hasUser) async {
      if (!mounted) return;
      if (hasUser) {
        // 本地 App，回显用户自己保存的 Key 方便修改
        final key = await svc.getApiKey();
        if (mounted && key != null) {
          setState(() => _apiKeyController.text = key);
        }
      } else if (svc.hasBuiltinApiKey) {
        // 编译期内置 Key：不明文回显，只提示已内置
        setState(() => _keyIsBuiltin = true);
      }
    });
  }

  @override
  void dispose() {
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    _modelController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final settings = context.read<SettingsProvider>();
    await settings.save(
      baseUrl: _baseUrlController.text,
      model: _modelController.text,
      apiKey: _apiKeyController.text,
    );
    if (!mounted) return;
    showIosToast(context, '已保存');
  }

  Future<void> _test() async {
    final settings = context.read<SettingsProvider>();
    // 先用当前输入保存，再测试，保证测试的就是用户看到的配置
    await settings.save(
      baseUrl: _baseUrlController.text,
      model: _modelController.text,
      apiKey: _apiKeyController.text,
    );
    await settings.testConnection(apiKeyOverride: _apiKeyController.text);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    _initializeForm(settings);
    final testStatus = settings.testStatus;

    return IosPage(
      title: '设置',
      children: [
        IosGroup(
          header: 'LLM 接口配置（OpenAI 兼容）',
          footer:
              '支持 DeepSeek / Kimi / 通义 / OpenAI 等兼容 /chat/completions 接口的服务商，Key 只保存在本机安全区。',
          children: [
            IosFieldRow(
              label: 'Base URL',
              controller: _baseUrlController,
              hint: 'https://api.deepseek.com/v1',
              keyboardType: TextInputType.url,
            ),
            IosFieldRow(
              label: 'API Key',
              controller: _apiKeyController,
              hint: _keyIsBuiltin ? '已内置，输入则以你输入的为准' : '必填',
              obscure: _obscureKey,
              suffix: GestureDetector(
                onTap: () => setState(() => _obscureKey = !_obscureKey),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    _obscureKey ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
                    size: 20,
                    color: Ios.label3(context),
                  ),
                ),
              ),
            ),
            IosFieldRow(
              label: '模型名称',
              controller: _modelController,
              hint: 'deepseek-chat',
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: IosButton(
                label: testStatus == '' ? '测试中' : '测试连接',
                icon: testStatus == ''
                    ? null
                    : CupertinoIcons.antenna_radiowaves_left_right,
                loading: testStatus == '',
                style: IosButtonStyle.tinted,
                onPressed: testStatus == '' ? null : _test,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: IosButton(
                label: '保存',
                style: IosButtonStyle.filled,
                onPressed: _save,
              ),
            ),
          ],
        ),
        if (testStatus == 'ok') ...[
          const SizedBox(height: 12),
          IosGroup(
            children: [
              IosRow(
                leading: Icon(
                  CupertinoIcons.checkmark_circle_fill,
                  color: Ios.green(context),
                  size: 22,
                ),
                title: '连接成功，可以开始生成',
              ),
            ],
          ),
        ] else if (testStatus != null && testStatus.isNotEmpty) ...[
          const SizedBox(height: 12),
          IosGroup(
            children: [
              IosRow(
                leading: Icon(
                  CupertinoIcons.xmark_circle_fill,
                  color: Ios.red(context),
                  size: 22,
                ),
                title: '连接失败',
                subtitle: testStatus,
              ),
            ],
          ),
        ],
        const SizedBox(height: 24),
          IosGroup(
          header: 'iPhone 截图导入',
          footer:
              '在招聘 App 截图后，请回到「生成」页，从相册一次选择一张或多张截图。应用会按顺序合并识别内容。',
          children: [
            IosRow(
              leading: Icon(
                CupertinoIcons.photo_on_rectangle,
                color: Ios.accent(context),
                size: 22,
              ),
              title: '从相册选择多张截图',
              subtitle: '最多一次选择 10 张，自动按顺序进行离线 OCR',
            ),
          ],
        ),
      ],
    );
  }
}
