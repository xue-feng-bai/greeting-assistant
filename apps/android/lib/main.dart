import 'dart:async';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'pages/main_scaffold.dart';
import 'providers/history_provider.dart';
import 'providers/resume_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/system_prompt_provider.dart';
import 'services/diagnostic_logger.dart';
import 'ui/ios.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      final logger = DiagnosticLogger.instance;
      await logger.initialize(appVersion: '2.0.2+4');
      FlutterError.onError = (details) {
        logger.error(
          'flutter.framework.error',
          fields: {
            'library': details.library,
            'context': details.context?.toDescription(),
          },
          error: details.exception,
          stackTrace: details.stack,
        );
        FlutterError.presentError(details);
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        logger.error('flutter.platform.error', error: error, stackTrace: stack);
        return true;
      };
      runApp(const GreetingAssistantApp());
    },
    (error, stack) {
      DiagnosticLogger.instance.error(
        'dart.zone.uncaught',
        error: error,
        stackTrace: stack,
      );
    },
  );
}

class GreetingAssistantApp extends StatelessWidget {
  const GreetingAssistantApp({super.key});

  /// iOS 风格主题：纯净背景、iOS 蓝、无水波纹、iOS 滑动转场。
  ThemeData _theme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final accent = isDark ? Ios.blueDark : Ios.blueLight;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: isDark
          ? CupertinoColors.black
          : const Color(0xFFF2F2F7),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: accent,
        onPrimary: CupertinoColors.white,
        secondary: accent,
        onSecondary: CupertinoColors.white,
        error: isDark ? Ios.redDark : Ios.redLight,
        onError: CupertinoColors.white,
        surface: isDark ? const Color(0xFF1C1C1E) : CupertinoColors.white,
        onSurface: isDark ? CupertinoColors.white : CupertinoColors.black,
      ),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: accent,
        scaffoldBackgroundColor: isDark
            ? CupertinoColors.black
            : const Color(0xFFF2F2F7),
        barBackgroundColor: isDark
            ? const Color(0xF01C1C1E)
            : const Color(0xF0FFFFFF),
        textTheme: CupertinoTextThemeData(primaryColor: accent),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
        ChangeNotifierProvider(create: (_) => ResumeProvider()..load()),
        ChangeNotifierProvider(create: (_) => SystemPromptProvider()..load()),
        ChangeNotifierProvider(create: (_) => HistoryProvider()..load()),
      ],
      child: MaterialApp(
        title: '打招呼助手',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.system, // 深色模式跟随系统
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: const MainScaffold(),
      ),
    );
  }
}
