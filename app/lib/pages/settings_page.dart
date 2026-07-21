import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../services/floating_ball_channel.dart';
import '../services/settings_service.dart';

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

  /// 悬浮球开关显示状态（持久化开关 + 服务实际运行状态同步）。
  bool _floatingBallOn = false;
  bool _floatingBallBusy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final settings = context.read<SettingsProvider>();
    _baseUrlController.text = settings.baseUrl;
    _modelController.text = settings.model;
    // 本地 App，直接回显已保存的 Key 方便修改
    SettingsService.instance.getApiKey().then((key) {
      if (mounted && key != null) _apiKeyController.text = key;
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
          _toast('悬浮球已开启，去招聘 App 点击小球即可截屏');
        }
      } else {
        if (mounted) _toast('已取消截屏授权，悬浮球未开启');
      }
    } on PlatformException catch (e) {
      if (mounted) _toast('开启失败：${e.message ?? e.code}');
    } finally {
      if (mounted) setState(() => _floatingBallBusy = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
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
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('已保存')));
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
    final testStatus = settings.testStatus;

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('LLM 接口配置（OpenAI 兼容）',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '支持 DeepSeek / Kimi / 通义 / OpenAI 等兼容 /chat/completions 接口的服务商，Key 只保存在本机安全区。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _baseUrlController,
            decoration: const InputDecoration(
              labelText: 'API Base URL',
              hintText: 'https://api.deepseek.com/v1',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.url,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _apiKeyController,
            obscureText: _obscureKey,
            decoration: InputDecoration(
              labelText: 'API Key',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                    _obscureKey ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _obscureKey = !_obscureKey),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _modelController,
            decoration: const InputDecoration(
              labelText: '模型名称',
              hintText: 'deepseek-chat',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: testStatus == '' ? null : _test,
                  icon: testStatus == ''
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_tethering),
                  label: Text(testStatus == '' ? '测试中…' : '测试连接'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('保存'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (testStatus == 'ok')
            const Card(
              color: Color(0xFFE7F6E7),
              child: ListTile(
                leading: Icon(Icons.check_circle, color: Colors.green),
                title: Text('✅ 连接成功，可以开始生成'),
              ),
            )
          else if (testStatus != null && testStatus.isNotEmpty)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: const Icon(Icons.error_outline),
                title: const Text('连接失败'),
                subtitle: Text(testStatus),
              ),
            ),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 8),
          Text('悬浮球（Android）',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '开启后屏幕上会出现一个可拖动的悬浮球。在招聘 App 浏览岗位时点击小球即可自动截屏并识别 JD，无需手动截图分享。'
            '需要授予「显示在其他应用上层」权限，且每次 App 会话需授权一次截屏（系统限制）。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('开启悬浮球'),
            subtitle: Text(
              _floatingBallOn ? '运行中，点击小球截屏' : '已关闭',
            ),
            value: _floatingBallOn,
            onChanged: _floatingBallBusy ? null : _toggleFloatingBall,
          ),
        ],
      ),
    );
  }
}
