import 'package:flutter/cupertino.dart';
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
import '../ui/ios.dart';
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

  /// 生成对话：user 为基础 prompt，后续 assistant/user 用于微调。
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
        _messages = buildInitialGreetingMessages(prompt);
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

  Future<String> _chat(
    SettingsProvider settings,
    String apiKey,
    List<Map<String, String>> messages,
  ) {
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
      final resume = resumes.byId(_selectedResumeId) ?? resumes.defaultResume;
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
    showIosToast(context, message);
  }

  /// 选择简历（iOS ActionSheet）。
  Future<void> _pickResume() async {
    final resumes = context.read<ResumeProvider>();
    if (resumes.resumes.isEmpty) {
      _toast('请先到「简历」页添加一份简历');
      return;
    }
    final value = await showIosActionSheet<int?>(
      context,
      title: '使用简历',
      actions: [
        for (final r in resumes.resumes)
          IosSheetAction(
            value: r.id,
            label: r.id == resumes.lastUsedId ? '${r.name}（最近）' : r.name,
          ),
      ],
    );
    if (value != null) setState(() => _selectedResumeId = value);
  }

  /// 选择风格模板（iOS ActionSheet）。
  Future<void> _pickTemplate() async {
    final templates = context.read<TemplateProvider>();
    final value = await showIosActionSheet<String>(
      context,
      title: '风格模板',
      actions: [
        for (var i = 0; i < templates.builtinCount; i++)
          IosSheetAction(value: 'builtin_$i', label: templates.builtinName(i)),
        for (final t in templates.customs)
          IosSheetAction(value: 'custom_${t.id}', label: t.name),
      ],
    );
    if (value != null) setState(() => _templateKey = value);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final resumes = context.watch<ResumeProvider>();
    final templates = context.watch<TemplateProvider>();

    // 默认简历：未手动选择时跟随「最近使用」
    final effectiveResume =
        resumes.byId(_selectedResumeId) ?? resumes.defaultResume;
    final effectiveTemplate = templates.resolve(_templateKey);

    return IosPage(
      title: '打招呼助手',
      children: [
        if (!settings.hasApiKey && settings.loaded) ...[
          IosGroup(
            children: [
              IosRow(
                leading: Icon(
                  CupertinoIcons.exclamationmark_triangle_fill,
                  color: Ios.orange(context),
                  size: 22,
                ),
                title: '尚未配置 API Key',
                subtitle: '到「设置」页填写后才能生成',
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        IosButton(
          label: '选择截图',
          icon: CupertinoIcons.photo,
          style: IosButtonStyle.tinted,
          onPressed: _ocrRunning ? null : _pickImage,
        ),
        if (_imagePath != null) ...[
          const SizedBox(height: 8),
          Text('已选择图片，可直接分享截图到本 App', style: Ios.footnote(context)),
        ],
        if (_ocrRunning)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                CupertinoActivityIndicator(radius: 9),
                SizedBox(width: 10),
                Text('正在识别截图文字…'),
              ],
            ),
          ),
        if (_ocrHint != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _ocrHint!,
              style: Ios.footnote(context).copyWith(color: Ios.red(context)),
            ),
          ),
        const SizedBox(height: 12),
        IosTextField(
          controller: _jdController,
          maxLines: 8,
          minLines: 4,
          hint: '岗位 JD（识别结果可编辑，也可直接粘贴）',
        ),
        const SizedBox(height: 12),
        IosGroup(
          children: [
            IosRow(
              title: '使用简历',
              onTap: _pickResume,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      effectiveResume?.name ?? '未选择',
                      style: Ios.body(
                        context,
                      ).copyWith(color: Ios.label2(context)),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    CupertinoIcons.chevron_up_chevron_down,
                    size: 14,
                    color: Ios.label3(context),
                  ),
                ],
              ),
            ),
            IosRow(
              title: '风格模板',
              onTap: _pickTemplate,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      effectiveTemplate.name,
                      style: Ios.body(
                        context,
                      ).copyWith(color: Ios.label2(context)),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    CupertinoIcons.chevron_up_chevron_down,
                    size: 14,
                    color: Ios.label3(context),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (resumes.resumes.isEmpty && resumes.loaded)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '还没有简历，请到「简历」页添加',
              style: Ios.footnote(context).copyWith(color: Ios.red(context)),
            ),
          ),
        const SizedBox(height: 12),
        IosTextField(
          controller: _extraController,
          hint: '补充要求（可选），如：重点突出我的管理经验',
        ),
        const SizedBox(height: 16),
        IosButton(
          label: _generating ? '生成中' : '生成打招呼语',
          icon: _generating ? null : CupertinoIcons.sparkles,
          loading: _generating,
          onPressed: (_generating || !settings.hasApiKey)
              ? null
              : () => _generate(),
        ),
        if (_genError != null) ...[
          const SizedBox(height: 12),
          IosGroup(
            children: [
              IosRow(
                leading: Icon(
                  CupertinoIcons.exclamationmark_circle_fill,
                  color: Ios.red(context),
                  size: 22,
                ),
                title: '生成失败',
                subtitle: _genError!,
              ),
              IosRow(
                title: '重试',
                titleColor: Ios.accent(context),
                onTap: _generating ? null : _retryLast,
              ),
            ],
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
            onTweak: (instruction) => _generate(tweakInstruction: instruction),
          ),
        ],
      ],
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
    return IosGroup(
      header: '生成结果',
      children: [
        IosRow(
          title: '简历：$resumeName',
          subtitle: '风格：$styleName',
          trailing: Text('${result.length} 字', style: Ios.footnote(context)),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SelectableText(result, style: Ios.body(context)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              IosChip(label: '复制', onPressed: onCopy),
              IosChip(
                label: '重新生成',
                onPressed: generating ? null : onRegenerate,
              ),
              for (final instruction in kTweakInstructions)
                IosChip(
                  label: instruction,
                  onPressed: generating ? null : () => onTweak(instruction),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
