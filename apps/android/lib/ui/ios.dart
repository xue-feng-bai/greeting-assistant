import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// iOS 风格设计系统（对标 iOS 17+）。
///
/// - 浅色：#F2F2F7 分组背景 / 纯白卡片 / #007AFF
/// - 深色：纯黑背景 / #1C1C1E 分组卡片 / #0A84FF
/// - 字号层级：大标题 34 粗体、正文 17、辅助说明 13–15 灰
class Ios {
  Ios._();

  static bool dark(BuildContext context) =>
      MediaQuery.platformBrightnessOf(context) == Brightness.dark;

  // ---- 系统色 ----
  static const Color blueLight = Color(0xFF007AFF);
  static const Color blueDark = Color(0xFF0A84FF);
  static const Color greenLight = Color(0xFF34C759);
  static const Color greenDark = Color(0xFF30D158);
  static const Color redLight = Color(0xFFFF3B30);
  static const Color redDark = Color(0xFFFF453A);
  static const Color orangeLight = Color(0xFFFF9500);
  static const Color orangeDark = Color(0xFFFF9F0A);

  static Color accent(BuildContext c) => dark(c) ? blueDark : blueLight;
  static Color green(BuildContext c) => dark(c) ? greenDark : greenLight;
  static Color red(BuildContext c) => dark(c) ? redDark : redLight;
  static Color orange(BuildContext c) => dark(c) ? orangeDark : orangeLight;

  // ---- 背景 / 填充 ----
  static Color bg(BuildContext c) =>
      dark(c) ? const Color(0xFF000000) : const Color(0xFFF2F2F7);
  static Color card(BuildContext c) =>
      dark(c) ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
  static Color fill(BuildContext c) =>
      dark(c) ? const Color(0x3D787880) : const Color(0x1F787880);

  // ---- 文字 ----
  static Color label(BuildContext c) =>
      dark(c) ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
  static Color label2(BuildContext c) =>
      dark(c) ? const Color(0x99EBEBF5) : const Color(0x993C3C43);
  static Color label3(BuildContext c) =>
      dark(c) ? const Color(0x4DEBEBF5) : const Color(0x4D3C3C43);
  static Color separator(BuildContext c) =>
      dark(c) ? const Color(0x99545458) : const Color(0x1F3C3C43);

  // ---- 字号（iOS HIG）----
  static TextStyle largeTitle(BuildContext c) => TextStyle(
      fontSize: 34,
      fontWeight: FontWeight.w700,
      color: label(c),
      letterSpacing: 0.36,
      height: 1.16);
  static TextStyle title3(BuildContext c) =>
      TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: label(c));
  static TextStyle headline(BuildContext c) =>
      TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: label(c));
  static TextStyle body(BuildContext c) =>
      TextStyle(fontSize: 17, color: label(c), height: 1.3);
  static TextStyle subhead(BuildContext c) =>
      TextStyle(fontSize: 15, color: label(c));
  static TextStyle footnote(BuildContext c) =>
      TextStyle(fontSize: 13, color: label2(c), height: 1.3);
  static TextStyle caption(BuildContext c) =>
      TextStyle(fontSize: 12, color: label3(c));
}

/// 大标题页面骨架：SafeArea + 顶部 34pt 大标题（iOS 设置/备忘录风），内容可滚动。
class IosPage extends StatelessWidget {
  final String title;
  final List<Widget> children;

  /// 大标题行右侧操作按钮（如「+」）。
  final List<Widget>? actions;

  /// 内容滚动时的内边距（默认水平 16）。
  final EdgeInsets contentPadding;

  const IosPage({
    super.key,
    required this.title,
    required this.children,
    this.actions,
    this.contentPadding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Ios.bg(context),
      body: SafeArea(
        child: ListView(
          padding: contentPadding,
          children: [
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(title, style: Ios.largeTitle(context)),
                ),
                ...?actions,
              ],
            ),
            const SizedBox(height: 18),
            ...children,
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

/// inset grouped 分组卡片：圆角 12 容器，行间 0.5 细分隔线（左缩进 16），
/// 可带组标题（header）与组脚注（footer）。
class IosGroup extends StatelessWidget {
  final String? header;
  final String? footer;
  final List<Widget> children;

  const IosGroup({super.key, this.header, this.footer, required this.children});

  @override
  Widget build(BuildContext context) {
    final body = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        body.add(Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Container(height: 0.5, color: Ios.separator(context)),
        ));
      }
      body.add(children[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 6),
            child: Text(header!, style: Ios.footnote(context)),
          ),
        Container(
          decoration: BoxDecoration(
            color: Ios.card(context),
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: body),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 16, top: 6),
            child: Text(footer!, style: Ios.footnote(context)),
          ),
      ],
    );
  }
}

