import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../services/diagnostic_logger.dart';
import '../services/floating_ball_channel.dart';
import '../services/settings_service.dart';
import '../ui/ios.dart';

/// 设置页：OpenAI 兼容接口配置（Base URL + API Key + 模型）+ 测试连接 + 悬浮球开关。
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

  /// 悬浮球开关显示状态（持久化开关 + 服务实际运行状态同步）。
  bool _floatingBallOn = false;
  bool _floatingBallBusy = false;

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
    _syncFloatingBallState();
  }

  /// 同步悬浮球开关：以服务实际运行状态为准（可能被通知栏动作关闭）。
  Future<void> _syncFloatingBallState() async {
    final svc = SettingsService.instance;
    final enabled = await svc.isFloatingBallEnabled();
    var running = false;
    try {
      running = await FloatingBallChannel.instance.isRunning();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _floatingBallOn = enabled && running);
    if (enabled && !running) {
      // 服务已不在（如被通知栏关闭），纠正持久化状态
      await svc.setFloatingBallEnabled(false);
    }
  }

  Future<void> _toggleFloatingBall(bool turnOn) async {
    if (_floatingBallBusy) return;
    setState(() => _floatingBallBusy = true);
    final channel = FloatingBallChannel.instance;
    final svc = SettingsService.instance;
    DiagnosticLogger.instance.info('settings.floating_ball.toggle', {
      'turn_on': turnOn,
    });
    try {
      if (!turnOn) {
        await channel.stop();
        await svc.setFloatingBallEnabled(false);
        if (mounted) setState(() => _floatingBallOn = false);
        return;
      }
      // 开启：先检查悬浮窗权限
      var hasOverlay = false;
      try {
        hasOverlay = await channel.checkOverlayPermission();
      } catch (_) {}
      if (!hasOverlay) {
        if (mounted) {
          _toast('需要先授予「显示在其他应用上层」权限，即将跳转系统设置，授权后请回来重新打开开关');
        }
        await channel.requestOverlayPermission();
        return;
      }
      // 再弹系统截屏授权（MediaProjection，系统限制每次会话需授权一次）
      final started = await channel.start();
      if (started) {
        await svc.setFloatingBallEnabled(true);
        if (mounted) {
          setState(() => _floatingBallOn = true);
          _toast('悬浮球已开启，点击小球可选截屏或长截屏');
        }
      } else {
        if (mounted) _toast('已取消截屏授权，悬浮球未开启');
      }
    } on PlatformException catch (e, stack) {
      DiagnosticLogger.instance.error(
        'settings.floating_ball.toggle_failure',
        fields: {'turn_on': turnOn, 'platform_code': e.code},
        error: e.message,
        stackTrace: stack,
      );
      if (mounted) _toast('开启失败：${e.message ?? e.code}');
    } finally {
      if (mounted) setState(() => _floatingBallBusy = false);
    }
  }

  void _toast(String message) {
    showIosToast(context, message);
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
          header: '悬浮球（Android）',
          footer:
              '开启后屏幕上会出现一个可拖动的悬浮球。点击可选「截当前屏」或「长截屏」；长截屏时正常向下滑动岗位页，再点红色「完成」，就会自动回到本 App 识别。'
              '需要授予「显示在其他应用上层」权限；每次开启需确认一次截屏授权（系统要求）。',
          children: [
            IosRow(
              title: '开启悬浮球',
              subtitle: _floatingBallOn ? '运行中，点击小球选择截屏方式' : '已关闭',
              trailing: CupertinoSwitch(
                value: _floatingBallOn,
                activeTrackColor: Ios.green(context),
                onChanged: _floatingBallBusy ? null : _toggleFloatingBall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        IosGroup(
          header: '诊断日志',
          footer: '日志保存在 App 私有目录，可通过 USB 调试读取；自动轮转，最多约 12 MB。',
          children: [
            IosRow(
              leading: Icon(
                CupertinoIcons.doc_text_search,
                color: Ios.accent(context),
                size: 22,
              ),
              title: '详细日志已开启',
              subtitle: '记录流程、耗时、状态码与错误堆栈；不记录 API Key、简历/JD 原文或生成正文。',
            ),
          ],
        ),
      ],
    );
  }
}
