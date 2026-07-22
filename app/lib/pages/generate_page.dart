import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../constants.dart';
import '../providers/history_provider.dart';
import '../providers/resume_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/system_prompt_provider.dart';
import '../services/diagnostic_logger.dart';
import '../services/llm_service.dart';
import '../services/ocr_service.dart';
import '../services/settings_service.dart';
import '../ui/ios.dart';
import '../utils/history_summary.dart';
import '../utils/prompt_builder.dart';

/// 首页 / 生成页：选图 → OCR → 编辑 JD → 选简历和系统提示词 → 生成。
class GeneratePage extends StatefulWidget {
  const GeneratePage({super.key});

  @override
  State<GeneratePage> createState() => GeneratePageState();
}

class GeneratePageState extends State<GeneratePage> {
  final _jdController = TextEditingController();
  final _extraController = TextEditingController();
  final _picker = ImagePicker();

  List<String> _imagePaths = [];
  int _captureFrameCount = 0;
  bool _ocrRunning = false;
  String? _ocrHint;
  bool _ocrHintIsSuccess = false;

  String _systemPromptKey = 'builtin_0';
  int? _selectedResumeId; // null 表示跟随「最近使用」

  bool _generating = false;
  bool _cancelRequested = false;
  int _generationElapsedSeconds = 0;
  Timer? _generationTimer;
  CancelToken? _generationCancelToken;
  String? _activeGenerationTraceId;
  List<String> _results = [];
  String? _genError;
  String? _usedResumeName;
  String? _usedSystemPromptName;

  /// 生成对话：user 为基础 prompt，后续 assistant/user 用于微调。
  List<Map<String, String>> _messages = [];

  @override
  void initState() {
    super.initState();
    SettingsService.instance.getSelectedSystemPromptKey().then((key) {
      if (mounted) setState(() => _systemPromptKey = key);
    });
  }

  @override
  void dispose() {
    _generationTimer?.cancel();
    _generationCancelToken?.cancel('page_disposed');
    _jdController.dispose();
    _extraController.dispose();
    super.dispose();
  }