/// 分组列表行：leading + 标题/副标题 + trailing，整行可点（按下浅灰反馈，无水波纹）。
class IosRow extends StatefulWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;
  final EdgeInsets padding;

  const IosRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.titleColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
  });

  @override
  State<IosRow> createState() => _IosRowState();
}

class _IosRowState extends State<IosRow> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: widget.padding,
      child: Row(
        children: [
          if (widget.leading != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: widget.leading,
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.title,
                  style: Ios.body(context).copyWith(color: widget.titleColor),
                ),
                if (widget.subtitle != null) ...[
                  const SizedBox(height: 1),
                  Text(
                    widget.subtitle!,
                    style: Ios.footnote(context),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (widget.trailing != null) ?widget.trailing,
        ],
      ),
    );
    if (widget.onTap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: Container(
        color: _down ? Ios.fill(context) : null,
        child: row,
      ),
    );
  }
}

/// 行内输入（iOS 设置风）：左侧固定宽标签 + 右侧无边框输入框。
class IosFieldRow extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final Widget? suffix;
  final double labelWidth;

  const IosFieldRow({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.obscure = false,
    this.keyboardType,
    this.suffix,
    this.labelWidth = 92,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.only(left: 16, right: 8),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(label, style: Ios.body(context)),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: obscure,
              keyboardType: keyboardType,
              style: Ios.body(context),
              cursorColor: Ios.accent(context),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: hint,
                hintStyle:
                    Ios.body(context).copyWith(color: Ios.label3(context)),
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              ),
            ),
          ),
          ?suffix,
        ],
      ),
    );
  }
}

/// 输入框：浅灰填充、圆角 10、无边框（iOS 搜索框风）。
class IosTextField extends StatelessWidget {
  final TextEditingController controller;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final int? maxLines;
  final int? minLines;

  const IosTextField({
    super.key,
    required this.controller,
    this.hint,
    this.obscure = false,
    this.keyboardType,
    this.maxLines = 1,
    this.minLines,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      maxLines: maxLines,
      minLines: minLines,
      style: Ios.body(context),
      cursorColor: Ios.accent(context),
      decoration: InputDecoration(
        filled: true,
        fillColor: Ios.fill(context),
        hintText: hint,
        hintStyle: Ios.body(context).copyWith(color: Ios.label3(context)),
        border: OutlineInputBorder(
            borderRadius: radius, borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: radius, borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: radius, borderSide: BorderSide.none),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      ),
    );
  }
}

/// 按钮风格：filled（蓝底白字）/ tinted（浅灰底蓝字）/ destructive（浅灰底红字）。
enum IosButtonStyle { filled, tinted, destructive }

/// iOS 风格按钮：圆角 14、17pt 半粗、按下变暗（CupertinoButton 自带）。
class IosButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final IosButtonStyle style;
  final bool loading;

  const IosButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.style = IosButtonStyle.filled,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final Color bg;
    final Color fg;
    switch (style) {
      case IosButtonStyle.filled:
        bg = enabled ? Ios.accent(context) : Ios.fill(context);
        fg = enabled ? CupertinoColors.white : Ios.label3(context);
      case IosButtonStyle.tinted:
        bg = Ios.fill(context);
        fg = enabled ? Ios.accent(context) : Ios.label3(context);
      case IosButtonStyle.destructive:
        bg = Ios.fill(context);
        fg = enabled ? Ios.red(context) : Ios.label3(context);
    }
    return SizedBox(
      width: double.infinity,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
        borderRadius: BorderRadius.circular(14),
        color: bg,
        disabledColor: Ios.fill(context),
        onPressed: enabled ? onPressed : null,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              const CupertinoActivityIndicator(radius: 9)
            else if (icon != null)
              Icon(icon, size: 19, color: fg),
            if (loading || icon != null) const SizedBox(width: 7),
            Flexible(
              child: Text(
                loading ? '$label…' : label,
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w600, color: fg),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 小号胶囊按钮（微调指令等场景）。
class IosChip extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const IosChip({super.key, required this.label, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      borderRadius: BorderRadius.circular(18),
      color: Ios.fill(context),
      minimumSize: Size.zero,
      onPressed: onPressed,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          color: enabled ? Ios.accent(context) : Ios.label3(context),
        ),
      ),
    );
  }
}

