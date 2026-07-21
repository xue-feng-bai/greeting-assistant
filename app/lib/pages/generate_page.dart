import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../constants.dart';
import '../providers/history_provider.dart';
import '../providers/resume_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/template_provider.dart';
import '../services/llm_service.dart';
import '../services/ocr_service.dart';
import '../services/settings_service.dart';
import '../utils/prompt_builder.dart';

/// 首页 / 生成页：选图 → OCR → 编辑 JD → 选简历选风格 → 生成 → 结果卡片。
class GeneratePage extends StatefulWidget {
  const GeneratePage({super.key});

  @override
  State<GeneratePage> createState() => GeneratePageState();
}

class GeneratePageState extends State<GeneratePage> {
  final _jdController = TextEditingController();
  final _extraController = TextEditingController();
  final _picker = ImagePicker();

  String? _imagePath;
  bool _ocrRunning = false;
  String? _ocrHint;

  String _templateKey = 'builtin_0';
  int? _selectedResumeId; // null 表示跟随「最近使用」

  bool _generating = false;
  String? _result;
  String? _genError;
  String? _usedResumeName;
  String? _usedStyleName;

  /// 生成对话：system 为基础 prompt，后续 assistant/user 用于微调。
  List<Map<String, String>> _messages = [];

  @override
  void dispose() {
    _jdController.dispose();
    _extraController.dispose();
    super.dispose();
  }

  /// 供主框架调用：处理系统分享来的截图。
  void handleSharedImage(String path) {
    setState(() => _imagePath = path);
    _runOcr(path);
  }