  void _startGenerationProgress(String traceId) {
    _generationTimer?.cancel();
    _generationCancelToken = CancelToken();
    _activeGenerationTraceId = traceId;
    _generationElapsedSeconds = 0;
    _cancelRequested = false;
    setState(() {
      _generating = true;
      _genError = null;
    });
    final startedAt = DateTime.now();
    _generationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_generating) return;
      setState(() {
        _generationElapsedSeconds = DateTime.now()
            .difference(startedAt)
            .inSeconds;
      });
    });
  }

  void _stopGenerationProgress() {
    _generationTimer?.cancel();
    _generationTimer = null;
    _generationCancelToken = null;
    _activeGenerationTraceId = null;
    _cancelRequested = false;
  }

  void _cancelGeneration() {
    final cancelToken = _generationCancelToken;
    if (!_generating || _cancelRequested || cancelToken == null) return;
    DiagnosticLogger.instance.info('generation.cancel_requested', {
      'trace_id': _activeGenerationTraceId,
      'elapsed_seconds': _generationElapsedSeconds,
    });
    setState(() => _cancelRequested = true);
    cancelToken.cancel('user_cancelled');
  }

  /// 供主框架调用：处理系统分享或悬浮球传来的一张/多张截图。
  void handleSharedImages(List<String> paths) {
    if (paths.isEmpty) return;
    DiagnosticLogger.instance.info('capture.images.received', {
      'source': 'share_or_floating_ball',
      'frame_count': paths.length,
    });
    setState(() {
      _imagePaths = paths;
      _captureFrameCount = paths.length;
    });
    _runOcr(paths);
  }

  Future<void> _pickImage() async {
    final traceId = DiagnosticLogger.instance.nextId('image-pick');
    DiagnosticLogger.instance.info('image_picker.open', {'trace_id': traceId});
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null) {
        DiagnosticLogger.instance.info('image_picker.cancel', {
          'trace_id': traceId,
        });
        return;
      }
      DiagnosticLogger.instance.info('image_picker.success', {
        'trace_id': traceId,
        'frame_count': 1,
      });
      setState(() {
        _imagePaths = [picked.path];
        _captureFrameCount = 1;
      });
      await _runOcr([picked.path]);
    } catch (e, stack) {
      DiagnosticLogger.instance.error(
        'image_picker.failure',
        fields: {'trace_id': traceId},
        error: e,
        stackTrace: stack,
      );
      _toast('选择图片失败：$e');
    }
  }

  Future<void> _runOcr(List<String> paths) async {
    final traceId = DiagnosticLogger.instance.nextId('ocr');
    final stopwatch = Stopwatch()..start();
    setState(() {
      _ocrRunning = true;
      _ocrHint = null;
      _ocrHintIsSuccess = false;
    });
    try {
      final text = await OcrService.instance.recognizeMany(
        paths,
        traceId: traceId,
      );
      if (!mounted) return;
      setState(() {
        _ocrRunning = false;
        if (text.replaceAll(RegExp(r'\s+'), '').length < 10) {
          DiagnosticLogger.instance.warning('ocr.result.too_short', {
            'trace_id': traceId,
            'elapsed_ms': stopwatch.elapsedMilliseconds,
            'recognized_chars': text.length,
          });
          _ocrHint = '未识别到有效文字，请重新截图或手动粘贴 JD';
        } else {
          _jdController.text = text;
          _ocrHint = paths.length > 1
              ? '长截图识别完成，已合并 ${paths.length} 屏内容'
              : null;
          _ocrHintIsSuccess = paths.length > 1;
          DiagnosticLogger.instance.info('ocr.workflow.completed', {
            'trace_id': traceId,
            'elapsed_ms': stopwatch.elapsedMilliseconds,
            'frame_count': paths.length,
            'recognized_chars': text.length,
          });
        }
      });
    } catch (e, stack) {
      DiagnosticLogger.instance.error(
        'ocr.workflow.failure',
        fields: {
          'trace_id': traceId,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
          'frame_count': paths.length,
        },
        error: e,
        stackTrace: stack,
      );
      if (!mounted) return;
      setState(() {
        _ocrRunning = false;
        _ocrHint = 'OCR 识别失败（$e），请重新截图或手动粘贴 JD';
        _ocrHintIsSuccess = false;
      });
    }
  }

  Future<void> _generate({String? tweakInstruction}) async {
    if (_generating) return;

    final logger = DiagnosticLogger.instance;
    final traceId = logger.nextId('generation');
    final stopwatch = Stopwatch()..start();
    logger.info('generation.requested', {
      'trace_id': traceId,
      'is_tweak': tweakInstruction != null,
      'has_existing_messages': _messages.isNotEmpty,
    });

    final settings = context.read<SettingsProvider>();
    if (!settings.hasApiKey) {
      logger.warning('generation.rejected', {
        'trace_id': traceId,
        'reason': 'missing_api_key',
      });
      _toast('请先到「设置」页配置 API Key');
      return;
    }
    final jd = _jdController.text.trim();
    if (jd.isEmpty) {
      logger.warning('generation.rejected', {
        'trace_id': traceId,
        'reason': 'empty_jd',
      });
      _toast('请先识别或粘贴岗位 JD');
      return;
    }

    final resumes = context.read<ResumeProvider>();
    final resume = resumes.byId(_selectedResumeId) ?? resumes.defaultResume;
    if (resume == null) {
      logger.warning('generation.rejected', {
        'trace_id': traceId,
        'reason': 'missing_resume',
      });
      _toast('请先到「简历」页添加一份简历');
      return;
    }

    final systemPrompt = context.read<SystemPromptProvider>().resolve(
      _systemPromptKey,
    );
    logger.info('generation.start', {
      'trace_id': traceId,
      'jd_chars': jd.length,
      'resume_id': resume.id,
      'resume_chars': resume.content.length,
      'prompt_key': systemPrompt.key,
      'prompt_chars': systemPrompt.content.length,
      'extra_chars': _extraController.text.trim().length,
      'model': settings.model,
    });

    _startGenerationProgress(traceId);
    final cancelToken = _generationCancelToken!;

    try {
      final apiKey = await SettingsService.instance.getApiKey() ?? '';
      List<String> variants;
      if (tweakInstruction == null) {
        // 首次生成 / 重新生成：重建对话
        final prompt = buildGreetingPrompt(
          jd: jd,
          resume: resume.content,
          extra: _extraController.text,
        );
        _messages = buildInitialGreetingMessages(
          systemPrompt: systemPrompt.content,
          userPrompt: prompt,
        );
        variants = await _requestVariants(
          settings,
          apiKey,
          traceId,
          cancelToken,
        );
      } else {
        if (_messages.isEmpty) {
          _stopGenerationProgress();
          setState(() => _generating = false);
          return;
        }
        _messages.add({
          'role': 'user',
          'content':
              '$tweakInstruction。请仍然输出两个明显不同的版本，严格使用两个 <variant>...</variant>，不要解释。',
        });
        variants = await _requestVariants(
          settings,
          apiKey,
          traceId,
          cancelToken,
        );
      }

      if (!mounted) return;
      _stopGenerationProgress();
      setState(() {
        _results = variants;
        _generating = false;
        _usedResumeName = resume.name;
        _usedSystemPromptName = systemPrompt.name;
      });
      logger.info('generation.success', {
        'trace_id': traceId,
        'elapsed_ms': stopwatch.elapsedMilliseconds,
        'variant_count': variants.length,
        'variant_char_counts': variants.map((item) => item.length).toList(),
      });
      // 记录最近使用的简历
      if (resume.id != null) resumes.markUsed(resume.id!);
      // 每次生成自动存历史
      await _saveHistoryAndSummarize(
        settings: settings,
        apiKey: apiKey,
        jd: jd,
        resumeName: resume.name,
        promptName: tweakInstruction == null
            ? systemPrompt.name
            : '${systemPrompt.name}（$tweakInstruction）',
        variants: variants,
        traceId: traceId,
      );
    } on LlmCancelledException catch (e) {
      logger.info('generation.cancelled', {
        'trace_id': traceId,
        'request_id': e.requestId,
        'elapsed_ms': stopwatch.elapsedMilliseconds,
      });
      _stopGenerationProgress();
      if (!mounted) return;
      setState(() => _generating = false);
      _toast('已取消本次生成');
    } on LlmException catch (e) {
      logger.error(
        'generation.llm_failure',
        fields: {
          'trace_id': traceId,
          'request_id': e.requestId,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
        },
        error: 'llm_exception',
      );
      _stopGenerationProgress();
      if (!mounted) return;
      setState(() {
        _generating = false;
        _genError = e.diagnosticMessage;
      });
    } catch (e, stack) {
      logger.error(
        'generation.unexpected_failure',
        fields: {
          'trace_id': traceId,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
        },
        error: e,
        stackTrace: stack,
      );
      _stopGenerationProgress();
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
    String traceId,
    CancelToken cancelToken,
  ) {
    return LlmService.instance.chat(
      baseUrl: settings.baseUrl,
      apiKey: apiKey,
      model: settings.model,
      messages: messages,
      purpose: 'greeting_generation',
      traceId: traceId,
      cancelToken: cancelToken,
    );
  }

  /// 要求模型一次返回两版；如果模型未遵守格式，自动补请第二版。
  Future<List<String>> _requestVariants(
    SettingsProvider settings,
    String apiKey,
    String traceId,
    CancelToken cancelToken,
  ) async {
    final raw = await _chat(settings, apiKey, _messages, traceId, cancelToken);
    _messages.add({'role': 'assistant', 'content': raw});
    final firstPass = parseGreetingVariants(raw);
    DiagnosticLogger.instance.info('generation.variants.parsed', {
      'trace_id': traceId,
      'pass': 1,
      'parsed_count': firstPass.length,
      'raw_chars': raw.length,
    });
    if (firstPass.length >= 2) return firstPass.take(2).toList();

    _messages.add({
      'role': 'user',
      'content': '请再补充一个与上一版角度明显不同的打招呼语，只输出 <variant>正文</variant>。',
    });
    DiagnosticLogger.instance.warning('generation.variant_fallback.requested', {
      'trace_id': traceId,
      'first_pass_count': firstPass.length,
    });
    final fallbackRaw = await _chat(
      settings,
      apiKey,
      _messages,
      traceId,
      cancelToken,
    );
    _messages.add({'role': 'assistant', 'content': fallbackRaw});
    final fallback = parseGreetingVariants(fallbackRaw);
    return [
      if (firstPass.isNotEmpty) firstPass.first,
      if (fallback.isNotEmpty) fallback.first else fallbackRaw.trim(),
    ].where((item) => item.isNotEmpty).take(2).toList();
  }

  /// 失败重试：直接重发当前对话（不追加新消息）。
  Future<void> _retryLast() async {
    if (_generating || _messages.isEmpty) return;
    final settings = context.read<SettingsProvider>();
    final traceId = DiagnosticLogger.instance.nextId('retry');
    final stopwatch = Stopwatch()..start();
    DiagnosticLogger.instance.info('generation.retry.start', {
      'trace_id': traceId,
      'message_count': _messages.length,
    });
    _startGenerationProgress(traceId);
    final cancelToken = _generationCancelToken!;
    try {
      final apiKey = await SettingsService.instance.getApiKey() ?? '';
      final variants = await _requestVariants(
        settings,
        apiKey,
        traceId,
        cancelToken,
      );
      if (!mounted) return;
      _stopGenerationProgress();
      setState(() {
        _results = variants;
        _generating = false;
      });
      final resumes = context.read<ResumeProvider>();
      final resume = resumes.byId(_selectedResumeId) ?? resumes.defaultResume;
      final prompt = context.read<SystemPromptProvider>().resolve(
        _systemPromptKey,
      );
      await _saveHistoryAndSummarize(
        settings: settings,
        apiKey: apiKey,
        jd: _jdController.text,
        resumeName: resume?.name ?? '未知简历',
        promptName: prompt.name,
        variants: variants,
        traceId: traceId,
      );
      DiagnosticLogger.instance.info('generation.retry.success', {
        'trace_id': traceId,
        'elapsed_ms': stopwatch.elapsedMilliseconds,
        'variant_count': variants.length,
      });
    } on LlmCancelledException catch (e) {
      DiagnosticLogger.instance.info('generation.retry.cancelled', {
        'trace_id': traceId,
        'request_id': e.requestId,
        'elapsed_ms': stopwatch.elapsedMilliseconds,
      });
      _stopGenerationProgress();
      if (!mounted) return;
      setState(() => _generating = false);
      _toast('已取消本次生成');
    } on LlmException catch (e) {
      DiagnosticLogger.instance.error(
        'generation.retry.llm_failure',
        fields: {
          'trace_id': traceId,
          'request_id': e.requestId,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
        },
        error: 'llm_exception',
      );
      _stopGenerationProgress();
      if (!mounted) return;
      setState(() {
        _generating = false;
        _genError = e.diagnosticMessage;
      });
    } catch (e, stack) {
      DiagnosticLogger.instance.error(
        'generation.retry.unexpected_failure',
        fields: {
          'trace_id': traceId,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
        },
        error: e,
        stackTrace: stack,
      );
      _stopGenerationProgress();
      if (!mounted) return;
      setState(() {
        _generating = false;
        _genError = '生成失败：$e';
      });
    }
  }

  Future<void> _saveHistoryAndSummarize({
    required SettingsProvider settings,
    required String apiKey,
    required String jd,
    required String resumeName,
    required String promptName,
    required List<String> variants,
    required String traceId,
  }) async {
    final history = context.read<HistoryProvider>();
    final id = await history.add(
      jdSummary: summarizeJd(jd),
      resumeName: resumeName,
      promptName: promptName,
      result: formatGreetingVariants(variants),
    );
    DiagnosticLogger.instance.info('history.record.created', {
      'trace_id': traceId,
      'history_id': id,
      'variant_count': variants.length,
      'result_chars': formatGreetingVariants(variants).length,
    });
    unawaited(
      _summarizeHistory(
        history: history,
        id: id,
        jd: jd,
        baseUrl: settings.baseUrl,
        apiKey: apiKey,
        model: settings.model,
        traceId: traceId,
      ),
    );
  }

  Future<void> _summarizeHistory({
    required HistoryProvider history,
    required int id,
    required String jd,
    required String baseUrl,
    required String apiKey,
    required String model,
    required String traceId,
  }) async {
    final stopwatch = Stopwatch()..start();
    DiagnosticLogger.instance.info('history.summary.start', {
      'trace_id': traceId,
      'history_id': id,
      'jd_chars': jd.length,
    });
    try {
      final raw = await LlmService.instance.chat(
        baseUrl: baseUrl,
        apiKey: apiKey,
        model: model,
        messages: buildHistorySummaryMessages(jd),
        temperature: 0.1,
        purpose: 'history_metadata_extraction',
        traceId: traceId,
      );
      final metadata = parseJobMetadata(raw);
      if (metadata == null) {
        DiagnosticLogger.instance.warning('history.summary.parse_failure', {
          'trace_id': traceId,
          'history_id': id,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
          'response_chars': raw.length,
        });
        await history.markSummaryFailed(id);
        return;
      }
      await history.updateMetadata(
        id,
        jobTitle: metadata.jobTitle,
        jobSummary: metadata.jobSummary,
        companyName: metadata.companyName,
        recruiterName: metadata.recruiterName,
      );
      DiagnosticLogger.instance.info('history.summary.success', {
        'trace_id': traceId,
        'history_id': id,
        'elapsed_ms': stopwatch.elapsedMilliseconds,
        'has_job_title': metadata.jobTitle != null,
        'has_job_summary': metadata.jobSummary != null,
        'has_company': metadata.companyName != null,
        'has_recruiter': metadata.recruiterName != null,
      });
    } catch (e, stack) {
      DiagnosticLogger.instance.error(
        'history.summary.failure',
        fields: {
          'trace_id': traceId,
          'history_id': id,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
        },
        error: e,
        stackTrace: stack,
      );
      await history.markSummaryFailed(id);
    }
  }

  Future<void> _copyResult(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    _toast('已复制，去招聘 App 粘贴吧');
  }

  void _toast(String message) {
    if (!mounted) return;
    showIosToast(context, message);
  }

  /// 选择简历：使用可滚动、带安全区的专用面板，避免长名称和多条记录遮挡。
  Future<void> _pickResume() async {
    final resumes = context.read<ResumeProvider>();
    if (resumes.resumes.isEmpty) {
      _toast('请先到「简历」页添加一份简历');
      return;
    }
    final effectiveId =
        (resumes.byId(_selectedResumeId) ?? resumes.defaultResume)?.id;
    final value = await showIosSelectionSheet<int>(
      context,
      title: '使用简历',
      selectedValue: effectiveId,
      options: [
        for (final r in resumes.resumes)
          IosSelectionOption(
            value: r.id!,
            label: r.name,
            detail: r.id == resumes.lastUsedId ? '最近使用' : null,
          ),
      ],
    );
    if (value != null) setState(() => _selectedResumeId = value);
  }

  /// 选择系统提示词；选中后持久化，后续默认继续使用。
  Future<void> _pickSystemPrompt() async {
    final prompts = context.read<SystemPromptProvider>();
    final value = await showIosSelectionSheet<String>(
      context,
      title: '系统提示词',
      selectedValue: prompts.resolve(_systemPromptKey).key,
      options: [
        for (var i = 0; i < prompts.builtinCount; i++)
          IosSelectionOption(
            value: 'builtin_$i',
            label: prompts.builtinName(i),
            detail: '内置提示词',
          ),
        for (final prompt in prompts.customs)
          IosSelectionOption(
            value: 'custom_${prompt.id}',
            label: prompt.name,
            detail: '自定义提示词',
          ),
      ],
    );
    if (value == null) return;
    await SettingsService.instance.setSelectedSystemPromptKey(value);
    if (mounted) setState(() => _systemPromptKey = value);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final resumes = context.watch<ResumeProvider>();
    final systemPrompts = context.watch<SystemPromptProvider>();

    // 默认简历：未手动选择时跟随「最近使用」
    final effectiveResume =
        resumes.byId(_selectedResumeId) ?? resumes.defaultResume;
    final effectiveSystemPrompt = systemPrompts.resolve(_systemPromptKey);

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
          label: '选择截图或长截图',
          icon: CupertinoIcons.photo,
          style: IosButtonStyle.tinted,
          onPressed: _ocrRunning ? null : _pickImage,
        ),
        if (_imagePaths.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            _captureFrameCount > 1
                ? '已接收长截图（$_captureFrameCount 屏）'
                : '已选择截图，也可直接分享截图到本 App',
            style: Ios.footnote(context),
          ),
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
              style: Ios.footnote(context).copyWith(
                color: _ocrHintIsSuccess
                    ? Ios.green(context)
                    : Ios.red(context),
              ),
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
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * 0.46,
                    ),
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
              title: '系统提示词',
              onTap: _pickSystemPrompt,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 170),
                    child: Text(
                      effectiveSystemPrompt.name,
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
          label: _generating ? '生成中 · $_generationElapsedSeconds 秒' : '生成两个版本',
          icon: _generating ? null : CupertinoIcons.sparkles,
          loading: _generating,
          onPressed: (_generating || !settings.hasApiKey)
              ? null
              : () => _generate(),
        ),
        if (_generating) ...[
          const SizedBox(height: 12),
          IosGroup(
            children: [
              IosRow(
                leading: const CupertinoActivityIndicator(radius: 9),
                title: _cancelRequested ? '正在取消请求…' : '模型正在生成',
                subtitle:
                    '已等待 $_generationElapsedSeconds 秒，最长等待 ${LlmService.receiveTimeoutSeconds} 秒',
              ),
              IosRow(
                title: _cancelRequested ? '取消处理中' : '取消本次生成',
                titleColor: _cancelRequested
                    ? Ios.label3(context)
                    : Ios.red(context),
                onTap: _cancelRequested ? null : _cancelGeneration,
              ),
            ],
          ),
        ],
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
        if (_results.isNotEmpty) ...[
          const SizedBox(height: 16),
          IosGroup(
            header: '生成结果 · ${_results.length} 个版本',
            children: [
              IosRow(
                title: '简历：${_usedResumeName ?? ''}',
                subtitle: '提示词：${_usedSystemPromptName ?? ''}',
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < _results.length; i++) ...[
            _VariantCard(
              index: i,
              result: _results[i],
              onCopy: () => _copyResult(_results[i]),
            ),
            const SizedBox(height: 12),
          ],
          _ResultActions(
            generating: _generating,
            onRegenerate: () => _generate(),
            onTweak: (instruction) => _generate(tweakInstruction: instruction),
          ),
        ],
      ],
    );
  }
}

/// 单个候选版本，可独立复制。
class _VariantCard extends StatelessWidget {
  final int index;
  final String result;
  final VoidCallback onCopy;

  const _VariantCard({
    required this.index,
    required this.result,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return IosGroup(
      header: index == 0 ? '方案一 · 匹配直达' : '方案二 · 自然对话',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SelectableText(result, style: Ios.body(context)),
          ),
        ),
        IosRow(
          title: '复制这一版',
          titleColor: Ios.accent(context),
          trailing: Text('${result.length} 字', style: Ios.footnote(context)),
          onTap: onCopy,
        ),
      ],
    );
  }
}

class _ResultActions extends StatelessWidget {
  final bool generating;
  final VoidCallback onRegenerate;
  final ValueChanged<String> onTweak;

  const _ResultActions({
    required this.generating,
    required this.onRegenerate,
    required this.onTweak,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        IosChip(label: '重新生成两版', onPressed: generating ? null : onRegenerate),
        for (final instruction in kTweakInstructions)
          IosChip(
            label: instruction,
            onPressed: generating ? null : () => onTweak(instruction),
          ),
      ],
    );
  }
}