/// 顶部轻提示（iOS 式 HUD）：深色半透明胶囊，自动消失。
void showIosToast(BuildContext context, String message) {
  final overlay = Overlay.of(context);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => _IosToastWidget(message: message),
  );
  overlay.insert(entry);
  Timer(const Duration(milliseconds: 2300), () {
    if (entry.mounted) entry.remove();
  });
}

class _IosToastWidget extends StatelessWidget {
  final String message;

  const _IosToastWidget({required this.message});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).viewPadding.top + 14;
    return Positioned(
      top: top,
      left: 24,
      right: 24,
      child: Center(
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xE61C1C1E),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 15, color: CupertinoColors.white, height: 1.3),
            ),
          ),
        ),
      ),
    );
  }
}

/// CupertinoAlertDialog 风格的确认框，返回用户是否确认。
Future<bool> showIosConfirm(
  BuildContext context, {
  required String title,
  String? content,
  String cancelText = '取消',
  String confirmText = '确定',
  bool destructive = false,
}) async {
  final result = await showCupertinoDialog<bool>(
    context: context,
    builder: (context) => CupertinoAlertDialog(
      title: Text(title),
      content: content != null ? Text(content) : null,
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(cancelText),
        ),
        CupertinoDialogAction(
          isDestructiveAction: destructive,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmText),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// ActionSheet 菜单项。
class IosSheetAction<T> {
  final T value;
  final String label;
  final bool destructive;

  const IosSheetAction({
    required this.value,
    required this.label,
    this.destructive = false,
  });
}

/// CupertinoActionSheet 风格菜单，返回选中的 value（取消返回 null）。
Future<T?> showIosActionSheet<T>(
  BuildContext context, {
  String? title,
  required List<IosSheetAction<T>> actions,
}) {
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (context) => CupertinoActionSheet(
      title: title != null ? Text(title) : null,
      actions: [
        for (final action in actions)
          CupertinoActionSheetAction(
            isDestructiveAction: action.destructive,
            onPressed: () => Navigator.of(context).pop(action.value),
            child: Text(action.label),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('取消'),
      ),
    ),
  );
}

/// 适合长名称和多选项的底部选择面板。
class IosSelectionOption<T> {
  final T value;
  final String label;
  final String? detail;

  const IosSelectionOption({
    required this.value,
    required this.label,
    this.detail,
  });
}

Future<T?> showIosSelectionSheet<T>(
  BuildContext context, {
  required String title,
  required List<IosSelectionOption<T>> options,
  T? selectedValue,
}) {
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (sheetContext) => Align(
      alignment: Alignment.bottomCenter,
      child: CupertinoPopupSurface(
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.58,
            child: Column(
              children: [
                SizedBox(
                  height: 54,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Text(title, style: Ios.headline(sheetContext)),
                      Positioned(
                        right: 8,
                        child: CupertinoButton(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          child: const Text('取消'),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(height: 0.5, color: Ios.separator(sheetContext)),
                Expanded(
                  child: ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: options.length,
                    separatorBuilder: (_, _) => Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Container(
                        height: 0.5,
                        color: Ios.separator(sheetContext),
                      ),
                    ),
                    itemBuilder: (context, index) {
                      final option = options[index];
                      final selected = option.value == selectedValue;
                      return CupertinoButton(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        onPressed: () =>
                            Navigator.of(sheetContext).pop(option.value),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    option.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Ios.body(sheetContext).copyWith(
                                      color: Ios.label(sheetContext),
                                    ),
                                  ),
                                  if (option.detail case final detail?) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      detail,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Ios.footnote(sheetContext),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            if (selected)
                              Icon(
                                CupertinoIcons.check_mark,
                                size: 20,
                                color: Ios.accent(sheetContext),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// 右上角圆形加号按钮（iOS 大标题页常用）。
class IosAddButton extends StatelessWidget {
  final VoidCallback onPressed;

  const IosAddButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Ios.fill(context),
          shape: BoxShape.circle,
        ),
        child: Icon(CupertinoIcons.add, size: 20, color: Ios.accent(context)),
      ),
    );
  }
}