  Future<void> _pickImage() async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      setState(() => _imagePath = picked.path);
      await _runOcr(picked.path);
    } catch (e) {
      _toast('选择图片失败：$e');
    }
  }

  Future<void> _runOcr(String path) async {
    setState(() {
      _ocrRunning = true;
      _ocrHint = null;
    });
    try {
      final text = await OcrService.instance.recognize(path);
      if (!mounted) return;
      setState(() {
        _ocrRunning = false;
        if (text.replaceAll(RegExp(r'\s+'), '').length < 10) {
          _ocrHint = '未识别到有效文字，请重新截图或手动粘贴 JD';
        } else {
          _jdController.text = text;
          _ocrHint = null;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ocrRunning = false;
        _ocrHint = 'OCR 识别失败（$e），请重新截图或手动粘贴 JD';
      });
    }
  }

  Future<void> _generate({String? tweakInstruction}) async {
    if (_generating) return;

    final settings = context.read<SettingsProvider>();
    if (!settings.hasApiKey) {
      _toast('请先到「设置」页配置 API Key');
      return;
    }
    final jd = _jdController.text.trim();
    if (jd.isEmpty) {
      _toast('请先识别或粘贴岗位 JD');
      return;
    }

    final resumes = context.read<ResumeProvider>();
    final resume = resumes.byId(_selectedResumeId) ?? resumes.defaultResume;
    if (resume == null) {
      _toast('请先到「简历」页添加一份简历');
      return;
    }

    final templates = context.read<TemplateProvider>();
    final style = templates.resolve(_templateKey);

    setState(() {
      _generating = true;
      _genError = null;
    });

    try {
      final apiKey = await SettingsService.instance.getApiKey() ?? '';
      String result;
      if (tweakInstruction == null) {
        // 首次生成 / 重新生成：重建对话
        final prompt = buildGreetingPrompt(
          styleContent: style.content,
          jd: jd,
          resume: resume.content,
          extra: _extraController.text,
        );
        _messages = [
          {'role': 'system', 'content': prompt},
        ];
        result = await _chat(settings, apiKey, _messages);
        _messages.add({'role': 'assistant', 'content': result});
      } else {
        if (_messages.isEmpty) return;
        _messages.add({
          'role': 'user',
          'content': '$tweakInstruction，直接输出修改后的打招呼语正文，不要解释',
        });
        result = await _chat(settings, apiKey, _messages);
        _messages.add({'role': 'assistant', 'content': result});
      }

      if (!mounted) return;
      setState(() {
        _result = result;
        _generating = false;
        _usedResumeName = resume.name;
        _usedStyleName = style.name;
      });
      // 记录最近使用的简历
      if (resume.id != null) resumes.markUsed(resume.id!);
      // 每次生成自动存历史
      await context.read<HistoryProvider>().add(
            jdSummary: summarizeJd(jd),
            resumeName: resume.name,
            styleName: tweakInstruction == null
                ? style.name
                : '${style.name}（$tweakInstruction）',
            result: result,
          );
    } on LlmException catch (e) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _genError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _genError = '生成失败：$e';
      });
    }
  }

  Future<String> _chat(SettingsProvider settings, String apiKey,
      List<Map<String, String>> messages) {
    return LlmService.instance.chat(
      baseUrl: settings.baseUrl,
      apiKey: apiKey,
      model: settings.model,
      messages: messages,
    );
  }

  /// 失败重试：直接重发当前对话（不追加新消息）。
  Future<void> _retryLast() async {
    if (_generating || _messages.isEmpty) return;
    final settings = context.read<SettingsProvider>();
    setState(() {
      _generating = true;
      _genError = null;
    });
    try {
      final apiKey = await SettingsService.instance.getApiKey() ?? '';
      final result = await _chat(settings, apiKey, _messages);
      _messages.add({'role': 'assistant', 'content': result});
      if (!mounted) return;
      setState(() {
        _result = result;
        _generating = false;
      });
      final resumes = context.read<ResumeProvider>();
      final resume =
          resumes.byId(_selectedResumeId) ?? resumes.defaultResume;
      final style = context.read<TemplateProvider>().resolve(_templateKey);
      await context.read<HistoryProvider>().add(
            jdSummary: summarizeJd(_jdController.text),
            resumeName: resume?.name ?? '未知简历',
            styleName: style.name,
            result: result,
          );
    } on LlmException catch (e) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _genError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _genError = '生成失败：$e';
      });
    }
  }

  Future<void> _copyResult() async {
    final text = _result;
    if (text == null) return;
    await Clipboard.setData(ClipboardData(text: text));
    _toast('已复制，去招聘 App 粘贴吧');
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final resumes = context.watch<ResumeProvider>();
    final templates = context.watch<TemplateProvider>();

    // 默认简历：未手动选择时跟随「最近使用」
    final effectiveResume =
        resumes.byId(_selectedResumeId) ?? resumes.defaultResume;

    return Scaffold(
      appBar: AppBar(title: const Text('打招呼助手')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!settings.hasApiKey && settings.loaded)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: const Icon(Icons.key_off_outlined),
                title: const Text('尚未配置 API Key'),
                subtitle: const Text('到「设置」页填写后才能生成'),
              ),
            ),
          Row(
            children: [
              FilledButton.tonalIcon(
                onPressed: _ocrRunning ? null : _pickImage,
                icon: const Icon(Icons.image_outlined),
                label: const Text('选择截图'),
              ),
              const SizedBox(width: 12),
              if (_imagePath != null)
                Expanded(
                  child: Text(
                    '已选择图片，可直接分享截图到本 App',
                    style: Theme.of(context).textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
          if (_ocrRunning)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Text('正在识别截图文字…'),
                ],
              ),
            ),
          if (_ocrHint != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _ocrHint!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _jdController,
            maxLines: 8,
            minLines: 4,
            decoration: const InputDecoration(
              labelText: '岗位 JD（识别结果可编辑，也可直接粘贴）',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: effectiveResume?.id,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: '使用简历',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final r in resumes.resumes)
                      DropdownMenuItem(
                        value: r.id,
                        child: Text(
                          r.id == resumes.lastUsedId
                              ? '${r.name}（最近）'
                              : r.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _selectedResumeId = v),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _templateKey,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: '风格模板',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (var i = 0; i < templates.builtinCount; i++)
                      DropdownMenuItem(
                        value: 'builtin_$i',
                        child: Text(templates.builtinName(i)),
                      ),
                    for (final t in templates.customs)
                      DropdownMenuItem(
                        value: 'custom_${t.id}',
                        child: Text(t.name),
                      ),
                  ],
                  onChanged: (v) =>
                      setState(() => _templateKey = v ?? 'builtin_0'),
                ),
              ),
            ],
          ),
          if (resumes.resumes.isEmpty && resumes.loaded)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '还没有简历，请到「简历」页添加',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _extraController,
            decoration: const InputDecoration(
              labelText: '补充要求（可选）',
              hintText: '如：重点突出我的管理经验',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: (_generating || !settings.hasApiKey)
                ? null
                : () => _generate(),
            icon: _generating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome),
            label: Text(_generating ? '生成中…' : '生成打招呼语'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
          if (_genError != null) ...[
            const SizedBox(height: 12),
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('生成失败：${_genError!}'),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _generating ? null : _retryLast,
                        child: const Text('重试'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (_result != null) ...[
            const SizedBox(height: 16),
            _ResultCard(
              result: _result!,
              resumeName: _usedResumeName ?? '',
              styleName: _usedStyleName ?? '',
              generating: _generating,
              onCopy: _copyResult,
              onRegenerate: () => _generate(),
              onTweak: (instruction) =>
                  _generate(tweakInstruction: instruction),
            ),
          ],
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

/// 生成结果卡片：复制 / 重新生成 / 快捷微调。
class _ResultCard extends StatelessWidget {
  final String result;
  final String resumeName;
  final String styleName;
  final bool generating;
  final VoidCallback onCopy;
  final VoidCallback onRegenerate;
  final ValueChanged<String> onTweak;

  const _ResultCard({
    required this.result,
    required this.resumeName,
    required this.styleName,
    required this.generating,
    required this.onCopy,
    required this.onRegenerate,
    required this.onTweak,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('生成结果', style: theme.textTheme.titleMedium),
                const Spacer(),
                Text(
                  '${result.length} 字',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '简历：$resumeName ｜ 风格：$styleName',
              style: theme.textTheme.bodySmall,
            ),
            const Divider(height: 20),
            SelectableText(result, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: onCopy,
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('复制'),
                ),
                OutlinedButton.icon(
                  onPressed: generating ? null : onRegenerate,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('重新生成'),
                ),
                for (final instruction in kTweakInstructions)
                  ActionChip(
                    label: Text(instruction),
                    onPressed:
                        generating ? null : () => onTweak(instruction),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
